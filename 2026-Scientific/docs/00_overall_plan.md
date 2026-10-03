# 2026 Scientific Edition: Overall Plan

Status: **this is the original plan; all 30 maps have since been built, and some data sources and concepts changed along the way (see `../STATUS.md` for what was built and why).** Days 01-30 follow the official 2026 themes.
Each day's three scored candidates and full detail are in `01_proposals_days_01-10.md`, `02_proposals_days_11-20.md` and `03_proposals_days_21-30.md`.

## 1. The 30-day table

| Day | Theme | Scientific concept | Proposed location | Main data | Visual idea | Difficulty |
|--:|---|---|---|---|---|---|
| 01 | Points | Japan earthquakes (M>=4.5, 1990-2025) as depth-coloured points tracing the subducting slabs | Asia (Japan) | USGS ComCat earthquake catalogue via FDSN web service | Depth-sorted additive points + profile strip | Easy |
| 02 | Lines | Atlantic hurricane tracks 1980-2024 coloured by intensity, threatening Gulf and Florida coasts | North America (Gulf of Mexico / Atlantic) | IBTrACS v04r01 North Atlantic CSV | Additive line overprint | Moderate |
| 03 | Polygons | Geological units of the Arabian Peninsula: Precambrian Shield, sedimentary platform, Cenozoic lava fields (harrats) | Arabian Peninsula | USGS Open-File Report 97-470B, Geologic map of the Arabian Peninsula | Stratigraphic-column legend over hillshade | Moderate |
| 04 | Clusters | Statistically significant surface-heat hot and cold spots (Getis-Ord Gi*) across Toronto-Hamilton | North America (Toronto-Hamilton) | Landsat 8/9 Collection 2 Level-2 surface temperature, summer scenes, via Microsoft Planetary Computer STAC | Significance-masked hot-spot raster | Advanced |
| 05 | Sight | Grand Canyon cumulative viewshed: how much of the canyon is seen from rim viewpoints, and what is never seen | North America (Grand Canyon) | USGS 3DEP 10 m DEM | Cumulative viewshed overlay | Advanced |
| 06 | Vintage | Red Sea bathymetry drawn as a nineteenth-century oceanographic chart (fathoms, soundings, hachured isobaths) | Red Sea | GEBCO 2024 Grid | Engraving imitation | Moderate |
| 07 | 10 minute map | Nile and its basin from Natural Earth only: how tightly cities hug the river through the desert | Africa (Nile basin) | Natural Earth 10m rivers + lake centrelines, lakes, populated places | Minimalism | Easy |
| 08 | Utopia | Solar utopia: the area of best Saudi desert needed to meet national electricity demand from PV (modelled scenario) | Saudi Arabia | Global Solar Atlas PVOUT GeoTIFF | Scale-comparison squares | Moderate |
| 09 | Urban-rural | Riyadh urban-to-desert transects: does an arid city have an urban cool island? (LST + NDVI) | Saudi Arabia (Riyadh) | Landsat 8/9 Level-2 surface temperature + surface reflectance | Radial transect composition | Advanced |
| 10 | Prompting only | Mediterranean summer sea-surface warming trend 1982-2024, designed through a documented prompt trail | Mediterranean | NOAA OISST v2.1 daily SST | Provenance panel | Moderate |
| 11 | Sound | Aircraft and road noise around Chicago O'Hare: who lives inside the 65 dB contour? | North America (Chicago) | BTS National Transportation Noise Map | Isophone ripples | Advanced |
| 12 | Power | Iceland's power plants against the neovolcanic zone: geothermal and hydro on rift and glacial river | Europe (Iceland) | OSM power=plant/generator features | Glow symbols over relief | Moderate |
| 13 | Interactions | Maumee watershed cropland and Lake Erie's western-basin algal bloom: land-to-lake interaction | North America (Lake Erie) | USDA NASS Cropland Data Layer | Source-to-sink composition | Advanced |
| 14 | Borgesian map | Every building in Manhattan at its own footprint, coloured by construction decade | North America (Manhattan) | NYC Building Footprints | Extreme-density print | Moderate |
| 15 | Inside out | Crustal root beneath the Himalaya: map plus Moho cross-section across India-Tibet | Asia (Himalaya) | CRUST1.0 global crustal model | Cutaway block diagram | Moderate |
| 16 | Collaborative map | Port-au-Prince after the January 2010 earthquake: the volunteer mapping surge, week by week | Caribbean (Haiti) | OSM history via the ohsome API | Time small multiples | Moderate |
| 17 | Light & dark | Africa: people versus night-time light, where many live in the dark (bivariate) | Africa | World Bank 'Light Every Night' VIIRS composites on AWS | Bivariate glow | Moderate |
| 18 | NULL | Where air is unmeasured: populated, polluted places with no ground monitor within 50 km | Global | OpenAQ monitoring locations | Hatched absence | Moderate |
| 19 | Smell | Downwind of the Houston Ship Channel: facilities releasing odorous compounds and the prevailing summer wind | North America (Houston) | EPA Toxics Release Inventory basic data files | Wind-driven plume wedges | Moderate |
| 20 | Hexagons | Wildfire recurrence across California on a 10 km hexagon grid | North America (California) | CAL FIRE FRAP historical fire perimeters | Ember hexbin | Moderate |
| 21 | OpenStreetMap | Street-orientation compass of 12 cities (bearing histograms and entropy) | Global cities | OSM street networks via osmdata/Overpass | Polar small multiples | Moderate |
| 22 | Projections | Tissot indicatrices and area-scale distortion under four projections, with Greenland, Africa and Antarctica overlays | Global | Natural Earth 1:110m land | Tissot small multiples | Moderate |
| 23 | Taste | Where Arabica coffee grows: climate suitability today and under a mid-century scenario | Global tropics | WorldClim 2.1 bioclimatic variables, current | Suitability difference | Moderate |
| 24 | Network | The Amazon river network as a graph: Strahler order, flow accumulation and downstream path | South America (Amazon) | HydroRIVERS | Width-by-discharge tree | Moderate |
| 25 | Is this a map? | Alps as stacked elevation profiles (ridgeline waveform), readable without any geographic outline | Europe (Alps) | Copernicus DEM GLO-30 | Ridgeline waveform | Easy |
| 26 | Water | Aral Sea water persistence and loss 1984-2021 from Global Surface Water | Central Asia (Aral Sea) | JRC Global Surface Water | Transition layering | Moderate |
| 27 | New tool | rayshader 3-D render of Harrat Rahat's volcanic field near Madinah | Saudi Arabia (Harrat Rahat) | Copernicus DEM GLO-30 | Rayshader | Advanced |
| 28 | Feeling | How August feels around Arabia: humid-heat limits using wet-bulb temperature | Arabian Peninsula | NASA POWER daily T2M and RH2M | Comfort-threshold bands | Moderate |
| 29 | Raster | Arctic September sea-ice concentration 1979 versus 2024 with visible 25 km pixels | Arctic | NSIDC Sea Ice Index v3 monthly GeoTIFF | Pixel-honest raster | Easy |
| 30 | Pen & paper | Hamilton and the Niagara Escarpment: a hand-drawn geomorphological sketch with waterfalls | North America (Hamilton) | Copernicus DEM GLO-30 or Ontario provincial DEM | Hand-drawn imitation | Moderate |

## 2. Geographic balance

| Group | Days | Count |
|---|---|--:|
| Saudi Arabia / Arabian Peninsula / Red Sea | 3, 6, 8, 9, 27, 28 | 6 |
| Canada / United States | 2, 4, 5, 11, 13, 14, 19, 20, 30 | 9 |
| Rest of the world | 1 Japan, 7 Nile, 10 Mediterranean, 12 Iceland, 15 Himalaya, 16 Haiti, 17 Africa, 18 Global, 21 Global cities, 22 Global, 23 Tropics, 24 Amazon, 25 Alps, 26 Aral Sea, 29 Arctic | 15 |

North America is one over the 5-8 guideline. Easiest swaps if you want it at 8: Day 11 (Chicago noise) to a European airport, or Day 2 (hurricanes) to the Amazon's river lines.
Antarctica appears only inside Day 22 (projection distortion); say so if you want it as a main subject elsewhere.

## 3. Five strongest scientific concepts

1. **Day 15 Inside out**: Himalayan crustal root, a cross-section that makes the invisible two-thirds of a mountain visible.
2. **Day 01 Points**: Japan earthquakes tracing subducting slabs through depth alone.
3. **Day 18 NULL**: highly polluted, populous places with no air monitor within 50 km.
4. **Day 26 Water**: Aral Sea bed switching from water to land, 1984-2021.
5. **Day 09 Urban-rural**: does arid Riyadh have an urban cool island? A counter-intuitive, testable result.

## 4. Five strongest visual concepts

1. **Day 25 Is this a map?**: Alps as stacked ridgeline waveforms.
2. **Day 24 Network**: the Amazon river tree, width by discharge, on black.
3. **Day 06 Vintage**: Red Sea bathymetry as a Victorian survey chart.
4. **Day 17 Light & dark**: Africa's people versus light, a bivariate glow.
5. **Day 14 Borgesian map**: every building of Manhattan, coloured by decade.

## 5. Five easiest maps (for tight days)

1. **Day 07** 10 minute map: Nile from Natural Earth only.
2. **Day 22** Projections: Tissot circles, no external data.
3. **Day 29** Raster: Arctic sea-ice pixels from one GeoTIFF pair.
4. **Day 25** Is this a map?: DEM profiles.
5. **Day 01** Points: one clean API call and one scatter.

## 6. Five technically ambitious maps

1. **Day 04** Clusters: Landsat surface temperature with Getis-Ord Gi* and FDR correction.
2. **Day 13** Interactions: cropland, watershed flow and bloom overlay for Lake Erie.
3. **Day 05** Sight: cumulative viewshed over a 10 m DEM.
4. **Day 27** New tool: rayshader 3-D render (package not yet installed).
5. **Day 21** OpenStreetMap: street networks for 12 cities from Overpass.

## 7. Repetition tracker (planned)

| Day | Location | Domain | Dataset | Geometry | Projection | Palette family | Technique | Method |
|--:|---|---|---|---|---|---|---|---|
| 01 | Asia (Japan) | Seismology / tectonics | USGS ComCat earthquake catalogue via FDSN web service | points | Lambert Conformal Conic fitted to Japan | night + depth ramp (violet-magenta-amber) | depth-sorted additive points + profile strip | filtering, KDE |
| 02 | North America (Gulf of Mexico / Atlantic) | Climate / hazards | IBTrACS v04r01 North Atlantic CSV | lines | Lambert Azimuthal Equal Area centred on the Gulf | night + intensity ramp | additive line overprint | segment classification, density |
| 03 | Arabian Peninsula | Geology | USGS Open-File Report 97-470B, Geologic map of the Arabian Peninsula | polygons | Lambert Conformal Conic (Arabia) | geological age colours | stratigraphic-column legend over hillshade | dissolve, area statistics |
| 04 | North America (Toronto-Hamilton) | Urban climate | Landsat 8/9 Collection 2 Level-2 surface temperature, summer scenes, via Microsoft Planetary Computer STAC | raster cells | UTM zone 17N (EPSG:32617) | diverging cool-warm (significance-masked) | significance-masked hot-spot raster | Getis-Ord Gi* |
| 05 | North America (Grand Canyon) | Terrain analysis | USGS 3DEP 10 m DEM | raster + points | UTM zone 12N (EPSG:32612) | monochrome relief + gold visibility | cumulative viewshed overlay | viewshed |
| 06 | Red Sea | Oceanography / tectonics | GEBCO 2024 Grid | contours + sampled points | Mercator, as period charts used (explicitly justified) | sepia / parchment | engraving imitation | contouring, profile |
| 07 | Africa (Nile basin) | Hydrology / human geography | Natural Earth 10m rivers + lake centrelines, lakes, populated places | lines + points | Lambert Azimuthal Equal Area centred on 30E,15N | paper + single blue | minimalism | distance analysis |
| 08 | Saudi Arabia | Energy scenario | Global Solar Atlas PVOUT GeoTIFF | raster + squares | Lambert Conformal Conic (Saudi) | solar gold + teal | scale-comparison squares | raster algebra, suitability mask |
| 09 | Saudi Arabia (Riyadh) | Urban climate | Landsat 8/9 Level-2 surface temperature + surface reflectance | raster + polar profile | UTM zone 38N (EPSG:32638) | temperature diverging + vegetation green | radial transect composition | radial binning |
| 10 | Mediterranean | Climate / process documentation | NOAA OISST v2.1 daily SST | raster | Lambert Conformal Conic fitted to the Mediterranean | heat ramp | provenance panel | per-pixel trend |
| 11 | North America (Chicago) | Environmental health / noise | BTS National Transportation Noise Map | raster bands | Illinois State Plane East or UTM 16N | night + acoustic ramp | isophone ripples | zonal statistics |
| 12 | Europe (Iceland) | Energy / geoscience | OSM power=plant/generator features | points + polygons | ISN2016 / Lambert 1993 (EPSG:8088) or LCC fitted to Iceland | night + source colours | glow symbols over relief | distance analysis |
| 13 | North America (Lake Erie) | Hydrology / agriculture | USDA NASS Cropland Data Layer | polygons + lines + raster | Albers Equal Area (Great Lakes) | ochre + blue + algal green | source-to-sink composition | zonal statistics, flow accumulation |
| 14 | North America (Manhattan) | Urban morphology / history | NYC Building Footprints | polygons (hundreds of thousands) | NY State Plane Long Island (EPSG:2263) or UTM 18N | decade sequential | extreme-density print | temporal binning |
| 15 | Asia (Himalaya) | Geophysics | CRUST1.0 global crustal model | map + profile | Albers Equal Area (South Asia) | geological section colours | cutaway block diagram | profile sampling, isostasy |
| 16 | Caribbean (Haiti) | Open data / disaster response | OSM history via the ohsome API | lines + polygons over time | UTM zone 18N (EPSG:32618) | monochrome + accent | time small multiples | temporal aggregation |
| 17 | Africa | Remote sensing / society | World Bank 'Light Every Night' VIIRS composites on AWS | raster | Africa Lambert Azimuthal Equal Area | night + bivariate | bivariate glow | aggregation, bivariate classes |
| 18 | Global | Monitoring gaps / air quality | OpenAQ monitoring locations | raster + points | Equal Earth | paper + hatch red | hatched absence | distance analysis, masking |
| 19 | North America (Houston) | Industrial pollution | EPA Toxics Release Inventory basic data files | points + wedges | Texas South Central State Plane or UTM 15N | paper + plume violet | wind-driven plume wedges | directional kernel |
| 20 | North America (California) | Wildfire / ecology | CAL FIRE FRAP historical fire perimeters | hexagons | California Albers (EPSG:3310) | night + ember | ember hexbin | H3 aggregation |
| 21 | Global cities | Urban form | OSM street networks via osmdata/Overpass | polar histograms + lines | local UTM per city for bearings | monochrome ink | polar small multiples | bearing entropy |
| 22 | Global | Cartography / geodesy | Natural Earth 1:110m land | polygons + circles | Mercator, Robinson, Equal Earth, LAEA (the subject) | paper + single scale-factor ramp | Tissot small multiples | area-scale factor |
| 23 | Global tropics | Agroclimate | WorldClim 2.1 bioclimatic variables, current | raster | Equal Earth (or Robinson, justified by global equal-area comparison) | coffee browns | suitability difference | rule-based envelope |
| 24 | South America (Amazon) | Hydrology / networks | HydroRIVERS | lines (network) | South America Albers Equal Area | night + aqua | width-by-discharge tree | graph metrics |
| 25 | Europe (Alps) | Terrain / representation | Copernicus DEM GLO-30 | stacked lines | UTM 32N (EPSG:32632) or equal-area Alpine | monochrome ink | ridgeline waveform | profile sampling |
| 26 | Central Asia (Aral Sea) | Hydrology / environmental change | JRC Global Surface Water | raster/polygons | UTM 40N or Albers Equal Area (Central Asia) | blues + sand | transition layering | area statistics |
| 27 | Saudi Arabia (Harrat Rahat) | Volcanology / geomorphology | Copernicus DEM GLO-30 | 3-D terrain | UTM 37N (EPSG:32637) | basalt dark + sand | rayshader | terrain shading |
| 28 | Arabian Peninsula | Human thermal comfort | NASA POWER daily T2M and RH2M | raster | Lambert Conformal Conic (Arabia) | comfort-to-danger heat ramp | comfort-threshold bands | wet-bulb calculation |
| 29 | Arctic | Cryosphere | NSIDC Sea Ice Index v3 monthly GeoTIFF | raster | NSIDC Polar Stereographic North (EPSG:3413) | ice blue + lost navy | pixel-honest raster | raster difference |
| 30 | North America (Hamilton) | Geomorphology | Copernicus DEM GLO-30 or Ontario provincial DEM | lines + points | UTM 17N (EPSG:32617) | ink on paper | hand-drawn imitation | contours, hachures |

Repetition check results:
- **Dark/night backgrounds:** Days 1, 2, 11, 12, 17, 20, 24 are all planned on near-black ground. That is too many. Suggested fix: keep 1, 17, 24 dark, and give Days 2, 11, 12, 20 light or coloured grounds (for example pale-ocean for Day 2, cream for Day 11, relief-tan for Day 12, pale-ash for Day 20).
- **Rasters:** Days 8, 10, 17, 18, 23, 28, 29 lean on gridded data; they differ in colour logic and projection, but check Days 10 and 28 (both warming-style heat ramps) so they do not look alike.
- **Same extent/projection:** no two days share an extent or CRS, except Days 9 and 27 (UTM Saudi zones) which are different places.

## 8. Data verification status (checked 2026-10-02)

Endpoints that answered HTTP 200 from this machine: USGS earthquake API, IBTrACS North Atlantic CSV, Macrostrat API, USGS OFR 97-470B page, Global Solar Atlas, GEBCO, NYC Building Footprints, Toronto open-data CKAN, GBIF API, WashU ACAG PM2.5, ohsome API, HydroSHEDS, JRC Global Surface Water, NSIDC Sea Ice Index, EPA TRI, CRUST1.0, NASA POWER, WorldClim, Planetary Computer STAC, Natural Earth, AWS registry pages for World Bank Light Every Night and Copernicus DEM.

Needs attention:
- **OpenAQ** returned 401: an API key is required (free registration). Needed for Day 18.
- **BTS National Transportation Noise Map** returned 403 to a script: unverified. Needed for Day 11; fallback is to find an alternative noise product or change the concept.
- A 200 on a landing page means the provider exists, not that the exact file/format works. The real download is confirmed on the day.
- Marked **[?]** in the proposals (not checked): USGS Slab2, 3DEP via AWS, NPS boundary, ESA WorldCover, NOAA OISST, tidycensus (key), USDA CDL, CAL FIRE FRAP / MTBS, NOAA/ERA5 wind, Bird 2003 plate boundaries, Iceland volcanic-zone layer.

## 9. Decisions for you

1. Approve this 30-day plan, or name the days you want swapped (suggested swaps are marked above).
2. Install the missing packages? `scripts/00_install_packages.R` lists them (18+, including rayshader, rstac, spdep). Not run yet.
3. Free keys needed: OpenAQ (Day 18); Census key (Day 11, optional); Copernicus CDS (Day 28, optional).
4. Day 10 "Prompting only": I propose documenting the prompt trail on the map. OK?
5. Whether to keep the earlier Saudi edition (project root, 30 scripts, `outputs/`) as a separate series, which it currently is, untouched.
