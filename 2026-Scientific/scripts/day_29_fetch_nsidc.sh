#!/bin/bash
# Day 29: NSIDC Sea Ice Index v4.0 (G02135), Northern Hemisphere monthly September concentration GeoTIFFs, 1979-2026. Public, no login.
cd "$(dirname "$0")/.." || exit 1
OUT=data/raw/polar_ocean/nsidc_g02135; mkdir -p "$OUT"
B=https://noaadata.apps.nsidc.org/NOAA/G02135/north/monthly/geotiff/09_Sep
for y in $(seq 1979 2026); do
  f=N_${y}09_concentration_v4.0.tif
  [ -s "$OUT/$f" ] && gdalinfo "$OUT/$f" >/dev/null 2>&1 && continue
  curl -sf -m 120 -o "$OUT/$f" "$B/$f" || echo "FAILED $f"
done
echo "done: $(ls $OUT | wc -l) files, $(du -sh $OUT | cut -f1)"
