#!/bin/bash
# Day 27 helper: stream the 6 Copernicus DEM GLO-30 tiles (AWS Open Data; N23-N24, E038-E040) through GDAL and keep a 100 m UTM 37N window
# around Harrat Rahat (about 250 MB read, 25 MB kept).
# Run from the 2026-Scientific/ folder:  bash scripts/day_27_fetch_dem.sh
set -e
D=data/processed/day_27; mkdir -p $D
OUT=$D/dem_utm37_100m.tif
[ -f $D/.dem_done ] && { echo "exists"; exit 0; }
LIST=$D/tiles.txt; : > $LIST
for lat in 23 24; do for lon in 38 39 40; do
  t=$(printf "Copernicus_DSM_COG_10_N%02d_00_E%03d_00_DEM" $lat $lon)
  echo "/vsicurl/https://copernicus-dem-30m.s3.amazonaws.com/$t/$t.tif" >> $LIST
done; done
export GDAL_CACHEMAX=1024 VSI_CACHE=TRUE CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif GDAL_HTTP_MAX_RETRY=6 GDAL_HTTP_RETRY_DELAY=3 GDAL_HTTP_MULTIPLEX=YES
gdalbuildvrt -q -input_file_list $LIST $D/tiles.vrt
gdalwarp -q -overwrite -multi -wo NUM_THREADS=4 -t_srs EPSG:32637 -te 445000 2560000 655000 2725000 -tr 100 100 -r average -ot Float32 -dstnodata -9999 \
  -co COMPRESS=DEFLATE -co PREDICTOR=3 -co TILED=YES $D/tiles.vrt $OUT
touch $D/.dem_done; echo done
