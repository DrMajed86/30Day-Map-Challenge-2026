# Day 02: Lines

- **Map title:** Where the Atlantic's Storms Become Giants
- **Study area:** North Atlantic basin, Gulf of Mexico and Caribbean (101W-14W, 7N-49N)
- **Scientific question:** Where along their tracks do Atlantic tropical cyclones reach major-hurricane strength, and which coasts lie under those segments?
- **Main dataset:** IBTrACS v04r01 North Atlantic (NOAA NCEI), USA/NHC best-track fields
- **Secondary datasets:** Natural Earth 1:110m countries
- **Analysis date:** 2026-10-02
- **Observation period:** Seasons 1980-2024
- **CRS:** Lambert Azimuthal Equal Area (lat_0=27, lon_0=-58, WGS84)
- **Spatial resolution:** 6-hourly best-track fixes
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, dplyr, tidyr, ggplot2, patchwork, rnaturalearth, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Best-track intensity is an analysis, not a direct measurement, and varies in quality; storms that were never tropical (post-tropical-only) are dropped; segment colour uses intensity at the start of each 6 h step; first-Cat-3 point is the first 6-hourly fix at or above Cat 3, not the true onset moment; no trend is inferred from the per-season bars.
