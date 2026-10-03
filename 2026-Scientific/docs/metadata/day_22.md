# Day 22: Projections

- **Map title:** How Big Is Greenland, Really?
- **Study area:** Global (four projections of the whole sphere)
- **Scientific question:** How much do area and shape distort under Mercator, Robinson, Equal Earth and Lambert azimuthal equal-area, and where?
- **Main dataset:** Natural Earth 1:110m admin-0 countries (public domain), naciscdn.org
- **Secondary datasets:** Computed Tissot circles (60 geodesic circles of 6 degrees radius) and numerical Jacobians; no external data
- **Analysis date:** 2026-10-03
- **Observation period:** not applicable
- **CRS:** Mercator: +proj=merc +lon_0=0 +R=6371008.800000 +units=m +no_defs; Robinson: +proj=robin +lon_0=0 +R=6371008.800000 +units=m +no_defs; Equal Earth: +proj=eqearth +lon_0=0 +R=6371008.800000 +units=m +no_defs; Lambert azimuthal: +proj=laea +lat_0=10.000000 +lon_0=20.000000 +R=6371008.800000 +units=m +no_defs
- **Spatial resolution:** 0.5-degree lattice for distortion statistics; 760-pixel-wide surface rasters; 1:110m polygons densified to 1 degree
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** sf, ggplot2, patchwork, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Everything is computed on a sphere of radius 6,371.0088 km, not the WGS84 ellipsoid (differences are well under 1% in area). Natural Earth 1:110m is a coarse generalisation, so country areas differ from published figures by a few percent; Greenland, Africa and Antarctica areas come from those polygons. Antarctica under Mercator is only the part north of 85 S, so its drawn size is set by that cut (Mercator has no finite pole). Each projection is at the standard scale PROJ gives on a sphere, so area scale is relative to that scale (Robinson's scale is not 1 anywhere in particular); the spread measure is scale-free, the colour surface is not. Lambert azimuthal distortion depends on its centre (here 20 E, 10 N); a different centre moves the badly stretched rim. Panels are fitted to their boxes, so panel sizes do not compare. The 6-degree circles are finite, not infinitesimal, so their measured areas differ slightly from the local scale where it changes quickly across a circle.
