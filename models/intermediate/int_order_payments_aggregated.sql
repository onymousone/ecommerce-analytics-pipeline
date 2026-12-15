with

payments as (

    select * from {{ ref('stg_olist__payments') }}

),

ranked as (

    select
        *,
        row_number() over (
            partition by order_id
            order by payment_value desc, payment_sequential
        ) as value_rank

    from payments

),

aggregated as (

    select
        order_id,
        sum(payment_value) as payment_total,
        count(*) as payment_count,
        max(payment_installments) as max_installments,
        max(case when value_rank = 1 then payment_type end) as primary_payment_type,
        bool_or(payment_type = 'voucher') as used_voucher

    from ranked
    group by order_id

)

select * from aggregated
