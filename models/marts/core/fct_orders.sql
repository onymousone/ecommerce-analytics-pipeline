with

orders as (

    select * from {{ ref('int_orders_enriched') }}

),

final as (

    select
        order_id,
        customer_unique_id,
        purchase_date,
        order_status,
        is_sale,
        purchased_at,
        approved_at,
        delivered_to_carrier_at,
        delivered_to_customer_at,
        estimated_delivery_date,
        customer_state,
        customer_city,
        is_delivered,
        is_late,
        days_to_deliver,
        days_vs_estimate,
        item_count,
        seller_count,
        items_subtotal,
        freight_total,
        order_total,
        payment_total,
        payment_count,
        max_installments,
        primary_payment_type,
        used_voucher,
        review_score,
        customer_order_number,
        customer_order_number > 1 as is_repeat_customer_order

    from orders

)

select * from final
