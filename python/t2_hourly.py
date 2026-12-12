"""Task 2 (SQL): rides per day, hour and rider type. Writes out/t2_hourly."""
from common import get_spark, parse_args, read_clean, write_csv

args = parse_args()
spark = get_spark("hw2-t2")
read_clean(spark, args.output).createOrReplaceTempView("rides")

# TODO: group by the calendar day of started_at as well (column `day`, type date).
hourly = spark.sql("""
    SELECT CAST(NULL AS DATE) AS day, hour(started_at) AS hour, member_casual, count(*) AS rides
    FROM rides
    GROUP BY hour(started_at), member_casual
    ORDER BY hour, member_casual
""")
write_csv(hourly, f"{args.output}/t2_hourly")
hourly.show(5)
