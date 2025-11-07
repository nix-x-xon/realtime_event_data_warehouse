# ClickHouse Engines Playground

🚀 **New to this playground?** Start with [GETTING_STARTED.md](GETTING_STARTED.md) for a guided walkthrough!

## Project overview
**Interactive playground for exploring and testing various ClickHouse table engines (ENGINE).** This repository provides a hands-on environment to understand how different engines work, how they store data, and what unique characteristics each one has.

The project includes a realistic product analytics pipeline where events flow through materialized views, demonstrating real-world usage patterns with multiple engine types:

```
[loader] --> raw.events --(MV core.mv_from_raw)--> core.events --(MV mart.mv_daily_user_metrics)--> mart.daily_user_metrics
```

Everything runs locally with Docker Compose and includes a Python loader that generates synthetic deterministic data, making it perfect for repeatable experiments and engine comparisons.

## Currently Implemented Engines

### 🎯 MergeTree Family

#### **MergeTree**
- Used in: [raw.events](sql/10_raw_events.sql), [core.events](sql/20_core_events.sql)
- **Purpose**: Most versatile engine for general-purpose analytics
- **Key features**:
  - Supports partitioning, primary keys, and data sampling
  - Efficient for both INSERT and SELECT operations
  - Data sorted on disk by ORDER BY key
- **Implementation details**:
  - Monthly partitioning: `partition by toYYYYMM(event_date)`
  - Ordered by: `(event_date, user_id, event_time)`
  - Compression: `DoubleDelta + LZ4` codec on timestamps
  - `LowCardinality` for dimension columns (event_name, source, device)

#### **SummingMergeTree**
- Used in: [mart.daily_user_metrics](sql/40_mart_daily_user_metrics.sql)
- **Purpose**: Automatic aggregation of numeric metrics during background merges
- **Key features**:
  - Sums numeric columns when merging parts with identical ORDER BY key
  - Perfect for pre-aggregated metrics (views, signups, purchases, revenue)
  - Reduces storage and speeds up aggregation queries
- **Implementation details**:
  - Auto-sums: `views`, `signups`, `purchases`, `revenue`
  - Ordered by: `(event_date, user_id)`
  - **Important**: When querying, use `sum()` to get final values
- **When to use**: Pre-aggregated dashboards, rollup tables, incremental metrics

## Engines to Explore

This playground can be extended with the following popular ClickHouse engines:

### 🔄 MergeTree Variants
- **ReplacingMergeTree** - Deduplicates rows with same ORDER BY key (keeps latest version)
  - Use case: Slowly changing dimensions, CDC data, event deduplication
- **AggregatingMergeTree** - Stores intermediate aggregation states (more powerful than Summing)
  - Use case: Complex metrics with `quantile`, `uniq`, `groupArray` states
- **CollapsingMergeTree** - Cancels out pairs of rows (sign column: +1/-1)
  - Use case: Modeling updates/deletes in append-only systems
- **VersionedCollapsingMergeTree** - Like Collapsing but with version column for ordering
  - Use case: Out-of-order updates, change data capture

### 📊 Specialized Engines
- **Log Family** (TinyLog, Log, StripeLog)
  - Use case: Temporary data, small tables, write-once-read-many
- **Memory** - Data stored in RAM, lost on restart
  - Use case: Temporary calculations, testing, caching
- **Dictionary** - Special engine for dictionary lookups
  - Use case: Fast key-value lookups, enrichment
- **Distributed** - Sharding across multiple ClickHouse servers
  - Use case: Horizontal scaling, cluster setups
- **Buffer** - Buffers writes in RAM before flushing to destination table
  - Use case: Reduce write load, batch small inserts

### 🔗 Integration Engines
- **Kafka** - Direct integration with Apache Kafka topics
- **MySQL/PostgreSQL** - Query external databases
- **URL** - Read data from HTTP endpoints
- **S3** - Read/write to S3-compatible storage

## What's inside
- `docker-compose.yml` – ClickHouse server (v24.8) plus optional client container
- `.env.example` – Default connection settings; copy to `.env` before running
- `Makefile` – Helper targets for lifecycle, initialization, loading, and queries
- `sql/` – Ordered DDL and example analytics queries
- `loader/` – Python 3.11+ event generator using `clickhouse-connect`
- `scripts/` – Startup helper (`wait_for_ch.sh`) and database initializer (`init_db.sh`)

## Prerequisites
- Docker and Docker Compose Plugin (v2)
- Python 3.11+ with `pip` (for the loader)
- Bash-compatible shell (for the helper scripts and Makefile)

## Quickstart
1. Copy environment defaults: `cp .env.example .env`
2. Start ClickHouse: `make up`
3. Initialize databases, tables, and views: `make init-db`
4. Install loader dependencies: `python3 -m pip install -r loader/requirements.txt`
5. Load synthetic sample data (~50k events across ~10 days): `make load-sample`
6. Run example analytics queries: `make query`

## Exploring Engines

### Compare Storage and Performance
```bash
# Check table sizes and compression
make query  # Then run in clickhouse-client:
SELECT
    table,
    engine,
    formatReadableSize(total_bytes) as size,
    total_rows,
    round(total_bytes / total_rows, 2) as bytes_per_row
FROM system.tables
WHERE database IN ('raw', 'core', 'mart')
ORDER BY total_bytes DESC;

# Check parts and merges
SELECT
    table,
    count() as parts_count,
    sum(rows) as total_rows,
    formatReadableSize(sum(bytes_on_disk)) as disk_size
FROM system.parts
WHERE database = 'mart' AND active
GROUP BY table;
```

### Test SummingMergeTree Behavior
```sql
-- Insert duplicate keys to see automatic summing
INSERT INTO mart.daily_user_metrics VALUES
    ('2024-01-01', 'user_123', 10, 1, 0, 0.0),
    ('2024-01-01', 'user_123', 5, 0, 1, 49.99);

-- Force merge to trigger summation
OPTIMIZE TABLE mart.daily_user_metrics FINAL;

-- Query with sum() to see final aggregated values
SELECT event_date, user_id, sum(views), sum(signups), sum(purchases), sum(revenue)
FROM mart.daily_user_metrics
WHERE user_id = 'user_123'
GROUP BY event_date, user_id;
```

## Learning Resources

This playground includes educational materials to master ClickHouse concepts:

### JOIN Operations (70-72 series)

📚 **Quick Reference**: See [JOIN_GUIDE.md](JOIN_GUIDE.md) for a comprehensive JOIN cheat sheet with decision trees, common mistakes, and performance tips.

**[sql/70_join_min_max_rows.sql](sql/70_join_min_max_rows.sql) - JOIN Row Count Analysis**
- **The Challenge**: Given two tables with 5 rows each, what are the min/max possible rows for each JOIN type?
- Covers: INNER, LEFT, RIGHT, FULL OUTER, CROSS JOIN
- Interactive examples with actual row counts
- NULL handling in JOINs
- Practical formulas and edge cases

**[sql/71_join_common_mistakes.sql](sql/71_join_common_mistakes.sql) - Common JOIN Mistakes**
- 12 typical errors developers make with JOINs
- Real examples of each mistake with explanations
- ✅ Correct solutions for each problem
- Topics covered:
  - Forgetting FINAL with ReplacingMergeTree
  - LEFT vs INNER JOIN confusion
  - Cartesian product explosions
  - NULL matching behavior
  - Join order performance
  - Orphaned foreign keys
  - Type mismatches
  - Pre-aggregation strategies

**[sql/72_clickhouse_advanced_joins.sql](sql/72_clickhouse_advanced_joins.sql) - ClickHouse-Specific JOINs**
- **SEMI JOIN** (LEFT/RIGHT) - Existence checks without duplicates
- **ANTI JOIN** (LEFT/RIGHT) - Non-existence checks (opposite of SEMI)
- **ANY JOIN** - Performance optimization (first match only)
- **ASOF JOIN** - Time-series joins (nearest earlier match)
- Join algorithms (hash, partial_merge, auto)
- Practical use cases and performance tips

**How to use the JOIN learning materials:**
```bash
# Run interactively to see results
clickhouse-client --queries-file sql/70_join_min_max_rows.sql
clickhouse-client --queries-file sql/71_join_common_mistakes.sql
clickhouse-client --queries-file sql/72_clickhouse_advanced_joins.sql

# Or execute specific sections by copying queries
```

### Engine Testing (60-64 series)

📚 **Quick Reference**: See [ENGINES_GUIDE.md](ENGINES_GUIDE.md) for a comprehensive engine comparison guide with decision trees and best practices.

**Available engine examples:**
- [sql/60_test_replacing_merge_tree.sql](sql/60_test_replacing_merge_tree.sql) - ReplacingMergeTree (deduplication)
- [sql/61_test_aggregating_merge_tree.sql](sql/61_test_aggregating_merge_tree.sql) - AggregatingMergeTree (complex aggregations)
- [sql/62_test_collapsing_merge_tree.sql](sql/62_test_collapsing_merge_tree.sql) - CollapsingMergeTree (modeling updates)
- [sql/63_test_specialized_engines.sql](sql/63_test_specialized_engines.sql) - Memory, Log, Buffer engines
- [sql/64_test_integration_engines.sql](sql/64_test_integration_engines.sql) - S3, Kafka, MySQL, PostgreSQL

## Example queries
The [sql/90_example_queries.sql](sql/90_example_queries.sql) script demonstrates several analytics patterns:
- **DAU** (Daily Active Users) – `event_date` and `dau` count
- **WAU / MAU** (Weekly/Monthly Active Users) – grouped by time periods
- **Retention 1/7/28** – cohort analysis with retention percentages
- **Simple funnel** – conversion funnel (page_view → signup → purchase)

## Customizing the event schema
- Extend [sql/10_raw_events.sql](sql/10_raw_events.sql) with new attributes or codecs
- Add the same fields to [sql/20_core_events.sql](sql/20_core_events.sql) and project them inside [sql/30_mv_raw_to_core.sql](sql/30_mv_raw_to_core.sql) using `JSONExtract*` functions
- For derived marts, adjust [sql/40_mart_daily_user_metrics.sql](sql/40_mart_daily_user_metrics.sql) and [sql/50_mv_core_to_daily_metrics.sql](sql/50_mv_core_to_daily_metrics.sql)
- Update [loader/generate_events.py](loader/generate_events.py) to emit new properties

## Performance notes
- `raw.events` partitions by `toYYYYMM(event_date)` and orders by `(event_date, user_id, event_time)` for efficient range scans
- The `DoubleDelta + LZ4` codec on `event_time` reduces storage without sacrificing query speed
- `LowCardinality` columns keep dictionaries for dimensions like `event_name`, `source`, and `device` to shrink storage and accelerate group-bys
- JSON properties are extracted once in `core.events` so downstream SQL hits typed fields
- `SummingMergeTree` on `mart.daily_user_metrics` maintains rolling aggregates that materialized views update incrementally

## Engine Comparison Tips

### When to Use Each Engine

| Engine | Best For | Avoid When |
|--------|----------|------------|
| **MergeTree** | General analytics, time-series, logs | Need real-time updates |
| **SummingMergeTree** | Pre-aggregated metrics, counters | Need exact INSERT order |
| **ReplacingMergeTree** | Deduplication, latest state | Need guaranteed uniqueness immediately |
| **AggregatingMergeTree** | Complex aggregations (quantiles, uniq) | Simple sum/count is enough |
| **CollapsingMergeTree** | Modeling updates/deletes | Data arrives in order |
| **Memory** | Temporary data, tests | Need persistence |

### Key Differences

**MergeTree vs SummingMergeTree:**
- MergeTree: Keeps all rows as-is
- SummingMergeTree: Merges rows with same key, summing numeric columns
- Trade-off: SummingMergeTree saves space but requires `sum()` in queries

**Performance Testing:**
```bash
# Measure query execution time
clickhouse-client --time --query "SELECT ..."

# Check disk usage by table
SELECT
    database, table, engine,
    formatReadableSize(sum(bytes)) AS size
FROM system.parts
WHERE active
GROUP BY database, table, engine
ORDER BY sum(bytes) DESC;
```

## Adding New Engines to This Playground

To add a new engine for testing:

1. Create a new SQL file in `sql/` (e.g., `60_test_replacing_merge_tree.sql`)
2. Define a table with the engine you want to test
3. Add sample INSERT statements to populate test data
4. Document the engine behavior and use cases
5. Run `make init-db` to recreate all objects

**Example - Adding ReplacingMergeTree:**
```sql
-- sql/60_test_replacing_merge_tree.sql
CREATE TABLE IF NOT EXISTS test.user_profiles_replacing
(
    user_id String,
    email String,
    name String,
    updated_at DateTime
)
ENGINE = ReplacingMergeTree(updated_at)
ORDER BY user_id;

-- Insert initial version
INSERT INTO test.user_profiles_replacing VALUES
    ('user_1', 'old@example.com', 'John', '2024-01-01 10:00:00');

-- Insert updated version (will replace old one after merge)
INSERT INTO test.user_profiles_replacing VALUES
    ('user_1', 'new@example.com', 'John Doe', '2024-01-02 15:00:00');

-- Force merge and query with FINAL to see deduplicated result
OPTIMIZE TABLE test.user_profiles_replacing FINAL;
SELECT * FROM test.user_profiles_replacing FINAL WHERE user_id = 'user_1';
```

## Cleanup
- Stop services: `make down`
- Remove the Docker volume manually if needed: `docker volume rm realtime_event_data_warehouse_ch_data`

## Troubleshooting
- **Ports already in use** – Adjust `CH_HTTP_PORT` or `CH_NATIVE_PORT` in `.env` before `make up`
- **ClickHouse not ready** – `scripts/wait_for_ch.sh` waits up to 120s; check `make logs` for details if it keeps failing
- **Loader fails to connect** – Verify `.env` values and ensure ClickHouse is running (`make logs`)
- **Missing Python deps** – Run `python3 -m pip install -r loader/requirements.txt` in your environment
- **Stale objects after schema change** – Run `make down` to drop the volume, then `make up` and `make init-db` to recreate everything cleanly

## Resources
- [ClickHouse Table Engines Documentation](https://clickhouse.com/docs/en/engines/table-engines/)
- [MergeTree Engine Family](https://clickhouse.com/docs/en/engines/table-engines/mergetree-family/)
- [ClickHouse Best Practices](https://clickhouse.com/docs/en/operations/best-practices)

## License
MIT
