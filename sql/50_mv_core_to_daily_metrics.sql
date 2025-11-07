create materialized view if not exists mart.mv_daily_user_metrics
to mart.daily_user_metrics
as
select
  event_date,
  user_id,
  sumIf(1, event_name = 'page_view')            as views,
  sumIf(1, event_name = 'signup_completed')     as signups,
  sumIf(1, event_name = 'purchase_completed')   as purchases,
  sumIf(price, event_name = 'purchase_completed') as revenue
from core.events
group by event_date, user_id;
