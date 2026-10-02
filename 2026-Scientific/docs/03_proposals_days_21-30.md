# Day-by-day proposals: Days 21-30

Generated from the planning data of the 2026 scientific edition. Scores run 1-5 on: scientific value, visual potential, data availability, theme compatibility, technical feasibility, originality.

Data marks: **[ok]** = the provider's landing page or API answered HTTP 200 on 2026-10-02 (the exact file is confirmed on the day the map is built); **[?]** = the dataset is known but its URL/format is *not yet verified*; **[key]** = free registration or API key needed.

## Day 21: OpenStreetMap

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Street-orientation compass of 12 cities (bearing histograms and entropy) **(recommended)** | 4 | 5 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Hamilton hospital accessibility by road network travel time | 4 | 3 | 4 | 4 | 3 | 3 | **21** |
| Concept 3: Building morphology of Riyadh versus Toronto from OSM footprints | 4 | 4 | 4 | 4 | 4 | 3 | **23** |

**Recommendation:** Concept 1. OSM's whole street graph is the analysis; strongest comparative visual.

| | |
|---|---|
| **Location** | 12 cities: Manhattan, Chicago, Toronto, Hamilton, Riyadh, Jeddah, Cairo, Rome, Barcelona, Brasilia, Tokyo, Venice |
| **Scientific question** | How strongly is each city's street network aligned to a few bearings, measured as orientation entropy? |
| **Primary dataset** | OSM street networks via osmdata/Overpass [ok] |
| **Secondary dataset** | none |
| **Intended analysis** | Segment bearings folded to 0-180 degrees; length-weighted 10-degree bins; Shannon entropy per city; ordered small multiples |
| **Cartographic style** | Polar bar plots (rose) in a grid ordered by entropy, each with a tiny street map at the centre in the same ink |
| **Why it should look strong** | A family of compasses: Manhattan and Chicago stand like two bold crosses, Venice and Rome dissolve into circles. |
| **Projection** | local UTM per city for bearings |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 22: Projections

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Tissot indicatrices and area-scale distortion under four projections, with Greenland, Africa and Antarctica overlays **(recommended)** | 5 | 5 | 5 | 5 | 5 | 3 | **28** |
| Concept 2: Antarctica's apparent size under Mercator versus polar stereographic versus equal-area | 4 | 4 | 5 | 5 | 5 | 3 | **26** |
| Concept 3: Great-circle versus rhumb routes between Riyadh, Toronto, Tokyo and Santiago | 4 | 4 | 5 | 5 | 4 | 4 | **26** |

**Recommendation:** Concept 1. Makes distortion quantitatively visible, which is the whole point of the theme.

| | |
|---|---|
| **Location** | Global |
| **Scientific question** | How much do area and shape distort under Mercator, Robinson, Equal Earth and Lambert Azimuthal, and where? |
| **Primary dataset** | Natural Earth 1:110m land [ok] |
| **Secondary dataset** | Computed Tissot circles (no external data) |
| **Intended analysis** | Draw 10-degree geodesic circles, project them, measure their area ratio and ellipse eccentricity; map the area-scale factor as a surface |
| **Cartographic style** | Four-up small multiples, same circles in each, shading by area scale; identical land silhouettes in muted ink |
| **Why it should look strong** | The same circles become lens-shaped giants or ellipses depending only on the projection. |
| **Projection** | Mercator, Robinson, Equal Earth, LAEA (the subject) |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 23: Taste

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Where Arabica coffee grows: climate suitability today and under a mid-century scenario **(recommended)** | 5 | 4 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Date-palm climatic suitability on the Arabian Peninsula | 4 | 3 | 5 | 5 | 5 | 3 | **25** |
| Concept 3: Wine terroir of Niagara and southern Ontario | 4 | 4 | 3 | 5 | 4 | 3 | **23** |

**Recommendation:** Concept 1. Taste via the environment that makes it; scenario is modelled and clearly labelled.

| | |
|---|---|
| **Location** | Tropics of Cancer to Capricorn (approx. 180W-180E, 35N-35S) |
| **Scientific question** | Which regions currently meet Arabica's climatic envelope, and how much suitable area is projected to be lost by mid-century? |
| **Primary dataset** | WorldClim 2.1 bioclimatic variables, current [ok] |
| **Secondary dataset** | WorldClim CMIP6 downscaled future (SSP2-4.5, 2041-2060) [ok - from the same site] |
| **Intended analysis** | Rule-based envelope on mean annual temperature and precipitation with literature-cited thresholds (to be confirmed with citations, not assumed); area retained/lost/gained |
| **Cartographic style** | Coffee-bean browns for suitable, cream for unsuitable; lost area outlined in dark crimson |
| **Why it should look strong** | A brown belt around the equator with its edges quietly eaten away. |
| **Projection** | Equal Earth (or Robinson, justified by global equal-area comparison) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 24: Network

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: The Amazon river network as a graph: Strahler order, flow accumulation and downstream path **(recommended)** | 4 | 5 | 5 | 5 | 4 | 4 | **27** |
| Concept 2: Global airline network with betweenness centrality | 3 | 4 | 3 | 5 | 4 | 3 | **22** |
| Concept 3: Tokyo rail network resilience under station closures | 4 | 3 | 3 | 5 | 4 | 4 | **23** |

**Recommendation:** Concept 1. A natural network with a measurable hierarchy; the branching tree is also the strongest visual.

| | |
|---|---|
| **Location** | Amazon basin (approx. 80-45W, 20S-6N) |
| **Scientific question** | How is discharge concentrated in the Amazon's drainage hierarchy, and how many tributary paths converge on the main stem? |
| **Primary dataset** | HydroRIVERS (HydroSHEDS) South America [ok] |
| **Secondary dataset** | HydroBASINS outlines [ok] |
| **Intended analysis** | Build a directed graph from reach connectivity; Strahler order; cumulative upstream discharge; centrality on the main stem |
| **Cartographic style** | White-to-aqua river tree on black; line width proportional to discharge |
| **Why it should look strong** | A luminous tree whose trunk thickens visibly as the branches join. |
| **Projection** | South America Albers Equal Area |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 25: Is this a map?

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Alps as stacked elevation profiles (ridgeline waveform), readable without any geographic outline **(recommended)** | 3 | 5 | 5 | 5 | 5 | 4 | **27** |
| Concept 2: Stream order as an abstract hierarchy diagram of the Rhine | 4 | 4 | 4 | 4 | 3 | 5 | **24** |
| Concept 3: A city encoded as a barcode of building heights | 3 | 4 | 4 | 4 | 4 | 4 | **23** |

**Recommendation:** Concept 1. Geography stays recoverable (Mont Blanc, the Rhone valley, the Po plain) while the form is pure signal.

| | |
|---|---|
| **Location** | Western and central Alps (approx. 5-14E, 44-48N) |
| **Scientific question** | Can the geography of an entire mountain range be read from elevation profiles alone? |
| **Primary dataset** | Copernicus DEM GLO-30 (AWS Open Data) [ok] |
| **Secondary dataset** | none |
| **Intended analysis** | Sample 70 parallel west-east profiles; vertical exaggeration; occlusion of rear lines; peak annotations |
| **Cartographic style** | White lines on black or black on cream, no coastline or boundaries; only 5-6 peak labels |
| **Why it should look strong** | A waveform poster that turns out to be a very accurate map. |
| **Projection** | UTM 32N (EPSG:32632) or equal-area Alpine |
| **Difficulty / data-access difficulty** | Easy / Easy |

## Day 26: Water

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Aral Sea water persistence and loss 1984-2021 from Global Surface Water **(recommended)** | 5 | 5 | 5 | 5 | 4 | 4 | **28** |
| Concept 2: Netherlands land below sea level and the dikes that hold it | 4 | 5 | 4 | 5 | 4 | 3 | **25** |
| Concept 3: Central Valley land subsidence from groundwater pumping (InSAR) | 5 | 4 | 3 | 5 | 2 | 4 | **23** |

**Recommendation:** Concept 1. Sharpest single environmental-change picture in the list; Landsat-era coverage matches the data.

| | |
|---|---|
| **Location** | Aral Sea basin (approx. 57-63E, 43-47.5N) |
| **Scientific question** | How much of the former Aral Sea bed has switched from permanent water to land since 1984? |
| **Primary dataset** | JRC Global Surface Water (occurrence, change, transitions) [ok] |
| **Secondary dataset** | Natural Earth lakes/rivers [ok]; Copernicus DEM [ok] |
| **Intended analysis** | Transition classes (permanent to none, seasonal, new permanent); area per class; share lost |
| **Cartographic style** | Layers from deep blue (permanent) to pale blue (seasonal) to sand (lost); thin line marking the 1960 shoreline if sourced |
| **Why it should look strong** | A dying blue eye with sand tendrils where the water retreated. |
| **Projection** | UTM 40N or Albers Equal Area (Central Asia) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 27: New tool

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: rayshader 3-D render of Harrat Rahat's volcanic field near Madinah **(recommended)** | 4 | 5 | 4 | 5 | 3 | 4 | **25** |
| Concept 2: WhiteboxTools watershed delineation and flow paths in the Grand Canyon | 4 | 4 | 4 | 5 | 3 | 4 | **24** |
| Concept 3: DuckDB spatial queries on global building footprints | 3 | 3 | 3 | 5 | 3 | 4 | **21** |

**Recommendation:** Concept 1. rayshader is not installed yet (to be added); the 3-D view genuinely contributes.

| | |
|---|---|
| **Location** | Harrat Rahat near Madinah (approx. 38.5-40.5E, 23.2-24.6N) |
| **Scientific question** | How does the relief of the Harrat Rahat volcanic field preserve its young cones and lava flows? |
| **Primary dataset** | Copernicus DEM GLO-30 (AWS) [ok] |
| **Secondary dataset** | Lava flows/ages from published geological map (Day 3 data) [?] |
| **Intended analysis** | Terrain shading and ambient occlusion; render at oblique camera; annotated cones |
| **Cartographic style** | Oblique 3-D ray-traced relief, low sun, warm basalt-dark against pale ground |
| **Why it should look strong** | Black lava flows lie across the desert like spilled ink in true relief. |
| **Projection** | UTM 37N (EPSG:32637) |
| **Difficulty / data-access difficulty** | Advanced / Easy |

## Day 28: Feeling

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: How August feels around Arabia: humid-heat limits using wet-bulb temperature **(recommended)** | 5 | 4 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Toronto walkability comfort | 3 | 3 | 3 | 4 | 4 | 3 | **20** |
| Concept 3: Landscape tranquillity in Scotland | 3 | 4 | 3 | 4 | 4 | 4 | **22** |

**Recommendation:** Concept 1. A real physiological limit; clearly separates the measured temperature from the felt interpretation.

| | |
|---|---|
| **Location** | Arabian Peninsula and the Gulf (approx. 34-60E, 12-32N) |
| **Scientific question** | Where does the combination of heat and humidity reach thresholds of physiological stress in an August on the Arabian Peninsula? |
| **Primary dataset** | NASA POWER daily T2M and RH2M (MERRA-2 based) [ok] |
| **Secondary dataset** | ERA5 hourly (Copernicus CDS) [key] if hourly peaks are needed |
| **Intended analysis** | Wet-bulb temperature from air temperature and relative humidity (Stull 2011 formula); maximum daily Tw per August grid cell; classify with cited thresholds |
| **Cartographic style** | Comfort scale from cool-cream to deep-crimson; legend stated in wet-bulb degrees with plain-language bands |
| **Why it should look strong** | A thermal gradient where the Gulf and Red Sea coasts burn deeper than the hotter-but-drier interior. |
| **Projection** | Lambert Conformal Conic (Arabia) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 29: Raster

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Arctic September sea-ice concentration 1979 versus 2024 with visible 25 km pixels **(recommended)** | 5 | 5 | 5 | 5 | 5 | 3 | **28** |
| Concept 2: Rondonia deforestation pixels | 4 | 4 | 4 | 5 | 4 | 3 | **24** |
| Concept 3: MODIS snow-cover persistence over the Alps | 4 | 4 | 4 | 5 | 4 | 3 | **24** |

**Recommendation:** Concept 1. The raster grid itself is on display; the polar projection is justified.

| | |
|---|---|
| **Location** | Arctic Ocean (north of ~55N) |
| **Scientific question** | How much has September Arctic sea-ice concentration declined between 1979 and 2024 at 25 km resolution? |
| **Primary dataset** | NSIDC Sea Ice Index v3 monthly GeoTIFF (G02135) [ok] |
| **Secondary dataset** | Natural Earth land [ok] |
| **Intended analysis** | Subtract 2024 from 1979 concentration; cells lost to open water; extent difference |
| **Cartographic style** | True square pixels in NSIDC polar stereographic grid; ice in white-blue, lost cells in dark navy, land charcoal |
| **Why it should look strong** | Visible pixels around the pole make the retreat feel measured rather than painted. |
| **Projection** | NSIDC Polar Stereographic North (EPSG:3413) |
| **Difficulty / data-access difficulty** | Easy / Easy |

## Day 30: Pen & paper

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Hamilton and the Niagara Escarpment: a hand-drawn geomorphological sketch with waterfalls **(recommended)** | 4 | 5 | 4 | 5 | 3 | 5 | **26** |
| Concept 2: Al-Ula sandstone landforms as a field sketch | 3 | 5 | 3 | 5 | 3 | 4 | **23** |
| Concept 3: Urban-to-rural transect sketch of the Greater Toronto Area | 3 | 4 | 4 | 5 | 3 | 3 | **22** |

**Recommendation:** Concept 1. Closes the series on Hamilton, the Waterfall Capital of the World, with a scientifically meaningful escarpment.

| | |
|---|---|
| **Location** | Hamilton, Ontario (approx. 80.1-79.7W, 43.15-43.35N) |
| **Scientific question** | How does the Niagara Escarpment divide Hamilton into an upper plateau and a lower plain, and where do waterfalls cluster along it? |
| **Primary dataset** | Copernicus DEM GLO-30 or Ontario provincial DEM [ok] |
| **Secondary dataset** | OSM waterfalls (waterway=waterfall) and streams [ok] |
| **Intended analysis** | Contours and slope; hachure lines along steepest descent; waterfall points; one cross-section line |
| **Cartographic style** | Wobbly-ink linework, hachures, hand-lettered labels and a pencil-grain ground, a sketched cross-section in the margin |
| **Why it should look strong** | A map that looks drawn at the edge of the escarpment with a field notebook. |
| **Projection** | UTM 17N (EPSG:32617) |
| **Difficulty / data-access difficulty** | Moderate / Easy |
