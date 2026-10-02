# 30DayMapChallenge 2026: Scientific Cartography edition

Thirty scientifically grounded, reproducible maps for the November 2026 [#30DayMapChallenge](https://30daymapchallenge.com/),
drawn from places around the world rather than one country. Every map is meant to answer a real
environmental, geological, climatic, ecological, urban or spatial question.

This folder is a **new approach** that sits beside the earlier Saudi-focused set in the project root
(`../scripts`, `../outputs`) and the 2025 practice run (`../2025-Challenge`). Neither is modified.

**Current phase: planning.** Start with [`docs/00_overall_plan.md`](docs/00_overall_plan.md).

## Structure

```
2026-Scientific/
├── data/
│   ├── raw/
│   │   ├── saudi/           # boundaries, cities, OSM city layers, elevation, extras (copied from the Saudi edition)
│   │   ├── climate/         # WorldClim tavg/prec for Saudi Arabia (copied)
│   │   ├── population/      # WorldPop Saudi Arabia 2025, 100 m (copied)
│   │   ├── global/ north_america/ europe_africa/ asia/ south_america/ polar_ocean/   # filled day by day
│   └── processed/day_01 ... day_30/    # intermediate results per day
├── scripts/
│   ├── utils.R                  # paths, CRS helpers, palettes, theme, footer, save_map(), metadata writer
│   ├── 00_install_packages.R    # packages still missing (not run)
│   └── day_XX_<theme>.R         # created one day at a time after concept approval
├── outputs/                     # final PNGs (300 dpi)
├── figures/                     # intermediates / drafts
├── docs/
│   ├── 00_overall_plan.md       # 30-day table, top-5 lists, repetition tracker, data verification
│   ├── 01..03_proposals_*.md    # three scored concepts per day + recommendation
│   ├── metadata/day_XX.md       # per-map metadata (written by write_metadata())
│   └── data_log.csv             # created automatically by ensure_file(): source, date, file
└── STATUS.md                    # per-day progress
```

Data files are **not tracked in git** (see `.gitignore`); the folder skeleton is, via `.gitkeep`. Each day's script
downloads what it needs with `ensure_file()` and logs it.

## Conventions

- Run scripts from this folder: `LC_ALL=en_US.UTF-8 Rscript scripts/day_01_points.R`.
- Ten script sections (packages, settings, data directories, import, clean, spatial processing, analysis, cartographic preparation, map, export), as in the master prompt.
- Footer on every map: `#30DayMapChallenge 2026 | Day XX: Theme`, `Data: ...`, `Map and analysis: Majed Turkistani`.
- Projections are chosen deliberately per map and justified in the script; EPSG:4326 is not used for final cartography.
- `sf_use_s2(FALSE)` is set in `utils.R` because the s2 library does not load on this machine.

## Workflow

One day at a time: inspect, three scored concepts, approval, verify and download data, process, map, critique,
refine, save, update metadata and status, then wait for approval before the next day.
