# Day 06: Vintage

- **Map title:** A Chart of the Red Sea
- **Study area:** Red Sea, Gulf of Suez and Aqaba to the Bab-el-Mandeb strait (31.8-45.2E, 11.4-30.4N)
- **Scientific question:** How does the Red Sea's bathymetry record the opening of a young ocean, with a deep axial trough flanked by shelves?
- **Main dataset:** NOAA NCEI ETOPO 2022 30 arc-second bedrock elevation (OPeNDAP subset)
- **Secondary datasets:** none (coast is the 0 m contour of the same grid)
- **Analysis date:** 2026-10-02
- **Observation period:** ETOPO 2022 compilation (not time-specific)
- **CRS:** World Mercator (EPSG:3395), as period sea charts used
- **Spatial resolution:** 30 arc-seconds (~0.9 km); isobaths smoothed with a 3x3 mean
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, httr, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** ETOPO 2022 replaces GEBCO 2024 (GEBCO tiles are too large to fetch by script); 30 arc-second grid, not original survey soundings; soundings drawn are a jittered sample; isobaths are smoothed; the Red Sea / Gulf of Aden boundary is set at 12.9N; paper texture and engraving effects are procedural; modern place names.
