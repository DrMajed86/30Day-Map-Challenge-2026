#!/bin/bash
# Day 26 helper: stream the 30 Copernicus DEM GLO-30 tiles (AWS Open Data; N43-N47, E057-E062) through GDAL and keep only a 100 m
# Albers equal-area window around the Aral Sea (about 1.2 GB read, 100 MB kept). Also warps the JRC transitions window to the same grid.
# Run from the 2026-Scientific/ folder:  bash scripts/day_26_fetch_dem.sh
set -e
D=data/processed/day_26; mkdir -p $D
OUT=$D/dem_aea_100m.tif
CRS="+proj=aea +lat_0=44 +lon_0=60 +lat_1=41 +lat_2=47 +datum=WGS84 +units=m +no_defs"
TE="-210000 -120000 225000 340000"
LIST=$D/tiles.txt; : > $LIST
for lat in 43 44 45 46 47; do for lon in 57 58 59 60 61 62; do
  t=$(printf "Copernicus_DSM_COG_10_N%02d_00_E%03d_00_DEM" $lat $lon)
  echo "/vsicurl/https://copernicus-dem-30m.s3.amazonaws.com/$t/$t.tif" >> $LIST
done; done
export GDAL_CACHEMAX=1024 VSI_CACHE=TRUE VSI_CACHE_SIZE=268435456 CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif GDAL_HTTP_MAX_RETRY=6 GDAL_HTTP_RETRY_DELAY=3 GDAL_HTTP_MULTIPLEX=YES
if [ ! -f $D/.dem_done ]; then
  gdalbuildvrt -q -input_file_list $LIST $D/tiles.vrt
  gdalwarp -q -overwrite -multi -wo NUM_THREADS=4 -t_srs "$CRS" -te $TE -tr 100 100 -r average -ot Float32 -dstnodata -9999 \
    -co COMPRESS=DEFLATE -co PREDICTOR=3 -co TILED=YES $D/tiles.vrt $OUT
  touch $D/.dem_done
fi
gdalwarp -q -overwrite -t_srs "$CRS" -te $TE -tr 100 100 -r mode -ot Byte \
  -co COMPRESS=LZW -co TILED=YES data/raw/polar_ocean/jrc_gsw/transitions_aral_57_63E_43_47p5N.tif $D/transitions_aea_100m.tif
echo "done"
