with

products as (

    select * from {{ ref('stg_olist__products') }}

),

translation as (

    select * from {{ ref('stg_olist__category_translation') }}

),

final as (

    select
        products.product_id,
        coalesce(
            translation.category_name_english,
            products.category_name_portuguese,
            'unknown'
        ) as category,
        products.category_name_portuguese,
        translation.category_name_english is not null as has_english_category,
        products.product_name_length,
        products.product_description_length,
        products.photo_count,
        products.weight_g,
        products.length_cm,
        products.height_cm,
        products.width_cm

    from products
    left join translation
        on products.category_name_portuguese = translation.category_name_portuguese

)

select * from final
