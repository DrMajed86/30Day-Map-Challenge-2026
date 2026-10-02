# Day-by-day proposals: Days 01-10

Generated from the planning data of the 2026 scientific edition. Scores run 1-5 on: scientific value, visual potential, data availability, theme compatibility, technical feasibility, originality.

Data marks: **[ok]** = the provider's landing page or API answered HTTP 200 on 2026-10-02 (the exact file is confirmed on the day the map is built); **[?]** = the dataset is known but its URL/format is *not yet verified*; **[key]** = free registration or API key needed.

## Day 01: Points

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Japan earthquakes (M>=4.5, 1990-2025) as depth-coloured points tracing the subducting slabs **(recommended)** | 5 | 5 | 5 | 5 | 5 | 3 | **28** |
| Concept 2: Toronto street trees by species: how exposed is the canopy to a single pest? | 4 | 4 | 5 | 4 | 5 | 3 | **25** |
| Concept 3: Groundwater wells of California's Central Valley by depth to water | 5 | 3 | 3 | 4 | 3 | 3 | **21** |

**Recommendation:** Concept 1. Highest total and a genuine 'process in points' story: depth alone reveals the plate geometry.

| | |
|---|---|
| **Location** | Japan and the Kuril-Izu-Bonin-Ryukyu arcs (approx. 125-150E, 25-47N) |
| **Scientific question** | How does earthquake depth trace the Pacific and Philippine Sea plates as they subduct beneath Japan? |
| **Primary dataset** | USGS ComCat earthquake catalogue via FDSN web service [ok] (GeoJSON/CSV, no registration) |
| **Secondary dataset** | Natural Earth coast/land [ok]; USGS Slab2 slab-depth contours [?] for validation |
| **Intended analysis** | Filter by magnitude and period; depth-sorted plotting; optional 2-D kernel density of hypocentres; depth-versus-longitude strip as a companion cross-section |
| **Cartographic style** | Night background; depth gradient shallow-warm to deep-violet; point area scaled by magnitude; additive transparency; slim cross-section strip under the map |
| **Why it should look strong** | Tens of thousands of glowing points resolve into two clean dipping sheets, a literal x-ray of a plate boundary. |
| **Projection** | Lambert Conformal Conic fitted to Japan |
| **Difficulty / data-access difficulty** | Easy / Easy |

## Day 02: Lines

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Atlantic hurricane tracks 1980-2024 coloured by intensity, threatening Gulf and Florida coasts **(recommended)** | 5 | 5 | 5 | 5 | 5 | 3 | **28** |
| Concept 2: Amazon stream network by Strahler order (rivers as lines of drainage hierarchy) | 4 | 5 | 5 | 5 | 4 | 3 | **26** |
| Concept 3: Active faults of California (GEM Global Active Faults) by slip rate | 5 | 3 | 4 | 5 | 4 | 3 | **24** |

**Recommendation:** Concept 1. Lines here are a process (storm motion) not a feature; Amazon rivers are reserved for Day 24.

| | |
|---|---|
| **Location** | Atlantic basin, zoomed to the Gulf of Mexico and US south-east (approx. 100-60W, 8-45N) |
| **Scientific question** | Where along their tracks do Atlantic tropical cyclones reach major-hurricane strength (Category 3+), and which coasts lie under those segments? |
| **Primary dataset** | IBTrACS v04r01 North Atlantic CSV (NOAA NCEI) [ok] |
| **Secondary dataset** | Natural Earth land and coast [ok]; Houston/Miami markers for orientation |
| **Intended analysis** | Split each track into 6-hourly segments; classify by sustained wind (Saffir-Simpson); density of Cat 3+ segments on a coarse grid; share of tracks making US landfall |
| **Cartographic style** | Dark ocean; each segment a glowing line coloured by wind speed (cool blue tropical storm to hot white Cat 5); land as a quiet charcoal silhouette |
| **Why it should look strong** | Four decades of tracks overprint into a fan of light whose brightest knot sits over the warm Caribbean and Gulf. |
| **Projection** | Lambert Azimuthal Equal Area centred on the Gulf |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 03: Polygons

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Geological units of the Arabian Peninsula: Precambrian Shield, sedimentary platform, Cenozoic lava fields (harrats) **(recommended)** | 5 | 5 | 3 | 5 | 3 | 4 | **25** |
| Concept 2: Great Lakes basin: HydroBASINS sub-watersheds nested by level | 4 | 4 | 5 | 5 | 5 | 3 | **26** |
| Concept 3: Protected-area polygons of the Red Sea coast (WDPA) against coastal development | 4 | 3 | 4 | 5 | 4 | 3 | **23** |

**Recommendation:** Concept 1. Lower data score (format risk) but by far the strongest scientific story; Macrostrat is the fallback. It is not the top total (25 vs 26); chosen deliberately.

| | |
|---|---|
| **Location** | Arabian Peninsula (approx. 34-60E, 12-33N) |
| **Scientific question** | How does the exposed Precambrian Arabian Shield relate to the sedimentary cover, the Cenozoic harrat lava fields and the Red Sea rift margin? |
| **Primary dataset** | USGS Open-File Report 97-470B, Geologic map of the Arabian Peninsula [ok - landing page]; fallback Macrostrat API [ok] |
| **Secondary dataset** | Existing SRTM 30 arc-second hillshade (already in data/raw/saudi/extra) |
| **Intended analysis** | Dissolve units by age/lithology class; area statistics per class; hillshade underlay; (optional) distance of harrats to the rift axis |
| **Cartographic style** | Classic geological-survey palette (ICS-like age colours), hairline unit boundaries, soft hillshade, legend as a stratigraphic column |
| **Why it should look strong** | A real geological map treated as a poster: the dark shield arc and the pale sedimentary dip-slope read like a landscape on their own. |
| **Projection** | Lambert Conformal Conic (Arabia) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 04: Clusters

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Statistically significant surface-heat hot and cold spots (Getis-Ord Gi*) across Toronto-Hamilton **(recommended)** | 5 | 4 | 4 | 5 | 3 | 4 | **25** |
| Concept 2: Amazon fire-detection clusters (HDBSCAN) in the arc of deforestation | 4 | 4 | 3 | 5 | 4 | 3 | **23** |
| Concept 3: Global landslide-catalogue clusters in the Himalaya (NASA Global Landslide Catalog) | 4 | 3 | 4 | 5 | 4 | 3 | **23** |

**Recommendation:** Concept 1. Real inferential clustering with a cartographic payoff; Landsat access without registration via STAC.

| | |
|---|---|
| **Location** | Greater Toronto and Hamilton, Lake Ontario shoreline (approx. 80.2-79.0W, 43.4-43.9N) |
| **Scientific question** | Where do statistically significant land-surface-temperature hot spots occur across Toronto-Hamilton, and what land cover do they sit on? |
| **Primary dataset** | Landsat 8/9 Collection 2 Level-2 surface temperature, summer scenes, via Microsoft Planetary Computer STAC [ok] |
| **Secondary dataset** | ESA WorldCover 10 m [?] for land-cover attribution; OSM lake shoreline [ok] |
| **Intended analysis** | Median of cloud-free summer scenes; resample to ~120 m cells; Getis-Ord Gi* with queen-contiguity weights and FDR correction; hot-spot share by land-cover class |
| **Cartographic style** | Muted desaturated base for non-significant cells; significant hot spots in glowing red-orange, cold spots cool blue; lake as flat dark water |
| **Why it should look strong** | The significant hot spots snap into the industrial strips and airport (Pearson), leaving the ravine system as a cool blue ribbon. |
| **Projection** | UTM zone 17N (EPSG:32617) |
| **Difficulty / data-access difficulty** | Advanced / Moderate |

## Day 05: Sight

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Grand Canyon cumulative viewshed: how much of the canyon is seen from rim viewpoints, and what is never seen **(recommended)** | 4 | 5 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Intervisibility of Nabataean tombs at Hegra (Al-Ula) | 4 | 4 | 3 | 5 | 4 | 4 | **24** |
| Concept 3: Geographic reach of lighthouses along the Norwegian coast | 3 | 4 | 4 | 5 | 4 | 3 | **23** |

**Recommendation:** Concept 1. Cumulative viewshed gives a continuous measurable surface and an unusual 'never seen' product.

| | |
|---|---|
| **Location** | Grand Canyon National Park, Arizona (approx. 112.4-111.7W, 35.9-36.4N) |
| **Scientific question** | What fraction of the canyon interior is visible from the accessible rim viewpoints, and where are the unseen areas? |
| **Primary dataset** | USGS 3DEP 10 m DEM (AWS / elevatr) [?] |
| **Secondary dataset** | OSM tourism=viewpoint and trails [ok]; NPS boundary [?] |
| **Intended analysis** | Viewshed (observer 1.7 m, radius 25 km) for each viewpoint; sum to a visibility-count surface; mask never-seen cells; area share by visibility class |
| **Cartographic style** | Monochrome shaded relief; visibility count as warm light; unseen terrain left dark; viewpoints as small ticks |
| **Why it should look strong** | The count surface looks like light spilling into the gorge, with the unseen side canyons staying black. |
| **Projection** | UTM zone 12N (EPSG:32612) |
| **Difficulty / data-access difficulty** | Advanced / Moderate |

## Day 06: Vintage

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Red Sea bathymetry drawn as a nineteenth-century oceanographic chart (fathoms, soundings, hachured isobaths) **(recommended)** | 4 | 5 | 5 | 5 | 4 | 4 | **27** |
| Concept 2: Humboldt-style altitudinal vegetation zones of the Alps | 4 | 5 | 3 | 5 | 3 | 4 | **24** |
| Concept 3: Koppen-Geiger climate classes as an early climatological atlas plate | 4 | 4 | 4 | 4 | 4 | 3 | **23** |

**Recommendation:** Concept 1. A young ocean's axial trough is the right subject for a survey chart; modern data stay in plain view in the footer.

| | |
|---|---|
| **Location** | Red Sea and Gulf of Aden margins (approx. 32-45E, 12-30N) |
| **Scientific question** | How does the Red Sea's bathymetry record the opening of a young ocean, with a deep axial trough flanked by shelves? |
| **Primary dataset** | GEBCO 2024 Grid [ok]; fallback NOAA ETOPO 2022 [?] |
| **Secondary dataset** | Natural Earth coast [ok]; plate-boundary line (Bird 2003) [?] |
| **Intended analysis** | Contours at fathom intervals (1 fm = 1.8288 m); regular 'soundings' sampled from the grid; axial-trough profile inset |
| **Cartographic style** | Parchment ground, copper-plate hatching along contours, serif typography, hand-lettered feature names, compass rose; footer states the data are modern |
| **Why it should look strong** | A Victorian survey sheet whose numbers are modern and exact. |
| **Projection** | Mercator, as period charts used (explicitly justified) |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 07: 10 minute map

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Nile and its basin from Natural Earth only: how tightly cities hug the river through the desert **(recommended)** | 3 | 4 | 5 | 5 | 5 | 3 | **25** |
| Concept 2: Holocene volcanoes of the world (Smithsonian GVP) | 4 | 4 | 3 | 5 | 4 | 3 | **23** |
| Concept 3: Antarctic research stations by country (COMNAP list) | 3 | 3 | 3 | 5 | 4 | 3 | **21** |

**Recommendation:** Concept 1. Everything needed is one download, so a true 10-minute build is realistic.

| | |
|---|---|
| **Location** | Nile basin (approx. 20-40E, 0-33N) |
| **Scientific question** | What share of the populated places in Egypt and Sudan lie within a few kilometres of the Nile? |
| **Primary dataset** | Natural Earth 10m rivers + lake centrelines, lakes, populated places [ok] |
| **Secondary dataset** | none |
| **Intended analysis** | Distance from each populated place to the nearest Nile line; share within 10 km |
| **Cartographic style** | Minimal: one blue line weighted by river rank, city dots scaled by population, vast empty paper for the desert |
| **Why it should look strong** | A single thread of blue with a bead-string of cities, the emptiness around it as the message. |
| **Projection** | Lambert Azimuthal Equal Area centred on 30E,15N |
| **Difficulty / data-access difficulty** | Easy / Easy |

## Day 08: Utopia

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Solar utopia: the area of best Saudi desert needed to meet national electricity demand from PV (modelled scenario) **(recommended)** | 4 | 5 | 5 | 5 | 4 | 4 | **27** |
| Concept 2: Toronto as a 15-minute city: where the walkable-amenity ideal is already met | 4 | 4 | 4 | 4 | 4 | 3 | **23** |
| Concept 3: Phoenix urban-cooling scenario with added canopy | 4 | 3 | 3 | 4 | 3 | 4 | **21** |

**Recommendation:** Concept 1. Clearly modelled, clearly hypothetical, and anchored in a measured raster.

| | |
|---|---|
| **Location** | Saudi Arabia (national) |
| **Scientific question** | How small a footprint of the highest-yield, flat, unbuilt Saudi land could supply the Kingdom's annual electricity demand if it were covered with solar PV? |
| **Primary dataset** | Global Solar Atlas PVOUT GeoTIFF (World Bank/Solargis) [ok] |
| **Secondary dataset** | Existing SRTM DEM (slope mask) and WorldPop built-up mask in data/raw; national demand figure from Ember/IEA [?] - cited, not assumed |
| **Intended analysis** | Slope < 5 degrees and unbuilt mask; rank cells by PVOUT; area needed = demand / (yield x packing assumptions); place equal squares at the best contiguous sites |
| **Cartographic style** | Warm gold yield raster fading to paper; a few crisp white-teal squares labelled SCENARIO; assumptions listed in a small legend box |
| **Why it should look strong** | A whole desert in gold with one tiny teal square that could run the country. |
| **Projection** | Lambert Conformal Conic (Saudi) |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 09: Urban-rural

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Riyadh urban-to-desert transects: does an arid city have an urban cool island? (LST + NDVI) **(recommended)** | 5 | 4 | 4 | 5 | 3 | 5 | **26** |
| Concept 2: Toronto-Hamilton population-density transect (Statistics Canada dissemination areas) | 4 | 4 | 4 | 5 | 4 | 3 | **24** |
| Concept 3: Cairo's expansion into the desert, 1975-2020 (GHSL built-up epochs) | 4 | 4 | 5 | 5 | 4 | 3 | **25** |

**Recommendation:** Concept 1. Counter-intuitive science: arid cities can be cooler than bare surroundings by day; the map tests it.

| | |
|---|---|
| **Location** | Riyadh and a 60 km radius of desert (approx. 46.0-47.5E, 24.2-25.2N) |
| **Scientific question** | Is Riyadh's daytime land surface cooler or hotter than its desert surroundings, and how do temperature and vegetation change with distance from the centre? |
| **Primary dataset** | Landsat 8/9 Level-2 surface temperature + surface reflectance (NDVI), Planetary Computer STAC [ok] |
| **Secondary dataset** | GHSL built-up surface [ok - landing]; OSM centre point |
| **Intended analysis** | Summer median LST and NDVI; 72 radial transects from the centre binned every 1 km; mean +/- spread per bin; urban-rural difference |
| **Cartographic style** | Radial 'sunburst' map: rays shaded by LST around the centre with a ring profile; vegetation as a thin outer ring; quiet paper ground |
| **Why it should look strong** | A circular thermal dial in which green oases of the city sit visibly inside the desert's heat. |
| **Projection** | UTM zone 38N (EPSG:32638) |
| **Difficulty / data-access difficulty** | Advanced / Moderate |

## Day 10: Prompting only

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Mediterranean summer sea-surface warming trend 1982-2024, designed through a documented prompt trail **(recommended)** | 4 | 4 | 4 | 5 | 5 | 4 | **26** |
| Concept 2: One dataset, three prompts: how the wording of a prompt changes the encoding of the same Gulf of Mexico data | 3 | 4 | 5 | 5 | 5 | 5 | **27** |
| Concept 3: AI-proposed hypothesis tested against rainfall data (prediction versus observation) | 4 | 3 | 4 | 4 | 4 | 4 | **23** |

**Recommendation:** Concept 1. Concept 2 scores higher on originality but reveals no new science; Concept 1 keeps AI in the process without letting it generate data, and the provenance panel is the creative element. It is not the top total (26 vs 27); chosen deliberately.

| | |
|---|---|
| **Location** | Mediterranean Sea (approx. 6W-37E, 30-46N) |
| **Scientific question** | How fast has the Mediterranean's summer sea surface warmed since 1982, and where is it warming fastest? |
| **Primary dataset** | NOAA OISST v2.1 daily SST (NOAA PSL / ERDDAP) [?] |
| **Secondary dataset** | Natural Earth coast [ok] |
| **Intended analysis** | July-September mean per year; per-pixel linear trend (Theil-Sen if time allows); trend significance mask |
| **Cartographic style** | Trend field in a warming ramp; a 'prompt trail' margin lists each prompt, what the AI proposed, and what the human changed |
| **Why it should look strong** | A warm-toned sea beside a typeset prompt log makes the process itself the poster. |
| **Projection** | Lambert Conformal Conic fitted to the Mediterranean |
| **Difficulty / data-access difficulty** | Moderate / Moderate |
