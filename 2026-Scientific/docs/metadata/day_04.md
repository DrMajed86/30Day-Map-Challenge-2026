# Day 04: Clusters

- **Map title:** Where the Heat Gathers
- **Study area:** Toronto-Hamilton, Lake Ontario shoreline (80.15-79.10W, 43.15-43.95N)
- **Scientific question:** Where do statistically significant land-surface-temperature hot spots occur across Toronto-Hamilton, and what land cover do they sit on?
- **Main dataset:** Landsat 8/9 Collection 2 Level-2 surface temperature (lwir11, QA_PIXEL), Microsoft Planetary Computer
- **Secondary datasets:** ESA WorldCover 2021 (10 m); Natural Earth
- **Analysis date:** 2026-10-02
- **Observation period:** June-August 2021-2024, daytime overpasses (~11:50 local)
- **CRS:** UTM zone 17N (EPSG:32617)
- **Spatial resolution:** 30 m Landsat pixels (thermal ~100 m resampled), aggregated to 150 m analysis cells
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Land-surface (skin) temperature, not air temperature; daytime clear-sky overpasses only; median of a few dozen observations over four summers; Gi* is relative to the regional mean and neighbourhood radius (450 m) chosen by the author; spatial autocorrelation makes most cells significant, so the FDR levels order strength rather than prove cause; WorldCover class is the dominant 10 m class per cell.
