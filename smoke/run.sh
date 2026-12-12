#!/usr/bin/env bash
# Smoke test: runs every task in local mode on a synthetic sample (smoke/gen_sample.py).
# It checks output formats and internal consistency only; it does not know the correct answers.
# shellcheck disable=SC2016 # awk programs are passed in single quotes on purpose
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
IN=$WORK/sample
OUT=$WORK/out
trap 'rm -rf "$WORK"' EXIT

fails=0
report=()
pass() { report+=("PASS  $*"); }
fail() {
    report+=("FAIL  $*")
    fails=$((fails + 1))
}

# run <name> <script> [args...]: log to $WORK/<name>.log
run() {
    local name=$1 script=$2
    shift 2
    echo "running $name ..."
    if (cd "$ROOT/python" && spark-submit --conf spark.ui.enabled=false "$script" --input "$IN" --output "$OUT" "$@") \
        >"$WORK/$name.log" 2>&1; then
        pass "$name: finished"
        return 0
    fi
    fail "$name: failed (log tail printed above)"
    tail -15 "$WORK/$name.log" | sed 's/^/      /'
    return 1
}

csv() { cat "$OUT/$1"/part-*.csv 2>/dev/null; }

# check_csv <name> <dir> <header> <awk program over the data rows that prints offending lines>
check_csv() {
    local bad
    if [ "$(csv "$2" | head -1)" != "$3" ]; then
        fail "$1: header must be exactly: $3"
        return
    fi
    if [ "$(csv "$2" | wc -l)" -lt 2 ]; then
        fail "$1: no data rows"
        return
    fi
    bad=$(csv "$2" | tail -n +2 | LC_ALL=C awk -F, "$4" | head -3)
    if [ -n "$bad" ]; then
        fail "$1: unexpected lines, e.g.:"
        report+=("      $bad")
    else
        pass "$1"
    fi
}

cd "$ROOT" || exit 1
for tool in python3 spark-submit; do
    command -v "$tool" >/dev/null || {
        echo "$tool is required (pip install pyspark==4.1.4, Java 17)" >&2
        exit 1
    }
done
python3 smoke/gen_sample.py "$IN" || exit 1
files=0
for _ in "$IN"/*.csv; do files=$((files + 1)); done
raw=$(($(cat "$IN"/*.csv | wc -l) - files))

if run t1 t1_clean.py; then
    check_csv "t1: out/t1_summary is step,rows" t1_summary "step,rows" \
        'NF != 2 || $2 !~ /^[0-9]+$/ || (NR > 1 && $2 > prev) { print } { prev = $2 }'
    first=$(csv t1_summary | sed -n 2p)
    if [ "$first" = "raw,$raw" ]; then pass "t1: first summary row is raw,$raw"; else fail "t1: first summary row is '$first', expected raw,$raw"; fi
    if [ -d "$OUT/t1_clean" ]; then pass "t1: out/t1_clean written"; else fail "t1: out/t1_clean missing"; fi
    clean=$(csv t1_summary | tail -1 | cut -d, -f2)
fi

if run t2 t2_hourly.py; then
    check_csv "t2: out/t2_hourly is day,hour,member_casual,rides" t2_hourly "day,hour,member_casual,rides" \
        'NF != 4 || $4 !~ /^[0-9]+$/ || ($2 != "" && ($2 !~ /^[0-9]+$/ || $2 > 23)) || ($3 != "member" && $3 != "casual")'
    total=$(csv t2_hourly | tail -n +2 | awk -F, '{ s += $4 } END { print s + 0 }')
    if [ "$total" = "${clean:-x}" ]; then pass "t2: rides add up to the clean row count ($total)"; else fail "t2: rides sum to $total, t1_clean has ${clean:-?} rows"; fi
fi

if run t3 t3_stations.py --k 3; then
    check_csv "t3: out/t3_stations is station_id,station_name,avg_lat,avg_lng" t3_stations "station_id,station_name,avg_lat,avg_lng" \
        'NF != 4 || $1 == ""'
    check_csv "t3: out/t3_top_stations, k=3, ranks 1..k, rides descending" t3_top_stations \
        "rank,start_station_id,station_name,avg_lat,avg_lng,rides" \
        'NF != 6 || $1 != NR || $1 > 3 || $6 !~ /^[0-9]+$/ || (NR > 1 && $6 > prev) { print } { prev = $6 }'
fi

if run t4 t4_pairs.py; then
    check_csv "t4: out/t4_pairs, at most 100 rows, rides descending" t4_pairs "start_station_id,end_station_id,rides" \
        'NF != 3 || $3 !~ /^[0-9]+$/ || NR > 100 || (NR > 1 && $3 > prev) { print } { prev = $3 }'
    check_csv "t4: out/t4_timing is variant,seconds" t4_timing "variant,seconds" \
        '$1 != "reduceByKey" && $1 != "groupByKey"'
fi

if run t5 t5_netflow.py; then
    check_csv "t5: out/t5_netflow is station_id,hour,departures,arrivals,net_flow" t5_netflow \
        "station_id,hour,departures,arrivals,net_flow" \
        'NF != 5 || $3 !~ /^[0-9]+$/ || $4 !~ /^[0-9]+$/ || $5 != $4 - $3 || ($2 != "" && ($2 !~ /^[0-9]+$/ || $2 > 23))'
fi

if run t6 t6_optimize.py; then
    check_csv "t6: out/t6_timing is variant,seconds" t6_timing "variant,seconds" \
        '($1 != "baseline" && $1 != "optimized") || $2 !~ /^[0-9]+(\.[0-9]+)?$/'
    if grep -q "Exchange\|BroadcastExchange" "$WORK/t6.log"; then pass "t6: explain() plans printed"; else fail "t6: no explain() plan in the output"; fi
fi

# Team table in README.md: 2-3 members, every cell filled and well-formed.
if python3 - "$ROOT/README.md" >"$WORK/team.txt" 2>&1 <<'EOF'
import re
import sys

team = started = False
rows = []
for line in open(sys.argv[1], encoding="utf-8"):
    s = line.strip()
    if s.startswith("## "):
        team = s == "## Team"
    elif team and s.startswith("|"):
        started = True
        rows.append([c.strip() for c in s.strip("|").split("|")])
    elif team and started:
        break
data = [r for r in rows[1:] if not re.fullmatch(r"[-:\s|]*", "".join(r))]  # rows[0] is the header


def id_ok(n):  # Israeli ID check digit
    t = sum(sum(divmod(int(d) * (1 + i % 2), 10)) for i, d in enumerate(n))
    return t % 10 == 0


problems, members = [], 0
for i, r in enumerate(data, 1):
    if not any(r):
        continue
    members += 1
    who = f"row {i}" + (f" ({r[0]})" if r[0] else "")
    if len(r) != 4 or not all(r):
        problems.append(f"{who}: need 4 filled cells: full name, ID number, email, GitHub username")
        continue
    _, uid, email, gh = r
    if not re.fullmatch(r"\d{9}", uid):
        problems.append(f"{who}: ID number must be exactly 9 digits (pad with leading zeros)")
    elif not id_ok(uid):
        problems.append(f"{who}: ID number fails the check digit; if your ID is correct, tell us on the course forum")
    if not re.fullmatch(r"[^@\s|]+@[^@\s|]+\.[^@\s|]+", email):
        problems.append(f"{who}: email is not of the form name@host.tld")
    if len(gh) > 39 or not re.fullmatch(r"[A-Za-z0-9](-?[A-Za-z0-9])*", gh):
        problems.append(f"{who}: GitHub username must be the bare name, no @ or URL")
if not 2 <= members <= 3:
    problems.append(f"need 2-3 members, found {members}")
if problems:
    sys.exit("\n".join(problems))
print(members)
EOF
then
    pass "README.md: Team table has $(cat "$WORK/team.txt") members"
else
    fail "README.md: Team table"
    while IFS= read -r l; do report+=("      $l"); done <"$WORK/team.txt"
fi

echo
printf '%s\n' "${report[@]}" | tee "$WORK/summary.txt"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo '```'
        cat "$WORK/summary.txt"
        echo '```'
    } >>"$GITHUB_STEP_SUMMARY"
fi
echo
if [ "$fails" -gt 0 ]; then
    echo "$fails smoke check(s) failed. These checks only cover format and consistency on a synthetic sample."
    exit 1
fi
echo "all smoke checks passed. These checks only cover format and consistency on a synthetic sample, not correctness."
