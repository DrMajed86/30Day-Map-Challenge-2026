# Day 29: Raster

- **Map title:** Arctic Sea Ice in 25 km Pixels
- **Study area:** Arctic Ocean and marginal seas, centred on the pole (frame half-width about 3,000 km)
- **Scientific question:** How much September sea-ice cover has the Arctic lost between 1979 and 2024, and where?
- **Main dataset:** NOAA/NSIDC Sea Ice Index v4.0 (G02135), monthly September concentration GeoTIFFs 1979-2026 (25 km), and the published September extent table
- **Secondary datasets:** None; land and pole hole come from the product's own flags
- **Analysis date:** 2026-10-03
- **Observation period:** September 1979-2026 (maps: 1979 and 2024)
- **CRS:** NSIDC Sea Ice Polar Stereographic North (the product's grid; Hughes 1980 ellipsoid, 70 N true scale, 45 W), not EPSG:3413 as the plan said
- **Spatial resolution:** 25 km pixels (304 x 448 grid)
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** terra, data.table, ggplot2, patchwork, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Concentration, not thickness or age; monthly means; 15% extent threshold; pole hole of 1799 pixels in 1979 and 44 in 2024 left out of the change map; published series changes source dataset (NSIDC-0051 to NSIDC-0803) and I did not harmonise it; trend is a naive least-squares fit; coastal and melt-season pixels are less reliable; flag codes (2510 pole hole, 2530 coast, 2540 land) were read from a third-party description and match the pixel counts
