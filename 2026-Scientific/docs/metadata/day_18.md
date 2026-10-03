# Day 18: NULL

- **Map title:** The Air Nobody Measures
- **Study area:** Global, 60S-70N
- **Scientific question:** Which regions combine PM2.5 above the WHO guideline, many residents and no PM2.5 monitor in the OpenAQ archive within 50 km?
- **Main dataset:** OpenAQ public S3 archive (openaq-data-archive): 25264 locations measuring PM2.5 with at least one daily file in 2023 (list built by scripts/day_18_openaq_crawl.py)
- **Secondary datasets:** ACAG V6.GL.02.04 annual surface PM2.5 2023 (0.1 degree; downloaded via the in-app browser from Box with the user's permission); WorldPop R2025A 1 km constrained population 2023; Natural Earth 1:50m countries and land
- **Analysis date:** 2026-10-03
- **Observation period:** Calendar year 2023
- **CRS:** Equal Earth (+proj=eqearth) for display; analysis on the 0.1 degree lon/lat grid
- **Spatial resolution:** 0.1 degree (about 11 km) analysis cells; 12 km display grid with a diagonal hatch
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, ggrepel, ragg; Python 3 standard library for the S3 crawl
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Absence from OpenAQ is not absence of instruments: national networks not shared with OpenAQ look unmonitored (the archive lists only 5 stations within 60 km of Seoul, 3 of Shanghai, 9 of Delhi), so this maps open data coverage, not all monitoring. The OpenAQ archive is partial for many networks (a location counts here if it has at least one daily PM2.5 file in the year; with 30, 90 and 180 minimum days the unmonitored share of residents above 5 ug/m3 is 75, 77 and 80% instead of 68%). Reference-grade and low-cost sensors are not separated, and the US count (16,927 locations) is probably inflated by low-cost sensors. The station file for each location is one mid-year daily file, so a PM2.5 sensor that is absent that day is missed. ACAG PM2.5 is modelled (satellite AOD, chemical transport model, CNN calibrated to ground monitors, some of which are the same stations), is smooth at 0.1 degree and less certain where there are no monitors. WorldPop is modelled and constrained to national totals. 99.8% of residents are above the 5 ug/m3 guideline, so the guideline tier barely discriminates; the 35 ug/m3 tier does. Distances are between 0.1 degree cells (about 11 km resolution), geodesic. Coverage stops at 60S and 70N.
