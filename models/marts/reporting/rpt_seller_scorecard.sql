-- One row per seller with sale activity: revenue rank, share and quality
-- flags. Flags only apply to sellers with enough orders to judge
-- (var scorecard_min_orders).

with

sellers as (

    select * from {{ ref('dim_sellers') }}
    where order_count > 0

),

order_items as (

    select * from {{ ref('fct_order_items') }}
    where is_sale

),

products as (

    select * from {{ ref('dim_products') }}

),

seller_items as (

    select
        order_items.seller_id,
        count(*) as item_count,
        count(distinct products.category) as category_count,
        sum(order_items.freight_value) as freight_total

    from order_items
    inner join products on order_items.product_id = products.product_id
    group by order_items.seller_id

),

category_revenue as (

    select
        order_items.seller_id,
        products.category,
        sum(order_items.price) as revenue

    from order_items
    inner join products on order_items.product_id = products.product_id
    group by 1, 2

),

primary_category as (

    select
        seller_id,
        category as primary_category

    from category_revenue
    qualify row_number() over (
        partition by seller_id
        order by revenue desc, category
    ) = 1

),

scored as (

    select
        sellers.seller_id,
        sellers.city,
        sellers.state,
        sellers.first_sale_date,
        sellers.last_sale_date,
        sellers.order_count,
        seller_items.item_count,
        seller_items.category_count,
        primary_category.primary_category,
        sellers.revenue,
        cast(seller_items.freight_total as decimal(12, 2)) as freight_total,
        sellers.avg_review_score,
        sellers.delivered_order_count,
        sellers.late_order_count,
        sellers.late_delivery_rate,
        rank() over (order by sellers.revenue desc) as revenue_rank,
        round(sellers.revenue / sum(sellers.revenue) over (), 6) as revenue_share,
        sellers.order_count >= {{ var('scorecard_min_orders') }} as has_enough_orders

    from sellers
    left join seller_items on sellers.seller_id = seller_items.seller_id
    left join primary_category on sellers.seller_id = primary_category.seller_id

),

final as (

    select
        *,
        has_enough_orders
            and avg_review_score < {{ var('scorecard_low_review_score') }} as is_low_rated,
        has_enough_orders
            and late_delivery_rate > {{ var('scorecard_high_late_rate') }} as is_often_late,
        case
            when revenue_rank <= ceil(count(*) over () * 0.10) then 'top 10%'
            when revenue_rank <= ceil(count(*) over () * 0.50) then 'top 50%'
            else 'bottom 50%'
        end as revenue_tier

    from scored

)

select * from final
