-- Warns when the share of delivered orders whose payments do not match
-- items + freight goes above var('max_mismatch_pct'). See
-- dq_order_reconciliation for the order-level detail.

{{ config(severity='warn') }}

with

delivered as (

    select * from {{ ref('dq_order_reconciliation') }}
    where order_status = 'delivered'

),

summary as (

    select
        count(*) as delivered_orders,
        count(*) filter (where reconciliation_status = 'mismatch') as mismatched_orders,
        round(100.0 * count(*) filter (where reconciliation_status = 'mismatch') / count(*), 2) as mismatch_pct

    from delivered

)

select * from summary
where mismatch_pct > {{ var('max_mismatch_pct') }}
