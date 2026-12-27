select
    product_id,
    coalesce(product_category_name, 'unknown') as category_name,
    product_weight_g
from {{ source('raw', 'products') }}