# Day 21: OpenStreetMap

- **Map title:** A Compass of Streets
- **Study area:** 12 city centres: Manhattan, Chicago, Toronto, Hamilton, Riyadh, Jeddah, Cairo, Rome, Barcelona, Brasilia, Tokyo, Venice
- **Scientific question:** How strongly is each city centre's street network aligned to a few bearings, measured as the Shannon entropy of its length-weighted street bearings?
- **Main dataset:** OpenStreetMap ways (drivable highways plus pedestrian and footway ways that are not sidewalks or crossings) within 3 km of a chosen centre point, through an Overpass mirror
- **Secondary datasets:** none
- **Analysis date:** 2026-10-03
- **Observation period:** OpenStreetMap snapshot of 2026-10-03
- **CRS:** None: local flat (equirectangular) coordinates around each centre, true-north bearings
- **Spatial resolution:** node-to-node segments; 10-degree bearing bins centred on 0, 10, 20 ...
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** dplyr, ggplot2, patchwork, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Each city is a 3 km disc around a centre point I chose (not an administrative boundary), so the results describe those districts, include water and surrounding districts of different design, and would change with another centre or radius (2 km versus 3 km: Spearman 0.89 for the entropy ranking). Bearings use consecutive way nodes, so curved streets contribute many short segments of changing bearing, unlike graph-edge methods that use one bearing per intersection-to-intersection edge; this raises entropy for curvy networks. The street definition includes pedestrian ways and footways that are not sidewalks or crossings, which matter in Venice (drivable streets are 3% of its network) but add noise elsewhere; dropping them leaves the ranking nearly unchanged (Spearman 0.97). OSM completeness differs between cities, and mapped footways can differ in how finely they are traced. The orientation order index follows Boeing's definition with 36 bins, but bin placement and weighting here are my implementation. Bearings are true north from a local flat projection (an error of a fraction of a degree), not UTM grid north. Entropy summarises directions only: it ignores street density, hierarchy and connectivity.
