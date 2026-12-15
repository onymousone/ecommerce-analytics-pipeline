"""Load the raw Olist CSV files into the DuckDB warehouse.

Steps:
1. Make sure the nine Olist CSV files are in the data directory. If any are
   missing, get them from a local zip (--zip) or download the dataset from
   Kaggle (needs KAGGLE_USERNAME and KAGGLE_KEY environment variables).
2. Load each CSV into the `raw` schema as all-text columns. Typing happens in
   the dbt staging layer, so values such as zip code prefixes keep their
   leading zeros.
3. Print a row count per table.

Re-running is safe: every raw table is replaced.

Usage:
    python scripts/ingest.py
    python scripts/ingest.py --zip path/to/brazilian-ecommerce.zip
"""

from __future__ import annotations

import argparse
import shutil
import sys
import zipfile
from pathlib import Path

import duckdb

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DATA_DIR = PROJECT_ROOT / "data" / "raw"
DEFAULT_DB_PATH = PROJECT_ROOT / "warehouse" / "olist.duckdb"
KAGGLE_DATASET = "olistbr/brazilian-ecommerce"

# CSV file name -> raw table name
SOURCE_FILES = {
    "olist_customers_dataset.csv": "customers",
    "olist_geolocation_dataset.csv": "geolocation",
    "olist_order_items_dataset.csv": "order_items",
    "olist_order_payments_dataset.csv": "order_payments",
    "olist_order_reviews_dataset.csv": "order_reviews",
    "olist_orders_dataset.csv": "orders",
    "olist_products_dataset.csv": "products",
    "olist_sellers_dataset.csv": "sellers",
    "product_category_name_translation.csv": "product_category_name_translation",
}


def missing_files(data_dir: Path) -> list[str]:
    return [name for name in SOURCE_FILES if not (data_dir / name).exists()]


def copy_csvs(source_dir: Path, data_dir: Path) -> None:
    """Copy the expected CSVs from source_dir (searched recursively)."""
    for name in SOURCE_FILES:
        matches = list(source_dir.rglob(name))
        if matches:
            shutil.copy2(matches[0], data_dir / name)


def extract_zip(zip_path: Path, data_dir: Path) -> None:
    print(f"Extracting {zip_path.name}")
    with zipfile.ZipFile(zip_path) as archive:
        for member in archive.namelist():
            file_name = Path(member).name
            if file_name in SOURCE_FILES:
                with archive.open(member) as src, open(data_dir / file_name, "wb") as dst:
                    shutil.copyfileobj(src, dst)


def download_from_kaggle(data_dir: Path) -> None:
    import kagglehub  # imported here so --zip works without Kaggle credentials

    print(f"Downloading {KAGGLE_DATASET} from Kaggle")
    download_dir = Path(kagglehub.dataset_download(KAGGLE_DATASET))
    copy_csvs(download_dir, data_dir)


def load_tables(db_path: Path, data_dir: Path) -> None:
    db_path.parent.mkdir(parents=True, exist_ok=True)
    with duckdb.connect(str(db_path)) as con:
        con.execute("create schema if not exists raw")
        print(f"\nLoading into {db_path.relative_to(PROJECT_ROOT) if db_path.is_relative_to(PROJECT_ROOT) else db_path}")
        print(f"{'table':<38}{'rows':>12}")
        print("-" * 50)
        for file_name, table in SOURCE_FILES.items():
            csv_path = (data_dir / file_name).as_posix()
            con.execute(
                f"""
                create or replace table raw.{table} as
                select
                    *,
                    current_timestamp as _loaded_at
                from read_csv(?, header = true, all_varchar = true)
                """,
                [csv_path],
            )
            rows = con.execute(f"select count(*) from raw.{table}").fetchone()[0]
            print(f"{table:<38}{rows:>12,}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--data-dir", type=Path, default=DEFAULT_DATA_DIR, help="folder for the raw CSV files")
    parser.add_argument("--db-path", type=Path, default=DEFAULT_DB_PATH, help="DuckDB database file")
    parser.add_argument("--zip", type=Path, help="use a downloaded Kaggle zip instead of the Kaggle API")
    args = parser.parse_args()

    data_dir: Path = args.data_dir.resolve()
    data_dir.mkdir(parents=True, exist_ok=True)

    if missing_files(data_dir):
        if args.zip:
            extract_zip(args.zip, data_dir)
        else:
            download_from_kaggle(data_dir)

    still_missing = missing_files(data_dir)
    if still_missing:
        print("ERROR: missing source files: " + ", ".join(still_missing), file=sys.stderr)
        return 1

    load_tables(args.db_path.resolve(), data_dir)
    print("\nIngestion complete.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
