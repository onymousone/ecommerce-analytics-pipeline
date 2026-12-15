-- Compares what each order should cost (items + freight) with what was paid.
-- Mismatches are reported here rather than filtered out, so they can be
-- tracked and explained.

with

orders as (

    select * from {{ ref('int_orders_enriched') }}

),

compared as (

    select
        order_id,
        order_status,
        purchase_date,
        is_sale,
        order_total,
        payment_total,
        payment_count,
        used_voucher,
        max_installments,
        payment_total - order_total as difference

    from orders

),

final as (

    select
        *,
        case
            when order_total is null then 'no_items'
            when payment_total is null then 'no_payment'
            when abs(difference) < 0.01 then 'matched'
            when abs(difference) <= {{ var('reconciliation_tolerance_brl') }} then 'within_tolerance'
            else 'mismatch'
        end as reconciliation_status

    from compared

)

select * from final
