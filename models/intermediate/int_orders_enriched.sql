with

orders as (

    select * from {{ ref('stg_olist__orders') }}

),

customers as (

    select * from {{ ref('stg_olist__customers') }}

),

items as (

    select * from {{ ref('int_order_items_aggregated') }}

),

payments as (

    select * from {{ ref('int_order_payments_aggregated') }}

),

reviews as (

    select * from {{ ref('stg_olist__reviews') }}

),

joined as (

    select
        orders.order_id,
        customers.customer_unique_id,
        orders.customer_id,
        orders.order_status,
        orders.purchased_at,
        cast(orders.purchased_at as date) as purchase_date,
        orders.approved_at,
        orders.delivered_to_carrier_at,
        orders.delivered_to_customer_at,
        orders.estimated_delivery_date,
        customers.zip_code_prefix as customer_zip_code_prefix,
        customers.city as customer_city,
        customers.state as customer_state,

        coalesce(items.item_count, 0) as item_count,
        coalesce(items.seller_count, 0) as seller_count,
        items.items_subtotal,
        items.freight_total,
        items.order_total,

        payments.payment_total,
        coalesce(payments.payment_count, 0) as payment_count,
        payments.max_installments,
        payments.primary_payment_type,
        coalesce(payments.used_voucher, false) as used_voucher,

        reviews.review_score,

        orders.order_status not in (
            {%- for status in var('non_sale_statuses') %}
            '{{ status }}'{{ "," if not loop.last }}
            {%- endfor %}
        ) as is_sale

    from orders
    left join customers on orders.customer_id = customers.customer_id
    left join items on orders.order_id = items.order_id
    left join payments on orders.order_id = payments.order_id
    left join reviews on orders.order_id = reviews.order_id

),

with_delivery_metrics as (

    select
        *,
        order_status = 'delivered'
            and delivered_to_customer_at is not null as is_delivered,

        case
            when delivered_to_customer_at is not null
                then date_diff('day', purchased_at, delivered_to_customer_at)
        end as days_to_deliver,

        case
            when delivered_to_customer_at is not null
                then date_diff('day', estimated_delivery_date, cast(delivered_to_customer_at as date))
        end as days_vs_estimate,

        case
            when delivered_to_customer_at is not null
                then cast(delivered_to_customer_at as date) > estimated_delivery_date
        end as is_late,

        row_number() over (
            partition by customer_unique_id
            order by purchased_at, order_id
        ) as customer_order_number

    from joined

)

select * from with_delivery_metrics
