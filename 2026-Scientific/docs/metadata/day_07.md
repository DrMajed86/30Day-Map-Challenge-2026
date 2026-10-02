# Day 07: 10 minute map

- **Map title:** A Thread of Blue, a String of Cities
- **Study area:** Nile basin (22-42E, 3S-33N)
- **Scientific question:** What share of the populated places in Egypt and Sudan lie within a few kilometres of the Nile?
- **Main dataset:** Natural Earth 1:10m rivers and lake centerlines, populated places
- **Secondary datasets:** Natural Earth lakes, countries
- **Analysis date:** 2026-10-02
- **Observation period:** Natural Earth version as downloaded 2026-10-02
- **CRS:** Lambert Azimuthal Equal Area (31E, 15N)
- **Spatial resolution:** 1:10,000,000
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** sf, dplyr, ggplot2, patchwork, ggrepel, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Natural Earth populated places are a rank-selected list, not a census; population is the largest available estimate; distances are straight-line to the generalised 1:10M river line; small n (72 places); the Nile system is defined by Natural Earth names (Nile, White Nile, Blue Nile, Atbara).
