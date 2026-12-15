-- The source has orders with more than one review and review_ids that repeat
-- across orders. Keep the most recent review per order so this model has one
-- row per order_id.

with

source as (

    select * from {{ source('olist', 'order_reviews') }}

),

renamed as (

    select
        review_id,
        order_id,
        cast(review_score as integer) as review_score,
        review_comment_title,
        review_comment_message,
        cast(review_creation_date as timestamp) as review_created_at,
        cast(review_answer_timestamp as timestamp) as review_answered_at

    from source

),

ranked as (

    select
        *,
        count(*) over (partition by order_id) as reviews_for_order,
        row_number() over (
            partition by order_id
            order by
                review_answered_at desc nulls last,
                review_created_at desc nulls last,
                review_id
        ) as review_rank

    from renamed

),

latest_per_order as (

    select
        review_id,
        order_id,
        review_score,
        review_comment_title,
        review_comment_message,
        review_created_at,
        review_answered_at,
        reviews_for_order

    from ranked
    where review_rank = 1

)

select * from latest_per_order
