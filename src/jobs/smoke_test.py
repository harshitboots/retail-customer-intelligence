"""Smoke test job: writes one row proving who ran it, where, and when."""

import argparse
from datetime import UTC, datetime

from pyspark.sql import SparkSession


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--catalog", required=True)
    parser.add_argument("--env", required=True)
    args = parser.parse_args()

    spark = SparkSession.builder.getOrCreate()
    run_as = spark.sql("SELECT current_user() AS u").first()["u"]

    table = f"{args.catalog}.monitoring.smoke_test"
    row = [(args.env, args.catalog, run_as, datetime.now(UTC))]
    df = spark.createDataFrame(
        row, "env STRING, catalog STRING, run_as STRING, ran_at_utc TIMESTAMP"
    )
    df.write.mode("append").saveAsTable(table)

    print(f"Wrote 1 row to {table} | env={args.env} | run_as={run_as}")


if __name__ == "__main__":
    main()
