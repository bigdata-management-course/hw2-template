"""Task 1: clean the raw trips. Writes out/t1_clean (Parquet) and out/t1_summary (step,rows)."""
from pyspark.sql import functions as F

from common import get_spark, parse_args, read_raw, write_csv

args = parse_args()
spark = get_spark("hw2-t1")

raw = read_raw(spark, args.input)
n_raw = raw.count()

# ANSI mode is on: a plain cast of a malformed timestamp raises, try_cast gives NULL.
trips = (raw
         .withColumn("started_at", F.expr("try_cast(started_at AS TIMESTAMP)"))
         .withColumn("ended_at", F.expr("try_cast(ended_at AS TIMESTAMP)"))
         .withColumn("start_lat", F.expr("try_cast(start_lat AS DOUBLE)"))
         .withColumn("start_lng", F.expr("try_cast(start_lng AS DOUBLE)"))
         .withColumn("duration_s", F.col("ended_at").cast("long") - F.col("started_at").cast("long")))

with_station = trips.where(F.col("start_station_id").isNotNull())
n_station = with_station.count()

# TODO: drop rows whose started_at or ended_at is NULL (malformed timestamp).
# TODO: drop rows with duration_s <= 0.
# TODO: add one summary row per step you added, in order; the last row is the size of t1_clean.
clean = with_station.select("ride_id", "rideable_type", "started_at", "ended_at", "start_station_id",
                            "start_station_name", "end_station_id", "end_station_name", "start_lat",
                            "start_lng", "member_casual", "duration_s")
clean.write.mode("overwrite").parquet(f"{args.output}/t1_clean")

summary = spark.createDataFrame([("raw", n_raw), ("start_station_not_null", n_station)], "step string, rows long")
write_csv(summary, f"{args.output}/t1_summary")
summary.show(truncate=False)
