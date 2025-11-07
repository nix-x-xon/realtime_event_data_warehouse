-- ================================================
-- JOIN Operations: Min/Max Row Count Analysis
-- ================================================
-- Task: Two tables t1 and t2, each with 5 rows.
-- Question: What is the minimum and maximum number of rows
-- for each JOIN type?
--
-- JOIN types covered:
-- - INNER JOIN
-- - LEFT OUTER JOIN
-- - RIGHT OUTER JOIN
-- - FULL OUTER JOIN
-- - CROSS JOIN

create database if not exists learning;

-- ================================================
-- Test Tables Setup
-- ================================================

-- Table t1: 5 rows
create or replace table learning.t1
(
    id    Int32,
    value String
)
engine = Memory;

-- Table t2: 5 rows
create or replace table learning.t2
(
    id    Int32,
    value String
)
engine = Memory;

-- ================================================
-- SCENARIO 1: INNER JOIN
-- ================================================
-- INNER JOIN returns only matching rows from both tables

select '=== INNER JOIN ===' as section;

-- MINIMUM ROWS: 0
-- When? No matching rows between tables
select '--- MINIMUM: 0 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (6, 'f'), (7, 'g'), (8, 'h'), (9, 'i'), (10, 'j');

select
    'INNER JOIN - No matches' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: 0 rows (no common IDs)

-- MAXIMUM ROWS: 25 (5 × 5)
-- When? Every row in t1 matches every row in t2
select '--- MAXIMUM: 25 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

-- All rows have the same join key
insert into learning.t1 values (1, 'a1'), (1, 'a2'), (1, 'a3'), (1, 'a4'), (1, 'a5');
insert into learning.t2 values (1, 'b1'), (1, 'b2'), (1, 'b3'), (1, 'b4'), (1, 'b5');

select
    'INNER JOIN - All match same key' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: 25 rows (5 × 5 Cartesian product for id=1)

-- Show actual results
select 'Actual rows:' as info;
select t1.id as t1_id, t1.value as t1_value, t2.id as t2_id, t2.value as t2_value
from learning.t1
inner join learning.t2 on t1.id = t2.id
order by t1.value, t2.value;

-- INTERMEDIATE EXAMPLE: Partial matches
select '--- INTERMEDIATE: 5 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (1, 'f'), (2, 'g'), (3, 'h'), (4, 'i'), (5, 'j');

select
    'INNER JOIN - One-to-one matches' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: 5 rows (perfect one-to-one match)

-- ================================================
-- SCENARIO 2: LEFT OUTER JOIN
-- ================================================
-- LEFT JOIN returns all rows from left table + matching from right

select '=== LEFT OUTER JOIN ===' as section;

-- MINIMUM ROWS: 5
-- When? Doesn't matter - always at least all left table rows
select '--- MINIMUM: 5 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (6, 'f'), (7, 'g'), (8, 'h'), (9, 'i'), (10, 'j');

select
    'LEFT JOIN - No matches' as scenario,
    count() as row_count
from learning.t1
left join learning.t2 on t1.id = t2.id;
-- Result: 5 rows (all from t1, t2 fields are NULL)

select 'Actual rows with NULLs:' as info;
select t1.id as t1_id, t1.value as t1_value, t2.id as t2_id, t2.value as t2_value
from learning.t1
left join learning.t2 on t1.id = t2.id;

-- MAXIMUM ROWS: 25 (5 × 5)
-- When? Every left row matches all right rows
select '--- MAXIMUM: 25 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a1'), (1, 'a2'), (1, 'a3'), (1, 'a4'), (1, 'a5');
insert into learning.t2 values (1, 'b1'), (1, 'b2'), (1, 'b3'), (1, 'b4'), (1, 'b5');

select
    'LEFT JOIN - All match same key' as scenario,
    count() as row_count
from learning.t1
left join learning.t2 on t1.id = t2.id;
-- Result: 25 rows (same as INNER JOIN in this case)

-- ================================================
-- SCENARIO 3: RIGHT OUTER JOIN
-- ================================================
-- RIGHT JOIN returns all rows from right table + matching from left

select '=== RIGHT OUTER JOIN ===' as section;

-- MINIMUM ROWS: 5
-- When? Always at least all right table rows
select '--- MINIMUM: 5 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (6, 'f'), (7, 'g'), (8, 'h'), (9, 'i'), (10, 'j');

select
    'RIGHT JOIN - No matches' as scenario,
    count() as row_count
from learning.t1
right join learning.t2 on t1.id = t2.id;
-- Result: 5 rows (all from t2, t1 fields are NULL)

-- MAXIMUM ROWS: 25
-- When? Every right row matches all left rows
select '--- MAXIMUM: 25 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a1'), (1, 'a2'), (1, 'a3'), (1, 'a4'), (1, 'a5');
insert into learning.t2 values (1, 'b1'), (1, 'b2'), (1, 'b3'), (1, 'b4'), (1, 'b5');

select
    'RIGHT JOIN - All match same key' as scenario,
    count() as row_count
from learning.t1
right join learning.t2 on t1.id = t2.id;
-- Result: 25 rows

-- ================================================
-- SCENARIO 4: FULL OUTER JOIN
-- ================================================
-- FULL JOIN returns all rows from both tables, matching where possible

select '=== FULL OUTER JOIN ===' as section;

-- MINIMUM ROWS: 5
-- When? All rows from one table match all rows from another
select '--- MINIMUM: 5 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

-- Each row in t1 matches exactly one row in t2
insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (1, 'f'), (2, 'g'), (3, 'h'), (4, 'i'), (5, 'j');

select
    'FULL JOIN - Perfect one-to-one match' as scenario,
    count() as row_count
from learning.t1
full outer join learning.t2 on t1.id = t2.id;
-- Result: 5 rows (each row finds its pair)

-- MAXIMUM ROWS: 25
-- When? All rows have same key (Cartesian product)
select '--- MAXIMUM: 25 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a1'), (1, 'a2'), (1, 'a3'), (1, 'a4'), (1, 'a5');
insert into learning.t2 values (1, 'b1'), (1, 'b2'), (1, 'b3'), (1, 'b4'), (1, 'b5');

select
    'FULL JOIN - All match same key' as scenario,
    count() as row_count
from learning.t1
full outer join learning.t2 on t1.id = t2.id;
-- Result: 25 rows (5 × 5)

-- INTERMEDIATE: No matches at all
select '--- INTERMEDIATE: 10 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (6, 'f'), (7, 'g'), (8, 'h'), (9, 'i'), (10, 'j');

select
    'FULL JOIN - No matches' as scenario,
    count() as row_count
from learning.t1
full outer join learning.t2 on t1.id = t2.id;
-- Result: 10 rows (5 from t1 + 5 from t2, all with NULLs on opposite side)

select 'Actual rows:' as info;
select t1.id as t1_id, t1.value as t1_value, t2.id as t2_id, t2.value as t2_value
from learning.t1
full outer join learning.t2 on t1.id = t2.id
order by t1_id, t2_id;

-- ================================================
-- SCENARIO 5: CROSS JOIN
-- ================================================
-- CROSS JOIN returns Cartesian product (all combinations)

select '=== CROSS JOIN ===' as section;

-- MINIMUM ROWS: 25 (always!)
-- MAXIMUM ROWS: 25 (always!)
-- CROSS JOIN always produces m × n rows (5 × 5 = 25)
select '--- ALWAYS: 25 rows ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (1, 'f'), (2, 'g'), (3, 'h'), (4, 'i'), (5, 'j');

select
    'CROSS JOIN - Case 1' as scenario,
    count() as row_count
from learning.t1
cross join learning.t2;
-- Result: 25 rows (always 5 × 5)

-- Different data, same result
truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (1, 'a'), (1, 'a'), (1, 'a'), (1, 'a');
insert into learning.t2 values (99, 'z'), (99, 'z'), (99, 'z'), (99, 'z'), (99, 'z');

select
    'CROSS JOIN - Case 2 (different data)' as scenario,
    count() as row_count
from learning.t1
cross join learning.t2;
-- Result: 25 rows (still 5 × 5)

-- Alternative syntax (comma join)
select
    'CROSS JOIN - Alternative syntax' as scenario,
    count() as row_count
from learning.t1, learning.t2;
-- Result: 25 rows (equivalent to CROSS JOIN)

-- ================================================
-- SUMMARY TABLE
-- ================================================

select '=== SUMMARY ===' as section;

select
    'JOIN Type' as join_type,
    'Min Rows' as min_rows,
    'Max Rows' as max_rows,
    'Condition for Min' as min_condition,
    'Condition for Max' as max_condition
union all
select 'INNER JOIN', '0', '25', 'No matches', 'All rows share same key' union all
select 'LEFT OUTER JOIN', '5', '25', 'Any case (always ≥ left table)', 'All rows share same key' union all
select 'RIGHT OUTER JOIN', '5', '25', 'Any case (always ≥ right table)', 'All rows share same key' union all
select 'FULL OUTER JOIN', '5', '25', 'Perfect one-to-one match', 'All rows share same key' union all
select 'CROSS JOIN', '25', '25', 'Always 5×5', 'Always 5×5';

-- ================================================
-- COMPLEX SCENARIOS
-- ================================================

select '=== COMPLEX SCENARIOS ===' as section;

-- Scenario: Multiple matching rows (one-to-many)
select '--- One-to-Many Join ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

-- t1: 5 rows, 2 distinct keys
insert into learning.t1 values
    (1, 'a1'),
    (1, 'a2'),
    (1, 'a3'),
    (2, 'b1'),
    (2, 'b2');

-- t2: 5 rows, 2 distinct keys
insert into learning.t2 values
    (1, 'c1'),
    (1, 'c2'),
    (2, 'd1'),
    (2, 'd2'),
    (2, 'd3');

select
    'One-to-Many INNER JOIN' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: 9 rows (3×2 for id=1 + 2×3 for id=2)

-- Verify the calculation
select 'Breakdown by key:' as info;
select
    t1.id,
    count() as match_count
from learning.t1
inner join learning.t2 on t1.id = t2.id
group by t1.id
order by t1.id;

-- ================================================
-- NULL HANDLING IN JOINS
-- ================================================

select '=== NULL HANDLING ===' as section;

truncate table learning.t1;
truncate table learning.t2;

-- Tables with NULL keys
insert into learning.t1 values (1, 'a'), (2, 'b'), (NULL, 'c'), (NULL, 'd'), (3, 'e');
insert into learning.t2 values (1, 'f'), (NULL, 'g'), (NULL, 'h'), (2, 'i'), (3, 'j');

select
    'INNER JOIN with NULLs' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on t1.id = t2.id;
-- Result: 3 rows (NULLs don't match each other!)

select 'NULLs do NOT match in standard JOINs:' as important_note;
select t1.id as t1_id, t1.value as t1_value, t2.id as t2_id, t2.value as t2_value
from learning.t1
inner join learning.t2 on t1.id = t2.id
order by t1.id;

-- To match NULLs, use explicit condition
select
    'Matching NULLs explicitly' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on (t1.id = t2.id OR (t1.id IS NULL AND t2.id IS NULL));
-- Result: 7 rows (3 regular matches + 4 NULL×NULL combinations)

-- ================================================
-- PRACTICAL FORMULAS
-- ================================================

select '=== FORMULAS ===' as section;

select
    'Formula' as formula_type,
    'Expression' as formula
union all
select 'INNER JOIN min', '0 (no matches)' union all
select 'INNER JOIN max', 'm × n (all rows share key)' union all
select 'LEFT JOIN min', 'm (left table size)' union all
select 'LEFT JOIN max', 'm × n' union all
select 'RIGHT JOIN min', 'n (right table size)' union all
select 'RIGHT JOIN max', 'm × n' union all
select 'FULL JOIN min', 'm (when all match 1:1)' union all
select 'FULL JOIN max', 'm × n (all share key)' union all
select 'CROSS JOIN', 'm × n (always)' union all
select '', '' union all
select 'Where:', 'm = rows in left table (t1)' union all
select '', 'n = rows in right table (t2)';

-- ================================================
-- EDGE CASES
-- ================================================

select '=== EDGE CASES ===' as section;

-- Case 1: Join on always true condition
select '--- JOIN with TRUE condition ---' as case_description;

truncate table learning.t1;
truncate table learning.t2;

insert into learning.t1 values (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd'), (5, 'e');
insert into learning.t2 values (6, 'f'), (7, 'g'), (8, 'h'), (9, 'i'), (10, 'j');

select
    'INNER JOIN ON 1=1 (equivalent to CROSS JOIN)' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on 1 = 1;
-- Result: 25 rows (Cartesian product)

-- Case 2: Join on always false condition
select '--- JOIN with FALSE condition ---' as case_description;

select
    'INNER JOIN ON 1=0 (no matches)' as scenario,
    count() as row_count
from learning.t1
inner join learning.t2 on 1 = 0;
-- Result: 0 rows

select
    'LEFT JOIN ON 1=0 (all left rows with NULLs)' as scenario,
    count() as row_count
from learning.t1
left join learning.t2 on 1 = 0;
-- Result: 5 rows (all from t1, t2 columns are NULL)

-- ================================================
-- QUIZ QUESTIONS
-- ================================================

select '=== QUIZ ===' as section;

select 'Q1: Can INNER JOIN produce more rows than CROSS JOIN?' as question,
       'A1: No. CROSS JOIN is always m×n. INNER JOIN is at most m×n.' as answer;

select 'Q2: Can LEFT JOIN produce fewer rows than the left table?' as question,
       'A2: No. LEFT JOIN always returns at least all rows from left table.' as answer;

select 'Q3: Can FULL JOIN produce fewer rows than either input table?' as question,
       'A3: No. FULL JOIN always returns at least max(m, n) rows.' as answer;

select 'Q4: When does INNER JOIN = FULL JOIN in row count?' as question,
       'A4: When all rows from both tables match (e.g., all share same key).' as answer;

select 'Q5: Do NULL values match in standard JOINs?' as question,
       'A5: No! NULL = NULL is unknown, not true. Use explicit IS NULL check.' as answer;

drop table learning.t1;
drop table learning.t2;
