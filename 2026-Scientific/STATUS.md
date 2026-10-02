# Work status

Last updated: 2026-10-02. Phase: **plan approved; Days 01-05 built and awaiting review.**

A day is marked *Complete* only when: the code runs, the output PNG exists, legends and units are correct, sources are documented and the scientific interpretation is defensible.

| Day | Theme | Status | Concept selected | Data acquired | Analysis | Map | Known issues | Next step |
|--:|---|---|---|---|---|---|---|---|
| 01 | Points | Built, awaiting your review | Japan earthquake depth (USGS ComCat, M>=4.5, 1990-2025) | yes (22,966 events) | yes (depth classes, section band) | yes: `outputs/day_01_points.png` | Section shows only the Pacific slab (Philippine Sea slab not isolated); shallow events overplot near 38N (Tohoku 2011 sequence); SW Ryukyu cut at 26N | Your review, then Day 02 |
| 02 | Lines | Built, awaiting your review | Atlantic hurricane tracks 1980-2024 by intensity, with first-Cat-3 points (IBTrACS v04r01) | yes (57 MB CSV, 710 storms kept) | yes (segments by SSHS class, onset points, majors per season) | yes: `outputs/day_02_lines.png` | Best-track intensity is an analysis not a measurement; per-season bars not read as a trend; pale (not dark) ground chosen to avoid repeating Day 1 | Your review, then Day 03 |
| 03 | Polygons | Built, awaiting your review | CHANGED from whole-peninsula geology to the Red Sea region: Arabian vs Nubian shield, shares by rock age on each side (Macrostrat tiles serving CGMW/BRGM 1:10M Africa map) | yes (~100 vector tiles + 1.2 km DEM) | yes (2 km raster shares; 97-99.8% of land covered) | yes: `outputs/day_03_polygons.png` | Generalised 1:10M geology; USGS OFR 97-470 (full peninsula) is on ScienceBase, which blocks scripts; no other Arabian source on Macrostrat; window stops near 44E | Your review (and decision on getting the USGS file by hand), then Day 04 |
| 04 | Clusters | Built, awaiting your review | Toronto-Hamilton surface-temperature hot/cold spots (Getis-Ord Gi*, FDR-adjusted), attributed to land cover | yes (20 Landsat 8/9 summer scenes 2021-2024, WorldCover 2021) | yes (Gi* on 150 m cells, 450 m neighbourhood; mean LST and land cover by class) | yes: `outputs/day_04_clusters.png` | Skin temperature not air temperature; Gi* is relative to the regional mean, and strong autocorrelation makes most cells significant (levels order strength); neighbourhood radius is my choice; no package installs were needed (own Gi*, plain STAC calls) | Your review, then Day 05 |
| 05 | Sight | Built, awaiting your review | Grand Canyon cumulative viewshed from 45 rim viewpoints (both rims) over a 20 m grid; share of canyon interior seen | yes (4 USGS 3DEP 1/3 arc-second tiles, OSM viewpoints and river) | yes (terra::viewshed per viewpoint, counted up to 20 km; seen share vs distance) | yes: `outputs/day_05_sight.png` | Bare-earth DEM (no vegetation); OSM viewpoints incomplete and approximate (observers placed on the highest ground within 40 m); canyon interior is a relief-based definition; 20 km reach is an assumed visual range; inner-canyon trail points removed by the same definition | Your review, then Day 06 |
| 06 | Vintage | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 07 | 10 minute map | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 08 | Utopia | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 09 | Urban-rural | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
| 10 | Prompting only | Planned | Proposed (awaiting approval) | no | no | no | - | Approve concept |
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
| 2026-10-02 | - | Folder structure, shared `scripts/utils.R`, Saudi reference data copied, 30-day proposal written. No maps built. |

## Per-day record template

```text
Day XX | Theme | Status | Concept selected | Datasets acquired | Analysis completed | Map completed
Files created | Known issues | Possible improvements | Date and time | Next step
```
