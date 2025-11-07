# ClickHouse JOIN Quick Reference

## The Challenge

**Problem**: Two tables `t1` and `t2`, each with 5 rows. What are the minimum and maximum number of rows that can result from joining them?

## Answer Summary

| JOIN Type | Min Rows | Max Rows | Min Condition | Max Condition |
|-----------|----------|----------|---------------|---------------|
| **INNER JOIN** | 0 | 25 | No matches | All rows share same key |
| **LEFT OUTER JOIN** | 5 | 25 | Any case | All rows share same key |
| **RIGHT OUTER JOIN** | 5 | 25 | Any case | All rows share same key |
| **FULL OUTER JOIN** | 5 | 25 | Perfect 1:1 match | All rows share same key |
| **CROSS JOIN** | 25 | 25 | Always | Always |

**Formula**: For tables with `m` and `n` rows:
- Maximum for most JOINs: `m × n` (Cartesian product)
- CROSS JOIN always: `m × n`
- LEFT JOIN minimum: `m` (left table size)
- RIGHT JOIN minimum: `n` (right table size)

## Standard JOIN Types

### INNER JOIN
Returns only rows that match in both tables.

```sql
SELECT * FROM t1 INNER JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ Only matching rows
- ✅ Can produce 0 rows (no matches)
- ✅ Can duplicate rows (multiple matches)
- ❌ Rows without matches are excluded

**Min rows**: 0 (when no matches exist)
**Max rows**: m × n (when all rows share same join key)

### LEFT OUTER JOIN
Returns all rows from left table, matching rows from right (NULL if no match).

```sql
SELECT * FROM t1 LEFT JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ Always returns at least all left table rows
- ✅ Right columns are NULL when no match
- ✅ Can duplicate left rows (multiple right matches)
- ❌ Never produces fewer rows than left table

**Min rows**: m (left table size)
**Max rows**: m × n

**Common mistake**: Using `count(*)` instead of `count(column)` - this counts NULL rows!

### RIGHT OUTER JOIN
Returns all rows from right table, matching rows from left (NULL if no match).

```sql
SELECT * FROM t1 RIGHT JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- Mirror of LEFT JOIN
- Less common (can rewrite as LEFT JOIN by swapping tables)

**Min rows**: n (right table size)
**Max rows**: m × n

### FULL OUTER JOIN
Returns all rows from both tables, matching where possible.

```sql
SELECT * FROM t1 FULL OUTER JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ All rows from both tables included
- ✅ NULLs on both sides for unmatched rows
- ✅ Best for finding all data with optional matches

**Min rows**: max(m, n) when perfect 1:1 match, or m when m=n and all match
**Max rows**: m × n (all share key)
**Typical no-matches case**: m + n (all rows, no matches)

### CROSS JOIN
Cartesian product - every row from left with every row from right.

```sql
SELECT * FROM t1 CROSS JOIN t2;
-- Equivalent to:
SELECT * FROM t1, t2;
```

**Characteristics:**
- ✅ No join condition needed
- ⚠️ Always produces m × n rows regardless of data
- ⚠️ Can explode quickly (1000 × 1000 = 1 million rows!)

**Min rows**: m × n
**Max rows**: m × n
**(Always the same!)**

## ClickHouse-Specific JOIN Types

### SEMI JOIN (LEFT/RIGHT)
Returns rows from left table that have a match in right, **without duplicating or returning right columns**.

```sql
SELECT * FROM t1 LEFT SEMI JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ No duplicates (even if multiple matches)
- ✅ Only left table columns returned
- ✅ Equivalent to `WHERE id IN (SELECT ...)`
- 🚀 Faster than INNER JOIN + DISTINCT

**Use case**: "Which users made a purchase?" (don't care how many purchases)

**Difference from INNER JOIN:**
- INNER: Returns duplicates if right has multiple matches
- SEMI: Returns each left row at most once

### ANTI JOIN (LEFT/RIGHT)
Returns rows from left table that do **NOT** have a match in right.

```sql
SELECT * FROM t1 LEFT ANTI JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ Opposite of SEMI JOIN
- ✅ Equivalent to `WHERE id NOT IN (SELECT ...)`
- ✅ Clearer than `LEFT JOIN ... WHERE right.id IS NULL`
- 🚀 Optimized for non-existence checks

**Use case**: "Which users have NOT made a purchase?"

### ANY JOIN
Returns only the **first** match (non-deterministic which one).

```sql
SELECT * FROM t1 INNER ANY JOIN t2 ON t1.id = t2.id;
```

**Characteristics:**
- ✅ Performance optimization
- ⚠️ Non-deterministic (which match is "first" is undefined)
- ✅ Avoids duplicates from multiple matches
- 🚀 Faster than regular join when you don't care which match

**Use case**: "Does user have ANY purchase?" (don't care which one)

**Warning**: Result depends on data order and internal implementation!

### ASOF JOIN
Time-series join: matches on the **nearest row** with time <= condition.

```sql
SELECT *
FROM orders o
ASOF LEFT JOIN prices p
  ON o.product_id = p.product_id
  AND o.order_time >= p.valid_from;
```

**Characteristics:**
- ✅ Perfect for point-in-time queries
- ✅ Finds nearest earlier match
- ⚠️ Right table must be sorted by ASOF key
- ⚠️ Uses >= or > operator only

**Use case**: "What was the price when this order was placed?" (historical price lookup)

**Requirements:**
1. Right table sorted by ASOF column
2. Inequality operator (>= or >)
3. Typically used with timestamps

## Common Mistakes

### ❌ Mistake 1: NULL Matching
```sql
-- NULLs do NOT match in standard JOINs!
SELECT * FROM t1 JOIN t2 ON t1.id = t2.id;
-- If both have NULL ids, they won't match
```

**✅ Fix**: Explicit NULL handling
```sql
SELECT * FROM t1 JOIN t2
  ON (t1.id = t2.id OR (t1.id IS NULL AND t2.id IS NULL));
```

### ❌ Mistake 2: count(*) with LEFT JOIN
```sql
-- WRONG: counts NULL row too
SELECT u.user_id, count(*) as orders
FROM users u LEFT JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id;
-- Users with no orders show count=1 instead of 0!
```

**✅ Fix**: Use count(column)
```sql
SELECT u.user_id, count(o.order_id) as orders
FROM users u LEFT JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id;
```

### ❌ Mistake 3: Forgetting FINAL
```sql
-- WRONG: May get duplicate rows with ReplacingMergeTree
SELECT * FROM users u
JOIN user_profiles p ON u.id = p.id;
```

**✅ Fix**: Add FINAL
```sql
SELECT * FROM users u
JOIN user_profiles FINAL p ON u.id = p.id;
```

### ❌ Mistake 4: Accidental CROSS JOIN
```sql
-- WRONG: Forgot join condition
SELECT * FROM users, orders, dates;
-- Result: 5 × 7 × 3 = 105 rows (Cartesian product!)
```

**✅ Fix**: Always specify join conditions
```sql
SELECT *
FROM users u
JOIN orders o ON u.user_id = o.user_id
CROSS JOIN dates d;  -- Intentional if needed
```

### ❌ Mistake 5: Using INNER when you want LEFT
```sql
-- WRONG: Excludes users without orders
SELECT u.user_id, count(*)
FROM users u
INNER JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id;
-- Missing users with 0 orders!
```

**✅ Fix**: Use LEFT JOIN
```sql
SELECT u.user_id, count(o.order_id)
FROM users u
LEFT JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id;
```

## JOIN Type Decision Tree

```
Do you need all rows from one table?
├─ YES → LEFT/RIGHT/FULL OUTER JOIN
│   └─ Which table(s)?
│       ├─ Left only → LEFT JOIN
│       ├─ Right only → RIGHT JOIN
│       └─ Both → FULL OUTER JOIN
│
└─ NO → Do you need existence check only?
    ├─ YES → SEMI/ANTI JOIN
    │   ├─ Has match? → SEMI JOIN
    │   └─ No match? → ANTI JOIN
    │
    └─ NO → INNER JOIN or CROSS JOIN
        ├─ With condition → INNER JOIN
        │   └─ Performance: first match only? → ANY JOIN
        │   └─ Time-series? → ASOF JOIN
        └─ No condition → CROSS JOIN
```

## Quick Comparison

| Need | Use This | Instead Of |
|------|----------|------------|
| All left rows | LEFT JOIN | INNER JOIN |
| Existence check | SEMI JOIN | INNER JOIN + DISTINCT |
| Non-existence | ANTI JOIN | LEFT JOIN + IS NULL |
| First match only | ANY JOIN | Regular JOIN + LIMIT |
| Time-series | ASOF JOIN | Complex subqueries |
| All combinations | CROSS JOIN | Nested loops |

## Performance Tips

1. **Filter before joining**: Reduce table size before join
2. **Join on indexed columns**: Faster lookups
3. **Smaller table first**: Usually better (ClickHouse optimizes this)
4. **Use SEMI/ANTI**: Instead of IN/NOT IN with subqueries
5. **Pre-aggregate**: GROUP BY before joining when possible
6. **Use ANY for existence**: When you don't care which match
7. **Watch for Cartesian products**: Always check row count expectations

## Testing JOIN Behavior

```sql
-- Create test tables
CREATE TABLE t1 (id Int32, val String) ENGINE = Memory;
CREATE TABLE t2 (id Int32, val String) ENGINE = Memory;

-- Scenario 1: No matches
INSERT INTO t1 VALUES (1,'a'),(2,'b'),(3,'c'),(4,'d'),(5,'e');
INSERT INTO t2 VALUES (6,'f'),(7,'g'),(8,'h'),(9,'i'),(10,'j');

SELECT 'INNER', count(*) FROM t1 INNER JOIN t2 ON t1.id=t2.id;  -- 0
SELECT 'LEFT', count(*) FROM t1 LEFT JOIN t2 ON t1.id=t2.id;    -- 5
SELECT 'FULL', count(*) FROM t1 FULL JOIN t2 ON t1.id=t2.id;    -- 10
SELECT 'CROSS', count(*) FROM t1 CROSS JOIN t2;                 -- 25

-- Scenario 2: All same key
TRUNCATE TABLE t1; TRUNCATE TABLE t2;
INSERT INTO t1 VALUES (1,'a'),(1,'b'),(1,'c'),(1,'d'),(1,'e');
INSERT INTO t2 VALUES (1,'f'),(1,'g'),(1,'h'),(1,'i'),(1,'j');

SELECT 'INNER', count(*) FROM t1 INNER JOIN t2 ON t1.id=t2.id;  -- 25
SELECT 'LEFT', count(*) FROM t1 LEFT JOIN t2 ON t1.id=t2.id;    -- 25
SELECT 'FULL', count(*) FROM t1 FULL JOIN t2 ON t1.id=t2.id;    -- 25
SELECT 'CROSS', count(*) FROM t1 CROSS JOIN t2;                 -- 25
```

## Resources

- **Hands-on examples**: [sql/70_join_min_max_rows.sql](sql/70_join_min_max_rows.sql)
- **Common mistakes**: [sql/71_join_common_mistakes.sql](sql/71_join_common_mistakes.sql)
- **Advanced features**: [sql/72_clickhouse_advanced_joins.sql](sql/72_clickhouse_advanced_joins.sql)
- **Official docs**: [ClickHouse JOIN Clause](https://clickhouse.com/docs/en/sql-reference/statements/select/join)
