-- The source has many rows per zip code prefix, and a few points fall outside
-- Brazil. Drop points outside Brazil's bounding box, then keep one row per
-- prefix with the average coordinates and the most common city and state.

with

source as (

    select * from {{ source('olist', 'geolocation') }}

),

renamed as (

    select
        lpad(geolocation_zip_code_prefix, 5, '0') as zip_code_prefix,
        cast(geolocation_lat as double) as latitude,
        cast(geolocation_lng as double) as longitude,
        geolocation_city as city,
        upper(geolocation_state) as state

    from source

),

within_brazil as (

    select * from renamed
    where
        latitude between -34.0 and 5.5
        and longitude between -74.0 and -34.0

),

coordinates as (

    select
        zip_code_prefix,
        round(avg(latitude), 6) as latitude,
        round(avg(longitude), 6) as longitude,
        count(*) as source_points

    from within_brazil
    group by zip_code_prefix

),

-- Most common city/state per prefix; ties go to the alphabetically first
-- value so the result is the same on every run.
place_counts as (

    select
        zip_code_prefix,
        city,
        state,
        count(*) as points

    from within_brazil
    group by zip_code_prefix, city, state

),

most_common_place as (

    select
        zip_code_prefix,
        city,
        state

    from place_counts
    qualify row_number() over (
        partition by zip_code_prefix
        order by points desc, city, state
    ) = 1

),

aggregated as (

    select
        coordinates.zip_code_prefix,
        coordinates.latitude,
        coordinates.longitude,
        most_common_place.city,
        most_common_place.state,
        coordinates.source_points

    from coordinates
    inner join most_common_place
        on coordinates.zip_code_prefix = most_common_place.zip_code_prefix

)

select * from aggregated
