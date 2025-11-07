-- DAU
select event_date, uniqExact(user_id) as dau
from core.events
group by event_date
order by event_date;

-- WAU (anchor = monday)
select toMonday(event_date) as week_start, uniqExact(user_id) as wau
from (select distinct user_id, event_date from core.events
      where event_date >= today() - 60)
group by week_start
order by week_start;

-- MAU
select toStartOfMonth(event_date) as month, uniqExact(user_id) as mau
from (select distinct user_id, event_date from core.events
      where event_date >= addMonths(today(), -6))
group by month
order by month;

with activity as (
  select distinct user_id, event_date from core.events
),
cohorts as (
  select user_id, min(event_date) as first_date
  from core.events
  group by user_id
)
select
  c.first_date                                              as cohort_day,
  count()                                                   as cohort_size,
  round(100 * sum(a.event_date = c.first_date + 1)  / cohort_size, 2)  as d1_ret,
  round(100 * sum(a.event_date = c.first_date + 7)  / cohort_size, 2)  as d7_ret,
  round(100 * sum(a.event_date = c.first_date + 28) / cohort_size, 2)  as d28_ret
from cohorts c
left join activity a using (user_id)
group by cohort_day
order by cohort_day
limit 90;

with s as (
  select user_id,
         minIf(event_time, event_name = 'page_view')          as t_view,
         minIf(event_time, event_name = 'signup_completed')   as t_signup,
         minIf(event_time, event_name = 'purchase_completed') as t_purchase
  from core.events
  group by user_id
)
select
  countIf(t_view is not null)                                 as step1_view,
  countIf(t_signup  is not null and t_signup  >= t_view)      as step2_signup,
  countIf(t_purchase is not null and t_purchase >= t_signup)  as step3_purchase,
  round(100*step2_signup/step1_view, 2)  as cr_view_to_signup,
  round(100*step3_purchase/step2_signup,2) as cr_signup_to_buy,
  round(100*step3_purchase/step1_view,2)   as cr_view_to_buy
from s;
