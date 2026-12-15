-- Known source gap: a few orders marked delivered have no delivery date.
-- Reported as a warning so the count stays visible on every run.

{{ config(severity='warn') }}

select
    order_id,
    order_status,
    purchased_at

from {{ ref('fct_orders') }}
where
    order_status = 'delivered'
    and delivered_to_customer_at is null
