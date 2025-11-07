create materialized view if not exists core.mv_from_raw
to core.events
as
select
  event_time,
  event_date,
  user_id,
  session_id,
  event_name,
  source,
  device,
  JSONExtractString(props, 'page')       as page,
  JSONExtractString(props, 'product_id') as product_id,
  toFloat64OrZero(JSONExtractString(props, 'price')) as price,
  JSONExtractString(props, 'currency')   as currency
from raw.events;
