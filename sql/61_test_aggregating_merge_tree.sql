-- ================================================
-- AggregatingMergeTree Engine Testing
-- ================================================
-- Purpose: Stores intermediate aggregation states for complex metrics
-- Use cases: Quantiles, unique counts, arrays, complex analytics
-- Key feature: More powerful than SummingMergeTree - can store ANY aggregate state

create database if not exists test;

-- ================================================
-- Example 1: User Session Analytics with Complex Aggregations
-- ================================================

create table if not exists test.user_sessions_agg
(
  event_date         Date,
  user_id            String,
  -- Aggregate states (using -State suffix)
  session_count      AggregateFunction(count, UInt64),
  unique_pages       AggregateFunction(uniq, String),
  page_views         AggregateFunction(sum, UInt64),
  session_durations  AggregateFunction(quantiles(0.5, 0.9, 0.99), Float64),
  visited_pages      AggregateFunction(groupArray, String)
)
engine = AggregatingMergeTree
partition by toYYYYMM(event_date)
order by (event_date, user_id);

-- ================================================
-- Materialized View to Populate AggregatingMergeTree
-- ================================================

create materialized view if not exists test.mv_sessions_to_agg
to test.user_sessions_agg
as
select
  toDate(event_time) as event_date,
  user_id,
  -- Use -State combinators to create aggregate states
  countState() as session_count,
  uniqState(page) as unique_pages,
  sumState(toUInt64(1)) as page_views,
  quantilesState(0.5, 0.9, 0.99)(session_duration) as session_durations,
  groupArrayState(page) as visited_pages
from
(
  select
    event_time,
    user_id,
    session_id,
    page,
    dateDiff('second',
      min(event_time) over (partition by session_id),
      max(event_time) over (partition by session_id)
    ) as session_duration
  from core.events
  where event_name = 'page_view' and page != ''
)
group by event_date, user_id;

-- ================================================
-- Querying AggregatingMergeTree
-- ================================================

-- Must use -Merge combinators to finalize aggregate states
select
  event_date,
  user_id,
  countMerge(session_count) as total_sessions,
  uniqMerge(unique_pages) as unique_pages_visited,
  sumMerge(page_views) as total_page_views,
  quantilesMerge(0.5, 0.9, 0.99)(session_durations) as session_duration_percentiles
from test.user_sessions_agg
where event_date >= today() - interval 7 day
group by event_date, user_id
order by event_date desc, total_page_views desc
limit 10;

-- ================================================
-- Example 2: Product Analytics with Aggregating
-- ================================================

create table if not exists test.product_metrics_agg
(
  event_date       Date,
  product_id       String,
  -- Various aggregate states
  view_count       AggregateFunction(count, UInt64),
  unique_viewers   AggregateFunction(uniq, String),
  total_revenue    AggregateFunction(sum, Float64),
  price_quantiles  AggregateFunction(quantiles(0.25, 0.5, 0.75), Float64),
  buyer_list       AggregateFunction(groupArray(10), String)  -- top 10 buyers
)
engine = AggregatingMergeTree
partition by toYYYYMM(event_date)
order by (event_date, product_id);

-- Manual insert with -State functions
insert into test.product_metrics_agg
select
  toDate(event_time) as event_date,
  product_id,
  countState() as view_count,
  uniqState(user_id) as unique_viewers,
  sumState(price) as total_revenue,
  quantilesState(0.25, 0.5, 0.75)(price) as price_quantiles,
  groupArrayState(10)(user_id) as buyer_list
from core.events
where product_id != '' and event_name in ('page_view', 'purchase_completed')
group by event_date, product_id;

-- Query with -Merge combinators
select
  event_date,
  product_id,
  countMerge(view_count) as views,
  uniqMerge(unique_viewers) as unique_users,
  sumMerge(total_revenue) as revenue,
  quantilesMerge(0.25, 0.5, 0.75)(price_quantiles) as price_percentiles,
  groupArrayMerge(10)(buyer_list) as top_buyers
from test.product_metrics_agg
group by event_date, product_id
order by revenue desc
limit 5;

-- ================================================
-- Comparison: AggregatingMergeTree vs SummingMergeTree
-- ================================================

-- SummingMergeTree: Only sums simple numeric columns
-- AggregatingMergeTree: Can store ANY aggregate state (quantiles, uniq, arrays, etc.)

-- Example showing what SummingMergeTree CANNOT do:
select '=== AggregatingMergeTree Advantages ===' as info;

select
  'Can calculate quantiles' as feature,
  quantilesMerge(0.5, 0.9)(price_quantiles) as example_result
from test.product_metrics_agg
limit 1;

select
  'Can track unique counts accurately' as feature,
  uniqMerge(unique_viewers) as example_result
from test.product_metrics_agg
limit 1;

select
  'Can maintain arrays of values' as feature,
  groupArrayMerge(10)(buyer_list) as example_result
from test.product_metrics_agg
limit 1;

-- ================================================
-- Performance Test: Incremental Aggregation
-- ================================================

-- Force merge to combine aggregate states
optimize table test.product_metrics_agg final;

-- Check storage efficiency
select
  table,
  engine,
  formatReadableSize(total_bytes) as size,
  total_rows,
  round(total_bytes / total_rows, 2) as bytes_per_row
from system.tables
where database = 'test' and table like '%_agg'
order by total_bytes desc;

-- ================================================
-- Key Behaviors and Best Practices
-- ================================================

-- 1. Use AggregateFunction(func, type) for column definitions
-- 2. Use -State combinators when inserting: countState(), uniqState(), etc.
-- 3. Use -Merge combinators when querying: countMerge(), uniqMerge(), etc.
-- 4. Great for pre-aggregated metrics that need quantiles or unique counts
-- 5. Materialized views work perfectly with AggregatingMergeTree
-- 6. More complex but more powerful than SummingMergeTree
-- 7. Aggregate states are binary blobs - more storage than raw values
-- 8. Perfect for incremental aggregation of complex metrics

-- Common aggregate functions:
-- - count / countState / countMerge
-- - sum / sumState / sumMerge
-- - avg / avgState / avgMerge
-- - uniq / uniqState / uniqMerge (HyperLogLog for cardinality)
-- - quantiles / quantilesState / quantilesMerge
-- - groupArray / groupArrayState / groupArrayMerge
-- - min / minState / minMerge
-- - max / maxState / maxMerge
