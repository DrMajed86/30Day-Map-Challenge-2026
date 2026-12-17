#!/usr/bin/env python3
"""Builds outputs/Instagram_captions.docx: one page per day with flavour text for the Instagram post.
Every number comes from the day's own script output, STATUS.md or docs/metadata. Re-run after changing any text:
    python3 scripts/make_instagram_captions.py        (needs python-docx; run from the 2026-Scientific/ folder)
"""
from docx import Document
from docx.shared import Pt, Cm, RGBColor
from docx.enum.text import WD_BREAK
from docx.oxml.ns import qn

AUTHOR = "Majed Turkistani"
BASE_TAGS = "#30DayMapChallenge #30DayMapChallenge2026 #maps #cartography #dataviz #rstats"

# (day, theme, post title, file stem, caption, numbers, read, credit, note, tags, alt)
D = []
def add(day, theme, title, stem, caption, numbers, read, credit, note, tags, alt):
    D.append(dict(day=day, theme=theme, title=title, stem=stem, caption=caption, numbers=numbers, read=read, credit=credit, note=note, tags=tags, alt=alt))

add(1, "Points", "Japan's Hidden Plates, Drawn in Depth", "Insta-Day01-Points",
    "Every dot is an earthquake of magnitude 4.5 or more, and its colour is how deep it began. Warm yellow-orange is shallow, violet is intermediate, blue is deep. Look at the colours march away from the trench: the quakes are tracing a slab of ocean floor as it sinks beneath Japan, all the way down to 683 km under the Sea of Japan. Thirty-five years of shaking, and the plate boundary draws itself.",
    ["22,966 earthquakes of M4.5 or more, 1990-2025", "19,404 shallow, 2,729 intermediate, 833 deep", "The deepest event began 683 km down"],
    "Colour = depth in km (yellow shallow, blue deep). Dot size = magnitude. The dotted box marks the cross-section band.",
    "Data: USGS ComCat earthquake catalogue; Natural Earth coastlines. Map and analysis: Majed Turkistani.",
    "Dots overlap where the 2011 Tohoku sequence is dense, so the shallow band looks solid near 38 N.",
    "#earthquakes #Japan #seismology #tectonics #USGS", "Dark map of Japan and its trenches with thousands of earthquake points, coloured from yellow (shallow) to blue (deep), forming a bright arc along the Pacific coast.")

add(2, "Lines", "Where the Atlantic's Storms Become Giants", "Insta-Day02-Lines",
    "Seven hundred and ten Atlantic storms, 1980 to 2024, each drawn as a line and coloured by its strength. Grey-blue is the weak stuff; the yellows, oranges and purples are hurricanes. The circles mark the spot where each storm first reached Category 3. They cluster across the warm Caribbean and Gulf of Mexico, and 60% of them lie west of 60 degrees west: the Atlantic grows its monsters close to the Americas.",
    ["710 storms, 15,558 six-hourly positions, 1980-2024", "310 became hurricanes, 129 reached Category 3 or more", "60% of first Category 3 points lie west of 60 W; 54% fall in the Caribbean and Gulf box"],
    "Line colour = Saffir-Simpson category at each six-hour step. White-filled circles = where a storm first reached Category 3. Houston and Miami are marked.",
    "Data: IBTrACS v04r01 (NOAA NCEI); Natural Earth. Map and analysis: Majed Turkistani.",
    "Best-track intensity is an analysis, not a direct measurement. The map shows where storms peak, not a trend.",
    "#hurricanes #Atlantic #IBTrACS #weather #climate", "Map of the North Atlantic covered by hundreds of storm tracks, coloured by hurricane category, with circles marking where storms first reached Category 3.")

add(3, "Polygons", "One Shield, Split by a Sea", "Insta-Day03-Polygons",
    "The Red Sea is a young ocean splitting an ancient shield. On both shores the oldest rocks on the map, the Precambrian basement in magenta, are the same shield cut in two. Their shares are not the same, though: two thirds of the Arabian side is basement (66.7%), against 36.7% on the African side, where Mesozoic rocks and Quaternary cover take over. The black patches are volcanic fields, the harrat of Arabia among them.",
    ["Arabian side: 66.7% Precambrian basement, 14.8% Cenozoic volcanic, 10.9% Quaternary cover", "African side: 36.7% basement, 26.8% Quaternary cover, 17.3% Cenozoic volcanic, 12.3% Mesozoic", "Geology mapped for 99.3% (Arabian) and 99.7% (African) of land cells"],
    "Each colour is a rock age (key beside the map): the youngest at the top of the list, Precambrian basement at the bottom.",
    "Data: Macrostrat serving the CGMW/BRGM 1:10,000,000 Geological Map of Africa; AWS Terrain Tiles (hillshade); Natural Earth. Map and analysis: Majed Turkistani.",
    "The geology is a generalised 1:10 million map and the window stops near 44 E, so this is the Red Sea region, not the whole peninsula.",
    "#geology #RedSea #Arabia #Nubian #tectonics", "Geological map of the Red Sea region with magenta basement rock on both coasts, yellow and green sedimentary areas and black volcanic fields, labelled Nubian Shield and Arabian Shield.")

add(4, "Clusters", "Where the Heat Gathers", "Insta-Day04-Clusters",
    "At a summer late-morning satellite pass, the Greater Toronto and Hamilton area is not one temperature but two. Red is a statistically significant hot spot, blue a cold one, and the red sprawls through Mississauga, Pearson Airport and downtown Toronto while tree-covered and farmed land stays cool. The gap between hot and cold clusters averages 9.9 degrees. Built-up land is a quarter of the area but two thirds of the hot spots.",
    ["Mean surface temperature: hot spots 38.4 C, cold spots 28.6 C (difference 9.9 C)", "Built-up land: 24.9% of the area, 67.6% of hot spots, 0.4% of cold spots", "Tree cover: 34.2% of the area, 18.1% of hot spots, 49.8% of cold spots"],
    "Red = hot spot, blue = cold spot; darker means more confident (90, 95, 99%, key beside the map). Pale grey = not significant.",
    "Data: Landsat 8/9 Collection 2 surface temperature (Microsoft Planetary Computer); ESA WorldCover 2021. Map and analysis: Majed Turkistani.",
    "This is skin temperature seen by a satellite, not the air temperature you feel, and the statistic is relative to the regional average.",
    "#UrbanHeat #Toronto #Hamilton #Landsat #remotesensing", "Map of the Toronto to Hamilton shoreline where large red areas of hot spots sit over the city and blue cold areas lie to the west, beside a pale Lake Ontario.")

add(5, "Sight", "What the Rim Can't See", "Insta-Day05-Sight",
    "Forty-five viewpoints along the rim of the Grand Canyon, and one question: how much of the canyon can anyone actually see from the edge? Orange is seen from many points, dark blue from none. Less than half of the canyon interior (46.7%) is visible from even one rim viewpoint, and only 3.8% from ten or more. Close to the rim you see most of it: 68% within 2 km of a viewpoint, but only 20% beyond 10 km.",
    ["45 rim viewpoints over a 20 m terrain grid", "46.7% of the canyon interior seen from at least 1 viewpoint, 11.7% from 5 or more, 3.8% from 10 or more; the most any cell sees is 25", "Seen share: 68% within 2 km of a viewpoint, 20% beyond 10 km"],
    "Colour = number of rim viewpoints with a clear line of sight to that spot (key under the map). Dark blue = hidden from all.",
    "Data: USGS 3DEP 1/3 arc-second DEM (Microsoft Planetary Computer); OpenStreetMap viewpoints (ODbL). Map and analysis: Majed Turkistani.",
    "A bare-earth model without trees; the viewpoint list is incomplete; 20 km is an assumed visual range.",
    "#GrandCanyon #viewshed #GIS #terrain #3DEP", "Shaded relief map of the Grand Canyon with a ramp from dark blue (hidden) to orange (visible from many rim viewpoints), with viewpoints labelled along both rims.")

add(6, "Vintage", "A Chart of the Red Sea", "Insta-Day06-Vintage",
    "A modern sea-floor model dressed as a Victorian sounding chart: fathoms instead of metres, hachures, rhumb lines and a compass rose. The Red Sea is a young ocean, and the chart shows it: broad shelves on both sides, a deep axial trough down the middle, and a strait at the southern end only 81 fathoms (149 m) deep at its sill. The deepest sounding is 1,545 fathoms, 2,825 m, at 19.61 N.",
    ["Red Sea area 458,453 km2; 40% shallower than 100 fathoms, 19% deeper than 500", "Deepest point 1,545 fathoms (2,825 m) at 19.61 N, 38.72 E", "Sill in the southern strait: 81 fathoms (149 m) at 13.73 N", "At 20 N the shelf is 16 km wide on the African side and 51 km on the Arabian side"],
    "Numbers in the sea are depths in fathoms. Fine hachure lines run down the slopes of the sea floor; the dashed frame is the chart border.",
    "Data: NOAA NCEI ETOPO 2022 (30 arc-second bedrock). Map and analysis: Majed Turkistani.",
    "The engraving style is imitation and the soundings are a jittered sample of a modern grid, not original survey lines.",
    "#vintagemap #bathymetry #RedSea #nauticalchart #ETOPO", "Sepia chart of the Red Sea in an old engraving style, with a compass rose, a decorative border, labelled coasts and tiny depth numbers across the sea.")

add(7, "10 minute map", "A Thread of Blue, a String of Cities", "Insta-Day07-10_minute_map",
    "A ten-minute map, nothing but Natural Earth: the Nile and the places that cling to it. Of the 55 populated places in Egypt and Sudan that I could test, 53% sit within 5 km of the river, and those towns hold 87% of the people living in the places tested. Only 9% of the people live more than 100 km away, even though 38% of the places do. The desert is large; the population is not.",
    ["55 places tested; 17 Lower Egypt places (8.5 million people) set aside because the Nile line ends at Cairo", "Within 5 km of the Nile: 53% of places, 87% of people", "Over 100 km away: 38% of places, 9% of people"],
    "Blue line = the Nile system. Dark dots = places within 10 km of it, rings = farther away; dot area is proportional to population.",
    "Data: Natural Earth 1:10m rivers, lakes and populated places. Map and analysis: Majed Turkistani.",
    "A small sample from a rank-selected list, using straight-line distance to a generalised river line.",
    "#Nile #Egypt #Sudan #NaturalEarth #10minutemap", "Narrow map of the Nile from Lake Victoria to the Mediterranean as a thick blue line with city names and circles whose sizes show population.")

add(8, "Utopia", "Five Squares for the Kingdom", "Insta-Day08-Utopia",
    "What would it take to power Saudi Arabia from the sun? This map is a scenario, not a plan: five equal squares, placed on the sunniest flat, unsettled land, would generate the Kingdom's 2024 electricity demand of 454.6 TWh. Together they would cover about 2,600 km2, roughly 0.14% of the country. Utopia, sized honestly.",
    ["228 GWp of solar in five equal squares", "About 2,600 km2, 0.14% of the Kingdom", "Demand covered: 454.6 TWh a year (2024, Ember)"],
    "Colour = long-term solar yield (kWh per kWp per day). Teal squares A to E = modelled solar sites; grey = too steep or settled.",
    "Data: Global Solar Atlas PVOUT (World Bank / Solargis); Ember; WorldPop; AWS Terrain Tiles; GADM. Map and analysis: Majed Turkistani.",
    "Annual energy only, no storage or grid; no protected-area or land-tenure screening; land use per MW is a US median.",
    "#SolarEnergy #SaudiArabia #renewables #energytransition #PVOUT", "Map of Saudi Arabia shaded orange by solar yield with five small teal squares labelled A to E marking modelled solar sites.")

add(9, "Urban / rural", "Toronto by Day: A Heat Island", "Insta-Day09-Urban_rural",
    "Drive out of Toronto on a summer day and the ground itself changes temperature. In midday Landsat images from four summers, land within 10 km of downtown averages 37.2 C, against 30.6 C at 40 to 60 km. The heat follows the surface, not the distance: built-up ground reads 39.0 C in the core and 38.0 C 40 to 60 km out, while cropland reads 30.4 C and tree cover 28.8 C.",
    ["Land within 10 km 37.2 C; 40-60 km away 30.6 C (core warmer on 82% of the 55 transects that reach land at both ends)", "Built-up ground: 39.0 C in the core, 38.0 C at 40-60 km", "Cropland 30.4 C, grassland 30.8 C, tree cover 28.8 C (40-60 km)", "Lake Ontario is 39% of the disc and is not analysed"],
    "Colour = land-surface temperature (26 to 44 C). Grey = no temperature value in the USGS product; pale blue = Lake Ontario. Rings are 10, 20, 40 and 60 km from the centre.",
    "Data: Landsat 8/9 Collection 2 surface temperature and reflectance (USGS); ESA WorldCover; OpenStreetMap. Map and analysis: Majed Turkistani.",
    "One midday overpass (median 12:03 EDT), summers 2021-2024; surface (skin) temperature, not air temperature, and no night view. 8% of the land has no temperature value (mostly the north-east); the 40-60 km ring holds towns such as Oshawa.",
    "#Toronto #UrbanHeat #Landsat #UrbanHeatIsland #remotesensing", "Circular heat map of Toronto and 60 km around it: oranges and dark reds across the built-up city and its suburbs, paler yellows in the countryside, grey patches of missing data to the north-east and pale blue Lake Ontario filling the south and east.")

add(10, "Prompting only", "A Warming Mediterranean, Documented", "Insta-Day10-Prompting_only",
    "Made by prompting alone, and kept honest by a trail of who decided what. Summer sea-surface temperature in the Mediterranean has risen 0.47 C per decade since 1982, from a basin mean of 24.8 C to 26.3 C. Almost nowhere is spared: 4,245 of 4,249 ocean cells show a statistically significant warming. The Gulf of Lion and the Ligurian Sea are warming fastest.",
    ["Basin mean July-September SST: 24.8 C to 26.3 C, +0.47 C per decade (1982-2025)", "4,245 of 4,249 cells warming significantly", "Fastest: Gulf of Lion and Ligurian Sea, 0.53 C per decade. Slowest: Aegean and off Tunisia, 0.41"],
    "Colour = warming trend in C per decade for each 0.25 degree cell (Theil-Sen slope). Faded cells are not statistically significant.",
    "Data: NOAA Optimum Interpolation SST v2.1 (NOAA PSL); Natural Earth. Map and analysis: Majed Turkistani.",
    "Yearly means are serially correlated, which makes the significance test optimistic; sensor changes in OISST are not corrected.",
    "#Mediterranean #SeaTemperature #ClimateChange #OISST #oceans", "Map of the Mediterranean Sea in oranges and reds showing warming trends per decade, deeper red in the western basin.")

add(11, "Sound", "Ripples Under the Flight Paths", "Insta-Day11-Sound",
    "Aircraft noise as luminous bands: each ring is 5 decibels louder as it nears the runways of O'Hare and Midway. Noise stretches along the flight paths, not around the airports, in long glowing arms. In this model, 263,900 people live in the 55 dBA band or louder, and 10,700 in the 65 dBA band or louder.",
    ["263,900 people at 55 dBA or more; 10,700 at 65 dBA or more", "Modelled 24-hour average aircraft noise (LAeq), 30 m grid, 2022"],
    "Brighter colours = louder. Solid white line = 65 dBA, dashed = 55 dBA.",
    "Data: BTS National Transportation Noise Map 2022; US Census 2020 blocks. Map and analysis: Majed Turkistani.",
    "A 24-hour average with no night penalty, so it is not the FAA's DNL 65 threshold; modelled, aircraft only; people are spread evenly inside census blocks.",
    "#noise #Chicago #aviation #OHare #publichealth", "Dark map around Chicago's O'Hare and Midway airports with purple-to-yellow bands of aircraft noise stretching out along runway directions.")

add(12, "Power", "Where Iceland Draws Its Power", "Insta-Day12-Power",
    "Iceland sits on the Mid-Atlantic Ridge and its electricity shows it. Orange glows are geothermal plants, blue are hydro, green are wind, all on a dark hillshade of volcanoes, glaciers and the 66 kV grid. Of the 2,893 MW of capacity tagged on OpenStreetMap, 72% is hydro and 28% geothermal. Geothermal plants sit a median 4 km from a Holocene volcano; random land is 36 km away.",
    ["72% hydro, 28% geothermal of 2,893 MW tagged capacity", "Geothermal plants: median 4 km from the nearest volcano (random land: 36 km)", "37% of the island lies within 10 km of a 66 kV or higher line", "Found, not assumed: hydro plants are not nearer glaciers than random land (44 km against 34)"],
    "Glow colour = type of plant; glow size = capacity. Triangles = Holocene volcanoes; pale areas = glaciers; lines = 66 kV and above.",
    "Data: OpenStreetMap power data (ODbL); Smithsonian Global Volcanism Program; Natural Earth; AWS Terrain Tiles. Map and analysis: Majed Turkistani.",
    "OpenStreetMap capacities are tagged, not official; volcanoes are points rather than a rift zone; no causal claim.",
    "#Iceland #geothermal #renewableenergy #hydropower #OpenStreetMap", "Dark relief map of Iceland with glowing orange, blue and green circles for power plants, white power lines and pale glaciers.")

add(13, "Interactions", "From Field to Bloom: The Maumee and Lake Erie", "Insta-Day13-Interactions",
    "Land and water in one picture. The ochre is cropland, 69% of the Maumee watershed's 17,009 km2, and 88% of that is corn and soy. The river carries it all to one place: the green glow at the mouth is how often satellites see a chlorophyll signal in western Lake Erie. Within 5 km of the river mouth, 61% of clear views show it; 14% at 20 km; 4% beyond 50 km.",
    ["Cropland 69% of the basin; 88% of it corn and soy", "Chlorophyll index at or above 0.10 on 61% of clear views within 5 km of the mouth, 14% at 20 km, 4% beyond 50 km", "Spearman correlation with distance -0.53, with a second peak at Sandusky Bay"],
    "Ochre = share of cropland; green = share of clear August-September views with a high chlorophyll index; blue lines = rivers.",
    "Data: USDA Cropland Data Layer 2021; Sentinel-2 L2A (Microsoft Planetary Computer); USGS WBD; OpenStreetMap; Natural Earth. Map and analysis: Majed Turkistani.",
    "The index is not calibrated and sediment can mimic it; the map shows co-location, not nutrient delivery.",
    "#LakeErie #algalbloom #agriculture #Sentinel2 #watershed", "Map of the Maumee River basin in ochre cropland flowing north-east into Lake Erie, where a green glow marks algal bloom frequency near the river mouth.")

add(14, "Borgesian map", "Manhattan, Building by Building", "Insta-Day14-Borgesian_map",
    "A map at the scale of the thing it maps, almost: every building in Manhattan, drawn at its own footprint and coloured by the decade it was completed, with no streets at all. The streets are the gaps. This is Lower Manhattan, where the old, irregular fabric below 14th Street meets the 1811 grid. North of 14th Street, 91% of edge length runs within 5 degrees of the grid; south of it, only 52%.",
    ["44,623 building footprints; 70% completed between 1880 and 1929", "30% of buildings south of 14th Street date from before 1900, against 19% north of it", "Edge alignment with the street grid: 91% north of 14th Street, 52% south"],
    "Each footprint is coloured by its decade of completion (key under the map). No street layer is drawn.",
    "Data: NYC Open Data, Building Footprints (NYC Office of Technology and Innovation). Map and analysis: Majed Turkistani.",
    "Construction years are often rounded (spikes at 1900, 1910, 1920), so decades are the honest unit; 1.6% of buildings have no year. This post shows the Lower Manhattan detail of the full poster.",
    "#NewYork #Manhattan #buildings #urbanhistory #opendata", "Dark map of Lower Manhattan with thousands of building footprints in bright colours by decade of construction and no street lines.")

add(15, "Inside out", "The Mountain Under the Mountain", "Insta-Day15-Inside_out",
    "The Himalaya and Tibet are held up from below. On the left, what you see: relief. On the right, what you do not: the depth of the crust's base, the Moho. Along 86 E it falls from about 47 km under the Ganges plain to about 61 km beneath the plateau, a root 4.3 times as deep as the surface is high. A simple floating-crust model predicts 62 km.",
    ["Moho about 47 km under the Ganges plain, 61 km under the plateau at about 5 km elevation", "A simple Airy isostasy model matches 61% of land cells in the window within 5 km", "Over 467 land cells R2 = 0.74, within 6 km (1 standard deviation)"],
    "Left: relief. Right: depth to the Moho (km). Line A to B marks the cross-section below, with crustal layers and the Moho.",
    "Data: CRUST1.0 (Laske, Masters, Ma and Pasyanos); AWS Terrain Tiles; Natural Earth. Map and analysis: Majed Turkistani.",
    "CRUST1 is a 1 degree interpolated model, itself informed by isostasy where data are sparse, so the agreement is not independent proof.",
    "#Himalaya #Tibet #geology #isostasy #CRUST1", "Two maps of the Himalaya and Tibet, relief and crustal depth, above a colourful cross-section of crustal layers and the Moho.")

add(16, "Collaborative map", "Eight Days to Put a City on the Map", "Insta-Day16-Collaborative_map",
    "Port-au-Prince before and after 12 January 2010: before the earthquake, two buildings were mapped on OpenStreetMap. By day 4 there were 1,048, by day 8 there were 6,916, with 263 mappers at work. By then the map covered 27% of residents; by 12 February, 39%; today, 71%, with 286,160 buildings. Six snapshots of a city being drawn into existence, one trace of a volunteer at a time.",
    ["2 buildings before the quake; 1,048 by 16 January; 6,916 by 20 January", "263 mappers by 20 January; 27% of residents covered by day 8, 39% by 12 February, 71% today", "286,160 buildings mapped today"],
    "Each panel is a date. Brighter = more mapped buildings per 250 m cell. Dark blue = people live there, but nothing is mapped yet. The marked point is the epicentre.",
    "Data: OpenStreetMap history via the ohsome API (HeiGIT); WorldPop 2010; USGS ComCat; Natural Earth. Map and analysis: Majed Turkistani.",
    "Counts measure mapped coverage, not true building numbers; later maintenance edits are included in mapper counts.",
    "#Haiti #OpenStreetMap #HOT #crisismapping #volunteers", "Six dark maps of Port-au-Prince and Leogane in a grid, filling with bright yellow and orange building clusters from the day of the 2010 earthquake to 2026.")

add(17, "Light & dark", "Dark From Orbit", "Insta-Day17-Light_and_dark",
    "Africa at night, with a twist: blue means lots of people but almost no light. Half of the continent's 1.53 billion people (50%) live where the night-time glow is below 0.1 nW/cm2/sr, and 510 million of them live at densities above 100 per km2. Chad (83%), Ethiopia and Madagascar (80%) are the darkest by share; Algeria (3%) and Egypt (0%) the brightest. Only 34% of Africans live in clearly lit places.",
    ["1.53 billion people; 50% in cells with night light below 0.1 nW/cm2/sr (47-61% across thresholds from 0.05 to 1)", "510 million people at 100 or more per km2 are dark", "Dark share: Chad 83%, Ethiopia 80%, Madagascar 80%, Algeria 3%, Egypt 0%"],
    "Colour mixes two things: blue = many people, little light; gold and white = brightly lit; the 3 x 3 key beside the map gives the share of people in each class.",
    "Data: annual night-time light 2025 v2 (Chen et al., Harvard Dataverse); WorldPop R2025A; Natural Earth. Map and analysis: Majed Turkistani.",
    "A harmonised product, not raw VIIRS, so faint light may be suppressed; light is not the same as access to electricity.",
    "#Africa #nightlights #electricity #population #VIIRS", "Black map of Africa with vivid blue showing populated but dark areas and gold and white lights around cities, with a bivariate key to the right.")

add(18, "NULL", "The Air Nobody Measures", "Insta-Day18-NULL",
    "A map of what is missing: the places with polluted air and no monitor to prove it. Hatching marks populated land where fine-particle pollution is above 5 micrograms per cubic metre and no OpenAQ monitor lies within 50 km. By that rule 68% of the world's 8.06 billion residents are out of range, and 2.4 billion of them breathe more than 35. Five countries hold 84% of monitors and 8% of residents.",
    ["68% of 8.06 billion residents live more than 50 km from an OpenAQ PM2.5 monitor (68-80% with stricter rules)", "2.4 billion above 35 micrograms per cubic metre and out of range", "India 1,254 million and China 1,246 million are above the guideline and out of range", "Five countries hold 84% of monitors and 8% of residents"],
    "Orange hatching = above 5 and no monitor within 50 km; crimson hatching = above 35 and no monitor; grey = monitored; dots = monitors.",
    "Data: OpenAQ public archive (2023); ACAG annual PM2.5 (V6.GL.02.04); WorldPop R2025A; Natural Earth. Map and analysis: Majed Turkistani.",
    "This maps the OpenAQ archive, not every instrument in the world; reference and low-cost sensors are not separated; pollution and population grids are modelled.",
    "#airquality #PM25 #OpenAQ #globalhealth #pollution", "World map in muted tones with orange and crimson hatching over large populated regions of Africa, India and China where air pollution is high and no monitors exist.")

add(19, "Smell", "Downwind of the Ship Channel", "Insta-Day19-Smell",
    "Not a smell map, a screening map: where reported hydrogen sulfide would drift when the summer wind blows. Twenty-two facilities released 180,600 lb to air in 2024, and five of them account for 76%. The wind comes from the south-east to south about half of summer hours, so the haze leans north-north-west across the Ship Channel area. 1.03 million of the area's 4.92 million residents live within 10 km of a facility.",
    ["22 facilities, 180,600 lb of hydrogen sulfide to air in 2024; five facilities = 76%", "1.03 million of 4.92 million residents within 10 km of a facility", "Rankings are stable: rank correlation 0.96 using 2023 data and 0.98 with a single airport's wind"],
    "Yellow-green haze = screening index (relative); contour lines at 0.01, 0.03 and 0.1; dots = facilities, area proportional to pounds released; grey squares = population.",
    "Data: EPA Toxics Release Inventory 2024; Iowa Environmental Mesonet wind; US Census 2020; OpenStreetMap; Natural Earth. Map and analysis: Majed Turkistani.",
    "A screening index, not a measurement of smell; not checked against complaints or monitors; ground-level plume only, with no terrain or sea-breeze.",
    "#Houston #airquality #environment #wind #TRI", "Map of the Houston Ship Channel and Texas City with a yellow-green haze drifting north-west from labelled industrial facilities over grey population squares.")

add(20, "Hexagons", "A Honeycomb of Embers", "Insta-Day20-Hexagons",
    "California in 1,521 hexagons, each one glowing as hot as it has burned. A hexagon's size is the share of its land inside a mapped wildfire perimeter since 1950; its colour is how many times it burned. Overall 23.8% of the state has burned, 7.8% twice or more. Since 2000, 18.2% of California has burned, and 29% of that had burned before. The hottest hexagons, near Monterey, Chico and Los Angeles, have burned about 2.6 to 3.0 times over.",
    ["23.8% of California inside a mapped wildfire perimeter since 1950; 7.8% twice or more; 2.2% three times or more", "18.2% burned since 2000, and 29% of that had already burned between 1950 and 1999", "Recorded burned area: 8-13 thousand km2 per decade in the 1950s-1990s, 26-35 thousand since 2000"],
    "Hexagon area = share burned (10%, 50%, 100% in the key); colour = how many times burned; numbers 1-6 mark the hottest hexagons.",
    "Data: CAL FIRE FRAP historic fire perimeters; Natural Earth; H3 hexagons. Map and analysis: Majed Turkistani.",
    "Record keeping before about 1980 is patchy and favours large fires; perimeters include unburned islands.",
    "#California #wildfire #H3 #fire #dataviz", "Dark map of California made of glowing orange hexagons whose size and brightness show how much and how often land has burned, with six numbered hot spots.")

add(21, "OpenStreetMap", "A Compass of Streets", "Insta-Day21-OpenStreetMap",
    "Twelve cities, each as a compass: the streets within 3 km of the centre, with a ring of wedges for the share of street length pointing in each direction. Chicago is the most ordered, with 77% of its street length in just four bearing bins. Tokyo is the most disordered, at the other end. A plan is not a grid, and the compass shows the difference at a glance.",
    ["Entropy (nats): Chicago 2.32, Hamilton 2.85, Manhattan 2.94, Toronto 3.01, Riyadh 3.02, Venice 3.16, Barcelona 3.20, Jeddah 3.21, Rome 3.27, Cairo 3.35, Brasilia 3.36, Tokyo 3.39 (maximum 3.58)", "The ranking holds (rank correlation 0.97) without pedestrian ways and at a 2 km radius (0.89)"],
    "Each wedge = share of street length in a 10 degree bearing bin. Short, even wedges = a street pattern with no dominant direction. Numbers = ranking from most to least ordered.",
    "Data: OpenStreetMap contributors (ODbL), through an Overpass mirror. Map and analysis: Majed Turkistani.",
    "Centres and the 3 km radius are my choices; OpenStreetMap completeness differs by city; entropy ignores density and street hierarchy.",
    "#OpenStreetMap #urbanform #streetnetworks #cities #OSM", "Twelve circular street maps arranged in a grid, each ringed by bars showing the directions of its streets, from Chicago to Tokyo.")

add(22, "Projections", "How Big Is Greenland, Really?", "Insta-Day22-Projections",
    "The same sixty circles on four maps of one sphere. On the globe they are all the same size. On Mercator, Greenland is drawn at 108% of Africa's area; in truth it is 7%. Antarctica swells to 853% of Africa; the true figure is 41%. The equal-area maps keep the sizes honest and bend the shapes instead: the angles stretch by 29 degrees on average in Equal Earth and 49 degrees in Lambert.",
    ["Greenland as a share of Africa: 108% Mercator, 14% Robinson, 7% in both equal-area maps (and in truth)", "Antarctica: 853% in Mercator (cut at 85 S), 93% in Robinson, 41% equal-area (truth)", "Area scale spread over 95% of the Earth: Mercator 18x, Robinson 2.2x, equal-area 1x", "Mean angular deformation: Mercator 0, Robinson 21, Equal Earth 29, Lambert 49 degrees"],
    "Each circle has the same 6 degree radius on the globe. If it stays round, the projection keeps local shape; if it grows or shrinks, it distorts area. Colour = area on the map relative to true.",
    "Data: Natural Earth 1:110m countries; computed Tissot circles. Map and analysis: Majed Turkistani.",
    "Sphere, not ellipsoid; Mercator is cut at 85 degrees so its Antarctica depends on the cut; each panel is fitted to its own box.",
    "#maps #projections #Mercator #cartography #Greenland", "Four world maps in different projections covered by identical circles that grow or shrink, with Greenland, Africa and Antarctica highlighted.")

add(23, "Taste", "Will the Coffee Belt Survive Mid-Century?", "Insta-Day23-Taste",
    "Arabica likes it mild: a mean of 18 to 23 C, 1,200 to 2,500 mm of rain, and a mild winter (coldest-month minimum of at least 5 C). Today 4.80 million km2 of the tropics fits that envelope. By mid-century under a moderate-emissions scenario, 45% of it is lost in at least four of five climate models, and nearly all the loss (99%) is heat, not rain. The new suitable ground, 0.87 million km2, is much smaller than what disappears.",
    ["4.80 million km2 suitable today; 45% lost in at least 4 of 5 models, 16% split; 0.87 million km2 newly suitable", "Single models lose between 39% and 66%; 99% of the loss is from heat", "The envelope holds at 7 of 14 well-known districts (10 of 14 with a 15-24 C band)"],
    "Dark brown = stays suitable; light brown = models split; red = lost; green = newly suitable; beige = outside the envelope. Boxes mark the zoom windows below.",
    "Data: WorldClim 2.1 (1970-2000) and CMIP6 downscaled data, SSP2-4.5 2041-2060, five models; Natural Earth. Map and analysis: Majed Turkistani.",
    "A climate screen, not a production forecast; 10 arc-minute cells average away mountains, where coffee often grows; five models and one scenario do not span the uncertainty.",
    "#coffee #ClimateChange #agriculture #Arabica #CMIP6", "World strip map of the tropics showing coffee suitability in browns and reds with four enlarged windows of Central America, Brazil, East Africa and Southeast Asia.")

add(24, "Network", "A River Is a Tree of 380,000 Streams", "Insta-Day24-Network",
    "The Amazon seen as a graph: 744,786 river reaches that all drain to one mouth, which delivers 205,600 cubic metres every second. Line width and brightness grow with flow. The big picture is lopsided in a lovely way: the biggest rivers (orders 8 to 10) make up only 0.8% of the river length but carry 85% of the flow-times-length; the smallest (orders 1 to 3) are 87% of the length and 0.5% of the flow-times-length.",
    ["744,786 reaches drain to the mouth, 379,915 of them headwaters; 2.06 million km of river", "Ten tributary mouths deliver 72% of the mouth discharge", "Orders 8-10 = 0.8% of length, 85% of flow x length; orders 1-3 = 87% of length, 0.5% of flow x length"],
    "Line width and brightness = modelled discharge. The ten largest tributaries are named with their share of the mouth flow.",
    "Data: HydroRIVERS v1.0 (HydroSHEDS; Lehner and Grill 2013); Natural Earth (names). Map and analysis: Majed Turkistani.",
    "Discharge is modelled with substantial error; source counts depend on the 10 km2 mapping threshold; the main stem uses my largest-area rule.",
    "#Amazon #rivers #hydrology #networkscience #HydroSHEDS", "Black map of the Amazon basin with glowing white and teal rivers branching like a tree, the main river brightest and widest, with named tributaries.")

add(25, "Is this a map?", "Seventy Lines Make the Alps", "Insta-Day25-Is_this_a_map",
    "Is a stack of lines a map? Seventy west-east elevation profiles of the Alps, 5.65 km apart, exaggerated six times. Nothing else, and yet Mont Blanc, the Monte Rosa and the Finsteraarhorn stand out, and the Po plain lies flat below. How few lines would do? With 70, rebuilding the surface gives an R2 of 0.94, and 65% of the ground within 100 m; with only 10 lines the typical error is 429 m.",
    ["70 profiles reproduce the surface with R2 0.94; 65% of ground within 100 m", "RMS error falls from 429 m with 10 lines to 66 m with 280", "A nearest profile sees a named summit at 81% of its height on average"],
    "Each line is the elevation along one west-east cut; higher ground lifts the line. Labels are summits (DEM heights).",
    "Data: Copernicus DEM GLO-30 (ESA / Airbus), AWS Open Data. Map and analysis: Majed Turkistani.",
    "A surface model averaged to 100-200 m lowers narrow summits; summit positions are approximate; the exaggeration is artistic.",
    "#Alps #terrain #ridgeline #joyplot #generativeart", "Pale lines on a near-black background, stacked like a ridgeline plot, showing the Alps as peaks, with labelled summits like Mont Blanc and the flat Po plain below.")

add(26, "Water", "Where the Aral Sea Went", "Insta-Day26-Water",
    "In 1960 the Aral Sea held about 68,000 km2 of water. This map reads that shoreline from the terrain (67,753 km2) and asks what became of it. Of the area that was permanent water in 1984-1999, 83% (33,366 km2) was land by 2000-2021, and only 9% is still permanent water. A sea the size of a small country, drawn here as a sheet of dried bed.",
    ["1960 sea area from the terrain: 67,753 km2 (published: 68,000; 61,600-72,400 for a plus or minus 1.5 m datum shift)", "40,286 km2 was permanent water in 1984-1999; 83% of it was land in 2000-2021", "Only 9% remained permanent water"],
    "Colours show how each pixel changed between 1984-1999 and 2000-2021 (see the key). The outline is the 1960 shoreline reconstructed from elevation.",
    "Data: JRC Global Surface Water v1.4 (Pekel et al. 2016); Copernicus DEM GLO-30; Natural Earth. Map and analysis: Majed Turkistani.",
    "The 1960 level comes from a secondary source and datums differ; the water record starts in 1984 so earlier drying cannot be dated; relief is exaggerated 30 times.",
    "#AralSea #waterloss #remotesensing #CentralAsia #JRC", "Map of the former Aral Sea in Uzbekistan and Kazakhstan showing which areas stayed water or became land between two time periods, over shaded relief.")

add(27, "New tool", "Harrat Rahat in Relief", "Insta-Day27-New_tool",
    "A new tool for the series: a software 3-D renderer, rayvertex, with shadows and ambient occlusion, pointed at Harrat Rahat, the lava field south-east of Madinah. The pictured 80 by 80 km tile is drawn ten times taller than life. Below it, 168 cone-like hills found by shape in a 210 by 165 km window: median relief 114 m, the tallest 355 m. Do they line up in one direction? Not clearly (p = 0.06).",
    ["168 cone-like hills in 210 x 165 km (38 in the 3-D tile); median relief 114 m, tallest 355 m, median flank slope 10 degrees", "Nearest-neighbour bearings favour 138 degrees but are not significant (resultant length 0.15, p = 0.06, 133 pairs)", "8 of 9 test points fall on a 1:10 million map of Cenozoic basalt, 2.6-23 million years old"],
    "Top: oblique 3-D view with numbered cones (the six tallest). Bottom: hillshade of the whole window; orange circles = cone-like hills, circle size = relief; the box is the 3-D tile.",
    "Data: Copernicus DEM GLO-30 (ESA / Airbus); Macrostrat (geology check). Map and analysis: Majed Turkistani. Tool: rayvertex (R).",
    "Cone-like hills are found by shape, so they may include inselbergs and nothing is dated; I planned rayshader, but it would not install here, so I used rayvertex; relief is exaggerated 10 times.",
    "#Harrat #SaudiArabia #3Dmap #rstats #volcanic", "A grey 3-D relief of a lava field tilted to show shadows, with six numbered hills, above a hillshade map with orange circles marking cone-shaped hills.")

add(28, "Feeling", "How an August Feels Around Arabia", "Insta-Day28-Feeling",
    "The thermometer and the body disagree. The hottest August air is inland, up to 52 C near the head of the Gulf, but the heaviest air hugs the Gulf and the Red Sea, where heat meets humidity. This map shows the wet-bulb temperature, the number that limits how well sweat can cool you: the northern Gulf reaches 32.2 C on an average August's worst day. The two rankings share no cell in their top 5%. In an average August, Abu Dhabi spends about 450 hours above 28 C wet-bulb; Riyadh, none.",
    ["Highest wet-bulb 32.2 C in the Gulf, where the air is only 35.6 C; hottest air 52.0 C at the head of the Gulf, where wet-bulb is 25.3 C", "58 cells average at least 30.5 C on their worst day; none reach 35 C", "Hours at or above 28 C wet-bulb in August: Abu Dhabi 450, Dubai 299, Doha 166, Dammam 151, Jizan 128, Kuwait City 37, Jeddah 10, Riyadh 0"],
    "Deeper crimson = higher wet-bulb temperature on the average August's hottest day (2015-2024). The scale ends at 35 C, the theoretical limit; 30.5 C marks the mean limit found in a laboratory study of young healthy adults.",
    "Data: NASA POWER (MERRA-2), daily and hourly, August 2015-2024; Natural Earth. Wet-bulb: Stull 2011. Map and analysis: Majed Turkistani.",
    "The daily wet-bulb is an estimate checked against hourly values (bias -0.2 C); 50-70 km cells smooth extremes, so real peaks are likely higher; the thresholds are laboratory means and not advice for vulnerable people.",
    "#heat #wetbulb #Arabia #climate #humidity", "Crimson map of the Arabian Peninsula where the Gulf coast, the Red Sea coast and Yemen's lowlands are darkest, with cities labelled and a colour bar for wet-bulb temperature.")

add(29, "Raster", "Arctic Sea Ice in 25 km Pixels", "Insta-Day29-Raster",
    "The raster is the map. Each square is a 25 km pixel of sea-ice concentration, and the squares on this page span 1979 to 2024. September ice covered 7.05 million km2 in 1979; in 2024, 4.35 million: 2.70 million km2, or 38%, gone. The pixel view shows where: 86% of the lost area is on the Pacific half of the Arctic, only 7% between 60 W and 60 E. The little grid on the right is a real window of 10 by 10 pixels, with each pixel's change printed in it.",
    ["Extent: 7.05 million km2 (1979) to 4.35 (2024), 38% less; record low 3.57 in 2012", "Trend -0.74 million km2 per decade, or -11.6% of the 1981-2010 mean", "4,565 pixels (2.92 million km2) fell below 15% ice; mean concentration inside the ice edge 75% to 66%"],
    "A and B: ice concentration (dark = open water, white = full ice; grey circle = the area the satellite cannot see at the pole). C: change in points of concentration. D: one 250 km window, pixel by pixel.",
    "Data: NOAA/NSIDC Sea Ice Index v4.0 (G02135), 1979-2026. Map and analysis: Majed Turkistani.",
    "Concentration, not thickness or age; one September a year; the grey pole hole is not measured; the published series changes source dataset in 2025.",
    "#SeaIce #Arctic #ClimateChange #NSIDC #raster", "Four panels of the Arctic: white and blue ice in September 1979 and 2024, a change map in dark blue, and a 10 by 10 grid of numbers showing the change in each 25 km pixel.")

add(30, "Pen & paper", "Hamilton: the escarpment drawn by hand", "Insta-Day30-Pen_and_paper",
    "I end the series in Hamilton, the Waterfall Capital of the World, with a map I drew by hand in pen and coloured pencil. The Niagara Escarpment runs through the city, splitting it into an upper plateau and a lower plain, and the waterfalls gather along it.",
    ["Eight waterfalls numbered on the map", "The colour ramp runs from 80 m to 300 m", "The cross-section stretches heights 15 times"],
    "Black lines follow the shape of the ground; short strokes mark steep slopes; blue lines are streams; the red dashed line is the cross-section drawn below the map.",
    "Hand-drawn by Majed Turkistani. Reference data: Copernicus DEM GLO-30 (ESA / Airbus); OpenStreetMap contributors (ODbL).",
    "A freehand sketch, not a survey: positions and shapes are approximate.",
    "#Hamilton #Ontario #waterfalls #NiagaraEscarpment #handdrawnmap", "A map of Hamilton, Ontario drawn by hand in pen and coloured pencil, with the escarpment, blue streams, Lake Ontario, numbered waterfalls and a cross-section beneath.")

# ------------------------------------------------------------------
doc = Document()
sec = doc.sections[0]
sec.left_margin = sec.right_margin = Cm(2.2); sec.top_margin = sec.bottom_margin = Cm(2.0)
st = doc.styles["Normal"]; st.font.name = "Calibri"; st.font.size = Pt(11)
st.element.rPr.rFonts.set(qn("w:eastAsia"), "Calibri")

def para(text="", bold=False, italic=False, size=None, color=None, space_after=4, style=None):
    p = doc.add_paragraph(style=style) if style else doc.add_paragraph()
    r = p.add_run(text); r.bold = bold; r.italic = italic
    if size: r.font.size = Pt(size)
    if color: r.font.color.rgb = RGBColor(*color)
    p.paragraph_format.space_after = Pt(space_after)
    return p

def labelled(label, text, color=(0x55, 0x55, 0x55)):
    p = doc.add_paragraph(); p.paragraph_format.space_after = Pt(3)
    r = p.add_run(label + "  "); r.bold = True; r.font.size = Pt(9.5); r.font.color.rgb = RGBColor(*color)
    r2 = p.add_run(text); r2.font.size = Pt(10.5)

doc.add_heading("#30DayMapChallenge 2026: Instagram captions", 0)
para("Flavour text for the 30 square posts (1080 x 1080 px, files named Insta-DayNN-Theme.png in the outputs folder). Each page holds the pieces to paste into an Instagram post: a hook-and-story caption, the numbers behind it, how to read the map, the credit line, one honest caveat, hashtags and a text description for accessibility.", space_after=6)
para("How to use it: paste the Caption, then the Credit line, then the Hashtags. The Numbers, the Reading guide and the Honest note are for a carousel text slide, a reply to a comment or a story. Every figure comes from the scripts' own output (STATUS.md and docs/metadata); nothing here is estimated by eye.", italic=True, space_after=6)
para("Two things to know. The squares carry only the title and the map, with a compact legend where the map cannot be read without one; everything else is on these pages. And Day 14 and Day 28 are single views of larger designs: Day 14 is the Lower Manhattan detail of the poster; Day 28 shows only the wet-bulb map (the thermometer map is described in the caption).", space_after=10)

t = doc.add_table(rows=1, cols=3); t.style = "Light Grid Accent 1"
h = t.rows[0].cells; h[0].text = "Day"; h[1].text = "Post title"; h[2].text = "File"
for d in D:
    c = t.add_row().cells; c[0].text = f"{d['day']:02d} {d['theme']}"; c[1].text = d["title"]; c[2].text = d["stem"] + ".png"
for row in t.rows:
    for c in row.cells:
        for p in c.paragraphs:
            for r in p.runs: r.font.size = Pt(9)

for d in D:
    doc.add_page_break()
    doc.add_heading(f"Day {d['day']:02d} - {d['theme']}", 1)
    para(d["title"], bold=True, size=14, space_after=2)
    para("File: " + d["stem"] + ".png", italic=True, size=9, color=(0x66, 0x66, 0x66), space_after=8)
    labelled("CAPTION", "")
    para(d["caption"], size=11.5, space_after=8)
    labelled("THE NUMBERS", "")
    for n in d["numbers"]:
        p = doc.add_paragraph(style="List Bullet"); p.add_run(n).font.size = Pt(10.5); p.paragraph_format.space_after = Pt(1)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    labelled("HOW TO READ IT", d["read"])
    labelled("CREDIT LINE", d["credit"])
    labelled("HONEST NOTE", d["note"])
    labelled("HASHTAGS", BASE_TAGS + " #Day%02d %s" % (d["day"], d["tags"]))
    labelled("ALT TEXT", d["alt"])

out = "outputs/Instagram_captions.docx"
doc.save(out)
print("saved", out, "with", len(D), "days")
