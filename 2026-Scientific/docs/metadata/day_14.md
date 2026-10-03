# Day 14: Borgesian map

- **Map title:** Manhattan, Building by Building
- **Study area:** Manhattan, New York City (all footprints with a Manhattan BIN, including Governors and Roosevelt Islands)
- **Scientific question:** How does the built fabric of Manhattan record growth by decade, and how much more orderly is the 1811 street grid north of 14th Street than the older city below it?
- **Main dataset:** NYC Open Data, Building Footprints (5zhs-2jue): footprints with feature code 2100 (Building), construction_year, height_roof
- **Secondary datasets:** None. Grid angle estimated from the footprints' own edges; 14th Street located by the Union Square point (-73.9910, 40.7359).
- **Analysis date:** 2026-10-03
- **Observation period:** Footprints as published in 2026 (dataset updated 2026-09); completion years from 1710s to 2026
- **CRS:** WGS84 / UTM zone 18N (EPSG:32618)
- **Spatial resolution:** Vector, photogrammetric footprints (stated +/- 2 ft for photogrammetric features)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, dplyr, tidyr, ggplot2, patchwork, jsonlite, ragg
- **Output dimensions:** 16 x 33 in @ 300 dpi (poster); 8 x 10 in @ 300 dpi (detail)
- **Limitations:** Construction year is the City's recorded completion year of the current building, not the date of the site's first use; for older buildings many years are rounded (clear spikes at 1900, 1910 and 1920), so only decades are shown. About 1.6% of buildings have no year and are grey. Only feature code Building is drawn (garages, sheds, canopies, skybridges and placeholders are dropped, about 570 features). Buildings are footprints, not parcels or blocks; a building rebuilt on an older site shows only its present decade. 14th Street is taken as the south edge of the 1811 grid (the grid plan also covers some area south of it and the street pattern changes elsewhere); the grid angle is estimated from the data, and edge alignment is a simple measure that ignores curved or diagonal streets such as Broadway. Printed scale is nominal.
