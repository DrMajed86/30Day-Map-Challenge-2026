# Day 17: Light & dark

- **Map title:** Dark From Orbit
- **Study area:** Africa (continental, plus Madagascar)
- **Scientific question:** Where do large populations coincide with little detectable night-time light, and where is light strong with few people beneath it?
- **Main dataset:** Annual NPP-VIIRS-like night-time light 2025, Version 2 (Chen et al., Harvard Dataverse doi:10.7910/DVN/YGIVCD, CC0), ~500 m
- **Secondary datasets:** WorldPop R2025A 1 km constrained population 2025 (53 country files); Natural Earth 1:10m countries and populated places
- **Analysis date:** 2026-10-03
- **Observation period:** Calendar year 2025 (light and population)
- **CRS:** Lambert azimuthal equal area, centre 3N 20E
- **Spatial resolution:** 5 km equal-area cells (population summed from 1 km; radiance averaged from ~500 m)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, ggrepel, ragg, GDAL command line (gdalwarp, gdal_translate, gdalbuildvrt)
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** The World Bank 'Light Every Night' bucket holds single orbits, not composites, and the Earth Observation Group composites need a login, so the open Chen et al. harmonised 'NPP-VIIRS-like' product is used: it is a cross-sensor calibrated and deep-learning reconstructed product, not raw VIIRS radiance, and its handling of very faint light is not examined here, so 'dark' may include faint village lighting. The dark threshold (0.1 nW/cm2/sr) and density classes (10 and 100 per km2) were fixed before looking at the map and the share is shown for thresholds 0.05-1. Light is a proxy for outdoor lighting, not electricity access (wired homes with unlit streets, solar home systems, and kerosene are not distinguished) and no access statistics were compared. WorldPop R2025A is modelled and constrained to building footprints; national totals are fixed to official estimates, which may be inaccurate or old. Bright, nearly empty cells (flares, mines, oil fields) are labelled 'likely', not checked. Somaliland is counted inside Somalia; WorldPop files for BRT and SOL do not exist. 5 km cell means hide sub-cell structure. Cities are labelled from Natural Earth only for orientation.
