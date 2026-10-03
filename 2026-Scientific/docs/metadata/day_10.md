# Day 10: Prompting only

- **Map title:** A Warming Mediterranean, Documented
- **Study area:** Mediterranean Sea (6W-37E, 30-46N; Black Sea, Atlantic and Bay of Biscay cells removed by an approximate rule)
- **Scientific question:** How fast has the Mediterranean's summer (July-September) sea surface warmed since 1982, and where is it warming fastest?
- **Main dataset:** NOAA Optimum Interpolation SST v2.1, daily 0.25 degree (NOAA PSL THREDDS); Huang et al. 2021, doi:10.1175/JCLI-D-20-0166.1
- **Secondary datasets:** Natural Earth 1:10m countries (land)
- **Analysis date:** 2026-10-04
- **Observation period:** July-September, 1982-2025 (44 summers)
- **CRS:** Lambert conformal conic, standard parallels 33N and 43N, centred 38N 15E
- **Spatial resolution:** 0.25 degree (about 25 km)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, ragg, parallel
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** OISST blends satellite and in-situ data with interpolation, 0.25 degrees, so coasts, straits and the smallest basins are coarse. Summer mean of daily values (cells need at least 80 of 92 days). The 44-point annual series is serially correlated and the Mann-Kendall test assumes no autocorrelation, so significance is optimistic; Theil-Sen slopes are robust but not corrected for changes in OISST's input sensors over the record. 2026 is excluded because its data are preliminary. The Black Sea, Atlantic and Bay of Biscay cells are removed with a longitude/latitude rule, not a polygon, and the regional bars use approximate boxes. The prompt trail records this session's decisions as they happened; the AI did not generate data.
