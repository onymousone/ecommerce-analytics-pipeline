# E-commerce Analytics Pipeline

[![CI](https://github.com/onymousone/ecommerce-analytics-pipeline/actions/workflows/ci.yml/badge.svg)](https://github.com/onymousone/ecommerce-analytics-pipeline/actions/workflows/ci.yml)
[![Scheduled build](https://github.com/onymousone/ecommerce-analytics-pipeline/actions/workflows/scheduled_build.yml/badge.svg)](https://github.com/onymousone/ecommerce-analytics-pipeline/actions/workflows/scheduled_build.yml)

An automated ELT pipeline that turns nine raw e-commerce CSV files (about 1.5 million rows) into tested, documented analytics tables. Python loads the raw data into DuckDB, dbt cleans and models it into a star schema, 73 data tests check it on every run, and GitHub Actions rebuilds everything weekly and publishes the documentation.

The source is the public [Olist Brazilian e-commerce dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce): 99,441 orders placed between September 2016 and October 2018 across a marketplace of 3,095 sellers.

**[Browse the model documentation and lineage graph](https://onymousone.github.io/ecommerce-analytics-pipeline/)**

## Architecture

```mermaid
flowchart LR
    A[Kaggle CSVs] --> B[scripts/ingest.py]
    B --> C[(DuckDB<br/>raw)]
    C --> D[staging<br/>clean + type]
    D --> E[intermediate<br/>join + aggregate]
    E --> F[marts<br/>facts + dimensions]
    E --> G[quality<br/>reconciliation]
    F --> H[scripts/export_marts.py]
    G --> H
    H --> I[Parquet exports]
    I --> J[Power BI / Streamlit]
```

| Layer | Materialized as | What happens there |
|---|---|---|
| `raw` | tables | CSVs loaded as text, untouched, with a `_loaded_at` timestamp |
| `staging` | views | One model per source: rename, cast types, fix source typos, deduplicate |
| `intermediate` | views | Order-level rollups of items and payments, joined into one enriched order record |
| `marts` | tables | Fact and dimension tables for reporting, plus a data quality table |

## Business questions the marts answer

1. How are revenue, orders and average order value trending by month, category and state?
2. How reliable is delivery, and does late delivery hurt review scores?
3. Who are the repeat customers, and how do they compare with one-time buyers?
4. Which sellers and categories drive revenue, and which have quality problems?
5. Where do payments fail to match order totals, and by how much?

A few answers from the current build:

- **Late deliveries drive bad reviews.** 6.8% of delivered orders arrived after the promised date. Those orders average a 2.27 review score, against 4.29 for orders that arrived on time.
- **Repeat buyers are rare.** Only 2,888 of 96,096 customers (3.0%) placed more than one order that went through, which makes retention the clearest growth lever in this data.
- **Delivery takes 12.5 days on average** from purchase to the customer's door.

## Lineage

![Full lineage graph](docs/images/lineage_full.png)

How `fct_orders` is built from five raw tables:

![fct_orders lineage](docs/images/lineage_fct_orders.png)

## Models

| Model | Grain | Purpose |
|---|---|---|
| `fct_orders` | one row per order | Order status, delivery performance, order and payment totals, review score, repeat-order flag |
| `fct_order_items` | one row per order line | Revenue by product, category and seller |
| `dim_customers` | one row per person | Location, first and last order, lifetime revenue, one-time vs. repeat |
| `dim_sellers` | one row per seller | Location, revenue, average review, late delivery rate |
| `dim_products` | one row per product | English category name and physical attributes |
| `dim_date` | one row per day | Calendar attributes for time-series reporting |
| `dq_order_reconciliation` | one row per order | Items + freight compared with payments, with a status for each order |

Two modeling decisions matter for anyone reporting on this data:

- **Customers.** Olist issues a new `customer_id` for every order, so the 99,441 customer IDs are really 96,096 people. Every customer metric here is built on `customer_unique_id`. Counting `customer_id` would make nearly every customer look like a one-time buyer.
- **Category revenue.** One order can contain items from several categories, so revenue by category comes from `fct_order_items`, not `fct_orders`. Attaching a category at the order level would double count or misassign revenue.

## Testing and data quality

`dbt build` runs 73 data tests: uniqueness and not-null checks on every key, relationship tests between facts and dimensions, accepted-value checks on status and payment fields, and four custom tests. Known source problems are surfaced as warnings with counts rather than hidden, so they stay visible on every run.

### Data quality findings

| Check | Result | How it's handled |
|---|---|---|
| Payments vs. items + freight | 98,089 orders match exactly and 327 are within 1 BRL. 249 differ by more than 1 BRL, a 3,262 BRL gap in total. Among delivered orders the mismatch rate is 0.25%. | Reported in `dq_order_reconciliation`. 236 of the 249 mismatches were paid in installments, which points to installment interest. A test warns if the delivered-order mismatch rate goes above 2%. |
| Orders with no items | 775 orders, almost all canceled or unavailable | Flagged `no_items` in the reconciliation table; `is_sale` excludes canceled and unavailable orders from revenue |
| Orders with no payment | 1 delivered order | Flagged `no_payment` |
| Delivered orders missing a delivery date | 8 orders | Excluded from delivery-time metrics; the test reports them as a warning |
| Duplicate reviews | 547 orders have more than one review | The latest review per order is kept (99,224 reviews become 98,673) |
| Products with no category | 610 products | Category set to `unknown` |
| Categories missing from the translation table | 2 categories (13 products) | The Portuguese name is kept as the category |
| Geolocation points outside Brazil | 42 of 1,000,163 points | Dropped before averaging to one point per zip prefix (19,010 prefixes) |
| Customers with no coordinates | 269 customers | Their zip prefix is missing from the geolocation source; latitude and longitude are left null |

## Running it locally

Requires Python 3.11 or later. Commands are for Windows PowerShell; on macOS or Linux, activate the environment with `source .venv/bin/activate`.

```powershell
git clone https://github.com/onymousone/ecommerce-analytics-pipeline.git
cd ecommerce-analytics-pipeline
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt

# Option 1: download from Kaggle (needs a Kaggle API token)
$env:KAGGLE_USERNAME = "your-username"
$env:KAGGLE_KEY = "your-key"
python scripts/ingest.py

# Option 2: use a zip downloaded from the Kaggle dataset page
python scripts/ingest.py --zip path\to\archive.zip

dbt deps --profiles-dir .
dbt build --profiles-dir .
python scripts/export_marts.py

dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir .
```

The warehouse is a single DuckDB file at `warehouse/olist.duckdb`, so there is no database server to set up.

## Automation

| Workflow | Runs | What it does |
|---|---|---|
| [CI](.github/workflows/ci.yml) | every push and pull request to `main` | Ingests the data, runs `dbt build`, and fails on any test error |
| [Scheduled build](.github/workflows/scheduled_build.yml) | Mondays 06:17 UTC, or on demand | Full rebuild and tests, Parquet export, run results saved as an artifact, documentation site published to GitHub Pages |

The Olist dataset is a fixed snapshot, so the weekly run doesn't bring in new orders. It shows the pipeline running unattended from a clean machine, with every test passing and the docs republished, the same way it would run on a schedule against live data. The raw data is cached between runs, so Kaggle is only called when the cache is empty.

## Outputs

`exports/` holds the mart tables as Parquet files. They are the shared input for a companion Power BI report and Streamlit app, so mart table and column names are treated as a contract.

## Project structure

```
.
├── scripts/
│   ├── ingest.py              # download + load raw CSVs into DuckDB
│   └── export_marts.py        # write marts to exports/*.parquet
├── models/
│   ├── staging/olist/         # 9 models, one per source table
│   ├── intermediate/          # order-level rollups and enrichment
│   └── marts/
│       ├── core/              # fct_orders, fct_order_items, dim_*
│       └── quality/           # dq_order_reconciliation
├── tests/                     # custom data tests
├── macros/
├── exports/                   # Parquet outputs
├── docs/images/
└── .github/workflows/
```

## Tech stack

Python, dbt Core, DuckDB, dbt_utils, GitHub Actions, GitHub Pages, Parquet

## Data and license

Data: [Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) by Olist, licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). The raw data is not stored in this repository. The Parquet files in `exports/` are derived from it and carry the same license.

Code: [MIT](LICENSE).
