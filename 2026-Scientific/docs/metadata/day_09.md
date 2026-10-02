# Day 09: Urban / rural

- **Map title:** Riyadh by Day: Not a Heat Island
- **Study area:** Riyadh and a 60 km radius of desert (centre 46.7160E, 24.6389N)
- **Scientific question:** How do summer daytime land-surface temperature and vegetation change with distance from the centre of Riyadh, and is there a surface urban heat island by day?
- **Main dataset:** Landsat 8/9 Collection 2 Level-2: lwir11 surface temperature, red and nir08 surface reflectance (NDVI), QA_PIXEL (Microsoft Planetary Computer)
- **Secondary datasets:** ESA WorldCover 2021 v200 (10 m, dominant class per 120 m cell); Riyadh centre from OpenStreetMap place node
- **Analysis date:** 2026-10-02
- **Observation period:** June-August 2021-2024, daytime overpasses (~07:15 UTC, ~10:15 local)
- **CRS:** UTM zone 38N (EPSG:32638)
- **Spatial resolution:** 30 m Landsat pixels (thermal ~100 m resampled) aggregated to 120 m analysis cells; 1 km distance bins; 5 degree sectors (72 transects)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Land-surface (skin) temperature, not air temperature; one mid-morning overpass in summer, so the result describes that hour and says nothing about night-time heat islands, which are usually stronger; median of the clear scenes of four summers (cells need at least 8); the desert ring is not uniform (sand, rock outcrops, irrigated farms, quarries, the airport area) so 'rural' is a mix, and WorldCover class is the dominant 10 m class per cell; scenes from five Landsat frames (path/row 165/42, 165/43, 165/44, 166/42, 166/43; 172 scenes read) are merged cell by cell, so different cells use different dates; bands are read from the COG overview level nearest 120 m (not averaged from 30 m pixels), and QA flags are sampled by nearest neighbour; bare land inside 10 km is a small sample (about 4,100 cells, 60 km2) and may differ in substrate from the open desert; the centre is the OSM node for the old city, while the built-up area extends mainly north; distance is straight-line from one OSM centre point; transects are not independent.
