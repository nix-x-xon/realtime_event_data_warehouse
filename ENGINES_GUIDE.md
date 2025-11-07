# ClickHouse Engines Quick Reference Guide

## Overview
This guide helps you choose the right ClickHouse table engine for your use case.

## Decision Tree

```
Need persistence?
├─ NO  → Memory, Buffer
└─ YES → Continue...
    │
    Need frequent updates/deletes?
    ├─ YES → CollapsingMergeTree, VersionedCollapsingMergeTree, ReplacingMergeTree
    └─ NO  → Continue...
        │
        Need aggregation?
        ├─ Simple sums → SummingMergeTree
        ├─ Complex (quantiles, uniq) → AggregatingMergeTree
        └─ No aggregation → Continue...
            │
            Table size?
            ├─ Small (<1M rows, static) → Log, TinyLog, StripeLog
            └─ Large or growing → MergeTree
```

## Engine Comparison Matrix

| Engine | Updates | Aggregation | Use Case | Complexity |
|--------|---------|-------------|----------|------------|
| **MergeTree** | ❌ | ❌ | General analytics, logs | ⭐ Easy |
| **ReplacingMergeTree** | ✅ Dedup | ❌ | User profiles, CDC | ⭐⭐ Medium |
| **SummingMergeTree** | ❌ | ✅ Simple | Counters, metrics | ⭐⭐ Medium |
| **AggregatingMergeTree** | ❌ | ✅ Complex | Quantiles, uniq | ⭐⭐⭐ Advanced |
| **CollapsingMergeTree** | ✅ Cancel | ❌ | Modeling updates | ⭐⭐⭐ Advanced |
| **VersionedCollapsingMergeTree** | ✅ Cancel | ❌ | Out-of-order updates | ⭐⭐⭐⭐ Expert |
| **Memory** | ✅ | ❌ | Temp calculations | ⭐ Easy |
| **Log/TinyLog** | ❌ | ❌ | Small static data | ⭐ Easy |
| **Buffer** | ✅ | ❌ | Batch writes | ⭐⭐ Medium |

## Implemented Examples in This Repo

### ✅ Currently Available
- **MergeTree**: [raw.events](sql/10_raw_events.sql), [core.events](sql/20_core_events.sql) - Base analytics
- **SummingMergeTree**: [mart.daily_user_metrics](sql/40_mart_daily_user_metrics.sql) - Aggregated metrics
- **ReplacingMergeTree**: [Test example](sql/60_test_replacing_merge_tree.sql) - Deduplication demo
- **AggregatingMergeTree**: [Test example](sql/61_test_aggregating_merge_tree.sql) - Complex aggregations
- **CollapsingMergeTree**: [Test example](sql/62_test_collapsing_merge_tree.sql) - Update modeling
- **Specialized Engines**: [Test examples](sql/63_test_specialized_engines.sql) - Memory, Log, Buffer
- **Integration Engines**: [Test examples](sql/64_test_integration_engines.sql) - S3, Kafka, MySQL, etc.

### 🔄 To Be Added
- **VersionedCollapsingMergeTree** - Out-of-order update handling
- **GraphiteMergeTree** - Time-series rollup for Graphite
- **Null** - Discarding writes (testing)
- **Set** - Set membership checks
- **Join** - Persistent JOIN tables

## Common Patterns

### Pattern 1: Event Pipeline (Current Implementation)
```
Raw Events (MergeTree)
  → Materialized View
  → Core Events (MergeTree)
  → Materialized View
  → Aggregated Metrics (SummingMergeTree)
```

### Pattern 2: User Profile Management
```
User Updates Stream
  → ReplacingMergeTree (keeps latest version)
  → Query with FINAL for current state
```

### Pattern 3: Real-time Metrics
```
Events (MergeTree)
  → Materialized View with aggregation
  → AggregatingMergeTree (stores states)
  → Query with -Merge functions
```

### Pattern 4: CDC / Change Tracking
```
Database Changes
  → CollapsingMergeTree (sign column: +1/-1)
  → Query with sum(sign) > 0 for active records
```

### Pattern 5: High-frequency Writes
```
Application Writes
  → Buffer (RAM accumulation)
  → Periodic flush
  → MergeTree (persistent storage)
```

## Performance Characteristics

### Write Speed (fastest to slowest)
1. **Memory** - RAM only, no disk I/O
2. **Buffer** - Batched RAM writes
3. **TinyLog/Log** - Simple append
4. **MergeTree** - Sorted inserts with parts
5. **AggregatingMergeTree** - Requires state calculation

### Read Speed (for analytics queries)
1. **Memory** - RAM access
2. **SummingMergeTree** - Pre-aggregated (with sum())
3. **AggregatingMergeTree** - Pre-aggregated (with -Merge)
4. **MergeTree** - Full scan with indexes
5. **Log family** - Full table scan

### Storage Efficiency
1. **SummingMergeTree** - Auto-reduces rows
2. **AggregatingMergeTree** - Stores states (compact)
3. **MergeTree** - Compressed but all rows
4. **ReplacingMergeTree** - Eventually deduplicated
5. **Memory** - RAM usage

## Testing New Engines

### Quick Test Template
```sql
-- 1. Create test database
CREATE DATABASE IF NOT EXISTS test;

-- 2. Create table with engine
CREATE TABLE test.my_engine_test (...) ENGINE = <Engine>;

-- 3. Insert test data
INSERT INTO test.my_engine_test VALUES (...);

-- 4. Query and verify behavior
SELECT * FROM test.my_engine_test;

-- 5. Check storage
SELECT
    table, engine,
    formatReadableSize(total_bytes) as size,
    total_rows
FROM system.tables
WHERE database = 'test' AND table = 'my_engine_test';

-- 6. Cleanup
DROP TABLE test.my_engine_test;
```

## Useful System Queries

### Check Table Engine Info
```sql
SELECT
    database, table, engine,
    formatReadableSize(total_bytes) as size,
    total_rows,
    partition_key, sorting_key
FROM system.tables
WHERE database IN ('raw', 'core', 'mart', 'test')
ORDER BY total_bytes DESC;
```

### Monitor Merge Activity
```sql
SELECT
    database, table,
    count() as parts_count,
    sum(rows) as total_rows,
    formatReadableSize(sum(bytes_on_disk)) as disk_size
FROM system.parts
WHERE active
GROUP BY database, table
ORDER BY parts_count DESC;
```

### Check Compression Ratio
```sql
SELECT
    table,
    formatReadableSize(sum(data_compressed_bytes)) as compressed,
    formatReadableSize(sum(data_uncompressed_bytes)) as uncompressed,
    round(sum(data_uncompressed_bytes) / sum(data_compressed_bytes), 2) as ratio
FROM system.columns
WHERE database = 'raw'
GROUP BY table;
```

## Common Mistakes to Avoid

### ❌ Don't
- Use ReplacingMergeTree without FINAL in queries (before merge)
- Use SummingMergeTree without sum() in queries
- Use CollapsingMergeTree without inserting sign pairs (-1, +1)
- Use Memory engine for production data
- Use Buffer for critical data (risk of data loss)
- Query MySQL/PostgreSQL engines in tight loops
- Forget to create indexes on MergeTree ORDER BY clause

### ✅ Do
- Use MergeTree as default for most cases
- Partition large tables by date
- Use LowCardinality for dimensions
- Apply compression codecs (DoubleDelta, LZ4)
- Test with real data volumes
- Monitor merge activity
- Optimize after testing (OPTIMIZE TABLE FINAL)

## Resources
- [Official ClickHouse Engines Docs](https://clickhouse.com/docs/en/engines/table-engines/)
- [MergeTree Family Guide](https://clickhouse.com/docs/en/engines/table-engines/mergetree-family/)
- [Integration Engines](https://clickhouse.com/docs/en/engines/table-engines/integrations/)
- [Special Engines](https://clickhouse.com/docs/en/engines/table-engines/special/)

## Contributing to This Playground

Want to add a new engine example?

1. Create `sql/6X_test_<engine_name>.sql`
2. Include:
   - Engine description and use cases
   - CREATE TABLE example
   - Sample INSERT statements
   - Query examples demonstrating behavior
   - Comparison with similar engines
   - Best practices and gotchas
3. Update [README.md](README.md) if needed
4. Run `make init-db` to test

Example structure:
```sql
-- ================================================
-- <Engine Name> Testing
-- ================================================
-- Purpose: ...
-- Use cases: ...
-- Key feature: ...

CREATE TABLE test.example_table (...) ENGINE = <Engine>;

-- Test data
INSERT INTO test.example_table VALUES (...);

-- Demonstration queries
SELECT ...;

-- Comparison with alternatives
...

-- Best practices
-- 1. ...
-- 2. ...
```
