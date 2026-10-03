# Day 30: Pen & paper

- **Map title:** Hamilton: the escarpment drawn by hand
- **Study area:** Hamilton, Ontario, 80.1-79.7 W, 43.15-43.35 N (about 32 x 22 km)
- **Scientific question:** How does the Niagara Escarpment divide Hamilton into an upper plateau and a lower plain, and where do its waterfalls cluster?
- **Main dataset:** Copernicus DEM GLO-30 (ESA / Airbus), two 1 degree tiles streamed with GDAL, bilinear to 30 m in UTM 17N
- **Secondary datasets:** OpenStreetMap (ODbL): waterfalls (waterway=waterfall), streams, rivers, canals, place names, via an Overpass mirror
- **Analysis date:** 2026-10-03
- **Observation period:** DEM: Copernicus GLO-30 product; OSM: retrieved on the analysis date
- **CRS:** UTM zone 17N (EPSG:32617)
- **Spatial resolution:** 30 m DEM; contours every 20 m from a 150 m smoothing
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** terra, sf, data.table, jsonlite, ggplot2, ggrepel, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** All linework is deliberately wobbled (10-20 m), so it is a sketch, not a survey; the escarpment face is defined by my thresholds (slope >= 12 deg, relief >= 40 m within 500 m) and includes ravine sides and some man-made cuts; OSM waterfalls are volunteer-mapped, include small cascades, and the heights are volunteer-entered; the DEM is a surface model (trees, buildings) at 30 m and flattens water to 73.5 m; the section is one straight line and is exaggerated 10 times; no geology is drawn, so the plateau and plain are defined by elevation only
