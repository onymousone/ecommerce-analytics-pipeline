with

order_items as (

    select * from {{ ref('stg_olist__order_items') }}

),

orders as (

    select * from {{ ref('int_orders_enriched') }}

),

final as (

    select
        order_items.order_item_key,
        order_items.order_id,
        order_items.order_item_id,
        order_items.product_id,
        order_items.seller_id,
        orders.customer_unique_id,
        orders.purchase_date,
        orders.order_status,
        orders.is_sale,
        orders.customer_state,
        order_items.price,
        order_items.freight_value,
        order_items.price + order_items.freight_value as item_total,
        orders.is_late,
        orders.review_score

    from order_items
    inner join orders on order_items.order_id = orders.order_id

)

select * from final
