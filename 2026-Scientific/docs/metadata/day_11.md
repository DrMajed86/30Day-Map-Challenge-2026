# Day 11: Sound

- **Map title:** Ripples Under the Flight Paths
- **Study area:** Chicago area around O'Hare and Midway (88.60-87.50W, 41.50-42.20N)
- **Scientific question:** How many people in the Chicago area live inside modelled aircraft-noise contours of 55, 65 dBA and above?
- **Main dataset:** BTS National Transportation Noise Map 2022, aviation noise, LAeq 24 h, 30 m raster, Illinois layer (values under 45 dBA not provided)
- **Secondary datasets:** US Census 2020 TIGER/Line tabulation blocks with POP20 (Illinois); Natural Earth 1:10m airports
- **Analysis date:** 2026-10-02
- **Observation period:** Noise model year 2022; population April 2020
- **CRS:** Analysis in the source's USA Contiguous Albers Equal Area (30 m); map in NAD83 / Illinois East (EPSG:26971)
- **Spatial resolution:** 30 m noise grid; census blocks; 90 m display
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Modelled, not measured, noise (annual-average aircraft operations, FAA INM-type modelling as described by BTS; I did not check the model documentation line by line). LAeq(24 h) carries no night-time penalty, so it is not the FAA DNL 65 dB significance threshold and cannot be read as a regulatory contour. Aircraft only: road and rail are separate BTS files, not used. Population is spread evenly over each census block, so a block that includes water, a park or an airfield spreads its people over the whole block; census year (2020) differs from the noise year (2022); bands near 45 dBA are bounded by the source's 45 dBA floor and by the analysis window. Nearest-airport split uses Natural Earth airport points, not flight tracks, so it is only a rough attribution.
