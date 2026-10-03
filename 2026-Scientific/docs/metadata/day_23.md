# Day 23: Taste

- **Map title:** Will the Coffee Belt Survive Mid-Century?
- **Study area:** Tropics and subtropics, 35 S to 35 N, all longitudes
- **Scientific question:** Which regions currently meet Arabica's climatic envelope, and how much suitable area is projected to be lost by mid-century?
- **Main dataset:** WorldClim 2.1 bioclimatic variables (bio1, bio6, bio12), 1970-2000, 10 arc-minutes (Fick and Hijmans 2017), geodata.ucdavis.edu
- **Secondary datasets:** WorldClim CMIP6 downscaled bioclimatic variables, SSP2-4.5, 2041-2060, five models (ACCESS-CM2, MRI-ESM2-0, MIROC6, CanESM5, IPSL-CM6A-LR); Natural Earth 1:110m countries
- **Analysis date:** 2026-10-03
- **Observation period:** baseline 1970-2000; scenario 2041-2060 (SSP2-4.5)
- **CRS:** Analysis in lon/lat (EPSG:4326) with spherical cell areas from terra::cellSize; map in +proj=eqearth +lon_0=0 +R=6371008.800000 +units=m +no_defs
- **Spatial resolution:** 10 arc-minutes (about 18 km at the equator)
- **Software:** R version 4.5.2 (2025-10-31)
- **Main packages:** terra, sf, ggplot2, patchwork, ragg
- **Output dimensions:** 8 x 10 in @ 300 dpi
- **Limitations:** Rule-based climate envelope, not a validated model or a production map: mean annual temperature 18-23 C (Camargo 1985; Teketay 1999, as quoted by Frontiers in Plant Science 2020, doi 10.3389/fpls.2020.01113; DaMatta and Ramalho 2006 give an optimum of 18-21 C), annual rainfall 1200-2500 mm (a deliberately broad band over values I found in sources that disagree: 1200-1800, 1250-2500, 1400-2000, 1500-2500 mm; I did not locate one authoritative citation), and a coldest-month mean minimum of at least 5 C that is my own screening choice. The envelope holds at 7 of 14 well-known Arabica districts (approximate locations I chose; 10 with a wider 15-24 C band) and misses cool highland districts (Yirgacheffe 16.0 C, Nyeri 16.4 C, Tarrazu 15.8 C at their 10-arcmin cells) and Saudi Arabia's irrigated Jazan terraces (25.5 C, 110 mm), because a 10-arcmin cell averages away mountains. Five of the available CMIP6 models and one scenario (SSP2-4.5) do not span the uncertainty; two of the five (CanESM5, IPSL-CM6A-LR) are high-sensitivity models. Single-model losses range from 39% to 66% of today's area; the headline 45% is the share lost in at least four of five models. WorldClim's future surfaces are statistically downscaled changes added to the same baseline. Soil, elevation, frost frequency, dry-season length, rainfall seasonality, disease (leaf rust), irrigation, shade, breeding and CO2 effects are not modelled. 'Newly suitable' land is climatically fitting only; it may be unsuitable for other reasons, or already used. Country rankings are by area meeting the climate envelope, not by coffee production (Angola, DR Congo and Zambia rank high on climate alone).
