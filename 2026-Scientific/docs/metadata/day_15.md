# Day 15: Inside out

- **Map title:** The Mountain Under the Mountain
- **Study area:** Ganges plain to the Kunlun along 86E (24.5-36.5N); map window 72-96E, 20-40N
- **Scientific question:** How deep is the crust beneath the Himalaya and the Tibetan Plateau compared with the Indian shield, and how well does topography match the Airy-isostatic expectation?
- **Main dataset:** CRUST1.0 (Laske, Masters, Ma and Pasyanos 2013): boundaries and densities of nine layers on a 1 x 1 degree grid
- **Secondary datasets:** AWS Terrain Tiles z7 for relief and the high-resolution surface; Natural Earth populated places
- **Analysis date:** 2026-10-03
- **Observation period:** Static models (CRUST1.0 released 2013)
- **CRS:** Albers equal-area (24N, 36N; 84E, 30N) for the maps; distance along 86E for the section
- **Spatial resolution:** CRUST1.0 1 degree (about 100 km); relief 1.5 km
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, elevatr, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** CRUST1.0 is a 1-degree model assembled from seismic refraction, receiver-function and surface-wave data, with large uncertainty (several km on the Moho) where data are sparse, and it smooths the range, so the section's crustal boundaries are interpolated and much smoother than the real Himalayan structure; the section uses CRUST1's own surface and shows the high-resolution surface line on top. Agreement with isostasy is not independent proof, because I did not check which CRUST1 cells are directly constrained by seismic data. Airy isostasy is a simple local-compensation model; real Tibet is partly supported by the strength of the lithosphere and by dynamic and flexural effects, and the Indian plate under-thrusts the Himalaya, so a residual is expected and not an error. The reference crust T0 is calibrated on the plains of this window, which assumes they are in Airy balance; densities are CRUST1's own thickness-weighted values. One meridian (86E) crosses the arc obliquely; it is a single profile. No plate-boundary layer was used (no verified dataset).
