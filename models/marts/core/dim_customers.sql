-- One row per person (customer_unique_id). Location comes from the
-- customer's most recent order, since the same person can order from
-- different addresses.

with

orders as (

    select * from {{ ref('int_orders_enriched') }}

),

geolocation as (

    select * from {{ ref('stg_olist__geolocation') }}

),

latest_location as (

    select
        customer_unique_id,
        customer_zip_code_prefix as zip_code_prefix,
        customer_city as city,
        customer_state as state

    from orders
    qualify row_number() over (
        partition by customer_unique_id
        order by purchased_at desc, order_id desc
    ) = 1

),

order_summary as (

    select
        customer_unique_id,
        min(purchase_date) as first_order_date,
        max(purchase_date) as last_order_date,
        count(*) as order_count,
        count(*) filter (where is_sale) as sale_order_count,
        coalesce(sum(order_total) filter (where is_sale), 0) as lifetime_revenue,
        avg(review_score) as avg_review_score

    from orders
    group by customer_unique_id

),

final as (

    select
        order_summary.customer_unique_id,
        latest_location.city,
        latest_location.state,
        latest_location.zip_code_prefix,
        geolocation.latitude,
        geolocation.longitude,
        order_summary.first_order_date,
        order_summary.last_order_date,
        order_summary.order_count,
        order_summary.sale_order_count,
        cast(order_summary.lifetime_revenue as decimal(12, 2)) as lifetime_revenue,
        round(order_summary.avg_review_score, 2) as avg_review_score,
        case
            when order_summary.sale_order_count > 1 then 'repeat'
            else 'one-time'
        end as customer_type

    from order_summary
    left join latest_location
        on order_summary.customer_unique_id = latest_location.customer_unique_id
    left join geolocation
        on latest_location.zip_code_prefix = geolocation.zip_code_prefix

)

select * from final
