# Day 27: New tool

- **Map title:** Harrat Rahat in Relief
- **Study area:** Harrat Rahat, western Saudi Arabia: 210 x 165 km DEM window (about 38.5-40.5 E, 23.2-24.6 N) and an 80 x 80 km render window east of Madinah
- **Scientific question:** How does the relief of the Harrat Rahat volcanic field preserve its young cones, and are the cone-like hills aligned?
- **Main dataset:** Copernicus DEM GLO-30 (ESA / Airbus), AWS Open Data, six tiles streamed with GDAL
- **Secondary datasets:** none (the Day 3 geological map is 1:10 million and too coarse for flows)
- **Analysis date:** 2026-10-03
- **Observation period:** DEM acquired 2011-2015
- **CRS:** EPSG:32637 (WGS 84 / UTM zone 37N)
- **Spatial resolution:** 30 m source averaged to 100 m; 3-D render from the 100 m mesh (1.28 million triangles)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** rayvertex, terra, sf, ggplot2, ggrepel, patchwork, png, ragg; GDAL command line
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Tool change: the plan named rayshader, which cannot be installed here (it needs rgl with OpenGL, and its renderer needs CMake and OpenEXR libraries); rayvertex, by the same author, renders the scene in software. No geological map finer than 1:10 million exists in the sources I could reach (8 of 9 points tested across the render window are mapped as Cenozoic volcanic rocks, basalt, 2.6-23 Ma, on that sheet), so lava flows and vent ages are not mapped: the tint is steepness-based and the cone-like hills are found from shape alone, so they may include inselbergs and other isolated hills, and no age or 'young' status is inferred. Alignment is weak and not significant (mean axis 138 degrees, resultant length 0.15, Rayleigh p = 0.06 for 133 pairs; bootstrap 95% interval 111-162 degrees; east of 570 km E: 171 degrees, p = 0.30), so no preferred vent direction is claimed. Detection thresholds are my choices and were tuned by eye on this window (the first, looser version picked up hills in the basement mountains); counts change with them. The DEM is a surface model on a 100 m grid, so cones below about 300 m across are blurred. The 3-D view exaggerates relief ten times and the lighting is artistic.
