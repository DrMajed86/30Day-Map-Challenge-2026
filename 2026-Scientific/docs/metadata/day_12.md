# Day 12: Power

- **Map title:** Where Iceland Draws Its Power
- **Study area:** Iceland (25-12.5W, 63-67N)
- **Scientific question:** Do Iceland's geothermal and hydropower stations sit where the rift and the glaciers supply the energy, and how much of the island does the high-voltage grid reach?
- **Main dataset:** OpenStreetMap power=plant (source, capacity tags) and power=line (66 kV and above), via an Overpass mirror
- **Secondary datasets:** Smithsonian GVP Holocene volcanoes (WFS); Natural Earth 1:10m land and glaciated areas; AWS Terrain Tiles z8 (hillshade)
- **Analysis date:** 2026-10-02
- **Observation period:** OpenStreetMap snapshot of 2026-10-02; GVP current catalogue
- **CRS:** ISN2016 / Lambert 2016 (EPSG:8088)
- **Spatial resolution:** Vector data; 250 m hillshade; 1 km grid for line coverage
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, ggrepel, jsonlite, httr, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** OSM completeness varies: capacities exist for most large plants but not all, so shares are of tagged capacity, not official installed capacity; plants without capacity are drawn tiny and excluded from sums; generators are not added (they would double count plants). Volcanoes are the GVP Holocene point list, not a mapped neovolcanic-zone polygon, so 'distance to the rift' is distance to the nearest volcano and the haze is a smoothed point density (sigma 20 km). Natural Earth glaciers are generalised and do not show recent retreat. Random-land baseline uses 5,000 points. Line coverage counts 66 kV and above tagged in OSM; the lower-voltage distribution network is not mapped. No causal claim: plants also follow demand, rivers and roads.
