"""Export the mart and reporting tables to Parquet for Power BI and Streamlit.

Writes one file per mart to exports/<model>.parquet and prints row counts.
Run after `dbt build`.

Usage:
    python scripts/export_marts.py
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import duckdb

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DB_PATH = PROJECT_ROOT / "warehouse" / "olist.duckdb"
DEFAULT_EXPORT_DIR = PROJECT_ROOT / "exports"

MARTS = [
    "fct_orders",
    "fct_order_items",
    "dim_customers",
    "dim_sellers",
    "dim_products",
    "dim_date",
    "dq_order_reconciliation",
    "rpt_sales_monthly",
    "rpt_category_monthly",
    "rpt_delivery_performance",
    "rpt_customer_cohorts",
    "rpt_seller_scorecard",
    "rpt_data_quality_summary",
]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db-path", type=Path, default=DEFAULT_DB_PATH, help="DuckDB database file")
    parser.add_argument("--export-dir", type=Path, default=DEFAULT_EXPORT_DIR, help="output folder")
    args = parser.parse_args()

    if not args.db_path.exists():
        print(f"ERROR: {args.db_path} not found. Run ingest.py and dbt build first.", file=sys.stderr)
        return 1

    args.export_dir.mkdir(parents=True, exist_ok=True)
    print(f"{'model':<28}{'rows':>12}")
    print("-" * 40)
    with duckdb.connect(str(args.db_path), read_only=True) as con:
        for model in MARTS:
            out_path = (args.export_dir / f"{model}.parquet").as_posix()
            con.execute(
                f"copy (select * from marts.{model} order by all) to '{out_path}' "
                "(format parquet, compression zstd)"
            )
            rows = con.execute(f"select count(*) from marts.{model}").fetchone()[0]
            print(f"{model:<28}{rows:>12,}")
    print(f"\nExports written to {args.export_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
