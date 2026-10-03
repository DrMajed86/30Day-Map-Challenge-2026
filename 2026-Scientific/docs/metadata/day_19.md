# Day 19: Smell

- **Map title:** Downwind of the Ship Channel
- **Study area:** Houston Ship Channel, Galveston Bay and Texas City (95.72-94.78W, 29.30-29.97N)
- **Scientific question:** Which neighbourhoods lie downwind of the facilities that report releasing hydrogen sulfide to air, given the measured summer wind?
- **Main dataset:** EPA Toxics Release Inventory reporting year 2024 (Texas, Envirofacts download): hydrogen sulfide, fugitive plus stack air releases; Iowa Environmental Mesonet ASOS hourly wind, 7 airports, summers 2019-2024
- **Secondary datasets:** US Census 2020 block internal points and POP100 (TIGERweb); OpenStreetMap motorways, waterways and places (Overpass mirror, tiled); Natural Earth 1:10m land
- **Analysis date:** 2026-10-03
- **Observation period:** TRI reporting year 2024 (RY2023 as a check); wind June-August 2019-2024; population Census 2020
- **CRS:** WGS 84 / UTM zone 15N (EPSG:32615)
- **Spatial resolution:** 500 m model grid
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, ggrepel, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** This is a screening index, not a measure of smell and not validated: no odour complaints, odour thresholds or ambient H2S monitors were used. TRI records pounds released per year; facility coordinates are as reported; releases are spread evenly over the year and over fugitive and stack sources, with no plume rise. The dispersion is a long-term sector-averaged Gaussian plume for a ground-level release and receptor in neutral stability (Briggs urban class D), with vertical spread capped at 800 m, driven by summer wind from the nearest of seven airport stations (no Baytown station returned data); it ignores terrain, stability, the sea-breeze and diurnal structure that matter for real odour episodes, and short-term peaks that cause smell are not represented by long-term means. Peak cells sit in the fenceline cell (500 m minimum distance). Hydrogen sulfide is the only chemical used for the main map because it needs no weighting between chemicals. The comparison set (14 other TRI chemicals: ammonia, styrene, acetaldehyde, formaldehyde and others) is my selection from general knowledge, not checked against odour thresholds, and its mass weights treat ammonia (2.2 million lb) like any other pound; its ranking of residents correlates 0.81 with the hydrogen sulfide index. Residents are block internal points binned to 500 m (people spread by block position, not by building). Facilities outside the map window still contribute plumes. The wind factor compares the modelled index with the index for uniform wind direction at the same speeds, so it measures wind direction alone.
