select
    oi.order_id || '-' || oi.order_item_id                     as order_item_key,
    oi.order_id,
    o.customer_id,
    oi.product_id,
    o.purchased_at::date                                       as purchase_date,
    o.order_status,
    oi.price,
    oi.freight_value,
    oi.price + oi.freight_value                                as item_total,
    o.delivered_at,
    o.estimated_delivery_at,
    datediff('day', o.estimated_delivery_at, o.delivered_at)   as days_vs_estimate,
    coalesce(o.delivered_at > o.estimated_delivery_at, false)  as is_late
from {{ ref('stg_order_items') }} oi
join {{ ref('stg_orders') }} o using (order_id)