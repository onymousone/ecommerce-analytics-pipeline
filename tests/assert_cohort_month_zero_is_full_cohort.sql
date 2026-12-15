-- In its first month every cohort is fully active by definition, and no
-- later month can have more active customers than the cohort holds.

select
    cohort_month,
    months_since_first_order,
    cohort_size,
    active_customer_count

from {{ ref('rpt_customer_cohorts') }}
where
    (months_since_first_order = 0 and active_customer_count <> cohort_size)
    or active_customer_count > cohort_size
    or months_since_first_order < 0
