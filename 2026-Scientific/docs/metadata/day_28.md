# Day 28: Feeling

- **Map title:** How an August Feels Around Arabia
- **Study area:** Arabian Peninsula and surroundings, 12-32 N, 34-60 E
- **Scientific question:** Where do heat and humidity together approach limits of human heat tolerance in an Arabian August, and is that where the air is hottest?
- **Main dataset:** NASA POWER daily T2M_MAX and T2MDEW, 0.5 x 0.625 degree, 1-31 August 2015-2024 (MERRA-2 based); hourly T2M and RH2M at ten city cells for the check and the hour counts
- **Secondary datasets:** Natural Earth 1:50m countries. Thresholds: Sherwood and Huber 2010, Raymond et al. 2020 (35 C); Vecellio et al. 2022 (30.5 C mean in humid heat)
- **Analysis date:** 2026-10-03
- **Observation period:** August 2015-2024
- **CRS:** Lambert Conformal Conic (lat_0 22, lon_0 47, lat_1 14, lat_2 30)
- **Spatial resolution:** 0.5 x 0.625 degree cells (about 50-70 km)
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** data.table, jsonlite, terra, sf, ggplot2, patchwork, ggrepel, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Daily wet-bulb estimate pairs the day's hottest air with the day's mean dew point, checked against hourly values at ten cities (bias -0.2 C overall, annual-peak bias -1.1 to +0.4 C); reanalysis cells of 50-70 km smooth station extremes; Stull (2011) formula is within about 1 C and reads +0.1 C against a psychrometric solve at sea level; thresholds are laboratory means for young healthy adults at light activity, not guidance for vulnerable people; 28 C is my own counting level; wet-bulb is not WBGT and ignores sun and wind; ten Augusts show variability, not a trend
