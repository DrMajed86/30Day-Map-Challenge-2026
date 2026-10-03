# Day 26: Water

- **Map title:** Where the Aral Sea Went
- **Study area:** Aral Sea basin, 435 x 460 km window (about 57-63 E, 43-47.1 N)
- **Scientific question:** How much of the former Aral Sea bed has switched from permanent water to land since 1984?
- **Main dataset:** JRC Global Surface Water v1.4 transitions (Pekel et al. 2016), 30 m, 1984-1999 versus 2000-2021
- **Secondary datasets:** Copernicus DEM GLO-30 (the 1960 shoreline as the 53.4 m contour and bed depths); Natural Earth populated places and lakes (names only)
- **Analysis date:** 2026-10-03
- **Observation period:** 1984-2021 (two epochs: 1984-1999, 2000-2021); 1960 shoreline from published level
- **CRS:** +proj=aea +lat_0=44 +lon_0=60 +lat_1=41 +lat_2=47 +datum=WGS84 +units=m +no_defs
- **Spatial resolution:** 30 m source, mode- and mean-resampled to 100 m (analysis) and 200 m (drawing)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, ggplot2, ggrepel, patchwork, ragg; GDAL command line
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** GSW's record begins in 1984 and compares two epochs, so it cannot show when water was lost within an epoch, and the part of the sea that had dried before 1984 (about 27% of the 1960 area here) cannot be dated. The 1960 shoreline is the connected area at or below 53.4 m in the Copernicus DEM (EGM2008 heights), a different vertical datum from the Soviet survey: it gives 67,753 km2 against a published 68,000 km2, and 61,593 to 72,414 km2 for a datum shift of 1.5 m, which changes the dry-before-1984 share between 23% and 31% of the sea but leaves the loss of permanent water at about 83%. The 1960 level (53.4 m) and area (68,000 km2) come from a secondary paper (Applied Water Science 2012), not from a primary survey I could check. Bed depths use the DEM on land that is dry today; dust, salt crusts and dunes alter the bed surface, and the DEM is a surface model acquired 2011-2015. Cells still under water are excluded from the depth chart because the DEM then gives the water surface, not the bed. Classes 9 and 10 (ephemeral) are grouped with dry land. The window also holds other water (Amu Darya delta lakes, Syr Darya wetlands) that is outside the 1960 shoreline and not counted.
