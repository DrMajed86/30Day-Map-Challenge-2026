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

## Daily themes

_To be announced October 1, 2026._
