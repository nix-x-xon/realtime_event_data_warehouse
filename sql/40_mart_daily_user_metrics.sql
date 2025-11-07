create table if not exists mart.daily_user_metrics
(
  event_date date,
  user_id    String,
  views      Int64,
  signups    Int64,
  purchases  Int64,
  revenue    Float64
)
engine = SummingMergeTree
partition by toYYYYMM(event_date)
order by (event_date, user_id);
