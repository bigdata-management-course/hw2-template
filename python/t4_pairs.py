"""Task 4 (RDD API): most frequent start->end station pairs. Writes out/t4_pairs and out/t4_timing."""
import time

from common import get_spark, parse_args, read_clean, write_csv

TOP = 100
args = parse_args()
spark = get_spark("hw2-t4")
clean = read_clean(spark, args.output)

pairs = (clean.select("start_station_id", "end_station_id").rdd
         .filter(lambda r: r[0] is not None and r[1] is not None)
         .map(lambda r: ((r[0], r[1]), 1)))

t0 = time.time()
counts = pairs.reduceByKey(lambda a, b: a + b)
top = counts.takeOrdered(TOP, key=lambda kv: (-kv[1], kv[0]))
t_reduce = time.time() - t0

# TODO: the same counts with pairs.groupByKey().mapValues(sum); time it and compare the outputs.
t_group = None

rows = [(s, e, n) for (s, e), n in top]
write_csv(spark.createDataFrame(rows, "start_station_id string, end_station_id string, rides long"),
          f"{args.output}/t4_pairs")
timing = [("reduceByKey", round(t_reduce, 2)), ("groupByKey", t_group)]
write_csv(spark.createDataFrame(timing, "variant string, seconds double"), f"{args.output}/t4_timing")
print(timing, rows[:3])
