# Day 03: Polygons

- **Map title:** One Shield, Split by a Sea
- **Study area:** Red Sea region: Nile valley to western Arabia, Eritrea/Ethiopia to Sinai (31.5-45E, 10.5-27N)
- **Scientific question:** How is Precambrian basement distributed on the two sides of the Red Sea rift, and how do the sedimentary cover and Cenozoic lava fields relate to the rift margins?
- **Main dataset:** Macrostrat vector tiles (CC-BY 4.0) serving the CGMW/BRGM 1:10,000,000 Geological Map of Africa (2016)
- **Secondary datasets:** AWS Terrain Tiles via elevatr (hillshade); Natural Earth countries
- **Analysis date:** 2026-10-02
- **Observation period:** Geological map compilation (not time-specific)
- **CRS:** Lambert Conformal Conic (lat_1=14, lat_2=24, lat_0=19, lon_0=38.5); areas in LAEA (38.5E, 19N)
- **Spatial resolution:** Map scale 1:10,000,000; hillshade ~2.5 km; statistics on a 2 km grid
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, rnaturalearth, elevatr, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Generalised 1:10M geology (boundaries approximate, small outcrops lost); classes from age-range midpoints are coarse; the source map does not cover the eastern Arabian Peninsula, so the study area stops near 45E; the more detailed USGS OFR 97-470 map could not be fetched by script; country-based side split and the rectangular window set the statistics' domain.
