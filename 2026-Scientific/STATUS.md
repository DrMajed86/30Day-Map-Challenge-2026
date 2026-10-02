# Work status

Last updated: 2026-10-02. Phase: **plan approved; Days 01-10 built and awaiting review.**

A day is marked *Complete* only when: the code runs, the output PNG exists, legends and units are correct, sources are documented and the scientific interpretation is defensible.

| Day | Theme | Status | Concept selected | Data acquired | Analysis | Map | Known issues | Next step |
|--:|---|---|---|---|---|---|---|---|
| 01 | Points | Built, awaiting your review | Japan earthquake depth (USGS ComCat, M>=4.5, 1990-2025) | yes (22,966 events) | yes (depth classes, section band) | yes: `outputs/day_01_points.png` | Section shows only the Pacific slab (Philippine Sea slab not isolated); shallow events overplot near 38N (Tohoku 2011 sequence); SW Ryukyu cut at 26N | Your review, then Day 02 |
| 02 | Lines | Built, awaiting your review | Atlantic hurricane tracks 1980-2024 by intensity, with first-Cat-3 points (IBTrACS v04r01) | yes (57 MB CSV, 710 storms kept) | yes (segments by SSHS class, onset points, majors per season) | yes: `outputs/day_02_lines.png` | Best-track intensity is an analysis not a measurement; per-season bars not read as a trend; pale (not dark) ground chosen to avoid repeating Day 1 | Your review, then Day 03 |
| 03 | Polygons | Built, awaiting your review | CHANGED from whole-peninsula geology to the Red Sea region: Arabian vs Nubian shield, shares by rock age on each side (Macrostrat tiles serving CGMW/BRGM 1:10M Africa map) | yes (~100 vector tiles + 1.2 km DEM) | yes (2 km raster shares; 97-99.8% of land covered) | yes: `outputs/day_03_polygons.png` | Generalised 1:10M geology; USGS OFR 97-470 (full peninsula) is on ScienceBase, which blocks scripts; no other Arabian source on Macrostrat; window stops near 44E | Your review (and decision on getting the USGS file by hand), then Day 04 |
| 04 | Clusters | Built, awaiting your review | Toronto-Hamilton surface-temperature hot/cold spots (Getis-Ord Gi*, FDR-adjusted), attributed to land cover | yes (20 Landsat 8/9 summer scenes 2021-2024, WorldCover 2021) | yes (Gi* on 150 m cells, 450 m neighbourhood; mean LST and land cover by class) | yes: `outputs/day_04_clusters.png` | Skin temperature not air temperature; Gi* is relative to the regional mean, and strong autocorrelation makes most cells significant (levels order strength); neighbourhood radius is my choice; no package installs were needed (own Gi*, plain STAC calls) | Your review, then Day 05 |
| 05 | Sight | Built, awaiting your review | Grand Canyon cumulative viewshed from 45 rim viewpoints (both rims) over a 20 m grid; share of canyon interior seen | yes (4 USGS 3DEP 1/3 arc-second tiles, OSM viewpoints and river) | yes (terra::viewshed per viewpoint, counted up to 20 km; seen share vs distance) | yes: `outputs/day_05_sight.png` | Bare-earth DEM (no vegetation); OSM viewpoints incomplete and approximate (observers placed on the highest ground within 40 m); canyon interior is a relief-based definition; 20 km reach is an assumed visual range; inner-canyon trail points removed by the same definition | Your review, then Day 06 |
| 06 | Vintage | Built, awaiting your review | Red Sea bathymetry as a Victorian sounding chart (fathoms, hachured isobaths, water-lining, rhumb lines) with a section at 20N and an axial profile | yes (NOAA ETOPO 2022 30" subset via OPeNDAP) | yes (shelf/deep area shares, deepest sounding, strait sill, shelf widths at 20N) | yes: `outputs/day_06_vintage.png` | Uses ETOPO 2022 instead of the planned GEBCO 2024 (GEBCO tiles too large to script); grid not original survey soundings; sounding numbers are a jittered sample; paper and engraving effects are procedural; modern place names | Your review, then Day 07 |
| 07 | 10 minute map | Built, awaiting your review | Nile basin from Natural Earth only: share of Egypt and Sudan populated places by distance from the Nile | yes (five Natural Earth 1:10m layers, ~15 MB) | yes (straight-line distance to the Nile system; 55 places tested, 17 Lower Egypt places set aside) | yes: `outputs/day_07_10_minute_map.png` | NE Nile line ends at Cairo (no Delta branches) so Lower Egypt is not tested; NE places are a rank-selected list not a census; small n; straight-line distance to a generalised line | Your review, then Day 08 |
| 08 | Utopia | Built, awaiting your review | Five equal PV squares that would supply Saudi Arabia's 2024 electricity demand (454.6 TWh, Ember) on the best flat, unsettled land: 228 GWp, ~2,600 km², 0.14% of the Kingdom; PVOUT raster, land budget, sensitivity table | yes (Global Solar Atlas v2 PVOUT 211 MB zip; Ember CSV 49 MB; AWS terrain z9) | yes (slope < 5 degrees, WorldPop settled mask, greedy equal-square siting, land per MW from Bolinger & Bolinger 2022) | yes: `outputs/day_08_utopia.png` | Modelled scenario, annual energy only (no storage/grid/night); no protected-area, tenure or lava-field exclusions; slope from ~300 m terrain; US-median land per MW; settled threshold (>10 people per 1.1 km2 block + 1 km ring) is my choice; 'any person' rule changes the eligible share 68% -> 55% but the footprint by under 1% | Your review, then Day 09 |
| 09 | Urban / rural | Built, awaiting your review | Riyadh within 60 km: summer mid-morning land-surface temperature as a circular map with NDVI overlay, plus temperature and NDVI profiles by distance (72 transects) and a land-cover comparison | yes (172 Landsat 8/9 scenes 2021-24 via the Planetary Computer; ESA WorldCover 2021) | yes (core 51.9 C vs 40-60 km ring 54.3 C; built-up 52.2 C vs bare desert 52.0 C inside 10 km and 54.4 C at 40-60 km) | yes: `outputs/day_09_urban_rural.png` | One mid-morning overpass only (no night); skin not air temperature; bare land inside 10 km is a small sample; overview-level reads; OSM old-city centre, city grew north; far-desert warmth is likely substrate but not tested | Your review, then Day 10 |
| 10 | Prompting only | Built, awaiting your review | Mediterranean July-September SST trend 1982-2025 (Theil-Sen per 0.25 degree cell, Mann-Kendall at FDR 5%), basin-mean series, area bars, and a typeset prompt trail of human vs AI decisions | yes (NOAA OISST v2.1 via NOAA PSL THREDDS, 44 summer subsets, ~4 MB each) | yes (basin +0.47 C/decade, 24.8 -> 26.3 C; 4,245 of 4,249 cells warm significantly; fastest Gulf of Lion/Ligurian 0.53, slowest Aegean/off Tunisia 0.41) | yes: `outputs/day_10_prompting_only.png` | Approximate lon/lat rules remove Black Sea, Atlantic, Bay of Biscay; area boxes approximate; serially correlated annual means make the test optimistic; OISST sensor changes not corrected; 2026 excluded (preliminary); the trail records this session's real steps, human edits so far none | Your review, then Day 11 |
| 11 | Sound | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 12 | Power | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 13 | Interactions | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 14 | Borgesian map | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 15 | Inside out | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 16 | Collaborative map | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 17 | Light & dark | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 18 | NULL | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 19 | Smell | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 20 | Hexagons | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 21 | OpenStreetMap | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 22 | Projections | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 23 | Taste | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 24 | Network | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 25 | Is this a map? | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 26 | Water | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 27 | New tool | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 28 | Feeling | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 29 | Raster | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 30 | Pen & paper | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |

## Log

| Date | Day | Entry |
|---|--:|---|
| 2026-10-02 | 1 | Day 1 built: `scripts/day_01_points.R`, `outputs/day_01_points.png`, `docs/metadata/day_01.md`, data log entry. Added `lonlat_box()` to utils.R. |
| 2026-10-02 | 2 | Day 2 built: `scripts/day_02_lines.R`, `outputs/day_02_lines.png`, `docs/metadata/day_02.md`. Fixed an east/west comparison bug before rendering. |
| 2026-10-02 | 3 | Day 3 built: `scripts/day_03_polygons.R`, `outputs/day_03_polygons.png`, `docs/metadata/day_03.md`. Concept re-framed from the whole peninsula to the Red Sea region because no complete, consistent geology source was reachable; reasons in the script header. |
| 2026-10-02 | 4 | Day 4 built: `scripts/day_04_clusters.R`, `outputs/day_04_clusters.png`, `docs/metadata/day_04.md`. Window extended south to include Hamilton; caught a STAC bbox-order bug (xmin,xmax,ymin,ymax vs xmin,ymin,xmax,ymax) before it affected results. |
| 2026-10-02 | 5 | Day 5 built: `scripts/day_05_sight.R`, `outputs/day_05_sight.png`, `docs/metadata/day_05.md`. Replaced my first 'hidden = mostly side canyons' wording with a tested result (visibility depends on distance, not depth) and separated 'out of reach' from 'hidden'. |
| 2026-10-02 | 6 | Day 6 built: `scripts/day_06_vintage.R`, `outputs/day_06_vintage.png`, `docs/metadata/day_06.md`. Data source swapped GEBCO -> ETOPO 2022; replaced my first subtitle claim of 'broad shelves on both sides' with measured shares after finding the African shelf at 20N is only 16 km wide. |
| 2026-10-02 | 7 | Day 7 built: `scripts/day_07_10_minute_map.R` (a short script, about 3 s to run), `outputs/day_07_10_minute_map.png`, `docs/metadata/day_07.md`. Found that Natural Earth's Nile line stops at Cairo and set Lower Egypt aside instead of counting Delta towns as 'far'. |
| 2026-10-02 | 8 | Day 8 built: `scripts/day_08_utopia.R`, `outputs/day_08_utopia.png`, `docs/metadata/day_08.md`. Checked the Ember demand figure in the CSV (454.59 TWh, not the 406 TWh a web summary gave). Settled mask loosened after WorldPop 'any person' excluded 35% of the Kingdom. |
| 2026-10-02 | 9 | Day 9 built: `scripts/day_09_urban_rural.R`, `outputs/day_09_urban_rural.png`, `docs/metadata/day_09.md`. Full-resolution COG reads took about 60 s per band, so bands are read via gdalwarp from the overviews. First headline ('cooler core') was an artefact of the hotter far desert; retitled after a like-for-like built-up vs bare comparison. |
| 2026-10-02 | 10 | Day 10 built: `scripts/day_10_prompting_only.R`, `outputs/day_10_prompting_only.png`, `docs/metadata/day_10.md`. Caught my own 'every cell significant' claim (4 cells fail) and a Bay of Biscay patch; added both to the AI-critique line of the prompt trail. |
| 2026-10-02 | - | Folder structure, shared `scripts/utils.R`, Saudi reference data copied, 30-day proposal written. No maps built. |

## Per-day record template

```text
Day XX | Theme | Status | Concept selected | Datasets acquired | Analysis completed | Map completed
Files created | Known issues | Possible improvements | Date and time | Next step
```
