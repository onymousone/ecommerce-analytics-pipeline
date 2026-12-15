-- One row per data quality check, with how many records it affects and how
-- the pipeline handles them. Rebuilt on every run, so it always reflects
-- the current data.

with

orders as (

    select * from {{ ref('fct_orders') }}

),

reconciliation as (

    select * from {{ ref('dq_order_reconciliation') }}

),

reviews as (

    select * from {{ ref('stg_olist__reviews') }}

),

products as (

    select * from {{ ref('dim_products') }}

),

customers as (

    select * from {{ ref('dim_customers') }}

),

raw_geolocation as (

    select * from {{ source('olist', 'geolocation') }}

),

checks as (

    select
        'payment_mismatch' as check_name,
        'Payments differ from items + freight by more than the tolerance' as check_description,
        count(*) filter (where reconciliation_status = 'mismatch') as affected_records,
        count(*) as total_records,
        'Reported in dq_order_reconciliation; test warns above max_mismatch_pct' as handling
    from reconciliation

    union all

    select
        'payment_within_tolerance',
        'Payments differ from items + freight by less than the tolerance',
        count(*) filter (where reconciliation_status = 'within_tolerance'),
        count(*),
        'Treated as reconciled'
    from reconciliation

    union all

    select
        'order_without_items',
        'Orders with no order lines',
        count(*) filter (where reconciliation_status = 'no_items'),
        count(*),
        'Mostly canceled or unavailable; excluded from revenue by is_sale'
    from reconciliation

    union all

    select
        'order_without_payment',
        'Orders with no payment record',
        count(*) filter (where reconciliation_status = 'no_payment'),
        count(*),
        'Flagged in dq_order_reconciliation'
    from reconciliation

    union all

    select
        'delivered_without_delivery_date',
        'Orders marked delivered with no delivery date',
        count(*) filter (where order_status = 'delivered' and delivered_to_customer_at is null),
        count(*) filter (where order_status = 'delivered'),
        'Excluded from delivery metrics; test warns'
    from orders

    union all

    select
        'order_with_multiple_reviews',
        'Orders with more than one review in the source',
        count(*) filter (where reviews_for_order > 1),
        count(*),
        'Latest review kept'
    from reviews

    union all

    select
        'product_without_category',
        'Products with no category',
        count(*) filter (where category = 'unknown'),
        count(*),
        'Category set to unknown'
    from products

    union all

    select
        'category_without_translation',
        'Products whose category has no English translation',
        count(*) filter (where not has_english_category and category <> 'unknown'),
        count(*),
        'Portuguese name kept'
    from products

    union all

    select
        'geolocation_outside_brazil',
        'Geolocation points outside Brazil',
        count(*) filter (
            where try_cast(geolocation_lat as double) not between -34.0 and 5.5
                or try_cast(geolocation_lng as double) not between -74.0 and -34.0
        ),
        count(*),
        'Dropped before averaging per zip prefix'
    from raw_geolocation

    union all

    select
        'customer_without_coordinates',
        'Customers whose zip prefix is missing from the geolocation source',
        count(*) filter (where latitude is null),
        count(*),
        'Latitude and longitude left null'
    from customers

),

final as (

    select
        check_name,
        check_description,
        affected_records,
        total_records,
        round(100.0 * affected_records / nullif(total_records, 0), 3) as affected_pct,
        handling,
        current_timestamp as checked_at

    from checks

)

select * from final
