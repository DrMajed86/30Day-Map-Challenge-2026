# 30 Day Map Challenge — 2026

My daily maps for the [#30DayMapChallenge](https://30daymapchallenge.com/), running November 1–30, 2026
([official 2026 themes](https://30daymapchallenge.com/#2026-themes), announced October 1, 2026).
Every map is built in R and focused on Saudi Arabia — the whole Kingdom, or Riyadh, Jeddah, Mecca and Madinah.

## Structure

```
30-Day-Map-Challenge/
├── data/
│   ├── raw/          # Boundaries, city OSM layers, elevation, extras (power, water, highways...)
│   ├── climate/       # WorldClim 2.1 country rasters (temperature, precipitation)
│   ├── population/    # WorldPop Saudi Arabia 2025 raster
│   └── processed/
├── scripts/
│   ├── utils.R                       # shared helpers: data readers, CRS, theme, save_map()
│   ├── 00_get_saudi_data.R           # boundaries, city points, per-city OSM roads/water/admin
│   ├── 01_get_buildings_elevation.R  # building footprints + per-city elevation rasters
│   ├── 02_get_2026_extra_data.R      # climate, power, water, highways, Al-Balad smellscape
│   ├── setup_challenge.R             # folder setup + the official theme list (reference)
│   ├── run_all.R                     # runs every day and reports pass/fail
│   └── day_01_points.R ... day_30_pen_paper.R
└── outputs/                          # the 30 rendered PNGs
```

## Run it

```bash
LC_ALL=en_US.UTF-8 Rscript scripts/00_get_saudi_data.R          # once, if data/raw is empty
LC_ALL=en_US.UTF-8 Rscript scripts/01_get_buildings_elevation.R # once
LC_ALL=en_US.UTF-8 Rscript scripts/02_get_2026_extra_data.R     # once
LC_ALL=en_US.UTF-8 Rscript scripts/run_all.R                    # all 30 days -> outputs/day_XX_*.png
LC_ALL=en_US.UTF-8 Rscript scripts/day_18_null.R                # or a single day
```

If you see broken characters or `<d8><a7>` in names, R started in the "C" locale — the `LC_ALL`
prefix (or `Sys.setlocale()` inside `utils.R`) fixes it.

## 2026 scientific edition (new approach)

[`2026-Scientific/`](2026-Scientific/) is a second, separate 2026 series: globally varied, science-first
maps planned from a master prompt. It does not touch anything in this folder. Start with
[`2026-Scientific/docs/00_overall_plan.md`](2026-Scientific/docs/00_overall_plan.md).

## 2025 practice run

[`2025-Challenge/`](2025-Challenge/) holds a full set of 30 Saudi-focused maps built from 2025's
official themes as a rehearsal for this project. It reuses this folder's `data/raw/`.

## The 30 maps

| Day | Theme | Map | Scope | Data |
|---|---|---|---|---|
| 1 | Points | Every building in Jeddah's Al-Balad, as a dot sized by footprint | Jeddah | OSM |
| 2 | Lines | Isotherms of mean annual temperature | Country | WorldClim |
| 3 | Polygons | 13 regions shaded by mean annual rainfall | Country | WorldClim / GADM |
| 4 | Clusters | DBSCAN density clusters of building centroids | Jeddah | OSM |
| 5 | Sight | Viewshed from the Abraj Al-Bait Clock Tower | Mecca | SRTM |
| 6 | Vintage | Al-Balad as an antique sepia engraving | Jeddah | OSM |
| 7 | 10 minute map | An 800m walking buffer around the Grand Mosque | Mecca | OSM |
| 8 | Utopia | Riyadh 2076 with a green ring and rooftop solar (**speculative**) | Riyadh | OSM + imagined |
| 9 | Urban-rural | Built-up vs rural classification from population density | Country | WorldPop |
| 10 | Prompting only | A dune field generated from one text prompt, no geodata | Fictional | none (procedural) |
| 11 | Sound | Distance-decay traffic-noise bands around major roads | Riyadh | OSM |
| 12 | Power | Power plants/generators/substations by fuel source | Country | OSM |
| 13 | Interactions | Curved connector lines between the four cities | 4 cities | manual points |
| 14 | Borgesian map | A 1:1-scale map of one small courtyard, after Borges | Mecca | OSM |
| 15 | Inside out | Buildings inverted through a circle on the Grand Mosque | Mecca | OSM |
| 16 | Collaborative map | Four independent open datasets layered into one map | Country | WorldPop/NE/GADM |
| 17 | Light & dark | Madinah by day and after dark, side by side | Madinah | OSM |
| 18 | NULL | The Rub' al Khali (Empty Quarter) — a map of near-total absence | Country | GADM / WorldPop |
| 19 | Smell | Al-Balad's souqs mapped by scent category | Jeddah | OSM |
| 20 | Hexagons | Population summarised on a 40km hex grid | Country | WorldPop |
| 21 | OpenStreetMap | How completely OSM has mapped each of the four cities | 4 cities | OSM |
| 22 | Projections | The Kingdom's outline under four different projections | Country/world | Natural Earth |
| 23 | Taste | One emblematic dish per region (**illustrative**) | Country | GADM |
| 24 | Network | Highway network as a graph, coloured by betweenness centrality | Country | OSM / igraph |
| 25 | Is this a map? | Riyadh's terrain as unlabelled contour texture | Riyadh | SRTM |
| 26 | Water | Wastewater treatment plants and flood-control dams in a near-riverless country | Country | OSM |
| 27 | New tool | Road names set as curved text with `{geomtextpath}` | Riyadh | OSM |
| 28 | Feeling | How August actually feels, as a thermal-comfort scale | Country | WorldClim |
| 29 | Raster | Elevation/slope/aspect RGB composite, no vectors at all | Asir region | SRTM |
| 30 | Pen & paper | A hand-sketched, cross-hatched pencil map | Riyadh | OSM |

## Notes

- Days 8 and 10 are deliberately speculative/fictional and labelled as such on the map; Day 23 is
  illustrative (one representative dish per region, not a culinary survey).
- A handful of themes admit more than one honest reading (Collaborative map, New tool, Is this a
  map?) — the caption on each map says which reading was chosen and why.
- For inspiration (not copied work), see a few past participants' galleries on the
  [challenge's own site](https://30daymapchallenge.com/) and `#30DayMapChallenge` on social media.

## Saudi Arabia reference data

| File | Source | Contents |
|---|---|---|
| `data/raw/boundaries/ksa_*naturalearth.geojson` | Natural Earth | Country outline, 13 regions |
| `data/raw/boundaries/ksa_gadm_level{0,1,2}.geojson` | GADM | Country / 13 regions / 147 governorates |
| `data/raw/cities/ksa_major_cities.{csv,geojson}` | manual | Riyadh, Jeddah, Mecca, Madinah points |
| `data/raw/osm/<city>/<city>_{major_roads,water,boundary,buildings}.geojson` | OpenStreetMap | Per-city layers, fixed ±0.16° bbox |
| `data/raw/elevation/<city>_elevation.tif` | AWS Terrain Tiles via `elevatr` | Per-city elevation, ~30m |
| `data/raw/extra/ksa_elevation_30s.tif` | CGIAR SRTM via `geodata` | Whole-country elevation |
| `data/raw/extra/{riyadh,jeddah}_airport_{lines,polygons}.geojson` | OpenStreetMap | Airport infrastructure |
| `data/raw/extra/madinah_mosques.geojson`, `{haramain,riyadh}_rail.geojson` | OpenStreetMap | Mosques, rail |
| `data/raw/extra/ksa_power_plants.geojson` | OpenStreetMap | Power plants/generators/substations |
| `data/raw/extra/ksa_{desalination,dams}.geojson` | OpenStreetMap | Water infrastructure |
| `data/raw/extra/ksa_national_highways.geojson` | OpenStreetMap | Motorway/trunk network |
| `data/raw/extra/jeddah_albalad_smellscape.geojson` | OpenStreetMap | Souq/cafe/bakery points |
| `data/climate/ksa_worldclim_{tavg,prec}.tif` | WorldClim 2.1 | 12-month climate normals, ~1km |
| `data/population/sau_pop_2025_CN_100m_R2025A_v1.tif` | WorldPop | Population, 100m (not tracked in git) |

All four cities use the same fixed bounding box centered on their point (±0.16°, ~35km × 35km)
so file sizes and raster extents stay comparable across cities — Nominatim's own geocoded
bbox for "Mecca" resolves to the whole Makkah province (~110km wide) rather than the city,
which is why the fetch scripts use a fixed box instead of `osmdata::getbb()`. Country-wide OSM
queries use a loose rectangle and are clipped to the real national boundary afterward, since the
rectangle otherwise catches slivers of Iraq/Jordan/Kuwait/Yemen near the edges.

OSM data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL 1.0.
Climate data: WorldClim 2.1 (Fick & Hijmans). Population: WorldPop. Elevation: CGIAR-CSI SRTM /
AWS Terrain Tiles. Boundaries: GADM 4.1, Natural Earth. The fetch scripts use Overpass mirrors
(`overpass.openstreetmap.fr`, `maps.mail.ru`) — the default `overpass-api.de` endpoint was
unreachable in the environment this was built in.

## Publishing

Once all 30 maps are finished and reviewed, they get pushed to
[github.com/DrMajed86/30Day-Map-Challenge-2026](https://github.com/DrMajed86/30Day-Map-Challenge-2026)
and shared with `#30DayMapChallenge`.
