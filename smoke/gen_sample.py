"""Writes a small synthetic trip sample with the Divvy 2024 schema (all names and values are invented)."""
import csv
import random
import sys
from datetime import datetime, timedelta
from pathlib import Path

COLUMNS = ["ride_id", "rideable_type", "started_at", "ended_at", "start_station_name", "start_station_id",
           "end_station_name", "end_station_id", "start_lat", "start_lng", "end_lat", "end_lng", "member_casual"]
STREETS = ["Alder", "Birch", "Cedar", "Dune", "Elm", "Fennel", "Garnet", "Harbor", "Iris", "Juniper",
           "Kestrel", "Linden", "Maple", "Nettle", "Oak", "Pine", "Quarry", "Reed", "Sorrel", "Tern"]
AVENUES = ["Mill", "Park", "Lake", "Hill", "Grove", "Field"]


def main(out, rows_per_file=1000, seed=42):
    rnd = random.Random(seed)
    stations = []
    for i in range(40):
        name = f"{STREETS[i % 20]} St & {AVENUES[i % 6]} Ave"
        stations.append((name, f"SYN-{1000 + i}", 41.80 + rnd.random() * 0.15, -87.70 + rnd.random() * 0.12))
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    n = 0
    for month in ("202403", "202407"):
        base = datetime(int(month[:4]), int(month[4:]), 1)
        with open(out / f"{month}-sample-tripdata.csv", "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(COLUMNS)
            for _ in range(rows_per_file):
                n += 1
                start = base + timedelta(days=rnd.randrange(28), hours=rnd.choices(range(24), [1] * 6 + [4] * 4 + [3] * 8 + [5] * 4 + [2] * 2)[0],
                                         minutes=rnd.randrange(60), seconds=rnd.randrange(60))
                end = start + timedelta(seconds=rnd.randrange(120, 3600))
                if rnd.random() < 0.02:
                    end = start - timedelta(seconds=rnd.randrange(0, 600))
                fmt = "%Y-%m-%d %H:%M:%S" + (".%f" if rnd.random() < 0.5 else "")
                s_txt, e_txt = start.strftime(fmt), end.strftime(fmt)
                if rnd.random() < 0.01:
                    s_txt = rnd.choice(["", "2024-13-45 99:00:00", "n/a"])
                electric = rnd.random() < 0.5
                s, e = rnd.choice(stations), rnd.choice(stations)
                s_cols = ["", ""] if electric and rnd.random() < 0.36 else [s[0], s[1]]
                e_cols = ["", ""] if rnd.random() < 0.1 else [e[0], e[1]]
                w.writerow([f"{rnd.getrandbits(64):016X}", "electric_bike" if electric else "classic_bike", s_txt, e_txt,
                            *s_cols, *e_cols, f"{s[2]:.6f}", f"{s[3]:.6f}", f"{e[2]:.6f}", f"{e[3]:.6f}",
                            rnd.choice(["member", "member", "casual"])])
    print(f"wrote {n} rows to {out}")


if __name__ == "__main__":
    main(sys.argv[1])
