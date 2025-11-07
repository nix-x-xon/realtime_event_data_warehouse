-- ================================================
-- CollapsingMergeTree Engine Testing
-- ================================================
-- Purpose: Models updates and deletes in append-only systems
-- Use cases: CDC, modeling mutable state, canceling operations
-- Key feature: Rows with same key but opposite sign (+1, -1) cancel each other

create database if not exists test;

-- ================================================
-- Example 1: Order Status Tracking with Collapsing
-- ================================================

create table if not exists test.orders_collapsing
(
  order_id      String,
  user_id       String,
  status        LowCardinality(String),  -- pending, confirmed, shipped, delivered, cancelled
  amount        Float64,
  updated_at    DateTime,
  sign          Int8  -- +1 for insert/current state, -1 for old state to cancel
)
engine = CollapsingMergeTree(sign)  -- sign column defines which rows collapse
order by (order_id, updated_at)
settings index_granularity = 8192;

-- ================================================
-- Simulating Updates with Collapse Pattern
-- ================================================

-- Insert initial order (sign = +1)
insert into test.orders_collapsing values
  ('order_001', 'user_123', 'pending', 99.99, '2024-01-01 10:00:00', 1);

-- Update: Cancel old state (sign = -1) and insert new state (sign = +1)
insert into test.orders_collapsing values
  ('order_001', 'user_123', 'pending', 99.99, '2024-01-01 10:00:00', -1),  -- cancel old
  ('order_001', 'user_123', 'confirmed', 99.99, '2024-01-01 11:30:00', 1); -- new state

-- Another update: pending -> confirmed -> shipped
insert into test.orders_collapsing values
  ('order_001', 'user_123', 'confirmed', 99.99, '2024-01-01 11:30:00', -1),
  ('order_001', 'user_123', 'shipped', 99.99, '2024-01-02 09:00:00', 1);

-- Insert another order
insert into test.orders_collapsing values
  ('order_002', 'user_456', 'pending', 149.50, '2024-01-01 14:00:00', 1);

-- Cancel order_002 completely (both sides will collapse)
insert into test.orders_collapsing values
  ('order_002', 'user_456', 'pending', 149.50, '2024-01-01 14:00:00', -1),
  ('order_002', 'user_456', 'cancelled', 149.50, '2024-01-01 15:00:00', 1);

-- ================================================
-- Querying CollapsingMergeTree
-- ================================================

-- Raw data (before merge): shows all rows with signs
select 'Raw data (all rows):' as info;
select order_id, user_id, status, amount, updated_at, sign
from test.orders_collapsing
order by order_id, updated_at;

-- Current state: sum(sign) = 1 means active row
select 'Current state (active orders):' as info;
select
  order_id,
  user_id,
  argMax(status, updated_at) as current_status,
  argMax(amount, updated_at) as amount,
  max(updated_at) as last_update,
  sum(sign) as sign_sum  -- should be 1 for active orders
from test.orders_collapsing
group by order_id, user_id
having sign_sum > 0
order by order_id;

-- Force merge to physically collapse rows
optimize table test.orders_collapsing final;

select 'After OPTIMIZE (collapsed):' as info;
select order_id, user_id, status, amount, updated_at, sign
from test.orders_collapsing
order by order_id, updated_at;

-- ================================================
-- Example 2: Inventory Management
-- ================================================

create table if not exists test.inventory_collapsing
(
  product_id   String,
  warehouse_id String,
  quantity     Int64,
  updated_at   DateTime,
  sign         Int8
)
engine = CollapsingMergeTree(sign)
order by (product_id, warehouse_id, updated_at);

-- Initial inventory
insert into test.inventory_collapsing values
  ('prod_A', 'wh_001', 100, '2024-01-01 08:00:00', 1),
  ('prod_B', 'wh_001', 50, '2024-01-01 08:00:00', 1);

-- Restock prod_A: cancel old quantity, insert new
insert into test.inventory_collapsing values
  ('prod_A', 'wh_001', 100, '2024-01-01 08:00:00', -1),
  ('prod_A', 'wh_001', 150, '2024-01-01 10:00:00', 1);

-- Sale: reduce quantity
insert into test.inventory_collapsing values
  ('prod_A', 'wh_001', 150, '2024-01-01 10:00:00', -1),
  ('prod_A', 'wh_001', 145, '2024-01-01 11:30:00', 1);

-- Query current inventory
select
  product_id,
  warehouse_id,
  argMax(quantity, updated_at) as current_quantity,
  max(updated_at) as last_update
from test.inventory_collapsing
where sign = 1  -- or use: having sum(sign) > 0 after GROUP BY
group by product_id, warehouse_id
order by product_id;

-- ================================================
-- Example 3: Real-time Metrics Counter
-- ================================================

create table if not exists test.metrics_collapsing
(
  metric_date  Date,
  metric_name  String,
  counter      Int64,
  sign         Int8
)
engine = CollapsingMergeTree(sign)
order by (metric_date, metric_name);

-- Initial counts
insert into test.metrics_collapsing values
  ('2024-01-01', 'page_views', 1000, 1),
  ('2024-01-01', 'signups', 50, 1);

-- Increment counter (collapse old value, insert new)
insert into test.metrics_collapsing values
  ('2024-01-01', 'page_views', 1000, -1),
  ('2024-01-01', 'page_views', 1100, 1);

-- Another increment
insert into test.metrics_collapsing values
  ('2024-01-01', 'page_views', 1100, -1),
  ('2024-01-01', 'page_views', 1250, 1);

-- Get current counter values
select
  metric_date,
  metric_name,
  argMax(counter, counter) as current_value,
  sum(sign) as sign_sum
from test.metrics_collapsing
group by metric_date, metric_name
having sign_sum != 0
order by metric_date, metric_name;

-- ================================================
-- Comparison with other engines
-- ================================================

-- Regular MergeTree would keep all versions (no collapsing)
create table if not exists test.orders_regular
(
  order_id      String,
  user_id       String,
  status        LowCardinality(String),
  amount        Float64,
  updated_at    DateTime
)
engine = MergeTree
order by (order_id, updated_at);

-- Insert same data (without sign column)
insert into test.orders_regular
select order_id, user_id, status, amount, updated_at
from test.orders_collapsing
where sign = 1;

select 'MergeTree (all versions):' as comparison;
select count() as total_rows from test.orders_regular;

select 'CollapsingMergeTree (collapsed):' as comparison;
select count() as total_rows from test.orders_collapsing;

-- ================================================
-- Key Behaviors and Best Practices
-- ================================================

-- 1. ALWAYS insert pairs: (old_row with sign=-1, new_row with sign=+1)
-- 2. Sign column must be Int8 with values -1 or +1
-- 3. Collapsing happens during background merges (not immediately)
-- 4. Use argMax() or max() to get latest state
-- 5. Filter by sign=1 or use HAVING sum(sign) > 0
-- 6. OPTIMIZE FINAL forces immediate collapse (testing only)
-- 7. ORDER BY must include all columns that identify unique row
-- 8. For out-of-order updates, use VersionedCollapsingMergeTree instead

-- Common query patterns:
select
  'Latest state with argMax' as pattern,
  argMax(status, updated_at) as latest_status
from test.orders_collapsing
where order_id = 'order_001'
group by order_id;

select
  'Filter active rows' as pattern,
  count() as active_orders
from test.orders_collapsing
where sign = 1;

select
  'Sum sign to check active' as pattern,
  sum(sign) as is_active  -- >0 = active, 0 = fully collapsed
from test.orders_collapsing
where order_id = 'order_001'
group by order_id;

-- When to use CollapsingMergeTree:
-- ✓ Modeling updates in append-only systems
-- ✓ CDC (Change Data Capture) scenarios
-- ✓ Canceling transactions or operations
-- ✓ When data arrives in order
-- ✗ Out-of-order updates (use VersionedCollapsingMergeTree)
-- ✗ Simple deduplication (use ReplacingMergeTree)
