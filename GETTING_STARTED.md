# Getting Started with ClickHouse Playground

This guide helps you navigate the learning materials in this repository.

## Quick Navigation

📖 **Documentation:**
- [README.md](README.md) - Main project overview and setup
- [ENGINES_GUIDE.md](ENGINES_GUIDE.md) - Complete guide to ClickHouse table engines
- [JOIN_GUIDE.md](JOIN_GUIDE.md) - Complete guide to JOIN operations
- This file - Getting started walkthrough

🎯 **Hands-on Materials:**
- SQL files 60-64: Engine testing and examples
- SQL files 70-72: JOIN operations and best practices

## Learning Paths

### Path 1: Complete Beginner to ClickHouse

**Day 1: Setup and Basic Concepts**
```bash
# 1. Start the environment
make up
make init-db
make load-sample

# 2. Explore the data
make query

# 3. Review basic project structure
cat README.md
```

**Day 2: Understanding Table Engines**
```bash
# Read the guide
cat ENGINES_GUIDE.md

# Run basic engine examples
clickhouse-client --queries-file sql/10_raw_events.sql
clickhouse-client --queries-file sql/40_mart_daily_user_metrics.sql

# Check what's running
clickhouse-client --query "
SELECT database, table, engine, total_rows
FROM system.tables
WHERE database IN ('raw', 'core', 'mart')
ORDER BY database, table"
```

**Day 3: Advanced Engines**
```bash
# Test ReplacingMergeTree
clickhouse-client --queries-file sql/60_test_replacing_merge_tree.sql

# Test AggregatingMergeTree
clickhouse-client --queries-file sql/61_test_aggregating_merge_tree.sql

# Test CollapsingMergeTree
clickhouse-client --queries-file sql/62_test_collapsing_merge_tree.sql
```

**Day 4: JOIN Operations**
```bash
# Read the guide
cat JOIN_GUIDE.md

# Work through JOIN examples
clickhouse-client --queries-file sql/70_join_min_max_rows.sql

# Learn common mistakes
clickhouse-client --queries-file sql/71_join_common_mistakes.sql

# Advanced JOIN features
clickhouse-client --queries-file sql/72_clickhouse_advanced_joins.sql
```

### Path 2: Experienced SQL Developer (Learning ClickHouse)

**Focus: ClickHouse-specific features**

1. **Engine Differences**
   - Read: [ENGINES_GUIDE.md](ENGINES_GUIDE.md) sections on MergeTree variants
   - Practice: Run `sql/61_test_aggregating_merge_tree.sql` (unique to ClickHouse)
   - Practice: Run `sql/62_test_collapsing_merge_tree.sql` (CDC patterns)

2. **ClickHouse JOIN Extensions**
   - Read: [JOIN_GUIDE.md](JOIN_GUIDE.md) - ClickHouse-specific JOINs
   - Practice: `sql/72_clickhouse_advanced_joins.sql`
   - Focus on: SEMI, ANTI, ANY, ASOF joins

3. **Performance Optimization**
   - Review: Compression codecs in `sql/10_raw_events.sql`
   - Review: Materialized views in `sql/30_mv_raw_to_core.sql`
   - Experiment: Run queries from `sql/90_example_queries.sql`

### Path 3: Testing Specific Features

**Scenario: Need to implement deduplication**
```bash
# 1. Read about ReplacingMergeTree
grep -A 20 "ReplacingMergeTree" ENGINES_GUIDE.md

# 2. Run interactive example
clickhouse-client --queries-file sql/60_test_replacing_merge_tree.sql

# 3. Adapt to your use case
clickhouse-client
```

**Scenario: Need to pre-aggregate metrics**
```bash
# 1. Compare options
grep -A 10 "SummingMergeTree\|AggregatingMergeTree" ENGINES_GUIDE.md

# 2. See SummingMergeTree in action (already in project)
clickhouse-client --query "SELECT * FROM mart.daily_user_metrics LIMIT 10"

# 3. See AggregatingMergeTree example
clickhouse-client --queries-file sql/61_test_aggregating_merge_tree.sql
```

**Scenario: Need to join time-series data**
```bash
# 1. Learn about ASOF JOIN
grep -A 30 "ASOF JOIN" JOIN_GUIDE.md

# 2. Run example
clickhouse-client --queries-file sql/72_clickhouse_advanced_joins.sql

# 3. Look for the prices/orders ASOF example
```

## Interactive Exercises

### Exercise 1: JOIN Row Count Challenge

**Goal**: Understand min/max row counts for different JOIN types

```bash
# Open the exercise file
clickhouse-client --queries-file sql/70_join_min_max_rows.sql

# Before running, try to predict:
# Q: Two tables with 5 rows each. How many rows from CROSS JOIN?
# A: Run and find out!
```

**What you'll learn:**
- INNER JOIN: 0 to 25 rows possible
- LEFT JOIN: always at least 5 rows
- CROSS JOIN: always exactly 25 rows
- How to construct edge cases

### Exercise 2: Spot the JOIN Mistake

**Goal**: Identify common JOIN errors

```bash
# Run the mistakes file
clickhouse-client --queries-file sql/71_join_common_mistakes.sql

# Each section shows:
# ❌ WRONG example
# ✅ CORRECT solution
# 📝 Explanation
```

**Common mistakes covered:**
1. Forgetting FINAL with ReplacingMergeTree
2. Using count(*) instead of count(column) in LEFT JOIN
3. Accidental Cartesian products
4. NULL handling in JOINs
5. And 8 more!

### Exercise 3: Engine Selection

**Goal**: Choose the right engine for your use case

```bash
# Interactive decision tree
cat ENGINES_GUIDE.md | grep -A 20 "Decision Tree"

# Test different engines
clickhouse-client --queries-file sql/63_test_specialized_engines.sql
```

**Practice questions:**
1. I need to store temporary calculation results (lost on restart OK)
   - Answer: Memory engine
   - See: `sql/63_test_specialized_engines.sql` - Memory section

2. I need to track user profiles with updates (keep latest only)
   - Answer: ReplacingMergeTree
   - See: `sql/60_test_replacing_merge_tree.sql`

3. I need to pre-aggregate metrics with quantiles
   - Answer: AggregatingMergeTree
   - See: `sql/61_test_aggregating_merge_tree.sql`

## Real-World Scenarios

### Scenario 1: Building a Product Analytics Pipeline

**Current implementation** (already in this repo):
```
Raw Events (MergeTree)
  ↓ Materialized View
Core Events (MergeTree)
  ↓ Materialized View
Daily Metrics (SummingMergeTree)
```

**Files to review:**
1. `sql/10_raw_events.sql` - Raw event storage
2. `sql/30_mv_raw_to_core.sql` - JSON extraction
3. `sql/40_mart_daily_user_metrics.sql` - Aggregated metrics
4. `sql/90_example_queries.sql` - Analytics queries

**Try it:**
```bash
# Load sample data
make load-sample

# Run analytics
make query

# Explore the pipeline
clickhouse-client --query "
SELECT
  'raw.events' as table,
  count() as rows,
  min(event_time) as earliest,
  max(event_time) as latest
FROM raw.events
UNION ALL
SELECT
  'core.events',
  count(),
  min(event_time),
  max(event_time)
FROM core.events
UNION ALL
SELECT
  'mart.daily_user_metrics',
  count(),
  min(event_date),
  max(event_date)
FROM mart.daily_user_metrics"
```

### Scenario 2: User Deduplication

**Problem**: User data comes from multiple sources, need latest version only

**Solution**: ReplacingMergeTree

```bash
# See complete example
clickhouse-client --queries-file sql/60_test_replacing_merge_tree.sql

# Key learnings:
# - Use version column (e.g., updated_at)
# - Always query with FINAL or after OPTIMIZE
# - Good for CDC (Change Data Capture)
```

### Scenario 3: Finding Users Who Abandoned Cart

**Problem**: Which users added items to cart but didn't purchase?

**Solution**: ANTI JOIN

```bash
# See example in advanced JOINs
clickhouse-client --queries-file sql/72_clickhouse_advanced_joins.sql

# Look for ANTI JOIN section
```

**Query pattern:**
```sql
-- Users who clicked but never purchased
SELECT user_id, username
FROM users
LEFT ANTI JOIN purchases USING (user_id);
```

## Troubleshooting

### "Table already exists" error
```bash
# Solution: Tables use CREATE OR REPLACE or IF NOT EXISTS
# If still issues, clean and restart:
make down
make up
make init-db
```

### ClickHouse not starting
```bash
# Check logs
make logs

# Common issues:
# - Port 8123 already in use (change in .env)
# - Port 9000 already in use (change in .env)
# - Insufficient memory (Docker settings)
```

### Queries return unexpected row counts
```bash
# For ReplacingMergeTree/CollapsingMergeTree:
# - Add FINAL keyword
# - Or run OPTIMIZE TABLE ... FINAL

# For SummingMergeTree:
# - Use sum() aggregate function
# - Don't query raw without GROUP BY
```

### "Permission denied" or connection errors
```bash
# Verify ClickHouse is running
docker ps

# Check connectivity
curl http://localhost:8123/ping

# Verify environment
cat .env
```

## Next Steps

### Advanced Topics to Explore

1. **Distributed Tables**
   - Multi-node ClickHouse clusters
   - Sharding strategies
   - Replication

2. **Query Optimization**
   - EXPLAIN syntax
   - Index usage
   - Partition pruning

3. **Data Loading**
   - Batch inserts
   - Kafka integration
   - S3 imports

4. **Production Patterns**
   - Monitoring with system tables
   - Backup strategies
   - Schema migrations

### Suggested Reading Order

1. ✅ [README.md](README.md) - Project setup
2. ✅ [ENGINES_GUIDE.md](ENGINES_GUIDE.md) - Engine fundamentals
3. ✅ [JOIN_GUIDE.md](JOIN_GUIDE.md) - JOIN mastery
4. Run `sql/70-72` - JOIN exercises
5. Run `sql/60-64` - Engine exercises
6. Experiment with `sql/90_example_queries.sql`
7. Build your own tables and queries!

### Practice Ideas

**Beginner:**
- Create a simple log table with TinyLog engine
- Load CSV data into a Memory table
- Write basic SELECT queries with WHERE filters

**Intermediate:**
- Create a ReplacingMergeTree table for user profiles
- Set up a materialized view to aggregate data
- Write queries using SEMI and ANTI joins

**Advanced:**
- Implement CDC with CollapsingMergeTree
- Create complex metrics with AggregatingMergeTree
- Build ASOF JOIN queries for time-series analysis
- Design a complete analytics pipeline

## Community and Resources

**Official Documentation:**
- [ClickHouse Docs](https://clickhouse.com/docs)
- [Table Engines](https://clickhouse.com/docs/en/engines/table-engines)
- [JOIN Clause](https://clickhouse.com/docs/en/sql-reference/statements/select/join)

**This Repository:**
- [GitHub Issues](../../issues) - Ask questions, report bugs
- [Discussions](../../discussions) - Share your experiments

**Tips for Learning:**
- Start with hands-on examples (run the SQL files)
- Read the guides when you need deeper understanding
- Experiment with your own data
- Compare ClickHouse with databases you know (PostgreSQL, MySQL, etc.)

## Quick Reference Commands

```bash
# Start environment
make up

# Initialize database
make init-db

# Load sample data
make load-sample

# Run example queries
make query

# Stop environment
make down

# View logs
make logs

# Connect to ClickHouse client
docker exec -it realtime_event_data_warehouse-clickhouse-1 clickhouse-client

# Execute specific SQL file
clickhouse-client --queries-file sql/filename.sql

# Run single query
clickhouse-client --query "SELECT version()"

# Interactive mode
clickhouse-client
```

Happy learning! 🚀
