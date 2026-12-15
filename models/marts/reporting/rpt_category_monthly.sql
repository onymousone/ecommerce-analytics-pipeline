-- Monthly item revenue by product category, built from order lines so
-- orders with items from several categories are split correctly.
-- order_count counts orders containing the category, so it does not sum to
-- the total order count across categories.

with

order_items as (

    select * from {{ ref('fct_order_items') }}
    where is_sale

),

products as (

    select * from {{ ref('dim_products') }}

),

monthly as (

    select
        cast(date_trunc('month', order_items.purchase_date) as date) as month_start_date,
        products.category,
        count(*) as item_count,
        count(distinct order_items.order_id) as order_count,
        count(distinct order_items.seller_id) as seller_count,
        sum(order_items.price) as item_revenue,
        sum(order_items.freight_value) as freight_total,
        count(order_items.review_score) as reviewed_item_count,
        sum(order_items.review_score) as review_score_sum

    from order_items
    inner join products on order_items.product_id = products.product_id
    group by 1, 2

),

final as (

    select
        month_start_date,
        category,
        item_count,
        order_count,
        seller_count,
        cast(item_revenue as decimal(14, 2)) as item_revenue,
        cast(freight_total as decimal(14, 2)) as freight_total,
        cast(item_revenue / nullif(item_count, 0) as decimal(12, 2)) as average_item_price,
        reviewed_item_count,
        review_score_sum,
        round(review_score_sum / nullif(reviewed_item_count, 0), 2) as average_review_score,
        {{ is_reporting_month('month_start_date') }} as is_reporting_month

    from monthly

)

select * from final
