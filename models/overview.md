{% docs __overview__ %}

# E-commerce Analytics Pipeline

Documentation for an automated ELT pipeline built on the public Olist
Brazilian e-commerce dataset: 99,441 orders from September 2016 to
October 2018.

Raw CSVs are loaded into DuckDB, then modeled in three layers:

- **staging**: one model per source table, with typed columns, corrected
  names and deduplicated reviews
- **intermediate**: order-level rollups of items and payments, joined
  into one enriched order record
- **marts**: `fct_orders`, `fct_order_items`, `dim_customers`,
  `dim_sellers`, `dim_products`, `dim_date`, plus the
  `dq_order_reconciliation` data quality table
- **reporting**: pre-aggregated `rpt_` tables that Power BI and Streamlit
  read directly, each tested to tie back to the fact tables

Every model has a description and a declared grain, and every key is
tested. Click the blue icon at the bottom right to open the lineage graph.

Source code, data quality findings and run instructions:
[github.com/onymousone/ecommerce-analytics-pipeline](https://github.com/onymousone/ecommerce-analytics-pipeline)

{% enddocs %}
