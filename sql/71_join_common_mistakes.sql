-- ================================================
-- Common JOIN Mistakes and Misconceptions
-- ================================================
-- This file demonstrates typical errors developers make with JOINs
-- and explains why they happen and how to fix them

create database if not exists learning;

-- ================================================
-- Setup Test Data
-- ================================================

create or replace table learning.users
(
    user_id   Int32,
    username  String,
    country   String
)
engine = Memory;

create or replace table learning.orders
(
    order_id  Int32,
    user_id   Int32,
    amount    Float64,
    status    String
)
engine = Memory;

create or replace table learning.products
(
    product_id Int32,
    name       String,
    price      Float64
)
engine = Memory;

insert into learning.users values
    (1, 'alice', 'US'),
    (2, 'bob', 'UK'),
    (3, 'charlie', 'US'),
    (4, 'diana', 'FR'),
    (5, 'eve', 'UK');

insert into learning.orders values
    (101, 1, 99.99, 'completed'),
    (102, 1, 149.50, 'completed'),
    (103, 2, 75.00, 'pending'),
    (104, 3, 200.00, 'completed'),
    (105, 3, 50.00, 'cancelled'),
    (106, 3, 120.00, 'completed'),
    (107, 6, 85.00, 'completed');  -- user_id 6 doesn't exist in users!

insert into learning.products values
    (1, 'Laptop', 999.99),
    (2, 'Mouse', 29.99),
    (3, 'Keyboard', 79.99);

select '=== Test Data Loaded ===' as status;

-- ================================================
-- MISTAKE 1: Forgetting FINAL with ReplacingMergeTree
-- ================================================

select '=== MISTAKE 1: Missing FINAL ===' as section;

create or replace table learning.user_profiles
(
    user_id    Int32,
    email      String,
    updated_at DateTime
)
engine = ReplacingMergeTree(updated_at)
order by user_id;

insert into learning.user_profiles values
    (1, 'old@example.com', '2024-01-01 10:00:00'),
    (1, 'new@example.com', '2024-01-02 15:00:00'),  -- updated version
    (2, 'bob@example.com', '2024-01-01 10:00:00');

-- ❌ WRONG: Joining without FINAL
select '❌ WRONG - Without FINAL (may get duplicates):' as warning;
select u.user_id, u.username, p.email
from learning.users u
inner join learning.user_profiles p on u.user_id = p.user_id
order by u.user_id, p.updated_at;
-- Problem: May return 2 rows for user_id=1 (both old and new email)

-- ✅ CORRECT: Using FINAL
select '✅ CORRECT - With FINAL:' as solution;
select u.user_id, u.username, p.email
from learning.users u
inner join learning.user_profiles final p on u.user_id = p.user_id
order by u.user_id;
-- Result: Only latest email for user_id=1

-- ================================================
-- MISTAKE 2: Confusing LEFT JOIN and INNER JOIN
-- ================================================

select '=== MISTAKE 2: LEFT vs INNER JOIN Confusion ===' as section;

-- ❌ WRONG: Using INNER JOIN when you want all users
select '❌ WRONG - INNER JOIN (loses users without orders):' as warning;
select
    u.user_id,
    u.username,
    count(o.order_id) as order_count
from learning.users u
inner join learning.orders o on u.user_id = o.user_id
group by u.user_id, u.username
order by u.user_id;
-- Problem: Users without orders (diana=4, eve=5) are missing!

-- ✅ CORRECT: Using LEFT JOIN to include all users
select '✅ CORRECT - LEFT JOIN (includes all users):' as solution;
select
    u.user_id,
    u.username,
    count(o.order_id) as order_count  -- count(column) ignores NULLs
from learning.users u
left join learning.orders o on u.user_id = o.user_id
group by u.user_id, u.username
order by u.user_id;
-- Result: All 5 users, diana and eve have 0 orders

-- Common misconception:
select '⚠️ COMMON MISTAKE - Using count(*) with LEFT JOIN:' as warning;
select
    u.user_id,
    u.username,
    count(*) as order_count  -- ❌ This counts the NULL row too!
from learning.users u
left join learning.orders o on u.user_id = o.user_id
group by u.user_id, u.username
order by u.user_id;
-- Problem: Users without orders show count=1 instead of 0!

-- ✅ CORRECT: Use count(column) or countIf()
select '✅ CORRECT - count(o.order_id) or countIf():' as solution;
select
    u.user_id,
    u.username,
    count(o.order_id) as order_count,          -- Correct
    countIf(o.order_id IS NOT NULL) as count2  -- Also correct
from learning.users u
left join learning.orders o on u.user_id = o.user_id
group by u.user_id, u.username
order by u.user_id;

-- ================================================
-- MISTAKE 3: Cartesian Product Explosion
-- ================================================

select '=== MISTAKE 3: Accidental Cartesian Product ===' as section;

create or replace table learning.dates
(
    date Date
)
engine = Memory;

insert into learning.dates values
    ('2024-01-01'),
    ('2024-01-02'),
    ('2024-01-03');

-- ❌ WRONG: Forgot join condition
select '❌ WRONG - Missing join condition:' as warning;
select
    'This returns ' || toString(count()) || ' rows!' as result
from learning.users, learning.orders, learning.dates;
-- Result: 5 users × 7 orders × 3 dates = 105 rows! (Cartesian product)

-- ✅ CORRECT: Always specify join conditions
select '✅ CORRECT - Proper join conditions:' as solution;
select
    u.username,
    o.order_id,
    d.date
from learning.users u
inner join learning.orders o on u.user_id = o.user_id
cross join learning.dates d  -- Intentional cross join if needed
where o.status = 'completed'
limit 5;

-- Warning sign: Unexpectedly large result set
select '⚠️ How to detect:' as tip;
select 'If result has way more rows than expected, check for missing JOIN conditions' as advice;

-- ================================================
-- MISTAKE 4: NULLs Don't Match
-- ================================================

select '=== MISTAKE 4: Expecting NULLs to Match ===' as section;

create or replace table learning.t1
(
    id Int32,
    val String
)
engine = Memory;

create or replace table learning.t2
(
    id Int32,
    val String
)
engine = Memory;

insert into learning.t1 values (1, 'a'), (NULL, 'b'), (3, 'c');
insert into learning.t2 values (1, 'x'), (NULL, 'y'), (NULL, 'z');

-- ❌ WRONG: Expecting NULLs to match
select '❌ WRONG - NULLs do NOT match:' as warning;
select
    t1.id as t1_id,
    t1.val as t1_val,
    t2.id as t2_id,
    t2.val as t2_val
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: Only 1 row (id=1). NULL rows are excluded!

-- ✅ CORRECT: Explicit NULL matching if needed
select '✅ CORRECT - Explicit NULL matching:' as solution;
select
    t1.id as t1_id,
    t1.val as t1_val,
    t2.id as t2_id,
    t2.val as t2_val
from learning.t1
inner join learning.t2 on (t1.id = t2.id OR (t1.id IS NULL AND t2.id IS NULL));
-- Result: 3 rows (1 match + 2 NULL×NULL combinations)

-- ================================================
-- MISTAKE 5: Wrong Join Order (Performance)
-- ================================================

select '=== MISTAKE 5: Inefficient Join Order ===' as section;

create or replace table learning.large_table
(
    id Int32,
    data String
)
engine = Memory;

create or replace table learning.small_filter
(
    id Int32
)
engine = Memory;

-- Simulate large table
insert into learning.large_table
select number, concat('data_', toString(number))
from numbers(10000);

-- Small filter table
insert into learning.small_filter values (1), (5), (10);

-- ❌ LESS EFFICIENT: Large table first
select '❌ LESS EFFICIENT - Large table first:' as warning;
select count(*)
from learning.large_table l
inner join learning.small_filter s on l.id = s.id;
-- ClickHouse optimizer usually handles this, but order can matter

-- ✅ MORE EFFICIENT: Smaller/filtered table first
select '✅ MORE EFFICIENT - Smaller table first:' as solution;
select count(*)
from learning.small_filter s
inner join learning.large_table l on s.id = l.id;

-- Best practice: Filter early
select '✅ BEST PRACTICE - Filter before join:' as solution;
select count(*)
from (
    select * from learning.large_table where id <= 100
) l
inner join learning.small_filter s on l.id = s.id;

-- ================================================
-- MISTAKE 6: Duplicate Column Names
-- ================================================

select '=== MISTAKE 6: Ambiguous Column Names ===' as section;

create or replace table learning.table1
(
    id   Int32,
    name String,
    type String
)
engine = Memory;

create or replace table learning.table2
(
    id   Int32,
    name String,
    type String
)
engine = Memory;

insert into learning.table1 values (1, 'Alice', 'user');
insert into learning.table2 values (1, 'Order-1', 'order');

-- ❌ WRONG: Ambiguous column reference
select '❌ WRONG - Ambiguous columns:' as warning;
-- This would error: select id, name, type from learning.table1 join learning.table2 using id;
select 'Cannot select "id" without qualifier - which table?' as error;

-- ✅ CORRECT: Use table aliases
select '✅ CORRECT - Table aliases:' as solution;
select
    t1.id as user_id,
    t1.name as user_name,
    t1.type as user_type,
    t2.id as order_id,
    t2.name as order_name,
    t2.type as order_type
from learning.table1 t1
inner join learning.table2 t2 on t1.id = t2.id;

-- Alternative: USING clause (deduplicates common columns)
select '✅ ALTERNATIVE - USING clause:' as solution;
select *
from learning.table1 t1
inner join learning.table2 t2 using (id);
-- Result: 'id' appears once, other columns prefixed

-- ================================================
-- MISTAKE 7: Filtering After Join Instead of Before
-- ================================================

select '=== MISTAKE 7: Filter Placement ===' as section;

-- ❌ WRONG: Filtering after join (processes more data)
select '❌ LESS EFFICIENT - Filter after join:' as warning;
select
    u.username,
    o.order_id,
    o.amount
from learning.users u
inner join learning.orders o on u.user_id = o.user_id
where u.country = 'US';  -- Filter applied after join
-- Works, but joins all users first, then filters

-- ✅ CORRECT: Pre-filter with subquery or WHERE before join
select '✅ MORE EFFICIENT - Filter before join:' as solution;
select
    u.username,
    o.order_id,
    o.amount
from (
    select * from learning.users where country = 'US'
) u
inner join learning.orders o on u.user_id = o.user_id;
-- Only joins US users

-- Note: ClickHouse optimizer often handles this automatically (predicate pushdown)
-- but explicit pre-filtering makes intent clear

-- ================================================
-- MISTAKE 8: Self-Join Without Alias
-- ================================================

select '=== MISTAKE 8: Self-Join Mistakes ===' as section;

create or replace table learning.employees
(
    emp_id     Int32,
    emp_name   String,
    manager_id Int32
)
engine = Memory;

insert into learning.employees values
    (1, 'Alice', NULL),    -- CEO (no manager)
    (2, 'Bob', 1),         -- Reports to Alice
    (3, 'Charlie', 1),     -- Reports to Alice
    (4, 'Diana', 2),       -- Reports to Bob
    (5, 'Eve', 2);         -- Reports to Bob

-- ❌ WRONG: Missing aliases in self-join
select '❌ WRONG - Ambiguous self-join:' as warning;
-- This would error:
-- select emp_name, manager_id from learning.employees join learning.employees on emp_id = manager_id;

-- ✅ CORRECT: Use clear aliases
select '✅ CORRECT - Proper self-join:' as solution;
select
    e.emp_name as employee,
    m.emp_name as manager
from learning.employees e
left join learning.employees m on e.manager_id = m.emp_id
order by e.emp_id;

-- ================================================
-- MISTAKE 9: Multiple JOINs Without Parentheses
-- ================================================

select '=== MISTAKE 9: Complex Join Clarity ===' as section;

-- ❌ CONFUSING: Long chain without clear structure
select '❌ CONFUSING - Unclear join chain:' as warning;
select
    u.username,
    o.order_id,
    o.status
from learning.users u
join learning.orders o on u.user_id = o.user_id
join learning.user_profiles p on u.user_id = p.user_id
where o.status = 'completed'
limit 3;
-- Works, but hard to read and maintain

-- ✅ BETTER: Use clear formatting and aliases
select '✅ BETTER - Clear formatting:' as solution;
select
    u.username,
    o.order_id,
    o.status
from learning.users u
    inner join learning.orders o
        on u.user_id = o.user_id
    left join learning.user_profiles p
        on u.user_id = p.user_id
where o.status = 'completed'
limit 3;

-- ✅ BEST: Use CTEs for complex queries
select '✅ BEST - Using CTEs:' as solution;
with
    completed_orders as (
        select * from learning.orders where status = 'completed'
    ),
    user_order_data as (
        select
            u.user_id,
            u.username,
            o.order_id,
            o.amount
        from learning.users u
        inner join completed_orders o on u.user_id = o.user_id
    )
select *
from user_order_data
order by amount desc
limit 3;

-- ================================================
-- MISTAKE 10: Not Handling Orphaned Foreign Keys
-- ================================================

select '=== MISTAKE 10: Orphaned Foreign Keys ===' as section;

-- Notice: order_id 107 has user_id=6, but user 6 doesn't exist!

select '❌ PROBLEM - Orphaned order:' as warning;
select order_id, user_id, amount, status
from learning.orders
where user_id not in (select user_id from learning.users);
-- Result: order_id=107 is orphaned

-- Impact on INNER JOIN
select 'Impact on INNER JOIN (orphan excluded):' as info;
select
    o.order_id,
    o.user_id,
    u.username
from learning.orders o
inner join learning.users u on o.user_id = u.user_id
order by o.order_id;
-- Result: order_id=107 is missing (good for data quality)

-- Impact on RIGHT JOIN
select 'Impact on RIGHT JOIN (orphan included with NULL user):' as info;
select
    u.username,
    o.order_id,
    o.user_id as order_user_id
from learning.users u
right join learning.orders o on u.user_id = o.user_id
order by o.order_id;
-- Result: order_id=107 appears with NULL username

-- ✅ SOLUTION: Always validate foreign keys or use appropriate JOIN type
select '✅ SOLUTION - Detect orphaned records:' as solution;
select
    'Orphaned orders' as issue,
    count(*) as count
from learning.orders o
left join learning.users u on o.user_id = u.user_id
where u.user_id is null;

-- ================================================
-- MISTAKE 11: String vs Numeric Join Keys
-- ================================================

select '=== MISTAKE 11: Type Mismatches ===' as section;

create or replace table learning.t_string
(
    id String,
    val String
)
engine = Memory;

create or replace table learning.t_numeric
(
    id Int32,
    val String
)
engine = Memory;

insert into learning.t_string values ('1', 'a'), ('2', 'b'), ('01', 'c');
insert into learning.t_numeric values (1, 'x'), (2, 'y');

-- ⚠️ WARNING: Implicit conversion may work but be careful
select '⚠️ WARNING - Type conversion in join:' as warning;
select
    ts.id as string_id,
    tn.id as numeric_id,
    ts.val,
    tn.val
from learning.t_string ts
inner join learning.t_numeric tn on ts.id = toString(tn.id);
-- Result: 2 rows ('1'=1, '2'=2), but '01' doesn't match

-- ✅ BEST PRACTICE: Keep join keys same type
select '✅ BEST PRACTICE:' as solution;
select 'Always use same data types for join keys' as advice;
select 'Convert at data load time, not in joins' as advice2;

-- ================================================
-- MISTAKE 12: GROUP BY After Join (Data Explosion)
-- ================================================

select '=== MISTAKE 12: Join Then Group ===' as section;

-- ❌ WRONG: Join creates duplicates, then GROUP BY
select '❌ INEFFICIENT - Join creates many rows:' as warning;
select
    u.user_id,
    u.username,
    sum(o.amount) as total_amount,
    count(*) as row_count
from learning.users u
inner join learning.orders o on u.user_id = o.user_id
group by u.user_id, u.username
order by u.user_id;

-- ✅ BETTER: Pre-aggregate, then join
select '✅ MORE EFFICIENT - Aggregate first:' as solution;
select
    u.user_id,
    u.username,
    coalesce(order_stats.total_amount, 0) as total_amount,
    coalesce(order_stats.order_count, 0) as order_count
from learning.users u
left join (
    select
        user_id,
        sum(amount) as total_amount,
        count(*) as order_count
    from learning.orders
    group by user_id
) order_stats on u.user_id = order_stats.user_id
order by u.user_id;
-- More efficient: aggregate once, join on unique keys

-- ================================================
-- BEST PRACTICES SUMMARY
-- ================================================

select '=== BEST PRACTICES SUMMARY ===' as section;

select 'Practice' as best_practice, 'Reason' as reason
union all
select '1. Always use table aliases', 'Clarity and disambiguation' union all
select '2. Specify join type explicitly', 'INNER vs LEFT is not obvious' union all
select '3. Filter before joining when possible', 'Reduce rows processed' union all
select '4. Use FINAL with ReplacingMergeTree', 'Avoid duplicate rows' union all
select '5. count(column) not count(*) in LEFT JOIN', 'Correct NULL handling' union all
select '6. Pre-aggregate before joining', 'Avoid row explosion' union all
select '7. Match data types in join keys', 'Performance and correctness' union all
select '8. Use CTEs for complex queries', 'Readability and maintainability' union all
select '9. Check for orphaned foreign keys', 'Data quality' union all
select '10. Format multi-line JOINs clearly', 'Code review and debugging';

-- Cleanup
drop table learning.users;
drop table learning.orders;
drop table learning.products;
drop table learning.user_profiles;
drop table learning.dates;
drop table learning.t1;
drop table learning.t2;
drop table learning.large_table;
drop table learning.small_filter;
drop table learning.table1;
drop table learning.table2;
drop table learning.employees;
drop table learning.t_string;
drop table learning.t_numeric;
