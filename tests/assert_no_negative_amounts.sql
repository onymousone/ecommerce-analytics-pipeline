-- Prices, freight and payments can never be negative.

select
    'order_item' as record_type,
    order_item_key as record_key,
    least(price, freight_value) as amount

from {{ ref('fct_order_items') }}
where price < 0 or freight_value < 0

union all

select
    'payment' as record_type,
    payment_key as record_key,
    payment_value as amount

from {{ ref('stg_olist__payments') }}
where payment_value < 0
