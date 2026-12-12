"""Task 6: explain() and runtime before/after. Writes out/t6_timing; plans go to the console."""
import time

from pyspark.sql import functions as F

from common import get_spark, parse_args, read_clean, write_csv

args = parse_args()
spark = get_spark("hw2-t6")
clean = read_clean(spark, args.output)
stations = spark.read.option("header", True).csv(f"{args.output}/t3_stations")


def workload(trips):
    joined = trips.join(stations, trips.start_station_id == stations.station_id)
    by_type = joined.groupBy("station_name", "member_casual").count()
    by_hour = joined.groupBy("station_name", F.hour("started_at").alias("hour")).count()
    return by_type, by_hour


def run(variant, trips):
    by_type, by_hour = workload(trips)
    by_type.explain("formatted")
    by_hour.explain("formatted")
    t0 = time.time()
    by_type.count()
    by_hour.count()
    return (variant, round(time.time() - t0, 2))


# Baseline: no broadcast, no cache. The plan should show a SortMergeJoin.
spark.conf.set("spark.sql.autoBroadcastJoinThreshold", "-1")
before = run("baseline", clean)

# TODO: optimise (broadcast the dimension, cache `clean`, ...), then reset the setting you changed.
after = run("optimized", clean)

timing = spark.createDataFrame([before, after], "variant string, seconds double")
write_csv(timing, f"{args.output}/t6_timing")
timing.show()
