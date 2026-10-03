#!/bin/bash
# Day 28: NASA POWER (MERRA-2 based) daily regional grids and hourly point series, Augusts 2015-2024.
# Regional API: one parameter per call, boxes of at most 10 x 10 degrees. Public, no key.
cd "$(dirname "$0")/.." || exit 1
OUT=data/raw/climate/power_arabia_aug
mkdir -p "$OUT/daily" "$OUT/hourly"
BASE="https://power.larc.nasa.gov/api/temporal"

fetch_daily() { # param box_id lat0 lat1 lon0 lon1 year
  f="$OUT/daily/$1_$2_$7.json"
  [ -s "$f" ] && grep -q '"features"' "$f" && return 0
  for try in 1 2 3; do
    curl -s -m 180 "$BASE/daily/regional?parameters=$1&community=SB&latitude-min=$3&latitude-max=$4&longitude-min=$5&longitude-max=$6&start=${7}0801&end=${7}0831&format=JSON" -o "$f.tmp" \
      && grep -q '"features"' "$f.tmp" && mv "$f.tmp" "$f" && return 0
    sleep 3
  done
  echo "FAILED $f"
}
fetch_hourly() { # name lat lon year
  f="$OUT/hourly/$1_$4.json"
  [ -s "$f" ] && grep -q '"properties"' "$f" && return 0
  for try in 1 2 3; do
    curl -s -m 180 "$BASE/hourly/point?parameters=T2M,RH2M&community=SB&latitude=$2&longitude=$3&start=${4}0801&end=${4}0831&format=JSON&time-standard=LST" -o "$f.tmp" \
      && grep -q '"properties"' "$f.tmp" && mv "$f.tmp" "$f" && return 0
    sleep 3
  done
  echo "FAILED $f"
}
export -f fetch_daily fetch_hourly; export OUT BASE

JOBS=$(mktemp)
for y in 2015 2016 2017 2018 2019 2020 2021 2022 2023 2024; do
  for p in T2M_MAX T2MDEW; do
    for box in "A 12 22 34 44" "B 12 22 44 54" "C 12 22 54 60" "D 22 32 34 44" "E 22 32 44 54" "F 22 32 54 60"; do
      set -- $box
      echo "fetch_daily $p $1 $2 $3 $4 $5 $y" >> "$JOBS"
    done
  done
  while read -r nm la lo; do echo "fetch_hourly $nm $la $lo $y" >> "$JOBS"; done <<PTS
jeddah 21.54 39.17
dammam 26.43 50.10
doha 25.29 51.53
dubai 25.20 55.27
abudhabi 24.45 54.38
riyadh 24.71 46.68
muscat 23.59 58.41
aden 12.78 45.04
kuwait 29.38 47.99
jizan 16.89 42.55
PTS
done
xargs -P 4 -I{} bash -c "{}" < "$JOBS"
rm -f "$JOBS"
echo "done: $(ls $OUT/daily | wc -l) daily files, $(ls $OUT/hourly | wc -l) hourly files"
