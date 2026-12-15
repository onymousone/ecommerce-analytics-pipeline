-- Each reporting table must add back up to the fact table it was built
-- from. Returns one row per total that does not match.

with

checks as (

    select
        'rpt_sales_monthly.order_revenue' as total_name,
        (select sum(order_revenue) from {{ ref('rpt_sales_monthly') }}) as reporting_value,
        (select sum(order_total) from {{ ref('fct_orders') }} where is_sale) as fact_value

    union all

    select
        'rpt_sales_monthly.order_count',
        (select sum(order_count) from {{ ref('rpt_sales_monthly') }}),
        (select count(*) from {{ ref('fct_orders') }} where is_sale)

    union all

    select
        'rpt_category_monthly.item_revenue',
        (select sum(item_revenue) from {{ ref('rpt_category_monthly') }}),
        (select sum(price) from {{ ref('fct_order_items') }} where is_sale)

    union all

    select
        'rpt_delivery_performance.delivered_order_count',
        (select sum(delivered_order_count) from {{ ref('rpt_delivery_performance') }}),
        (select count(*) from {{ ref('fct_orders') }} where is_delivered)

    union all

    select
        'rpt_delivery_performance.late_order_count',
        (select sum(late_order_count) from {{ ref('rpt_delivery_performance') }}),
        (select count(*) from {{ ref('fct_orders') }} where is_delivered and is_late)

    union all

    select
        'rpt_customer_cohorts.cohort_size',
        (select sum(cohort_size) from {{ ref('rpt_customer_cohorts') }} where months_since_first_order = 0),
        (select count(distinct customer_unique_id) from {{ ref('fct_orders') }} where is_sale)

    union all

    select
        'rpt_customer_cohorts.order_revenue',
        (select sum(order_revenue) from {{ ref('rpt_customer_cohorts') }}),
        (select sum(order_total) from {{ ref('fct_orders') }} where is_sale)

    union all

    select
        'rpt_seller_scorecard.revenue',
        (select sum(revenue) from {{ ref('rpt_seller_scorecard') }}),
        (select sum(price) from {{ ref('fct_order_items') }} where is_sale)

)

select * from checks
where abs(coalesce(reporting_value, 0) - coalesce(fact_value, 0)) > 0.01
