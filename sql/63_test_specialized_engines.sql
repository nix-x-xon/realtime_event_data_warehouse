-- ================================================
-- Specialized Engines Testing
-- ================================================
-- Testing: Memory, Log family, Buffer
-- Purpose: Understand use cases for non-MergeTree engines

create database if not exists test;

-- ================================================
-- 1. Memory Engine
-- ================================================
-- Data stored in RAM, lost on server restart
-- Use cases: Temporary calculations, testing, caching

create table if not exists test.temp_calculations_memory
(
  calculation_id String,
  user_id        String,
  metric_value   Float64,
  computed_at    DateTime
)
engine = Memory;

-- Insert test data
insert into test.temp_calculations_memory values
  ('calc_001', 'user_123', 45.67, now()),
  ('calc_002', 'user_456', 78.90, now()),
  ('calc_003', 'user_123', 12.34, now());

-- Query is fast (in-memory)
select 'Memory engine data:' as info;
select * from test.temp_calculations_memory
order by user_id, calculation_id;

-- Use case: Temporary staging for ETL
create table if not exists test.staging_memory
(
  event_id   String,
  event_data String,
  loaded_at  DateTime default now()
)
engine = Memory;

-- Characteristics:
-- ✓ Extremely fast reads/writes
-- ✓ No disk I/O overhead
-- ✓ Perfect for temporary data
-- ✗ Data lost on restart
-- ✗ Limited by available RAM
-- ✗ No replication or durability

select
  'Memory engine characteristics' as info,
  count() as row_count,
  formatReadableSize(sum(length(event_data))) as estimated_size
from test.staging_memory;

-- ================================================
-- 2. TinyLog Engine
-- ================================================
-- Simple append-only file storage
-- Use cases: Small reference tables, write-once data, logs

create table if not exists test.application_logs_tinylog
(
  log_time  DateTime,
  level     LowCardinality(String),
  message   String,
  thread_id UInt32
)
engine = TinyLog;

-- Insert log entries
insert into test.application_logs_tinylog values
  ('2024-01-01 10:00:00', 'INFO', 'Application started', 1),
  ('2024-01-01 10:00:01', 'DEBUG', 'Database connection established', 1),
  ('2024-01-01 10:00:05', 'WARN', 'Slow query detected: 2.5s', 2),
  ('2024-01-01 10:00:10', 'ERROR', 'Failed to connect to external API', 3),
  ('2024-01-01 10:00:15', 'INFO', 'Request processed successfully', 2);

-- Query logs
select 'TinyLog engine data:' as info;
select log_time, level, message, thread_id
from test.application_logs_tinylog
where level in ('WARN', 'ERROR')
order by log_time;

-- Characteristics:
-- ✓ Very simple implementation
-- ✓ Fast writes (append-only)
-- ✓ No indexes, no marks
-- ✓ Good for small tables (<1M rows)
-- ✗ No concurrent writes (table-level lock)
-- ✗ Full table scan for all queries
-- ✗ No partitioning or sampling

-- ================================================
-- 3. Log Engine
-- ================================================
-- Like TinyLog but with marks for faster reads
-- Use cases: Write-once-read-many, small lookup tables

create table if not exists test.country_codes_log
(
  country_code String,
  country_name String,
  region       String,
  population   UInt64
)
engine = Log;

-- Load reference data
insert into test.country_codes_log values
  ('US', 'United States', 'North America', 331000000),
  ('GB', 'United Kingdom', 'Europe', 67000000),
  ('DE', 'Germany', 'Europe', 83000000),
  ('FR', 'France', 'Europe', 67000000),
  ('JP', 'Japan', 'Asia', 126000000),
  ('CN', 'China', 'Asia', 1400000000);

-- Query with filter
select 'Log engine lookups:' as info;
select country_code, country_name, population
from test.country_codes_log
where region = 'Europe'
order by population desc;

-- Characteristics:
-- ✓ Small marks file for faster scans
-- ✓ Concurrent reads allowed
-- ✓ Better than TinyLog for medium tables
-- ✗ Still locks for writes
-- ✗ No complex indexes

-- ================================================
-- 4. StripeLog Engine
-- ================================================
-- All columns in one file, more efficient for multi-column reads
-- Use cases: Small tables with frequent full-row reads

create table if not exists test.config_settings_stripelog
(
  setting_key   String,
  setting_value String,
  category      String,
  updated_at    DateTime
)
engine = StripeLog;

-- Insert configuration
insert into test.config_settings_stripelog values
  ('max_connections', '100', 'database', '2024-01-01 10:00:00'),
  ('timeout_ms', '5000', 'network', '2024-01-01 10:00:00'),
  ('cache_size_mb', '512', 'performance', '2024-01-01 10:00:00'),
  ('log_level', 'INFO', 'logging', '2024-01-01 10:00:00');

-- Read configuration
select 'StripeLog config:' as info;
select setting_key, setting_value, category
from test.config_settings_stripelog
order by category, setting_key;

-- Characteristics:
-- ✓ All columns in single file (better locality)
-- ✓ Efficient for reading full rows
-- ✓ Concurrent reads supported
-- ✗ Locks for writes
-- ✗ Less efficient for single-column scans

-- ================================================
-- 5. Buffer Engine
-- ================================================
-- Accumulates data in RAM, periodically flushes to destination
-- Use cases: Batch small inserts, reduce write amplification

-- First create destination table
create table if not exists test.events_destination
(
  event_time DateTime,
  event_type String,
  user_id    String,
  value      Float64
)
engine = MergeTree
order by (event_time, user_id);

-- Create buffer table pointing to destination
create table if not exists test.events_buffer
(
  event_time DateTime,
  event_type String,
  user_id    String,
  value      Float64
)
engine = Buffer(
  test,                    -- destination database
  events_destination,      -- destination table
  16,                      -- number of RAM buffers
  10,                      -- min time (seconds) before flush
  100,                     -- max time (seconds) before flush
  10000,                   -- min rows before flush
  1000000,                 -- max rows before flush
  10000000,                -- min bytes before flush
  100000000                -- max bytes before flush
);

-- Write to buffer (goes to RAM first)
insert into test.events_buffer values
  (now(), 'click', 'user_001', 1.0),
  (now(), 'view', 'user_002', 1.0),
  (now(), 'purchase', 'user_001', 99.99);

-- Read from buffer (includes RAM + destination data)
select 'Buffer reads (RAM + disk):' as info;
select event_type, count() as count, sum(value) as total_value
from test.events_buffer
group by event_type;

-- Check destination (may not have data yet if not flushed)
select 'Destination table:' as info;
select event_type, count() as count
from test.events_destination
group by event_type;

-- Force flush
optimize table test.events_buffer;

-- Characteristics:
-- ✓ Reduces write load on destination
-- ✓ Batches small inserts automatically
-- ✓ Transparent - writes go to buffer, reads merge both
-- ✗ Data in buffer not replicated or durable
-- ✗ Can lose data if server crashes before flush
-- ✗ Queries slower (must scan RAM + disk)
-- ✗ Not recommended for critical data

-- ================================================
-- Comparison: When to Use Each Engine
-- ================================================

select '=== Engine Comparison ===' as section;

-- Check table sizes
select
  database,
  table,
  engine,
  total_rows,
  formatReadableSize(total_bytes) as size
from system.tables
where database = 'test'
  and table in (
    'temp_calculations_memory',
    'application_logs_tinylog',
    'country_codes_log',
    'config_settings_stripelog',
    'events_buffer',
    'events_destination'
  )
order by engine, table;

-- Performance comparison (write speed)
select 'Write Performance:' as metric;
select 'Memory > Buffer > TinyLog/Log/StripeLog > MergeTree' as ranking;

-- Performance comparison (read speed)
select 'Read Performance (small tables):' as metric;
select 'Memory > Log family > MergeTree' as ranking;

-- Durability comparison
select 'Durability:' as metric;
select 'MergeTree (best) > Log family > Buffer (partial) > Memory (none)' as ranking;

-- ================================================
-- Use Case Decision Tree
-- ================================================

select '=== When to Use Each Engine ===' as guide;

select 'Memory' as engine,
       'Temporary calculations, testing, session data' as use_case,
       'Data can be lost, very small tables' as requirements;

select 'TinyLog' as engine,
       'Application logs, small reference data' as use_case,
       'Write-once, <1M rows, simple queries' as requirements;

select 'Log' as engine,
       'Lookup tables, write-once-read-many' as use_case,
       'Small-medium tables, need concurrent reads' as requirements;

select 'StripeLog' as engine,
       'Config files, small dimension tables' as use_case,
       'Full-row reads, small tables' as requirements;

select 'Buffer' as engine,
       'Batching high-frequency small writes' as use_case,
       'Can tolerate small data loss, write optimization' as requirements;

-- ================================================
-- Testing Buffer Flush Behavior
-- ================================================

-- Insert more data to trigger flush
insert into test.events_buffer
select
  now() - interval number minute as event_time,
  ['click', 'view', 'purchase'][number % 3 + 1] as event_type,
  concat('user_', toString(number % 100)) as user_id,
  rand() % 100 as value
from numbers(1000);

-- Wait a moment and check destination
select
  'After bulk insert:' as checkpoint,
  count() as buffer_count
from test.events_buffer;

select
  'Destination after flush:' as checkpoint,
  count() as destination_count
from test.events_destination;

-- ================================================
-- Cleanup and Best Practices
-- ================================================

-- Best practices:
-- 1. Memory: Use for temporary data only, never for production critical data
-- 2. TinyLog: Perfect for small static reference tables
-- 3. Log: Better than TinyLog for frequently queried small tables
-- 4. StripeLog: Use when reading full rows frequently
-- 5. Buffer: Only for non-critical high-frequency writes
-- 6. Default choice: MergeTree family for almost everything else

-- Drop buffer tables when done (optional)
-- drop table if exists test.events_buffer;
-- drop table if exists test.events_destination;
