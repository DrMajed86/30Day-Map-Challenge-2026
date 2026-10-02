# Day 05: Sight

- **Map title:** What the Rim Can't See
- **Study area:** Central Grand Canyon, Arizona, both rims (112.40-111.70W, 35.93-36.40N)
- **Scientific question:** What fraction of the Grand Canyon's interior is visible from the rim viewpoints, and which parts are never seen?
- **Main dataset:** USGS 3DEP seamless 1/3 arc-second DEM (Microsoft Planetary Computer)
- **Secondary datasets:** OpenStreetMap viewpoints (tourism=viewpoint) and Colorado River (ODbL)
- **Analysis date:** 2026-10-02
- **Observation period:** 3DEP compilation (tiles dated 2019); OSM extract of the day of download
- **CRS:** UTM zone 12N (EPSG:32612)
- **Spatial resolution:** 10 m source resampled to 20 m
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Bare-earth DEM: vegetation, buildings and atmospheric haze ignored; OSM viewpoints are incomplete and some positions are approximate (observers are placed on the highest ground within 40 m); canyon interior is a relief-based definition (300 m below the highest ground within 5 km); visibility is binary line of sight, not perceived quality of view; sight lines capped at 20 km (an assumed visual reach); resampling to 20 m can close or open narrow slots.
