select
    product_id,
    category_name,
    product_weight_g
from {{ ref('stg_products') }}