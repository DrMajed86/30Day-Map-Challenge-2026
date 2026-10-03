#!/bin/bash
# Day 30 helper: stream the Copernicus DEM GLO-30 tiles N43 W081 and N43 W080 (AWS Open Data) through GDAL and keep a 30 m UTM 17N window around Hamilton, Ontario.
# Run from the 2026-Scientific/ folder:  bash scripts/day_30_fetch_dem.sh
set -e
D=data/processed/day_30; mkdir -p $D
OUT=$D/dem_utm17_30m.tif
[ -f $D/.dem_done ] && { echo "exists"; exit 0; }
export GDAL_CACHEMAX=512 CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif GDAL_HTTP_MAX_RETRY=6 GDAL_HTTP_RETRY_DELAY=3
gdalwarp -q -overwrite -t_srs EPSG:32617 -te_srs EPSG:4326 -te -80.20 43.10 -79.60 43.40 -tr 30 30 -r bilinear -ot Float32 -dstnodata -9999 \
  -co COMPRESS=DEFLATE -co PREDICTOR=3 -co TILED=YES /vsicurl/https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N43_00_W081_00_DEM/Copernicus_DSM_COG_10_N43_00_W081_00_DEM.tif /vsicurl/https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N43_00_W080_00_DEM/Copernicus_DSM_COG_10_N43_00_W080_00_DEM.tif $OUT
touch $D/.dem_done; gdalinfo -stats $OUT | grep -i "size is\|minimum"; echo done
