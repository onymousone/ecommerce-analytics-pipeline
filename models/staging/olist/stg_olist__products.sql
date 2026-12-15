-- Fixes the misspelled "lenght" columns from the source.

with

source as (

    select * from {{ source('olist', 'products') }}

),

renamed as (

    select
        product_id,
        product_category_name as category_name_portuguese,
        cast(cast(product_name_lenght as double) as integer) as product_name_length,
        cast(cast(product_description_lenght as double) as integer) as product_description_length,
        cast(cast(product_photos_qty as double) as integer) as photo_count,
        cast(cast(product_weight_g as double) as integer) as weight_g,
        cast(cast(product_length_cm as double) as integer) as length_cm,
        cast(cast(product_height_cm as double) as integer) as height_cm,
        cast(cast(product_width_cm as double) as integer) as width_cm

    from source

)

select * from renamed
