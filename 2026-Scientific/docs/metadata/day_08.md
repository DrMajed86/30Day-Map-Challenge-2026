# Day 08: Utopia

- **Map title:** Five Squares for the Kingdom
- **Study area:** Saudi Arabia (national)
- **Scientific question:** How small a footprint of the highest-yield, flat, unbuilt Saudi land could supply the Kingdom's annual electricity demand if it were covered with solar PV?
- **Main dataset:** Global Solar Atlas v2 PVOUT, long-term average daily total, kWh/kWp (Solargis for the World Bank, CC BY 4.0; 1999-2018)
- **Secondary datasets:** Ember Yearly Electricity Data (Saudi demand 2024 = 454.59 TWh); AWS Terrain Tiles z9 (slope); WorldPop 2025 100 m (population mask); GADM 4.1; Natural Earth 10m; land per MWdc from Bolinger & Bolinger 2022 (doi:10.1109/JPHOTOV.2021.3136805)
- **Analysis date:** 2026-10-02
- **Observation period:** PVOUT 1999-2018 average; demand 2024
- **CRS:** Lambert azimuthal equal-area, centred 45E 24N (analysis and map)
- **Spatial resolution:** 1 km analysis grid (PVOUT 30 arc-second; slope from ~300 m terrain)
- **Software:** R version 4.6.1 (2026-06-24)
- **Main packages:** terra, sf, dplyr, ggplot2, patchwork, ggrepel, elevatr, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** A modelled energy-equivalence scenario, not a plan. Annual energy only: no storage, night-time supply, curtailment, transmission or grid stability. PVOUT is Solargis' modelled output for a fixed optimum-tilt array, 1 km grid. Eligible land = slope under 5 degrees (from ~300 m terrain tiles), not settled (WorldPop above 10 people per 1.1 km² block plus a 1 km ring); protected areas, military zones, land tenure, sand dunes, flood channels, mining and existing infrastructure are NOT excluded because no verified dataset was used. Land per MW is a US median (2019 projects) applied to Saudi desert. Harrat lava fields in the north-west, where the best sites fall, are rough ground that a 300 m slope mask cannot see. The settled threshold is the author's choice (see sensitivity in the notes). Squares are placed greedily (best site first, at least 200 km apart, at least 90% eligible ground).
