-- ================================================
-- ReplacingMergeTree Engine Testing
-- ================================================
-- Purpose: Demonstrates automatic deduplication by keeping the latest version
-- Use cases: User profiles, CDC, slowly changing dimensions
-- Key feature: Merges duplicate rows (same ORDER BY key), keeps last version

-- Create test database if not exists
create database if not exists test;

-- User profiles table with ReplacingMergeTree
-- The 'updated_at' column is the version column (optional but recommended)
create table if not exists test.user_profiles_replacing
(
  user_id    String,
  email      String,
  name       String,
  status     LowCardinality(String),  -- active, suspended, deleted
  updated_at DateTime
)
engine = ReplacingMergeTree(updated_at)  -- version column ensures correct deduplication
order by user_id
settings index_granularity = 8192;

-- ================================================
-- Test data: Insert multiple versions of same user
-- ================================================

-- Initial user registration
insert into test.user_profiles_replacing values
  ('user_001', 'john@example.com', 'John Smith', 'active', '2024-01-01 10:00:00'),
  ('user_002', 'alice@example.com', 'Alice Johnson', 'active', '2024-01-01 11:00:00'),
  ('user_003', 'bob@example.com', 'Bob Wilson', 'active', '2024-01-01 12:00:00');

-- User updates their email (version 2)
insert into test.user_profiles_replacing values
  ('user_001', 'john.smith@newmail.com', 'John Smith', 'active', '2024-01-02 15:30:00');

-- User changes name and email (version 3)
insert into test.user_profiles_replacing values
  ('user_001', 'j.smith@final.com', 'John S. Smith', 'active', '2024-01-03 09:00:00');

-- Another user gets suspended
insert into test.user_profiles_replacing values
  ('user_002', 'alice@example.com', 'Alice Johnson', 'suspended', '2024-01-02 16:00:00');

-- ================================================
-- Querying ReplacingMergeTree
-- ================================================

-- WITHOUT FINAL: May show duplicate rows (depends on merge state)
-- This is faster but not deduplicated
select 'Without FINAL (may have duplicates):' as info;
select user_id, email, name, status, updated_at
from test.user_profiles_replacing
order by user_id, updated_at;

-- WITH FINAL: Always shows deduplicated data (latest version)
-- This is slower but guaranteed to be correct
select 'With FINAL (deduplicated):' as info;
select user_id, email, name, status, updated_at
from test.user_profiles_replacing final
order by user_id;

-- Force background merge to deduplicate data on disk
-- After this, even queries without FINAL will show deduplicated results
optimize table test.user_profiles_replacing final;

select 'After OPTIMIZE (physically merged):' as info;
select user_id, email, name, status, updated_at
from test.user_profiles_replacing
order by user_id;

-- ================================================
-- Key Behaviors and Best Practices
-- ================================================

-- 1. FINAL keyword is REQUIRED for correct results before merge
-- 2. Version column (updated_at) ensures newest version is kept
-- 3. Without version column, behavior is non-deterministic
-- 4. OPTIMIZE FINAL forces immediate merge (use in tests only)
-- 5. Background merges happen automatically but not immediately
-- 6. ORDER BY key defines what makes rows "duplicates"

-- Compare with regular MergeTree (would keep all versions)
create table if not exists test.user_profiles_regular
(
  user_id    String,
  email      String,
  name       String,
  status     LowCardinality(String),
  updated_at DateTime
)
engine = MergeTree
order by user_id;

insert into test.user_profiles_regular
select * from test.user_profiles_replacing;

select 'MergeTree (keeps all versions):' as info;
select user_id, email, name, status, updated_at
from test.user_profiles_regular
order by user_id, updated_at;

-- Show the difference in row counts
select
  'ReplacingMergeTree' as engine_type,
  count() as total_rows,
  uniq(user_id) as unique_users
from test.user_profiles_replacing
union all
select
  'MergeTree' as engine_type,
  count() as total_rows,
  uniq(user_id) as unique_users
from test.user_profiles_regular;
