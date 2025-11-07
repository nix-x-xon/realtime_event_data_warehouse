create table if not exists raw.events
(
  event_time  datetime64(3) codec(DoubleDelta, LZ4),
  event_date  date materialized toDate(event_time),
  user_id     String,
  session_id  String,
  event_name  LowCardinality(String),
  source      LowCardinality(String),
  device      LowCardinality(String),
  props       String  -- json string with arbitrary attributes
)
engine = MergeTree
partition by toYYYYMM(event_date)
order by (event_date, user_id, event_time)
settings index_granularity = 8192;
