import argparse

from pyspark.sql import SparkSession
from pyspark.sql.types import StringType, StructField, StructType

RAW_COLUMNS = ["ride_id", "rideable_type", "started_at", "ended_at", "start_station_name", "start_station_id",
               "end_station_name", "end_station_id", "start_lat", "start_lng", "end_lat", "end_lng", "member_casual"]


def parse_args(extra=None):
    p = argparse.ArgumentParser()
    p.add_argument("--input", default="data", help="directory with the Divvy CSV files")
    p.add_argument("--output", default="out", help="output directory")
    if extra:
        extra(p)
    return p.parse_args()


def get_spark(name):
    return (SparkSession.builder.appName(name).master("local[*]")
            .config("spark.sql.shuffle.partitions", "8")
            .config("spark.sql.session.timeZone", "UTC")
            .getOrCreate())


def read_raw(spark, path):
    # All columns as strings: casting is Task 1's job, and ANSI mode makes a bad cast an error.
    schema = StructType([StructField(c, StringType()) for c in RAW_COLUMNS])
    return spark.read.option("header", True).schema(schema).csv(f"{path}/*.csv")


def read_clean(spark, out):
    return spark.read.parquet(f"{out}/t1_clean")


def write_csv(df, path):
    df.coalesce(1).write.mode("overwrite").option("header", True).csv(path)
