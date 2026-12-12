#!/usr/bin/env bash
# Prints a team's HW2 parameters and downloads its three monthly Divvy trip files (public S3 listing).
set -euo pipefail

usage() {
    cat >&2 <<'EOT'
usage: ./get-data.sh [-n] [-o DIR] [TEAM]
  TEAM  your repository as OWNER/REPO (its GitHub URL works too); default: the origin remote,
        or the reference set (2024-03, 2024-07, 2024-10) if there is none
  -n    print the parameters only
  -o    download directory (default: data/ next to this script); complete files are skipped
EOT
    exit 2
}

print_only=
dir="$(cd "$(dirname "$0")" && pwd)/data"
while getopts no: opt; do
    case $opt in
        n) print_only=1 ;;
        o) dir=$OPTARG ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))
[ $# -le 1 ] || usage

team=${1:-}
if [ -z "$team" ]; then
    team=$(git -C "$(dirname "$0")" remote get-url origin 2>/dev/null || true)
fi
team=$(printf '%s' "$team" | sed -E 's#/+$##; s#\.git$##' |
    sed -nE 's#^((https?://|ssh://git@)github\.com/|git@github\.com:)?([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)$#\3#p' |
    tr '[:upper:]' '[:lower:]')

sha256() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -c1-64; }
part() { echo $((16#${seed:$(($1 * 4)):4})); }

# pick3 YEAR: three distinct months of YEAR from the seed, ascending
pick3() {
    local pool=(01 02 03 04 05 06 07 08 09 10 11 12) picked=() i j
    for i in 0 1 2; do
        j=$(($(part "$i") % ${#pool[@]}))
        picked+=("$1${pool[$j]}")
        pool=("${pool[@]:0:$j}" "${pool[@]:$((j + 1))}")
    done
    printf '%s\n' "${picked[@]}" | sort | tr '\n' ' ' | sed 's/ $//'
}

if [ -z "$team" ]; then
    months="202403 202407 202410"
elif [ -z "${HW2_SALT:-}" ]; then
    seed=$(printf '%s' "$team" | sha256)
    months=$(pick3 2024)
else
    # Grader only: a secret salt picks three months of 2025 (unseen data).
    seed=$(printf '%s:%s' "$team" "$HW2_SALT" | sha256)
    months=$(pick3 2025)
fi

echo "TEAM=${team:-reference}"
echo "MONTHS=\"$months\""
[ -z "$print_only" ] || exit 0

command -v unzip >/dev/null || {
    echo "unzip is required (sudo apt install -y unzip)" >&2
    exit 1
}
base=https://divvy-tripdata.s3.amazonaws.com
mkdir -p "$dir"
for m in $months; do
    f=$m-divvy-tripdata
    if [ -s "$dir/$f.csv" ]; then
        echo "ok       $f.csv"
        continue
    fi
    echo "fetching $f.zip ..."
    curl -fsSL --retry 3 -A "Mozilla/5.0" -o "$dir/$f.zip.part" "$base/$f.zip"
    unzip -tq "$dir/$f.zip.part" >/dev/null
    unzip -o -j -q "$dir/$f.zip.part" "$f.csv" -d "$dir"
    rm -f "$dir/$f.zip.part"
    echo "ok       $f.csv"
done
echo "your files in $dir:"
for m in $months; do ls -l "$dir/$m-divvy-tripdata.csv"; done
