# Day-by-day proposals: Days 11-20

Generated from the planning data of the 2026 scientific edition. Scores run 1-5 on: scientific value, visual potential, data availability, theme compatibility, technical feasibility, originality.

Data marks: **[ok]** = the provider's landing page or API answered HTTP 200 on 2026-10-02 (the exact file is confirmed on the day the map is built); **[?]** = the dataset is known but its URL/format is *not yet verified*; **[key]** = free registration or API key needed.

## Day 11: Sound

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Aircraft and road noise around Chicago O'Hare: who lives inside the 65 dB contour? **(recommended)** | 5 | 4 | 3 | 5 | 3 | 4 | **24** |
| Concept 2: Tohoku 2011: seismic wave-front travel times as concentric 'sound' rings | 4 | 5 | 3 | 4 | 3 | 4 | **23** |
| Concept 3: Whale acoustic detections along the US west coast | 4 | 4 | 2 | 5 | 3 | 4 | **22** |

**Recommendation:** Concept 1. Measured/modelled sound levels tied to people; data access is the risk (BTS site blocked automated checks).

| | |
|---|---|
| **Location** | Chicago and O'Hare (approx. 88.4-87.4W, 41.5-42.2N) |
| **Scientific question** | How many people in the Chicago area live inside modelled 65 dB (and higher) transportation-noise contours? |
| **Primary dataset** | BTS National Transportation Noise Map (aviation + road, LAeq 24 h) [? - site returned 403 to a script; verify in browser] |
| **Secondary dataset** | US Census tracts/blocks via tigris and tidycensus [key]; WorldPop 100 m as fallback [ok] |
| **Intended analysis** | Class the noise raster into 5 dB bands; zonal population per band (exactextractr or terra) |
| **Cartographic style** | Dark ground; noise as concentric isophone ripples centred on runways; population exposure bar beside the map |
| **Why it should look strong** | Runways radiate bands of sound like ripples on black water. |
| **Projection** | Illinois State Plane East or UTM 16N |
| **Difficulty / data-access difficulty** | Advanced / Moderate |

## Day 12: Power

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Iceland's power plants against the neovolcanic zone: geothermal and hydro on rift and glacial river **(recommended)** | 4 | 5 | 3 | 5 | 4 | 4 | **25** |
| Concept 2: Mean wind power density over the North Sea and its wind farms | 4 | 4 | 4 | 5 | 4 | 3 | **24** |
| Concept 3: Niagara-Great Lakes hydropower and transmission corridors | 4 | 3 | 3 | 5 | 3 | 3 | **21** |

**Recommendation:** Concept 1. Closest link between energy and earth science; volcanic-zone layer needs verification, with wind as the fallback.

| | |
|---|---|
| **Location** | Iceland (approx. 25-13W, 63-67N) |
| **Scientific question** | Do Iceland's geothermal and hydropower stations sit where the rift and the glaciers supply the energy, and how much of the island is electrified? |
| **Primary dataset** | OSM power=plant/generator features [ok] |
| **Secondary dataset** | Neovolcanic zone / volcanic systems [?]; Natural Earth glaciers [ok]; Copernicus DEM [ok] |
| **Intended analysis** | Classify plants by source; distance to volcanic zone and to glacier outlets; capacity-weighted share by source |
| **Cartographic style** | Dark relief; plants as glowing symbols by source (geothermal orange, hydro blue); volcanic zone as a faint band |
| **Why it should look strong** | Orange geothermal glow along the rift against pale-blue glacial hydro. |
| **Projection** | ISN2016 / Lambert 1993 (EPSG:8088) or LCC fitted to Iceland |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 13: Interactions

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Maumee watershed cropland and Lake Erie's western-basin algal bloom: land-to-lake interaction **(recommended)** | 5 | 4 | 3 | 5 | 3 | 4 | **24** |
| Concept 2: Banff wildlife movement and the Trans-Canada Highway (collars vs roads) | 4 | 4 | 2 | 5 | 3 | 4 | **22** |
| Concept 3: Mississippi floodplain settlement and levees | 4 | 3 | 4 | 5 | 4 | 3 | **23** |

**Recommendation:** Concept 1. A textbook two-way interaction (nutrients in, bloom out); data assembly is the cost.

| | |
|---|---|
| **Location** | Maumee River watershed and western Lake Erie (approx. 85.5-82.5W, 40.5-42.2N) |
| **Scientific question** | Where does intensively cropped land in the Maumee watershed coincide with the footprint of the summer cyanobacterial bloom in the lake? |
| **Primary dataset** | USDA NASS Cropland Data Layer [?] |
| **Secondary dataset** | Bloom extent from Sentinel-3 OLCI chlorophyll (Planetary Computer) [ok] or NOAA HAB bulletins [?]; HydroSHEDS/NHD flowlines [ok] |
| **Intended analysis** | Zonal cropland share per sub-watershed; flow-weighted accumulation to the river mouth; bloom frequency raster; overlay |
| **Cartographic style** | Two-layer composition: land in ochre by crop share flowing through a blue line into a green bloom plume |
| **Why it should look strong** | Ochre fields drain through one thin river into a green stain. |
| **Projection** | Albers Equal Area (Great Lakes) |
| **Difficulty / data-access difficulty** | Advanced / Hard |

## Day 14: Borgesian map

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Every building in Manhattan at its own footprint, coloured by construction decade **(recommended)** | 4 | 5 | 5 | 5 | 4 | 4 | **27** |
| Concept 2: The coastline paradox: Norway's coast measured with rulers of decreasing length | 5 | 4 | 4 | 5 | 4 | 5 | **27** |
| Concept 3: Every street tree of Vancouver | 3 | 4 | 4 | 4 | 5 | 3 | **23** |

**Recommendation:** Concept 1. The coastline paradox is the more Borgesian idea; Manhattan wins on legibility and data, but keep the paradox as the alternate.

| | |
|---|---|
| **Location** | Manhattan, New York (approx. 74.03-73.90W, 40.68-40.88N) |
| **Scientific question** | How does the built fabric of Manhattan record a century and a half of growth when every building appears at true footprint and year? |
| **Primary dataset** | NYC Building Footprints (NYC Open Data, dataset 5zhs-2jue) [ok] |
| **Secondary dataset** | OSM street grid [ok]; NYC PLUTO [?] |
| **Intended analysis** | Join construction year and roof height; bin by decade; density of pre-1920 stock; size of the 1811 grid versus older fabric |
| **Cartographic style** | Oversized poster-ratio print designed to be zoomed; sequential decade ramp; every footprint hairline-outlined; no basemap |
| **Why it should look strong** | A map so dense it must be zoomed, with the 1811 grid and its older exceptions in the colour. |
| **Projection** | NY State Plane Long Island (EPSG:2263) or UTM 18N |
| **Difficulty / data-access difficulty** | Moderate / Easy |

## Day 15: Inside out

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Crustal root beneath the Himalaya: map plus Moho cross-section across India-Tibet **(recommended)** | 5 | 5 | 4 | 5 | 3 | 4 | **26** |
| Concept 2: Saq aquifer cross-section beneath north-western Saudi Arabia | 4 | 4 | 2 | 5 | 2 | 4 | **21** |
| Concept 3: Buried bedrock valleys beneath Toronto | 4 | 3 | 2 | 5 | 3 | 4 | **21** |

**Recommendation:** Concept 1. Best theme fit: it literally turns the map inside out, showing the mountains' roots.

| | |
|---|---|
| **Location** | Transect from the Ganges plain to the Tibetan Plateau (approx. 78-90E, 24-36N) |
| **Scientific question** | How deep is the crust beneath the Himalaya compared with the Indian shield, and how well does topography match the isostatic expectation? |
| **Primary dataset** | CRUST1.0 global crustal model (UCSD) [ok] |
| **Secondary dataset** | GEBCO 2024 or Copernicus DEM for topography [ok]; USGS plate boundaries [?] |
| **Intended analysis** | Sample topography and Moho depth along the profile; Airy-isostatic root predicted from elevation with stated densities; compare with CRUST1.0 |
| **Cartographic style** | Block-diagram: surface map on top, cutaway section below with crustal layers and Moho; geological-section colours |
| **Why it should look strong** | A cutaway that finally shows the mountain's invisible two-thirds beneath it. |
| **Projection** | Albers Equal Area (South Asia) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 16: Collaborative map

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Port-au-Prince after the January 2010 earthquake: the volunteer mapping surge, week by week **(recommended)** | 4 | 5 | 4 | 5 | 4 | 5 | **27** |
| Concept 2: iNaturalist/GBIF observation bias in Ontario: records versus roads and population | 5 | 4 | 5 | 5 | 4 | 3 | **26** |
| Concept 3: OpenStreetMap contributors in Nairobi: who mapped which neighbourhood | 4 | 4 | 4 | 5 | 4 | 3 | **24** |

**Recommendation:** Concept 1. Maps the phenomenon and the collaboration itself; the Ontario bias map is the stronger science if time allows.

| | |
|---|---|
| **Location** | Port-au-Prince metropolitan area (approx. 72.5-72.1W, 18.4-18.7N) |
| **Scientific question** | How fast did a distributed volunteer community map a city after a disaster, and which areas were mapped first? |
| **Primary dataset** | OSM history via the ohsome API (HeiGIT) [ok] |
| **Secondary dataset** | Natural Earth/OSM coastline [ok]; WorldPop for coverage comparison [ok] |
| **Intended analysis** | Monthly snapshots of building and road counts and length; density per grid cell at fixed dates; contributor counts |
| **Cartographic style** | Small-multiple strip of the same city on successive dates, each map filling in; counter showing contributors |
| **Why it should look strong** | The city literally appears, fill by fill, as people mapped it. |
| **Projection** | UTM zone 18N (EPSG:32618) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 17: Light & dark

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Africa: people versus night-time light, where many live in the dark (bivariate) **(recommended)** | 4 | 5 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Arabian Peninsula: dark-sky refuges between lit corridors | 3 | 5 | 4 | 5 | 4 | 3 | **24** |
| Concept 3: Polar day and night: hours of daylight across the year on the Arctic | 4 | 4 | 5 | 5 | 5 | 3 | **26** |

**Recommendation:** Concept 1. Directly measures the gap between population and detectable light, with the important caveat that light is a proxy.

| | |
|---|---|
| **Location** | Africa (continental) |
| **Scientific question** | Where do large populations coincide with little detectable night-time light, and where is light disproportionately strong? |
| **Primary dataset** | World Bank 'Light Every Night' VIIRS composites on AWS [ok] |
| **Secondary dataset** | WorldPop 1 km population [ok]; Natural Earth borders [ok] |
| **Intended analysis** | Aggregate to 0.1 degree; population and radiance terciles; bivariate classes and a light-per-person index |
| **Cartographic style** | Black ground; lit areas glow white-gold; 'populated but dark' shown in deep blue; a 3x3 bivariate legend |
| **Why it should look strong** | A black continent where the Nile, the Gulf of Guinea and Johannesburg blaze and populous interiors stay dim. |
| **Projection** | Africa Lambert Azimuthal Equal Area |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 18: NULL

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Where air is unmeasured: populated, polluted places with no ground monitor within 50 km **(recommended)** | 5 | 4 | 3 | 5 | 3 | 5 | **25** |
| Concept 2: Argo float coverage gaps in the deep ocean | 4 | 4 | 3 | 5 | 3 | 4 | **23** |
| Concept 3: Cloud-obscured days in Sentinel-2 over the Amazon | 4 | 4 | 4 | 5 | 3 | 3 | **23** |

**Recommendation:** Concept 1. Absence is the data: the map's hatched blanks are populations that nobody is measuring.

| | |
|---|---|
| **Location** | Global, with Africa/South Asia/Middle East emphasised |
| **Scientific question** | Which regions combine high modelled PM2.5, high population and no ground-based monitor within 50 km? |
| **Primary dataset** | OpenAQ monitoring locations [key] |
| **Secondary dataset** | WashU ACAG annual surface PM2.5 [ok]; WorldPop or GHSL population [ok] |
| **Intended analysis** | Distance-to-nearest-active-station raster; mask PM2.5 above the WHO 2021 annual guideline (5 ug/m3); population in the unmonitored polluted mask by country |
| **Cartographic style** | Equal Earth; monitored areas quiet grey, unmonitored-polluted areas as bold hatching; stations as fine dots |
| **Why it should look strong** | A world whose loudest pollution is drawn as silence. |
| **Projection** | Equal Earth |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 19: Smell

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Downwind of the Houston Ship Channel: facilities releasing odorous compounds and the prevailing summer wind **(recommended)** | 4 | 5 | 4 | 5 | 4 | 4 | **26** |
| Concept 2: Hamilton: wastewater and landfill sites and odour exposure | 3 | 3 | 3 | 5 | 4 | 3 | **21** |
| Concept 3: Kilauea volcanic smog (SO2) plume from satellite column data | 4 | 4 | 3 | 4 | 3 | 4 | **22** |

**Recommendation:** Concept 1. Uses reported releases and measured wind, not invented smell; the caption states TRI records quantities, not odour.

| | |
|---|---|
| **Location** | Houston Ship Channel and Harris County (approx. 95.6-94.9W, 29.5-30.0N) |
| **Scientific question** | Which neighbourhoods lie downwind of the facilities that report releases of recognisably odorous compounds (for example hydrogen sulfide or ammonia)? |
| **Primary dataset** | EPA Toxics Release Inventory basic data files [ok] |
| **Secondary dataset** | NOAA/ERA5 wind [?]; WorldPop or Census population [ok] |
| **Intended analysis** | Select TRI chemicals by odour-relevance list; release-weighted downwind kernel using summer wind-direction frequencies; population within kernel |
| **Cartographic style** | Translucent plume wedges radiating from facilities, layered like drifting vapour on a pale map |
| **Why it should look strong** | Wind-shaped plumes make the invisible, pervasive thing visible. |
| **Projection** | Texas South Central State Plane or UTM 15N |
| **Difficulty / data-access difficulty** | Moderate / Moderate |

## Day 20: Hexagons

| Candidate | Sci | Vis | Data | Theme | Tech | Orig | Total |
|---|--:|--:|--:|--:|--:|--:|--:|
| Concept 1: Wildfire recurrence across California on a 10 km hexagon grid **(recommended)** | 5 | 5 | 4 | 5 | 4 | 3 | **26** |
| Concept 2: Netherlands population exposed to flooding on a hexagon grid | 5 | 4 | 4 | 5 | 4 | 3 | **25** |
| Concept 3: Bird species richness in Japan on H3 hexagons from GBIF | 4 | 4 | 4 | 5 | 4 | 3 | **24** |

**Recommendation:** Concept 1. Hexagons avoid the orientation bias of square grids for edge-heavy fire perimeters; hexes are justified analytically.

| | |
|---|---|
| **Location** | California (approx. 124.5-114W, 32.5-42N) |
| **Scientific question** | Where has fire recurred most often, and how much of each hexagon has burned, since 1950? |
| **Primary dataset** | CAL FIRE FRAP historical fire perimeters [?] or USGS MTBS [?] |
| **Secondary dataset** | Natural Earth state/coast [ok]; H3 grid via h3jsr (installed) |
| **Intended analysis** | H3 resolution 5 (~253 km2 per hex, stated); count overlapping perimeters per hex; burned fraction; recurrence versus area burned |
| **Cartographic style** | Dark charred ground; hexes lit in ember tones by recurrence; small hex legend; Sierra and coast ranges implied by the pattern |
| **Why it should look strong** | A honeycomb of embers that glows along the Sierra and the southern coast ranges. |
| **Projection** | California Albers (EPSG:3310) |
| **Difficulty / data-access difficulty** | Moderate / Moderate |
