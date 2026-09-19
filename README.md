# 30 Day Map Challenge — 2026

My daily maps for the [#30DayMapChallenge](https://30daymapchallenge.com/), running November 1–30, 2026.
Official themes are announced October 1, 2026 — until then, `scripts/day_01.R` … `day_30.R` are generic placeholders.

## Structure

```
30-Day-Map-Challenge/
├── data/
│   ├── raw/          # Original, unmodified datasets (GeoJSON, CSV, Shapefiles, TIFs)
│   └── processed/    # Cleaned or aggregated spatial files ready for plotting
├── scripts/          # One R script per day (day_01.R ... day_30.R)
│   └── setup_challenge.R  # Re-run to (re)create folders/day scripts
├── outputs/          # Exported maps (PNG, PDF, HTML widgets)
└── README.md
```

## Setup

```r
source("scripts/setup_challenge.R")
```

Re-running is safe — it only creates files that don't already exist yet.
Once the 2026 themes are announced, edit the `THEMES` vector in `scripts/setup_challenge.R`
and rename `scripts/day_NN.R` files to match (e.g. `day_01_points.R`), or just update the
titles inside each script.

## 2025 practice run

[`2025-Challenge/`](2025-Challenge/) holds a full set of 30 Saudi-focused maps built from last year's official
themes as a rehearsal for 2026. Its scripts reuse this folder's `data/raw/` (see its README).

## Daily themes

_To be announced October 1, 2026._

## Saudi Arabia reference data

Pre-fetched ahead of the challenge, focused on Riyadh, Jeddah, Mecca, and Madinah.
Run the scripts below to (re)download — both skip files that already exist.

```r
source("scripts/00_get_saudi_data.R")           # boundaries, city points, roads/water/admin
source("scripts/01_get_buildings_elevation.R")  # building footprints + elevation rasters
```

| File | Source | Contents |
|---|---|---|
| `data/raw/boundaries/ksa_country_naturalearth.geojson` | Natural Earth | Country outline |
| `data/raw/boundaries/ksa_regions_naturalearth.geojson` | Natural Earth | 13 regions |
| `data/raw/boundaries/ksa_gadm_level0.geojson` | GADM | Country outline (higher detail) |
| `data/raw/boundaries/ksa_gadm_level1.geojson` | GADM | 13 regions |
| `data/raw/boundaries/ksa_gadm_level2.geojson` | GADM | 147 governorates (muhafazah) |
| `data/raw/cities/ksa_major_cities.{csv,geojson}` | manual | Riyadh, Jeddah, Mecca, Madinah center points (name, region, lat/lon) |
| `data/raw/osm/<city>/<city>_major_roads.geojson` | OpenStreetMap | Motorway/trunk/primary/secondary roads |
| `data/raw/osm/<city>/<city>_water.geojson` | OpenStreetMap | Water polygons |
| `data/raw/osm/<city>/<city>_boundary.geojson` | OpenStreetMap | City/district admin boundaries |
| `data/raw/osm/<city>/<city>_buildings.geojson` | OpenStreetMap | Building footprints |
| `data/raw/elevation/<city>_elevation.tif` | AWS Terrain Tiles (via `elevatr`) | Elevation raster, ~30m resolution |

All four cities use the same fixed bounding box centered on their point (±0.16°, ~35km × 35km)
so file sizes and raster extents stay comparable across cities — Nominatim's own geocoded
bbox for "Mecca" resolves to the whole Makkah province (~110km wide) rather than the city,
which is why the fetch scripts use a fixed box instead of `osmdata::getbb()`.

OSM data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL 1.0.
Note: the scripts point `osmdata` at the `overpass.openstreetmap.fr` mirror — the default
`overpass-api.de` endpoint was unreachable in the environment this was built in.
