create table if not exists core.events
(
  event_time  datetime64(3),
  event_date  date,
  user_id     String,
  session_id  String,
  event_name  LowCardinality(String),
  source      LowCardinality(String),
  device      LowCardinality(String),
  -- denormalized fields extracted from props
  page        LowCardinality(String),
  product_id  String,
  price       Float64,
  currency    LowCardinality(String)
)
engine = MergeTree
partition by toYYYYMM(event_date)
order by (event_date, user_id, event_time);
