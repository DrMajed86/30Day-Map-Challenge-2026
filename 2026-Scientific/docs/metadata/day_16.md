# Day 16: Collaborative map

- **Map title:** Eight Days to Put a City on the Map
- **Study area:** Port-au-Prince and Leogane, Haiti (72.62-72.15W, 18.38-18.67N)
- **Scientific question:** How fast did a distributed volunteer community map a city in OpenStreetMap after the 12 January 2010 earthquake, where was it mapped first, and how much of the population did that early map cover?
- **Main dataset:** OpenStreetMap history via the ohsome API (HeiGIT): building polygons (bbox centres) at six snapshots, building count and highway length series, cumulative distinct mappers
- **Secondary datasets:** WorldPop 2010 population (~100 m, modelled); USGS ComCat event usp000h60h (epicentre); Natural Earth 1:10m land and populated places
- **Analysis date:** 2026-10-03
- **Observation period:** 12 Jan 2010 to 1 Jan 2026 (snapshots 12 Jan, 16 Jan, 20 Jan, 12 Feb 2010, 12 Jan 2012, 1 Jan 2026)
- **CRS:** WGS 84 / UTM zone 18N (EPSG:32618)
- **Spatial resolution:** 250 m grid cells; buildings as bbox centres
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, viridisLite, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** ohsome refuses /elements/centroid and /elements/geometry from this machine (HTTP 403), so each building is the centre of its bounding box (a few metres from its centroid, negligible at 250 m). Counts show what was mapped, not how many buildings exist: early tracing from imagery may merge blocks, later work adds detail and imports. A cell counts as covered with a single mapped building, a generous test, and WorldPop is modelled (the 2010 raster comes from a model I did not check for dependence on OSM-derived covariates, so overlap is not an independent test). Mappers are distinct users who edited a building or highway in the window since 2007, not volunteers recruited because of the quake, and include later maintenance. Window edges are arbitrary and include sea; Natural Earth land is generalised. Straight edges in the 2012 panel look like mapping-task boundaries (not verified); the bright 60+ cells in the north of the 2026 panel were not examined. Road length counts every highway=* line (tracks and footways included). No claim about why the 2014-2017 growth happened: the series shows it, the cause was not looked up.
