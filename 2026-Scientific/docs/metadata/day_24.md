# Day 24: Network

- **Map title:** A River Is a Tree of 380,000 Streams
- **Study area:** Amazon basin (all HydroRIVERS reaches that drain to the Amazon mouth)
- **Scientific question:** How is discharge concentrated in the Amazon's drainage hierarchy, and how many tributary paths converge on the main stem?
- **Main dataset:** HydroRIVERS v1.0 South America (HydroSHEDS; Lehner and Grill 2013), data.hydrosheds.org
- **Secondary datasets:** Natural Earth 1:10m rivers and lake centerlines, used only to name the ten largest tributaries
- **Analysis date:** 2026-10-03
- **Observation period:** long-term mean discharge 1971-2000 (WaterGAP 2.2, downscaled)
- **CRS:** Analysis on the topology (no projection); map in +proj=aea +lat_0=-12 +lon_0=-60 +lat_1=-5 +lat_2=-20 +datum=WGS84 +units=m +no_defs
- **Spatial resolution:** 15 arc-second HydroSHEDS grid (about 450 m); reaches start at 10 km2 upstream area or 0.1 m3/s
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, data.table, ggplot2, ggrepel, patchwork, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Discharge is modelled long-term mean flow (WaterGAP downscaled), not gauged data; HydroRIVERS' own validation reports a symmetric mean absolute percentage error of 35% overall and 13% for rivers of 100 m3/s or more. Headwater source counts depend on the mapping threshold (10 km2 upstream area or 0.1 m3/s) and the 15 arc-second grid, so '379,915 streams' is a count of mapped headwater reaches, not of real streams. The main stem is defined by me (largest drainage area at each confluence, 5,159 km); HydroRIVERS' longest path to the mouth is 5,992 km and its own ORD_CLAS = 1 backbone differs, so tributary shares depend on that rule. Shares of mouth discharge are not additive along the stem. Flow x length is a descriptive measure I chose, not a standard hydrological quantity; the near-proportionality of discharge to headwater paths mixes rainfall gradients, glacier and floodplain effects. Tributary names are matched to Natural Earth 1:10m lines by position (all within 9 km), not read from HydroRIVERS, which carries no names. Natural discharge only: dams, withdrawals and floodplain exchange are not represented.
