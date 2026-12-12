"""Task 3: station dimension and top-K start stations. Writes out/t3_stations and out/t3_top_stations."""
from pyspark.sql import Window
from pyspark.sql import functions as F

from common import get_spark, parse_args, read_clean, write_csv


def extra(p):
    p.add_argument("--k", type=int, default=10)


args = parse_args(extra)
spark = get_spark("hw2-t3")
clean = read_clean(spark, args.output)

# TODO: one row per station_id; one name (the most frequent) and the mean lat/lng of its rides.
stations = (clean.select(F.col("start_station_id").alias("station_id"), F.col("start_station_name").alias("station_name"),
                         F.col("start_lat").alias("avg_lat"), F.col("start_lng").alias("avg_lng"))
            .dropDuplicates(["station_id"]))
write_csv(stations, f"{args.output}/t3_stations")

rides = clean.groupBy("start_station_id").agg(F.count("*").alias("rides"))
# TODO: justify the broadcast in your report (what does the plan show without the hint?).
top = (rides.join(F.broadcast(stations), rides.start_station_id == stations.station_id)
       .withColumn("rank", F.row_number().over(Window.orderBy(F.desc("rides"), "start_station_id")))
       .where(F.col("rank") <= args.k)
       .select("rank", "start_station_id", "station_name", "avg_lat", "avg_lng", "rides")
       .orderBy("rank"))
write_csv(top, f"{args.output}/t3_top_stations")
top.show(truncate=False)
