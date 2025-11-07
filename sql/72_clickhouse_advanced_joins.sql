-- ================================================
-- ClickHouse Advanced JOIN Features
-- ================================================
-- ClickHouse-specific JOIN types and modifiers:
-- - SEMI JOIN (LEFT/RIGHT)
-- - ANTI JOIN (LEFT/RIGHT)
-- - ANY JOIN (INNER/LEFT/RIGHT)
-- - ASOF JOIN
-- - Join strictness and algorithms

create database if not exists learning;

-- ================================================
-- Setup Test Data
-- ================================================

create or replace table learning.users
(
    user_id    Int32,
    username   String,
    registered DateTime
)
engine = Memory;

create or replace table learning.purchases
(
    purchase_id   Int32,
    user_id       Int32,
    amount        Float64,
    purchase_time DateTime
)
engine = Memory;

create or replace table learning.clicks
(
    user_id    Int32,
    page       String,
    click_time DateTime
)
engine = Memory;

insert into learning.users values
    (1, 'alice', '2024-01-01 10:00:00'),
    (2, 'bob', '2024-01-02 11:00:00'),
    (3, 'charlie', '2024-01-03 12:00:00'),
    (4, 'diana', '2024-01-04 13:00:00'),
    (5, 'eve', '2024-01-05 14:00:00');

insert into learning.purchases values
    (101, 1, 99.99, '2024-01-10 10:00:00'),
    (102, 1, 149.50, '2024-01-11 11:00:00'),
    (103, 2, 75.00, '2024-01-10 12:00:00'),
    (104, 3, 200.00, '2024-01-12 13:00:00'),
    (105, 3, 50.00, '2024-01-13 14:00:00');

insert into learning.clicks values
    (1, '/home', '2024-01-10 09:30:00'),
    (1, '/product/A', '2024-01-10 09:45:00'),
    (1, '/cart', '2024-01-10 09:50:00'),
    (2, '/home', '2024-01-10 11:00:00'),
    (2, '/product/B', '2024-01-10 11:30:00'),
    (3, '/home', '2024-01-12 12:00:00'),
    (4, '/home', '2024-01-15 10:00:00'),
    (4, '/pricing', '2024-01-15 10:15:00');

select '=== Test Data Loaded ===' as status;

-- ================================================
-- 1. SEMI JOIN (LEFT/RIGHT)
-- ================================================
-- Returns rows from left table that have a match in right table
-- Does NOT return columns from right table
-- Does NOT duplicate rows if multiple matches exist

select '=== SEMI JOIN ===' as section;

-- Use case: "Which users have made purchases?"
select '--- LEFT SEMI JOIN ---' as description;
select
    user_id,
    username
from learning.users
left semi join learning.purchases using (user_id)
order by user_id;
-- Result: users 1, 2, 3 (only these have purchases)
-- Note: user 1 appears once even though they have 2 purchases!

-- Compare with INNER JOIN (returns duplicates)
select '--- INNER JOIN (for comparison) ---' as description;
select
    u.user_id,
    u.username
from learning.users u
inner join learning.purchases p using (user_id)
order by u.user_id;
-- Result: user 1 appears twice (has 2 purchases)

-- Compare with IN subquery (similar to SEMI JOIN)
select '--- IN subquery (equivalent to SEMI JOIN) ---' as description;
select
    user_id,
    username
from learning.users
where user_id in (select user_id from learning.purchases)
order by user_id;
-- Result: Same as SEMI JOIN

-- RIGHT SEMI JOIN: Reverse perspective
select '--- RIGHT SEMI JOIN ---' as description;
select
    purchase_id,
    user_id,
    amount
from learning.purchases
right semi join learning.users using (user_id)
order by purchase_id;
-- Result: All purchases that belong to existing users

-- Key differences SEMI vs INNER:
select '=== SEMI vs INNER Comparison ===' as comparison;
with
    semi_result as (
        select count(*) as cnt
        from learning.users
        left semi join learning.purchases using (user_id)
    ),
    inner_result as (
        select count(distinct u.user_id) as cnt
        from learning.users u
        inner join learning.purchases p using (user_id)
    )
select
    'SEMI JOIN' as join_type,
    semi_result.cnt as user_count
from semi_result
union all
select
    'INNER JOIN (distinct)',
    inner_result.cnt
from inner_result;

-- ================================================
-- 2. ANTI JOIN (LEFT/RIGHT)
-- ================================================
-- Returns rows from left table that do NOT have a match in right table
-- Opposite of SEMI JOIN

select '=== ANTI JOIN ===' as section;

-- Use case: "Which users have NOT made purchases?"
select '--- LEFT ANTI JOIN ---' as description;
select
    user_id,
    username
from learning.users
left anti join learning.purchases using (user_id)
order by user_id;
-- Result: users 4, 5 (no purchases)

-- Compare with NOT IN subquery
select '--- NOT IN subquery (equivalent) ---' as description;
select
    user_id,
    username
from learning.users
where user_id not in (select user_id from learning.purchases)
order by user_id;
-- Result: Same as ANTI JOIN

-- Compare with LEFT JOIN + NULL check
select '--- LEFT JOIN + NULL (traditional approach) ---' as description;
select
    u.user_id,
    u.username
from learning.users u
left join learning.purchases p using (user_id)
where p.user_id is null
order by u.user_id;
-- Result: Same, but ANTI JOIN is clearer and faster

-- RIGHT ANTI JOIN: Purchases without valid users
select '--- RIGHT ANTI JOIN ---' as description;

-- First, add an orphaned purchase
insert into learning.purchases values
    (999, 999, 50.00, '2024-01-20 10:00:00');

select
    purchase_id,
    user_id,
    amount
from learning.purchases
right anti join learning.users using (user_id)
order by purchase_id;
-- Result: purchase_id=999 (user_id=999 doesn't exist in users)

-- ================================================
-- 3. ANY JOIN (INNER/LEFT/RIGHT)
-- ================================================
-- When there are multiple matches, returns only the FIRST match
-- Optimization: faster than ALL join, but non-deterministic

select '=== ANY JOIN ===' as section;

-- Setup: User with multiple purchases
select '--- Data check: alice has multiple purchases ---' as info;
select user_id, count(*) as purchase_count
from learning.purchases
group by user_id
having purchase_count > 1;

-- Standard INNER JOIN (returns all matches)
select '--- Standard INNER JOIN (ALL matches) ---' as description;
select
    u.user_id,
    u.username,
    p.purchase_id,
    p.amount
from learning.users u
inner join learning.purchases p using (user_id)
where u.user_id = 1
order by p.purchase_id;
-- Result: 2 rows for alice (both purchases)

-- INNER ANY JOIN (returns only first match)
select '--- INNER ANY JOIN (first match only) ---' as description;
select
    u.user_id,
    u.username,
    p.purchase_id,
    p.amount
from learning.users u
inner any join learning.purchases p using (user_id)
where u.user_id = 1;
-- Result: 1 row (arbitrary first match)
-- ⚠️ Which match is "first" is non-deterministic!

-- LEFT ANY JOIN
select '--- LEFT ANY JOIN ---' as description;
select
    u.user_id,
    u.username,
    p.purchase_id,
    p.amount
from learning.users u
left any join learning.purchases p using (user_id)
order by u.user_id;
-- Result: Each user appears once, at most one purchase per user

-- Use case: Performance optimization when you don't care which match
select '✅ When to use ANY JOIN:' as use_case;
select 'Performance optimization' as scenario,
       'When you only need to know IF a match exists' as reason union all
select 'Example', 'User has at least one purchase (don\'t care which)' union all
select '⚠️ Warning', 'Result is non-deterministic - which row is undefined';

-- ================================================
-- 4. ASOF JOIN
-- ================================================
-- Time-series join: matches on closest time <= condition
-- Perfect for event correlation, point-in-time joins

select '=== ASOF JOIN ===' as section;

-- Use case: "What was the last click before each purchase?"
select '--- ASOF JOIN: Last click before purchase ---' as description;

select
    p.purchase_id,
    p.user_id,
    p.purchase_time,
    c.page as last_page_before_purchase,
    c.click_time as last_click_time
from learning.purchases p
asof left join learning.clicks c
    on p.user_id = c.user_id
    and p.purchase_time >= c.click_time
order by p.purchase_id;
-- Result: Each purchase matched with nearest earlier click

-- ASOF with strict inequality
select '--- ASOF with strictly less than ---' as description;

create or replace table learning.prices
(
    product_id Int32,
    price      Float64,
    valid_from DateTime
)
engine = Memory;

create or replace table learning.orders
(
    order_id   Int32,
    product_id Int32,
    order_time DateTime
)
engine = Memory;

insert into learning.prices values
    (1, 99.99, '2024-01-01 00:00:00'),
    (1, 89.99, '2024-01-10 00:00:00'),  -- price drop
    (1, 79.99, '2024-01-20 00:00:00'),  -- another drop
    (2, 49.99, '2024-01-01 00:00:00');

insert into learning.orders values
    (1, 1, '2024-01-05 10:00:00'),  -- should get price 99.99
    (2, 1, '2024-01-15 10:00:00'),  -- should get price 89.99
    (3, 1, '2024-01-25 10:00:00'),  -- should get price 79.99
    (4, 2, '2024-01-10 10:00:00');  -- should get price 49.99

-- ASOF JOIN: Get price valid at order time
select
    o.order_id,
    o.product_id,
    o.order_time,
    p.price as price_at_order_time,
    p.valid_from
from learning.orders o
asof left join learning.prices p
    on o.product_id = p.product_id
    and o.order_time >= p.valid_from
order by o.order_id;
-- Result: Each order gets correct historical price

-- ASOF requirements:
select '⚠️ ASOF JOIN Requirements:' as requirements;
select '1. Right table must be sorted by ASOF key' as req1 union all
select '2. Inequality operator must be >= or >' union all
select '3. Typically used with time-series data' union all
select '4. Left table can have multiple rows per key';

-- ================================================
-- 5. Join Algorithms (Engine Settings)
-- ================================================

select '=== JOIN ALGORITHMS ===' as section;

-- ClickHouse supports different join algorithms:
-- - hash (default): Hash join in memory
-- - partial_merge: Merge join for sorted data
-- - prefer_partial_merge: Try merge, fallback to hash
-- - auto: Let ClickHouse decide

select 'Join algorithm can be specified:' as info;
select 'SET join_algorithm = ''hash'';' as example1 union all
select 'SET join_algorithm = ''partial_merge'';' union all
select 'SET join_algorithm = ''auto'';';

-- Hash join (default, fast for small-medium tables)
select '--- Hash Join (default) ---' as algo;
select
    u.username,
    count(p.purchase_id) as purchases
from learning.users u
left join learning.purchases p using (user_id)
group by u.username
settings join_algorithm = 'hash';

-- For very large joins, consider these settings:
select '📚 Large Join Settings:' as settings_info;
select 'max_bytes_in_join' as setting, 'Limit join hash table size' as description union all
select 'join_overflow_mode', 'throw or break on overflow' union all
select 'max_rows_in_join', 'Limit rows in hash table' union all
select 'partial_merge_join_rows_in_right_blocks', 'Merge join block size';

-- ================================================
-- 6. CROSS JOIN with ASOF-like behavior
-- ================================================

select '=== Advanced Patterns ===' as section;

-- Pattern: Find first event after user registration
select '--- First purchase after registration ---' as pattern;

select
    u.user_id,
    u.username,
    u.registered,
    min(p.purchase_time) as first_purchase_time,
    dateDiff('day', u.registered, min(p.purchase_time)) as days_to_first_purchase
from learning.users u
left join learning.purchases p
    on u.user_id = p.user_id
    and p.purchase_time > u.registered
group by u.user_id, u.username, u.registered
order by u.user_id;

-- ================================================
-- 7. Comparison Table
-- ================================================

select '=== JOIN TYPE COMPARISON ===' as section;

select
    'JOIN Type' as join_type,
    'Duplicates' as duplicates,
    'Right Columns' as right_columns,
    'Use Case' as use_case
union all
select 'INNER', 'Yes (if multi-match)', 'Yes', 'Matching rows only' union all
select 'LEFT', 'Yes (if multi-match)', 'Yes (NULL if no match)', 'All left rows' union all
select 'LEFT SEMI', 'No', 'No', 'Existence check (which left rows have match)' union all
select 'LEFT ANTI', 'No', 'No', 'Non-existence check (which left rows have no match)' union all
select 'LEFT ANY', 'No (first match)', 'Yes', 'Performance: one arbitrary match per left row' union all
select 'ASOF', 'No (nearest match)', 'Yes', 'Time-series: nearest earlier match';

-- ================================================
-- 8. Practical Examples
-- ================================================

select '=== PRACTICAL EXAMPLES ===' as section;

-- Example 1: Active users (clicked but didn't purchase)
select '--- Example 1: Users who clicked but never purchased ---' as example;
select distinct
    c.user_id,
    u.username
from learning.clicks c
inner join learning.users u using (user_id)
left anti join learning.purchases p using (user_id)
order by c.user_id;
-- Result: Users who clicked but have no purchases

-- Example 2: Conversion funnel with SEMI/ANTI
select '--- Example 2: Conversion funnel ---' as example;
with
    total_users as (
        select count(*) as cnt from learning.users
    ),
    clicked as (
        select count(*) as cnt
        from learning.users
        left semi join learning.clicks using (user_id)
    ),
    purchased as (
        select count(*) as cnt
        from learning.users
        left semi join learning.purchases using (user_id)
    )
select
    'Total Users' as stage,
    total_users.cnt as count,
    100.0 as percentage
from total_users
union all
select
    'Clicked',
    clicked.cnt,
    round(100.0 * clicked.cnt / total_users.cnt, 2)
from clicked, total_users
union all
select
    'Purchased',
    purchased.cnt,
    round(100.0 * purchased.cnt / total_users.cnt, 2)
from purchased, total_users;

-- Example 3: Time-to-convert with ASOF
select '--- Example 3: Time from registration to first purchase ---' as example;
select
    u.user_id,
    u.username,
    u.registered,
    p.purchase_time as first_purchase,
    dateDiff('hour', u.registered, p.purchase_time) as hours_to_convert
from learning.users u
asof left join learning.purchases p
    on u.user_id = p.user_id
    and p.purchase_time >= u.registered
where p.purchase_time is not null
order by hours_to_convert;

-- Example 4: Find users with ANY purchase > 100
select '--- Example 4: Users with any high-value purchase ---' as example;
select
    user_id,
    username
from learning.users
left semi join (
    select user_id from learning.purchases where amount > 100
) high_value using (user_id)
order by user_id;

-- ================================================
-- Performance Tips
-- ================================================

select '=== PERFORMANCE TIPS ===' as section;

select 'Tip' as tip, 'Explanation' as explanation
union all
select 'Use SEMI instead of IN + DISTINCT', 'SEMI JOIN is optimized, doesn\'t duplicate' union all
select 'Use ANTI instead of LEFT JOIN + IS NULL', 'ANTI JOIN is clearer and faster' union all
select 'Use ANY for existence checks', 'Faster when you don\'t need all matches' union all
select 'Use ASOF for time-series', 'Specialized for point-in-time queries' union all
select 'Pre-filter before joining', 'Reduce rows in hash table' union all
select 'Sort right table for ASOF', 'ASOF requires sorted right table' union all
select 'Monitor join_overflow_mode', 'Prevent OOM on huge joins';

-- ================================================
-- Common Pitfalls
-- ================================================

select '=== COMMON PITFALLS ===' as section;

select '❌ Pitfall' as pitfall, '✅ Solution' as solution
union all
select 'Using INNER when you meant SEMI', 'Use SEMI to avoid duplicates' union all
select 'Using LEFT JOIN + IS NULL for anti-join', 'Use ANTI JOIN instead' union all
select 'Forgetting ASOF requires sorted data', 'Ensure right table is sorted' union all
select 'Using ANY JOIN and expecting deterministic results', 'ANY is non-deterministic' union all
select 'Mixing ALL and ANY in same query', 'Be consistent with join strictness';

-- Cleanup
drop table learning.users;
drop table learning.purchases;
drop table learning.clicks;
drop table learning.prices;
drop table learning.orders;
