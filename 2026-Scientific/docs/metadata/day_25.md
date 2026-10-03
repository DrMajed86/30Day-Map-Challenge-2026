# Day 25: Is this a map?

- **Map title:** Seventy Lines Make the Alps
- **Study area:** Western and central Alps, about 5-14 E and 44-48 N (UTM 32N window 200-880 km E, 4,880-5,290 km N)
- **Scientific question:** Can the geography of an entire mountain range be read from elevation profiles alone, and how much does a set of 70 lines throw away?
- **Main dataset:** Copernicus DEM GLO-30 (ESA / Airbus), AWS Open Data bucket copernicus-dem-30m, 36 tiles streamed with GDAL
- **Secondary datasets:** none
- **Analysis date:** 2026-10-03
- **Observation period:** DEM acquired 2011-2015 (TanDEM-X era), as published
- **CRS:** EPSG:32632 (WGS 84 / UTM zone 32N)
- **Spatial resolution:** 30 m source cells averaged to 100 m, then 200 m for profiles; 70 profiles sampled every 200 m
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, ggplot2, ggrepel, patchwork, ragg; GDAL command line
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** The DEM is a surface model (it includes glacier ice, forest canopy and buildings) and averaging 30 m cells to 100 m and 200 m lowers narrow summits: named summits read tens to about 200 m below their surveyed heights, and the nearest profile reaches only 81% of a summit's height on average. Summit coordinates are approximate positions I supplied from general knowledge; the heights are the DEM maximum within 3 km, not published elevations. Profiles follow UTM northing lines (they tilt by up to about 1 degree from true east-west) and the window straddles UTM zones 32 and 33, so scale distortion at the far east edge is about 0.1%. Vertical exaggeration x6 is an artistic choice; row spacing is true to scale. The reconstruction test uses linear interpolation between lines, which is only one way to rebuild a surface, and is judged against the same 200 m DEM (so it ignores detail below 200 m). 'Is this a map?' is a design question, answered here only with the reconstruction and summit-visibility measures; the poster itself carries no coordinates, which is the point.
