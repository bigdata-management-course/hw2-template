"""Task 5: net flow per station and hour of day. Writes out/t5_netflow."""
from pyspark.sql import functions as F

from common import get_spark, parse_args, read_clean, write_csv

args = parse_args()
spark = get_spark("hw2-t5")
clean = read_clean(spark, args.output)

departures = (clean.groupBy(F.col("start_station_id").alias("station_id"), F.hour("started_at").alias("hour"))
              .agg(F.count("*").alias("departures")))
# TODO: arrivals per (end_station_id, hour of ended_at), full outer join, missing counts become 0.
flow = (departures.withColumn("arrivals", F.lit(0).cast("long"))
        .withColumn("net_flow", F.col("arrivals") - F.col("departures"))
        .select("station_id", "hour", "departures", "arrivals", "net_flow")
        .orderBy("station_id", "hour"))
write_csv(flow, f"{args.output}/t5_netflow")
flow.show(5)
