-- ================================================
-- Integration Engines Testing & Examples
-- ================================================
-- Note: These engines require external systems or configuration
-- This file demonstrates syntax and use cases
-- Some examples may not work without proper setup

create database if not exists test;

-- ================================================
-- 1. URL Engine - Read data from HTTP endpoints
-- ================================================

-- Read CSV from public URL
select 'URL engine - reading remote CSV:' as info;

create table if not exists test.remote_data_url
(
  id     UInt32,
  name   String,
  value  Float64
)
engine = URL('https://example.com/data.csv', 'CSV');

-- Query would fetch data from URL each time
-- select * from test.remote_data_url limit 10;

-- Alternative: Use url() table function (more flexible)
-- select * from url('https://example.com/api/data.json', 'JSONEachRow') limit 10;

-- Use cases:
-- ✓ Query external APIs or file servers
-- ✓ Import data from HTTP endpoints
-- ✓ Integrate with REST APIs
-- ✗ Performance depends on network
-- ✗ No caching (fetches each time)

-- Example with public test API
select 'Example with url() function:' as info;
-- select * from url('https://jsonplaceholder.typicode.com/todos', 'JSONEachRow') limit 5;

-- ================================================
-- 2. File Engine - Read files from server filesystem
-- ================================================

-- Read CSV file from disk
create table if not exists test.local_file
(
  date       Date,
  user_id    String,
  metric     String,
  value      Float64
)
engine = File(CSV, '/var/lib/clickhouse/user_files/data.csv');

-- Note: File must be in user_files directory
-- Queries read directly from file
-- select * from test.local_file;

-- Use cases:
-- ✓ Import static reference data
-- ✓ Read log files
-- ✓ One-time data loads
-- ✗ Slow for large files
-- ✗ No indexes

-- Example with various formats
create table if not exists test.json_file
(
  event_time DateTime,
  event_type String,
  data       String
)
engine = File(JSONEachRow, '/var/lib/clickhouse/user_files/events.json');

-- ================================================
-- 3. S3 Engine - Read/Write to S3-compatible storage
-- ================================================

-- Read Parquet files from S3
create table if not exists test.s3_parquet_table
(
  timestamp  DateTime,
  user_id    String,
  action     String,
  properties String
)
engine = S3(
  'https://s3.amazonaws.com/bucket-name/path/data.parquet',
  'aws_access_key_id',
  'aws_secret_access_key',
  'Parquet'
);

-- Query would read from S3
-- select action, count() from test.s3_parquet_table group by action;

-- Use s3() function for ad-hoc queries
-- select * from s3(
--   'https://s3.amazonaws.com/bucket/*.parquet',
--   'access_key',
--   'secret',
--   'Parquet'
-- ) limit 100;

-- Use cases:
-- ✓ Data lake integration
-- ✓ Archive cold data
-- ✓ Import/export large datasets
-- ✓ Works with S3, MinIO, GCS, Azure Blob
-- ✗ Network latency for queries
-- ✗ Costs for data transfer

-- Example: Write to S3
-- insert into table function s3(
--   'https://s3.amazonaws.com/bucket/export.csv',
--   'access_key',
--   'secret',
--   'CSV'
-- ) select * from raw.events;

-- ================================================
-- 4. Kafka Engine - Stream from Apache Kafka
-- ================================================

-- Create Kafka consumer table
create table if not exists test.kafka_events
(
  event_time  DateTime,
  event_type  String,
  user_id     String,
  properties  String
)
engine = Kafka
settings
  kafka_broker_list = 'localhost:9092',
  kafka_topic_list = 'events',
  kafka_group_name = 'clickhouse_consumer',
  kafka_format = 'JSONEachRow',
  kafka_num_consumers = 2;

-- Kafka table is read-once stream, typically used with Materialized View
create table if not exists test.kafka_events_destination
(
  event_time  DateTime,
  event_type  String,
  user_id     String,
  properties  String
)
engine = MergeTree
order by (event_time, user_id);

-- Materialized view continuously consumes from Kafka
create materialized view if not exists test.kafka_events_mv
to test.kafka_events_destination
as select * from test.kafka_events;

-- Use cases:
-- ✓ Real-time event streaming
-- ✓ Continuous data ingestion
-- ✓ Integrate with Kafka ecosystem
-- ✓ High throughput pipelines
-- ⚠ Requires Kafka infrastructure
-- ⚠ Complex error handling

-- ================================================
-- 5. MySQL Engine - Query MySQL databases
-- ================================================

-- Connect to external MySQL database
create table if not exists test.mysql_users
(
  id         UInt32,
  username   String,
  email      String,
  created_at DateTime
)
engine = MySQL(
  'mysql-host:3306',    -- host:port
  'database_name',      -- database
  'users',              -- table
  'mysql_user',         -- username
  'mysql_password'      -- password
);

-- Query MySQL table directly
-- select * from test.mysql_users where id < 100;

-- Join ClickHouse and MySQL data
-- select
--   e.user_id,
--   u.username,
--   count() as event_count
-- from raw.events e
-- left join test.mysql_users u on e.user_id = toString(u.id)
-- group by e.user_id, u.username;

-- Use cases:
-- ✓ Join with transactional data
-- ✓ Enrich analytics with operational data
-- ✓ Migrate data from MySQL
-- ✗ Slow for large scans (network overhead)
-- ✗ Not for high-frequency queries

-- ================================================
-- 6. PostgreSQL Engine - Query PostgreSQL databases
-- ================================================

create table if not exists test.postgres_orders
(
  order_id    String,
  user_id     UInt32,
  amount      Float64,
  status      String,
  created_at  DateTime
)
engine = PostgreSQL(
  'postgres-host:5432',
  'database_name',
  'orders',
  'postgres_user',
  'postgres_password'
);

-- Use cases: Same as MySQL
-- ✓ Join operational and analytical data
-- ✓ Real-time dashboards with fresh OLTP data
-- ✗ Network latency
-- ✗ Load on source database

-- ================================================
-- 7. HDFS Engine - Read from Hadoop HDFS
-- ================================================

create table if not exists test.hdfs_logs
(
  log_time   DateTime,
  level      String,
  message    String
)
engine = HDFS(
  'hdfs://namenode:9000/logs/*.log',
  'TSV'
);

-- Use cases:
-- ✓ Query Hadoop data lakes
-- ✓ Process large log files
-- ✓ Integrate with Hadoop ecosystem
-- ⚠ Requires HDFS cluster

-- ================================================
-- 8. Distributed Engine - Query sharded cluster
-- ================================================

-- Distributed table over cluster shards
create table if not exists test.events_distributed
(
  event_time DateTime,
  user_id    String,
  event_type String
)
engine = Distributed(
  'cluster_name',      -- cluster defined in config
  'raw',              -- database
  'events',           -- local table name
  rand()              -- sharding key
);

-- Queries are distributed across all shards
-- select event_type, count() from test.events_distributed group by event_type;

-- Use cases:
-- ✓ Horizontal scaling across multiple servers
-- ✓ Query parallelization
-- ✓ Large-scale deployments
-- ⚠ Requires cluster setup
-- ⚠ More complex operations

-- ================================================
-- Integration Patterns & Best Practices
-- ================================================

select '=== Integration Engine Best Practices ===' as guide;

-- Pattern 1: Kafka -> MergeTree (Real-time ingestion)
-- Kafka (ephemeral) -> MV -> MergeTree (persistent)

-- Pattern 2: MySQL/PostgreSQL -> Materialized View (Enrichment)
-- Join MergeTree events with MySQL/PostgreSQL reference data

-- Pattern 3: S3 -> ClickHouse (Batch import)
-- Use s3() function to read large datasets into MergeTree

-- Pattern 4: ClickHouse -> S3 (Export/Archive)
-- Insert into s3() function to export results

-- Performance tips:
select 'Performance Tips:' as category;

select 'URL/MySQL/PostgreSQL' as engine_type,
       'Use for small reference data only' as tip,
       'Cache frequently accessed data in MergeTree' as best_practice;

select 'S3' as engine_type,
       'Use Parquet format for best performance' as tip,
       'Partition large datasets' as best_practice;

select 'Kafka' as engine_type,
       'Always use Materialized View to persist' as tip,
       'Monitor consumer lag' as best_practice;

select 'File' as engine_type,
       'Use for one-time imports' as tip,
       'Consider INSERT INTO MergeTree instead' as best_practice;

-- ================================================
-- Practical Example: Hybrid Architecture
-- ================================================

-- Common real-world pattern:
-- 1. Kafka: Ingest real-time events
-- 2. MergeTree: Store events persistently
-- 3. SummingMergeTree: Pre-aggregate metrics
-- 4. MySQL: Join with user profiles for enrichment
-- 5. S3: Archive old partitions

select 'Example Hybrid Architecture:' as architecture;

select 1 as step, 'Kafka' as component, 'Ingest events' as purpose
union all
select 2, 'MergeTree', 'Store raw events'
union all
select 3, 'Materialized View', 'Transform and aggregate'
union all
select 4, 'SummingMergeTree', 'Pre-aggregated metrics'
union all
select 5, 'MySQL engine', 'Enrich with user data'
union all
select 6, 'S3', 'Archive cold data'
order by step;

-- ================================================
-- Testing with Table Functions
-- ================================================

-- Table functions are often easier than creating tables

-- Example: Query remote file once
-- select * from url('https://example.com/data.csv', 'CSV');

-- Example: Query S3 with wildcard
-- select * from s3('s3://bucket/logs/*.parquet', 'Parquet');

-- Example: Query local file
-- select * from file('/var/lib/clickhouse/user_files/data.json', 'JSONEachRow');

-- Example: Test MySQL connection
-- select * from mysql('host:3306', 'db', 'table', 'user', 'pass') limit 10;

-- ================================================
-- Common Integration Scenarios
-- ================================================

select '=== Common Integration Scenarios ===' as scenarios;

-- Scenario 1: Import CSV from URL once
-- insert into raw.events
-- select * from url('https://example.com/events.csv', 'CSV');

-- Scenario 2: Continuous Kafka ingestion
-- (Already shown above with MV)

-- Scenario 3: Join with MySQL for enrichment
-- select
--   e.event_type,
--   u.user_segment,
--   count() as events
-- from raw.events e
-- left join mysql('host', 'db', 'users', 'user', 'pass') u
--   on e.user_id = u.user_id
-- group by e.event_type, u.user_segment;

-- Scenario 4: Export to S3
-- insert into function s3(
--   's3://bucket/export.parquet',
--   'access_key',
--   'secret',
--   'Parquet'
-- )
-- select * from mart.daily_user_metrics
-- where event_date < today() - interval 90 day;

-- Scenario 5: Distributed queries
-- select user_id, count()
-- from distributed_cluster.events
-- group by user_id
-- order by count() desc
-- limit 100;

-- ================================================
-- Monitoring Integration Tables
-- ================================================

-- Check Kafka consumer lag
-- select * from system.kafka_consumers;

-- Check S3 requests
-- select * from system.s3_requests;

-- Check MySQL/PostgreSQL connections
-- select * from system.tables
-- where engine like '%MySQL%' or engine like '%PostgreSQL%';

select '=== End of Integration Engines Demo ===' as end_marker;
