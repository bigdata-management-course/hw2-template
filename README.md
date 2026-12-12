# HW2: Apache Spark

## Team

Fill in one row per member in your first commit (keep the repository private: this table holds your IDs).

One row per member, 2-3 members; delete unused rows or leave them empty. The smoke test checks the table.
- ID number: exactly 9 digits, padded with leading zeros.
- GitHub username: the bare name, without `@` or a URL.

Example row: `| Dana Levi | 012345674 | dana@example.com | danalevi |`

| full name | ID number | email | GitHub username |
|---|---|---|---|
|  |  |  |  |
|  |  |  |  |
|  |  |  |  |

Your team's repository for Homework 2, created from this template under one member's account (private, with the other members and `C0rWin` added as collaborators). The handout (hw2.pdf on Moodle) is the specification; this file
only says where things are. Creating the repository, `gh auth login`, cloning and reading CI: the guide *Getting your course
repository* on Moodle. Every member submits the same online text in the Moodle assignment *HW2 repository link*: the repository URL, then one
line per member, copied from the Team table without the outer pipes, so both match:

```
https://github.com/<owner>/<repo>
<full name> | <ID number> | <email> | <GitHub username>
<full name> | <ID number> | <email> | <GitHub username>
```

| path | what |
|---|---|
| `python/` | One PySpark script per task (`t1_clean.py` ... `t6_optimize.py`) and `common.py`. They run as they are; fill in the `TODO`s. |
| `get-data.sh` | `./get-data.sh -n` prints your team's three months; `./get-data.sh` downloads them into `data/`. |
| `out/` | Task outputs (commit them, except `out/t1_clean/`). |
| `logs/` | Create it: console output of Task 4 and Task 6 runs (plans, timings). |
| `report/` | Put `report.pdf` here. |
| `smoke/` | Smoke test: `smoke/run.sh` and the generator of its synthetic sample. |

## Running the tasks

Python 3.10+ and Java 17 (`java -version`), then `pip install pyspark==4.1.4 pyarrow pandas`. Download your data and
run the tasks in order (each reads the output of the previous ones); give Spark enough memory for three months, 4 GB is plenty:

```sh
./get-data.sh
for t in t1_clean t2_hourly t3_stations t4_pairs t5_netflow t6_optimize; do
  spark-submit --driver-memory 4g python/$t.py --input data --output out 2>&1 | tee logs/$t.log
done
```

Each task writes a folder of CSV (or Parquet for `out/t1_clean`) under `out/`; the exact files and columns are in the handout. `--k 20` sets K in Task 3.

No Java 17? Use the course Spark image (only Docker needed; the first run downloads it). It runs as root, so
the `chown` hands the results back to you:

```sh
docker run --rm --name l7-hw2-$USER -v "$PWD":/work -w /work spark:4.1.4-scala2.13-java17-python3-ubuntu bash -c \
  '/opt/spark/bin/spark-submit --driver-memory 4g python/t1_clean.py; r=$?; chown -R '"$(id -u):$(id -g)"' out; exit $r'
```

Windows: run everything in the Ubuntu (WSL2) app, in your Linux home, never in PowerShell or under `/mnt/c`.
Three months of Divvy data are about 1.5 million rides; if Spark runs out of memory, close other programs or lower
`--driver-memory` to what your laptop can spare and say so in the report.

## Smoke test

Every push to `main` runs `.github/workflows/smoke.yml` (see the Actions tab). It runs all six tasks in local mode on a
small synthetic sample (`smoke/gen_sample.py`, invented stations) and checks output formats and that the Task 2 totals match Task 1.
Locally, with Spark on your path (pip install above, or inside the container):

```sh
smoke/run.sh
```

A green run means your code runs and its output is well formed. It says nothing about correctness:
grading uses hidden data and the reference solution after the deadline.

## Data

Divvy trip data are owned by the City of Chicago and operated as Divvy. Do not commit them or put them anywhere
public: the licence forbids redistributing them as a stand-alone dataset (`data/` is in `.gitignore`).

## Submission

The last commit pushed before the deadline is graded. Commit early and often; do not commit the data.
