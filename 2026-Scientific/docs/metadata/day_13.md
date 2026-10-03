# Day 13: Interactions

- **Map title:** From Field to Bloom: The Maumee and Lake Erie
- **Study area:** Maumee River watershed (HUC8 04100003-04100009) and western Lake Erie
- **Scientific question:** Where does intensively cropped land in the Maumee watershed coincide with the footprint of the late-summer algal-bloom signal in western Lake Erie, and how does that signal fall away with distance from the river mouth?
- **Main dataset:** USDA NASS Cropland Data Layer 2021 (30 m, Planetary Computer); Sentinel-2 L2A bands B04, B05, SCL (Planetary Computer), August-September 2021-2024
- **Secondary datasets:** USGS WBD 10-digit watersheds (REST); OpenStreetMap rivers (Overpass mirror); Natural Earth lakes and populated places
- **Analysis date:** 2026-10-02
- **Observation period:** Cropland 2021; bloom views Aug-Sep 2021-2024
- **CRS:** NAD83 / Conus Albers (EPSG:5070)
- **Spatial resolution:** CDL 30 m aggregated to 90 m; Sentinel-2 read from COG overviews at 100 m
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, ggrepel, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** The bloom layer is an index, not a bloom map: NDCI responds to chlorophyll-a but also to suspended sediment, which the Maumee plume carries too, and the 0.10 threshold is mine (profiles for 0.05 and 0.15 are shown) and uncalibrated against in-situ chlorophyll or cyanobacteria data; shallow bays and island shoals can raise the index through bottom reflectance or aquatic plants; dense surface scums can be mis-classified by the scene classification, so the lake is masked from a fixed outline and only cloud, shadow and cirrus are removed; clear views depend on cloud cover and revisit, so frequency is the share of clear observations in four summers, not days of bloom. Cropland is from 2021 (latest in the collection) and crop class is not nutrient load: no fertiliser, flow or load data were used, so the map shows co-location, not delivery. Other rivers (Sandusky, Raisin, Detroit) enter the same basin and are not separated. Distance is straight-line from the Maumee mouth, found as the OSM river vertex nearest the lake.
