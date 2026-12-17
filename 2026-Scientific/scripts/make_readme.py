#!/usr/bin/env python3
"""Builds the gallery thumbnails (docs/gallery/) and the two README files from docs/metadata/day_XX.md.
Run from the repository root:  python3 2026-Scientific/scripts/make_readme.py   (Pillow, or macOS sips, for the thumbnails)
"""
import glob, os, re
import subprocess
try:
    from PIL import Image
except ImportError:
    Image = None          # fall back to macOS sips

ED = "2026-Scientific"
SRC = {  # short data credit for each day (full lists are in docs/metadata/day_XX.md and docs/data_log.csv)
 1: "USGS ComCat earthquakes", 2: "IBTrACS v04r01 (NOAA)", 3: "CGMW/BRGM 1:10M geology via Macrostrat", 4: "Landsat 8/9 surface temperature; ESA WorldCover",
 5: "USGS 3DEP DEM; OpenStreetMap", 6: "NOAA ETOPO 2022", 7: "Natural Earth", 8: "Global Solar Atlas; Ember; WorldPop", 9: "Landsat 8/9; ESA WorldCover",
 10: "NOAA OISST v2.1", 11: "BTS aviation noise 2022; US Census 2020", 12: "OpenStreetMap; Smithsonian GVP", 13: "USDA CDL; Sentinel-2; USGS WBD",
 14: "NYC Open Data building footprints", 15: "CRUST1.0; AWS Terrain Tiles", 16: "OpenStreetMap history (ohsome); WorldPop", 17: "Annual night-time light v2; WorldPop",
 18: "OpenAQ archive; ACAG PM2.5; WorldPop", 19: "EPA TRI 2024; Iowa Mesonet wind; US Census", 20: "CAL FIRE FRAP perimeters; H3", 21: "OpenStreetMap",
 22: "Natural Earth; computed Tissot circles", 23: "WorldClim 2.1; CMIP6 (5 models)", 24: "HydroRIVERS v1.0", 25: "Copernicus DEM GLO-30", 26: "JRC Global Surface Water; Copernicus DEM",
 27: "Copernicus DEM GLO-30; Macrostrat", 28: "NASA POWER (MERRA-2)", 29: "NOAA/NSIDC Sea Ice Index v4", 30: "Hand drawing; reference: Copernicus DEM GLO-30, OpenStreetMap"}

def meta(d):
    t = open(f"{ED}/docs/metadata/day_{d:02d}.md", encoding="utf-8").read()
    g = lambda k: (re.search(r"\*\*%s:\*\* (.*)" % k, t) or [None, ""])[1].strip()
    return dict(theme=re.search(r"# Day \d+: (.*)", t).group(1).strip(), title=g("Map title"), q=g("Scientific question"), area=g("Study area"))

os.makedirs(f"{ED}/docs/gallery", exist_ok=True)
rows = []
for d in range(1, 31):
    m = meta(d)
    sq = glob.glob(f"{ED}/outputs/Insta-Day{d:02d}-*.png")[0]
    full = [f for f in glob.glob(f"{ED}/outputs/day_{d:02d}_*.png") if "detail" not in f][0]
    script = [f for f in glob.glob(f"{ED}/scripts/day_{d:02d}_*") if f.endswith((".R", ".py"))][0]
    th = f"{ED}/docs/gallery/day_{d:02d}.jpg"
    if Image:
        im = Image.open(sq).convert("RGB"); im = im.resize((480, 480), Image.LANCZOS); im.save(th, quality=84, optimize=True)
    else:
        subprocess.run(["sips", "-Z", "480", "-s", "format", "jpeg", "-s", "formatOptions", "84", sq, "--out", th], check=True, capture_output=True)
    rows.append(dict(d=d, sq=os.path.relpath(sq, ED), full=os.path.relpath(full, ED), script=os.path.relpath(script, ED), th=os.path.relpath(th, ED), **m))

def cell(r, base):
    p = lambda x: x if base == ED else f"{ED}/{x}"
    return f"[<img src=\"{p(r['th'])}\" width=\"250\">]({p(r['full'])})<br>**Day {r['d']:02d} · {r['theme']}**<br><sub>{r['title']}</sub>"

def grid(base, ncol=3, picks=None):
    rs = [r for r in rows if picks is None or r["d"] in picks]
    out = ["| " + " | ".join([" "] * ncol) + " |", "|" + " --- |" * ncol]
    for i in range(0, len(rs), ncol):
        line = [cell(r, base) for r in rs[i:i + ncol]]
        out.append("| " + " | ".join(line + [" "] * (ncol - len(line))) + " |")
    return "\n".join(out)

table = ["| Day | Theme | Map | Question | Main data | Script |", "|--:|---|---|---|---|---|"]
for r in rows:
    q = r["q"].rstrip("?") + "?"
    table.append(f"| {r['d']:02d} | {r['theme']} | [{r['title']}]({r['full']}) | {q} | {SRC[r['d']]} | [`{os.path.basename(r['script'])}`]({r['script']}) |")

STATUS = "**Status:** complete. All 30 maps were made for the challenge, which ran 1-30 November 2026."

sci = f"""# 30DayMapChallenge 2026: Scientific Cartography edition

Thirty reproducible maps for the November 2026 [#30DayMapChallenge](https://30daymapchallenge.com/), each answering a real environmental, geological, climatic, ecological or urban question with open data, drawn from places around the world (Japan, the Atlantic, the Red Sea and Arabia, Toronto and Hamilton, the Alps, the Amazon, the Arctic and more) rather than one country. Days 1-29 are made in R; Day 30 is drawn by hand.

{STATUS}

{grid(ED)}

*Click a thumbnail for the full 8 x 10 in map (300 dpi). Square 1080 x 1080 px versions for Instagram are in `outputs/Insta-DayNN-Theme.png`.*

## The 30 maps

{chr(10).join(table)}

## How each map is made

* **One question per map**, stated in `docs/metadata/day_XX.md` together with the data, the projection, the resolution and the limitations.
* **Real data only.** Every download is logged in [`docs/data_log.csv`](docs/data_log.csv) (date, file, URL, note). Nothing is invented, and every limitation is stated on the map or in its metadata.
* **AI assistance, stated openly.** The R scripts for Days 1-29 were written with Claude (Anthropic's AI assistant) as a coding partner, working from a brief and approved one day at a time by Majed Turkistani. Day 30 is drawn by hand, with no AI in the drawing; the script for it only crops and cleans the photo.
* **A footer on every computer-made map:** `#30DayMapChallenge 2026 | Day XX: Theme`, the data credit, and `Map and analysis: Majed Turkistani`.
* **Honest statistics.** Where a result is not significant (for example the Day 27 vent alignment) the map says so; where a threshold is my own choice it is labelled as such.
* [`STATUS.md`](STATUS.md) records, day by day, what was built, the numbers, the known issues and what changed from the plan in [`docs/00_overall_plan.md`](docs/00_overall_plan.md).

## Repository layout

```
{ED}/
├── scripts/
│   ├── utils.R                 shared helpers: paths, projections, palettes, theme, save_map(), save_insta(), metadata writer
│   ├── day_XX_<theme>.R        one script per day (data, analysis, map, metadata)
│   ├── day_XX_fetch_*.sh       helpers that stream DEM / climate / ice windows with GDAL or curl (Day 18 also has a Python crawler)
│   ├── make_instagram_captions.py   builds outputs/Instagram_captions.docx
│   └── make_readme.py          builds the gallery and these README files
├── outputs/                    8 x 10 in maps (day_XX_*.png), Instagram squares (Insta-DayNN-*.png), captions .docx
├── docs/
│   ├── metadata/day_XX.md      question, data, CRS, resolution, software, limitations
│   ├── data_log.csv            every download
│   ├── gallery/                thumbnails used in this README
│   └── 0*_*.md                 the original plan and scored concepts
├── data/                       empty skeleton: raw and processed data are not stored in git
└── STATUS.md                   progress log
```

## Reproduce a map

Requirements: R 4.5 or newer (developed on 4.6.1), GDAL command-line tools (`gdalwarp`, `gdalbuildvrt`; Days 25, 26, 27 and 30), `curl`, Python 3 with python-docx (caption document) and Pillow or macOS `sips` (thumbnails), used only by the two helper scripts. R packages used:
`sf`, `terra`, `dplyr`, `tidyr`, `ggplot2`, `patchwork`, `scales`, `ggrepel`, `ragg`, `png`, `data.table`, `jsonlite`, `httr`, `rnaturalearth`, `elevatr`, `h3jsr`, `viridisLite`, and `rayvertex` (Day 27).

```bash
cd {ED}
LC_ALL=en_US.UTF-8 Rscript scripts/day_01_points.R          # downloads what it needs, then draws outputs/day_01_points.png
bash scripts/day_28_fetch_power.sh                          # helpers named day_XX_fetch_* run first where a day needs one
INSTA_ONLY=1 LC_ALL=en_US.UTF-8 Rscript scripts/day_XX_name.R   # re-render only the Instagram square
```

* Raw and processed data are **not** in the repository (they are large and reproducible); each script downloads its own data into `data/raw/` and logs it.
* Two datasets need a manual step: the BTS aviation-noise geodatabase (Day 11; the server refuses scripted downloads) and the ACAG PM2.5 NetCDF (Day 18; hosted on Box). The script says what to fetch and where to put it.
* Some services are slow or occasionally unavailable (Overpass mirrors, Planetary Computer, THREDDS); the scripts retry, and re-running resumes from the files already downloaded.
* The Day 26 script needs several minutes (4,350 x 4,600 cells), and Day 18 about three minutes.
* Known quirk: with the R 4.5 framework build of `terra` (GDAL 3.8) a NetCDF's extent can be misread from its `actual_range` attribute. Day 10 reads the axes itself and checks the extent, so it gives the same result on R 4.5.2 and 4.6.1.

## Credits and licences

The code is MIT-licensed (see [`LICENSE`](../LICENSE)). The maps are original work; the data keep their own licences and are credited on each map: OpenStreetMap contributors (ODbL), Copernicus DEM (ESA / Airbus), NOAA, NASA, USGS, NSIDC, JRC, WorldPop, WorldClim, Natural Earth and the others listed per day in `docs/metadata/` and `docs/data_log.csv`.

Map and analysis: Majed Turkistani.
"""
open(f"{ED}/README.md", "w", encoding="utf-8").write(sci)

teasers = (1, 5, 10, 16, 24, 30)
root = f"""# #30DayMapChallenge 2026

My participation in the [#30DayMapChallenge](https://30daymapchallenge.com/) 2026, built in R, with Day 30 drawn by hand.

{STATUS}

The R code for Days 1-29 was written with Claude (Anthropic's AI assistant) as a coding partner, working from a brief and approved one day at a time; Day 30 is a hand drawing. Details are in [`2026-Scientific/README.md`](2026-Scientific/README.md).

## The 2026 maps: Scientific Cartography edition  ->  [`{ED}/`](./{ED}/)

Thirty reproducible, globally varied maps, each tied to a scientific question and to open data. See the [full gallery, the table of all 30 maps and the instructions to reproduce them]({ED}/README.md).

{grid(".", 3, teasers)}

## Other work in this repository

| Folder | What it is |
|---|---|
| [`{ED}/`](./{ED}/) | **The 2026 series** (this is the one being posted in November): scripts, 8 x 10 in maps, Instagram squares, captions, metadata |
| [`scripts/`](./scripts/), [`outputs/`](./outputs/), [`data/`](./data/) | An earlier, Saudi-focused set of 2026 scripts and workspace; see [`SAUDI_EDITION.md`](SAUDI_EDITION.md) |
| [`2025-Challenge/`](./2025-Challenge/) | A practice run on the 2025 themes, all mapped on Saudi Arabia |

## Licence

Code: MIT (see [`LICENSE`](LICENSE)). Maps are credited on the image; each dataset keeps its own licence (see the data log and metadata in `{ED}/docs/`).
"""
open("README.md", "w", encoding="utf-8").write(root)
print("thumbnails", len(rows), "README files written")
