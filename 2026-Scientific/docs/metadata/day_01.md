# Day 01: Points

- **Map title:** Japan's Hidden Plates, Drawn in Depth
- **Study area:** Japan and surrounding trenches (125-149E, 26-47N)
- **Scientific question:** How does earthquake depth trace the Pacific and Philippine Sea plates as they subduct beneath Japan?
- **Main dataset:** USGS ComCat earthquake catalogue (FDSN event service), M>=4.5
- **Secondary datasets:** Natural Earth 1:110m/50m countries (coastline)
- **Analysis date:** 2026-10-02
- **Observation period:** 1990-01-01 to 2025-12-31
- **CRS:** Lambert Conformal Conic (lat_1=30, lat_2=42, lat_0=36, lon_0=137, WGS84)
- **Spatial resolution:** Point catalogue; depth uncertainty several km
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, dplyr, ggplot2, patchwork, rnaturalearth, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Mixed contributing networks; shallow events concentrated by the 2011 Tohoku aftershock sequence; depths of shallow events are poorly constrained; M>=4.5 completeness varies slightly through time; no slab model is fitted.
