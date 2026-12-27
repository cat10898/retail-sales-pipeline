with dates as (
    select distinct purchased_at::date as date_day
    from {{ ref('stg_orders') }}
)
select
    date_day,
    year(date_day)      as year,
    month(date_day)     as month,
    monthname(date_day) as month_name,
    dayofweek(date_day) as day_of_week
from dates