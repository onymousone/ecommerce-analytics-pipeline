-- Retention by acquisition cohort. A customer's cohort is the month of their
-- first sale order; each row shows how many of that cohort ordered again
-- N months later. Canceled and unavailable orders are excluded.

with

orders as (

    select * from {{ ref('fct_orders') }}
    where is_sale

),

customer_orders as (

    select
        customer_unique_id,
        cast(date_trunc('month', purchase_date) as date) as order_month,
        order_total

    from orders

),

first_month as (

    select
        customer_unique_id,
        min(order_month) as cohort_month

    from customer_orders
    group by customer_unique_id

),

activity as (

    select
        first_month.cohort_month,
        date_diff('month', first_month.cohort_month, customer_orders.order_month) as months_since_first_order,
        count(distinct customer_orders.customer_unique_id) as active_customer_count,
        count(*) as order_count,
        coalesce(sum(customer_orders.order_total), 0) as order_revenue

    from customer_orders
    inner join first_month
        on customer_orders.customer_unique_id = first_month.customer_unique_id
    group by 1, 2

),

cohort_sizes as (

    select
        cohort_month,
        count(*) as cohort_size

    from first_month
    group by cohort_month

),

final as (

    select
        activity.cohort_month,
        activity.months_since_first_order,
        cohort_sizes.cohort_size,
        activity.active_customer_count,
        round(activity.active_customer_count / cohort_sizes.cohort_size, 4) as retention_rate,
        activity.order_count,
        cast(activity.order_revenue as decimal(14, 2)) as order_revenue,
        {{ is_reporting_month('activity.cohort_month') }} as is_reporting_cohort

    from activity
    inner join cohort_sizes on activity.cohort_month = cohort_sizes.cohort_month

)

select * from final
