with

order_items as (

    select * from {{ ref('stg_olist__order_items') }}

),

aggregated as (

    select
        order_id,
        count(*) as item_count,
        count(distinct seller_id) as seller_count,
        count(distinct product_id) as product_count,
        sum(price) as items_subtotal,
        sum(freight_value) as freight_total,
        sum(price) + sum(freight_value) as order_total

    from order_items
    group by order_id

)

select * from aggregated
