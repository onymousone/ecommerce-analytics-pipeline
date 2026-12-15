with

sellers as (

    select * from {{ ref('stg_olist__sellers') }}

),

geolocation as (

    select * from {{ ref('stg_olist__geolocation') }}

),

order_items as (

    select * from {{ ref('fct_order_items') }}

),

-- One row per seller per order, so orders with several items from the same
-- seller are not counted more than once in delivery and review metrics.
seller_orders as (

    select
        seller_id,
        order_id,
        min(purchase_date) as purchase_date,
        bool_and(is_sale) as is_sale,
        any_value(is_late) as is_late,
        any_value(review_score) as review_score,
        sum(price) as revenue

    from order_items
    group by seller_id, order_id

),

seller_summary as (

    select
        seller_id,
        min(purchase_date) filter (where is_sale) as first_sale_date,
        max(purchase_date) filter (where is_sale) as last_sale_date,
        count(*) filter (where is_sale) as order_count,
        coalesce(sum(revenue) filter (where is_sale), 0) as revenue,
        avg(review_score) as avg_review_score,
        count(*) filter (where is_late is not null) as delivered_order_count,
        count(*) filter (where is_late) as late_order_count

    from seller_orders
    group by seller_id

),

final as (

    select
        sellers.seller_id,
        sellers.city,
        sellers.state,
        sellers.zip_code_prefix,
        geolocation.latitude,
        geolocation.longitude,
        seller_summary.first_sale_date,
        seller_summary.last_sale_date,
        coalesce(seller_summary.order_count, 0) as order_count,
        cast(coalesce(seller_summary.revenue, 0) as decimal(12, 2)) as revenue,
        round(seller_summary.avg_review_score, 2) as avg_review_score,
        coalesce(seller_summary.delivered_order_count, 0) as delivered_order_count,
        coalesce(seller_summary.late_order_count, 0) as late_order_count,
        round(
            seller_summary.late_order_count / nullif(seller_summary.delivered_order_count, 0),
            4
        ) as late_delivery_rate

    from sellers
    left join seller_summary on sellers.seller_id = seller_summary.seller_id
    left join geolocation on sellers.zip_code_prefix = geolocation.zip_code_prefix

)

select * from final
