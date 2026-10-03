# Day 20: Hexagons

- **Map title:** A Honeycomb of Embers
- **Study area:** California
- **Scientific question:** Where has fire recurred most often, and how much of each hexagon has burned, since 1950?
- **Main dataset:** CAL FIRE FRAP California historic fire perimeters (public ArcGIS feature service, geometry simplified by the server to about 150 m), 1950-2025
- **Secondary datasets:** Natural Earth 1:10m state outline and populated places; H3 hexagon grid via h3jsr
- **Analysis date:** 2026-10-03
- **Observation period:** 1950 to 2025 (the service's latest records)
- **CRS:** NAD83 / California Albers (EPSG:3310)
- **Spatial resolution:** H3 resolution 5 hexagons (242-292 km2, mean 270 km2 here; the nominal global mean is 253 km2); overlap counts on a 500 m grid
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, terra, dplyr, ggplot2, patchwork, ggrepel, h3jsr, httr, jsonlite, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** The FRAP record is patchy before about 1980 and keeps larger fires only (median perimeter 1.7 km2 in the 1950s, 0.1 km2 in the 2020s), so decades and early recurrence are not like for like; the 2020s cover six years. 'Burned' means inside a mapped perimeter, which includes unburned islands, and perimeter accuracy and generalisation vary (the server simplified geometry to about 150 m). Wildfire records only: 282 prescribed or resource-benefit (OBJECTIVE 2) records, 4 whole-complex records with components present and exact duplicates were dropped, which is my cleaning rule. Perimeters of the same fire mapped by different agencies could still add to a count; the two top hexagons were checked and were separate fires (Dolan, Gorda-Rat, Gallery, Marble-Cone and Kirk near Big Sur; Park, Gun II, Barkley and Campbell near Chico). Hexagons are H3 cells on a sphere projected to California Albers, so their areas differ by up to about 20% and the 253 km2 nominal size does not hold; hexagons less than half inside California were dropped and fractions use the California part only. California is the Natural Earth outline (409,742 km2, land and inland water). Recurrence is the mean overlap count over burned cells at 500 m, so it is undefined for unburned hexagons. 'Near X' is the nearest Natural Earth populated place, not a place-name for the fire area.
