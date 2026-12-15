{#
    True when a month falls inside the window with complete order volume
    (vars reporting_first_month and reporting_last_month).
#}
{% macro is_reporting_month(month_column) -%}
    {{ month_column }} between cast('{{ var("reporting_first_month") }}' as date)
        and cast('{{ var("reporting_last_month") }}' as date)
{%- endmacro %}
