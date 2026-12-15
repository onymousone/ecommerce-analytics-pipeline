-- Monthly order revenue by customer state. Additive columns (counts and
-- amounts) can be summed across states or months; average_order_value must
-- be recalculated as order_revenue / order_count after summing.

with

orders as (

    select * from {{ ref('fct_orders') }}
    where is_sale

),

monthly as (

    select
        cast(date_trunc('month', purchase_date) as date) as month_start_date,
        customer_state,
        count(*) as order_count,
        count(distinct customer_unique_id) as customer_count,
        count(*) filter (where is_repeat_customer_order) as repeat_order_count,
        coalesce(sum(item_count), 0) as item_count,
        coalesce(sum(items_subtotal), 0) as items_subtotal,
        coalesce(sum(freight_total), 0) as freight_total,
        coalesce(sum(order_total), 0) as order_revenue

    from orders
    group by 1, 2

),

final as (

    select
        month_start_date,
        customer_state,
        order_count,
        customer_count,
        repeat_order_count,
        item_count,
        cast(items_subtotal as decimal(14, 2)) as items_subtotal,
        cast(freight_total as decimal(14, 2)) as freight_total,
        cast(order_revenue as decimal(14, 2)) as order_revenue,
        cast(order_revenue / nullif(order_count, 0) as decimal(12, 2)) as average_order_value,
        {{ is_reporting_month('month_start_date') }} as is_reporting_month

    from monthly

)

select * from final
