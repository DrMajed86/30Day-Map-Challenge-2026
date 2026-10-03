#!/bin/bash
# Day 25 helper: stream the 36 Copernicus DEM GLO-30 tiles (AWS Open Data, 1 degree each, 5-14 E, 44-48 N) through GDAL and keep only a
# 100 m UTM 32N window (average of the 30 m cells), so the 1.4 GB of source tiles is never stored.
# Run from the 2026-Scientific/ folder:  bash scripts/day_25_fetch_dem.sh
set -e
OUT=data/processed/day_25/dem_utm32_100m.tif
mkdir -p data/processed/day_25
[ -f "$OUT" ] && { echo "exists: $OUT"; exit 0; }
LIST=data/processed/day_25/tiles.txt; : > "$LIST"
for lat in 44 45 46 47; do for lon in 5 6 7 8 9 10 11 12 13; do
  t=$(printf "Copernicus_DSM_COG_10_N%02d_00_E%03d_00_DEM" $lat $lon)
  echo "/vsicurl/https://copernicus-dem-30m.s3.amazonaws.com/$t/$t.tif" >> "$LIST"
done; done
export GDAL_CACHEMAX=1024 VSI_CACHE=TRUE VSI_CACHE_SIZE=268435456 CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif GDAL_HTTP_MAX_RETRY=6 GDAL_HTTP_RETRY_DELAY=3 GDAL_HTTP_MULTIPLEX=YES
gdalbuildvrt -q -input_file_list "$LIST" data/processed/day_25/tiles.vrt
gdalwarp -q -overwrite -multi -wo NUM_THREADS=4 -t_srs EPSG:32632 -te 200000 4880000 880000 5290000 -tr 100 100 -r average -ot Float32 -dstnodata -9999 \
  -co COMPRESS=DEFLATE -co PREDICTOR=3 -co TILED=YES data/processed/day_25/tiles.vrt "$OUT"
echo "done: $OUT"
