-- Delivery speed, lateness and review scores by month and customer state,
-- for delivered orders. Sums and counts are included next to every average
-- so the averages can be recalculated correctly at any rollup level.

with

delivered as (

    select * from {{ ref('fct_orders') }}
    where is_delivered

),

monthly as (

    select
        cast(date_trunc('month', purchase_date) as date) as month_start_date,
        customer_state,
        count(*) as delivered_order_count,
        count(*) filter (where is_late) as late_order_count,
        sum(days_to_deliver) as days_to_deliver_sum,
        sum(days_vs_estimate) as days_vs_estimate_sum,

        count(review_score) filter (where not is_late) as on_time_reviewed_count,
        sum(review_score) filter (where not is_late) as on_time_review_score_sum,
        count(review_score) filter (where is_late) as late_reviewed_count,
        sum(review_score) filter (where is_late) as late_review_score_sum

    from delivered
    group by 1, 2

),

final as (

    select
        month_start_date,
        customer_state,
        delivered_order_count,
        late_order_count,
        round(late_order_count / delivered_order_count, 4) as late_rate,
        days_to_deliver_sum,
        round(days_to_deliver_sum / delivered_order_count, 2) as average_days_to_deliver,
        days_vs_estimate_sum,
        round(days_vs_estimate_sum / delivered_order_count, 2) as average_days_vs_estimate,
        on_time_reviewed_count,
        on_time_review_score_sum,
        round(on_time_review_score_sum / nullif(on_time_reviewed_count, 0), 2) as average_review_on_time,
        late_reviewed_count,
        late_review_score_sum,
        round(late_review_score_sum / nullif(late_reviewed_count, 0), 2) as average_review_late,
        {{ is_reporting_month('month_start_date') }} as is_reporting_month

    from monthly

)

select * from final
