# ==============================================================================
# Day 03: Polygons
# One shield, split by a sea: the Arabian-Nubian Shield on both sides of the Red Sea.
# Scientific question: how is Precambrian basement distributed on the two sides of
# the Red Sea rift, and how do the younger sedimentary cover and the Cenozoic lava
# fields (harrats) relate to the rift margins?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_03_polygons.R
#
# Data note: the planned USGS bedrock map of the Arabian Peninsula (OFR 97-470) is hosted on
# ScienceBase, which blocks scripted downloads, and no other Arabian source exists on
# Macrostrat. The one consistent source that maps both sides of the Red Sea completely is the
# CGMW/BRGM 1:10,000,000 Geological Map of Africa, which also covers western Arabia, so the
# map is framed on the Red Sea region, not the whole peninsula.
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(rnaturalearth)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 3
THEME <- "Polygons"

# Window (lon/lat): inside the footprint of the 1:10M source, which ends near 44E at 27N and near 45E further south
WIN <- c(xmin = 31.5, xmax = 44.1, ymin = 10.5, ymax = 27)

# Macrostrat 'carto' vector tiles; source 190 = CGMW/BRGM Geological Map of Africa (2016)
ZOOM   <- 5
SOURCE <- 190

# Lambert Conformal Conic centred on the Red Sea, standard parallels at 1/6 and 5/6 of the
# latitude range (conformal, minimal distortion across the window)
RS_CRS   <- "+proj=lcc +lat_1=14 +lat_2=24 +lat_0=19 +lon_0=38.5 +datum=WGS84 +units=m +no_defs"
AREA_CRS <- laea_at(lon = 38.5, lat = 19)       # equal-area, for the statistics only

# Sides of the rift, by country (Natural Earth names), for the side-by-side statistic
ARABIAN_SIDE <- c("Saudi Arabia", "Yemen", "Jordan", "Israel", "Palestine")
AFRICAN_SIDE <- c("Egypt", "Sudan", "Eritrea", "Ethiopia", "Djibouti", "Somalia", "South Sudan")

# Geological classes, oldest to youngest, assigned from each unit's age range (section 05)
CLASSES   <- c("Precambrian basement", "Paleozoic", "Mesozoic", "Paleogene - Neogene",
               "Quaternary cover", "Cenozoic volcanic")
CLASS_AGE <- c("> 539 Ma", "539 - 252 Ma", "252 - 66 Ma", "66 - 2.6 Ma", "< 2.6 Ma", "< 66 Ma")
CLASS_COL <- c("Precambrian basement" = "#b5476a", "Paleozoic" = "#79ad8a", "Mesozoic" = "#4f9fb5",
               "Paleogene - Neogene" = "#e6cf62", "Quaternary cover" = "#f2ead0",
               "Cenozoic volcanic" = "#2f2422")

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
tile_dir <- raw_path("asia", sprintf("macrostrat_carto_z%d", ZOOM))
dem_file <- raw_path("asia", "arabia_dem_aws_z6.tif")
dir.create(tile_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# ==============================================================================
lon2x <- function(lon, z) floor((lon + 180) / 360 * 2^z)
lat2y <- function(lat, z) floor((1 - log(tan(lat * pi / 180) + 1 / cos(lat * pi / 180)) / pi) / 2 * 2^z)
tiles <- expand.grid(x = lon2x(WIN["xmin"], ZOOM):lon2x(WIN["xmax"], ZOOM),
                     y = lat2y(WIN["ymax"], ZOOM):lat2y(WIN["ymin"], ZOOM))

n_new <- 0
for (i in seq_len(nrow(tiles))) {
  f <- file.path(tile_dir, sprintf("%d_%d_%d.mvt", ZOOM, tiles$x[i], tiles$y[i]))
  if (!file.exists(f)) {
    url <- sprintf("https://tiles.macrostrat.org/carto/%d/%d/%d", ZOOM, tiles$x[i], tiles$y[i])
    ok <- tryCatch(utils::download.file(url, f, mode = "wb", quiet = TRUE), error = function(e) 1)
    if (!identical(ok, 0L)) { unlink(f); warning("tile failed: ", url) } else n_new <- n_new + 1
  }
}
if (n_new > 0) log_data(tile_dir, "https://tiles.macrostrat.org/carto/{z}/{x}/{y} (Macrostrat, CC-BY 4.0)", DAY,
                        sprintf("%d vector tiles, zoom %d, source %d, box %s", n_new, ZOOM, SOURCE, paste(WIN, collapse = ",")))

if (!file.exists(dem_file)) {
  need("elevatr")
  loc <- data.frame(x = c(32, 61), y = c(11, 34))
  r <- elevatr::get_elev_raster(loc, prj = "EPSG:4326", z = 6, src = "aws", verbose = FALSE)
  writeRaster(rast(r), dem_file, overwrite = TRUE)
  log_data(dem_file, "AWS Terrain Tiles (Mapzen) via elevatr, zoom 6", DAY, "~1.2 km")
}

# Read the 'units' layer of one MVT tile, georeferenced from its z/x/y file name (-> EPSG:3857)
read_tile <- function(f) {
  p <- as.integer(strsplit(sub("\\.mvt$", "", basename(f)), "_")[[1]])    # z, x, y
  x <- tryCatch(suppressWarnings(st_read(f, layer = "units", quiet = TRUE,
                        options = c(paste0("Z=", p[1]), paste0("X=", p[2]), paste0("Y=", p[3])))),
                error = function(e) NULL)
  if (is.null(x) || nrow(x) == 0) return(NULL)
  x[, c("map_id", "source_id", "name", "age", "lith", "best_age_top", "best_age_bottom", "geometry")]
}

files <- file.path(tile_dir, sprintf("%d_%d_%d.mvt", ZOOM, tiles$x, tiles$y))
units_raw <- do.call(rbind, Filter(Negate(is.null), lapply(files[file.exists(files)], read_tile)))
message(sprintf("%d tile fragments read; sources: %s", nrow(units_raw),
                paste(names(table(units_raw$source_id)), table(units_raw$source_id), sep = "=", collapse = ", ")))

# Tiles mix compilations (here also Iran 1:1M, Afghanistan, Europe 1:5M): keep the one consistent
# source, and only fragments near the window (far-away polygons break in the Lambert projection)
units_raw <- units_raw[units_raw$source_id == SOURCE, ]
box_3857  <- lonlat_box(WIN["xmin"] - 1, WIN["xmax"] + 1, WIN["ymin"] - 1, WIN["ymax"] + 1) |> st_transform(3857)
units_raw <- units_raw[lengths(st_intersects(units_raw, box_3857)) > 0, ]
message(nrow(units_raw), " fragments from source ", SOURCE, " in the window")

# ==============================================================================
# 05. CLEAN DATA
# Assign each unit to one of six geological classes from the midpoint of its age range
# (best_age_top/bottom, Ma). Midpoints keep "Neoproterozoic to Cambrian" with the
# Precambrian rather than letting its youngest end pull it into the Paleozoic.
# Volcanic units no older than the Paleogene form their own class (the harrats in Arabia).
# ==============================================================================
units_raw <- units_raw |>
  mutate(mid = (best_age_top + best_age_bottom) / 2,
         class = case_when(
           grepl("volcanic|basalt", lith) & best_age_bottom <= 66     ~ "Cenozoic volcanic",
           mid > 538.8                                               ~ "Precambrian basement",
           mid > 251.9                                               ~ "Paleozoic",
           mid > 66                                                  ~ "Mesozoic",
           mid > 2.588                                               ~ "Paleogene - Neogene",
           TRUE                                                      ~ "Quaternary cover"),
         class = factor(class, levels = CLASSES))
stopifnot(!anyNA(units_raw$class))

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
# Tile fragments overlap slightly at their edges, so units are drawn as they are (opaque, with a
# hairline in their own colour to hide seams); the area statistics below are rasterised instead.
units <- units_raw |> st_transform(RS_CRS)

countries <- ne_countries(scale = "medium", returnclass = "sf") |> st_make_valid()
win_box   <- lonlat_box(WIN["xmin"] - 3, WIN["xmax"] + 3, WIN["ymin"] - 3, WIN["ymax"] + 3)
land <- countries[lengths(st_intersects(countries, win_box)) > 0, ]      # whole countries (st_crop breaks some polygons)
land_p <- st_transform(land, RS_CRS)

win <- lonlat_box(WIN["xmin"], WIN["xmax"], WIN["ymin"], WIN["ymax"], n = 100) |> st_transform(RS_CRS) |> st_bbox()

# Hillshade from the DEM, projected to the map CRS
dem  <- project(rast(dem_file), RS_CRS, res = 2500, method = "bilinear")
slp  <- terrain(dem, "slope", unit = "radians")
asp  <- terrain(dem, "aspect", unit = "radians")
shd  <- shade(slp, asp, angle = 40, direction = 315)
shd_df <- as.data.frame(shd, xy = TRUE, na.rm = TRUE); names(shd_df)[3] <- "s"
# Shadows as translucent black, highlights as translucent white: relief shows through the geology
a_dark  <- pmin(pmax(0.62 - shd_df$s, 0) * 0.95, 0.6)
a_light <- pmin(pmax(shd_df$s - 0.62, 0) * 0.5, 0.25)
shd_df$col <- ifelse(shd_df$s < 0.62, grDevices::rgb(0, 0, 0, a_dark), grDevices::rgb(1, 1, 1, a_light))

# ==============================================================================
# 07. ANALYSIS
# Share of each rock class on each side of the Red Sea, over land inside the window, from a
# 2 km equal-area raster. Where fragments overlap, the highest class code wins (harrats last).
# ==============================================================================
win_area <- lonlat_box(WIN["xmin"], WIN["xmax"], WIN["ymin"], WIN["ymax"], n = 100) |> st_transform(AREA_CRS)
side_poly <- function(names) {
  g <- countries |> filter(admin %in% names) |> st_union() |> st_transform(AREA_CRS)
  st_sf(geometry = suppressWarnings(st_intersection(g, win_area)))
}
sides <- list("Arabian side" = side_poly(ARABIAN_SIDE), "African side" = side_poly(AFRICAN_SIDE))

grid <- rast(ext(vect(win_area)), resolution = 2000, crs = AREA_CRS)
ua   <- units_raw |> st_transform(AREA_CRS) |> mutate(code = as.integer(class))
cls  <- rasterize(vect(ua), grid, field = "code", fun = "max")

side_tbl <- do.call(rbind, lapply(names(sides), function(nm) {
  m <- rasterize(vect(sides[[nm]]), grid, field = 1)
  v <- values(mask(cls, m))[, 1]
  n_land <- sum(!is.na(values(m)[, 1]))
  n_map  <- sum(!is.na(v))
  message(sprintf("%s: %d land cells, %d with a mapped unit (%.1f%% covered)", nm, n_land, n_map, 100 * n_map / n_land))
  cells <- table(factor(v, levels = seq_along(CLASSES)))
  data.frame(side = nm, class = factor(CLASSES, levels = CLASSES), km2 = as.numeric(cells) * 4,
             pct = 100 * as.numeric(cells) / n_map, mapped_km2 = n_map * 4)
}))
print(side_tbl)
pct <- function(side, cl) side_tbl$pct[side_tbl$side == side & side_tbl$class == cl]

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2420"
SEA <- "#dbe7ec"
PAPER <- "#f7f3ea"

# Feature labels (lon, lat). Positions are landmarks, checked against the rendered map.
place <- tibble::tribble(
  ~name,                       ~lon,  ~lat,  ~kind,
  "ARABIAN SHIELD",            41.3,  20.6,  "big",
  "NUBIAN SHIELD",             33.7,  23.3,  "big",
  "Harrat Rahat",              40.3,  23.4,  "small",
  "Harrat Khaybar",            40.0,  25.9,  "small",
  "Harrat Uwayrid",            37.6,  26.5,  "small",
  "Afar rift floor",           41.0,  12.1,  "small",
  "Ethiopian plateau",         38.9,  12.3,  "small",
  "Yemen volcanics",           44.0,  14.7,  "small",
  "RED SEA",                   37.1,  19.5,  "sea"
) |> st_as_sf(coords = c("lon", "lat"), crs = 4326) |> st_transform(RS_CRS)
place <- cbind(place, st_coordinates(place))

# Labels sit in translucent dark boxes with white text, so they read on any fill
map_label <- function(data, size, fontface, hjust = 0.5)
  geom_label(data = data, aes(X, Y, label = name), fill = alpha(INK, 0.62), colour = "white", size = size,
             family = FONT, fontface = fontface, hjust = hjust, label.size = 0,
             label.padding = unit(0.14, "lines"), label.r = unit(0.1, "lines"))

# ==============================================================================
# 09. MAP
# ==============================================================================
sea_box <- lonlat_box(WIN["xmin"] - 3, WIN["xmax"] + 3, WIN["ymin"] - 3, WIN["ymax"] + 3, n = 100) |> st_transform(RS_CRS)

p_map <- ggplot() +
  geom_sf(data = sea_box, fill = SEA, colour = NA) +
  geom_sf(data = land_p, fill = "#e9e4d8", colour = NA) +
  geom_sf(data = units, aes(fill = class, colour = class), linewidth = 0.15) +
  scale_fill_manual(values = CLASS_COL, guide = "none") +
  scale_colour_manual(values = CLASS_COL, guide = "none") +
  geom_raster(data = shd_df, aes(x, y), fill = shd_df$col, inherit.aes = FALSE) +
  geom_sf(data = land_p, fill = NA, colour = alpha(INK, 0.5), linewidth = 0.15) +
  map_label(place |> filter(kind == "big"), size = 3.8, fontface = "bold") +
  map_label(place |> filter(kind == "small", name != "Yemen volcanics"), size = 2.7, fontface = "italic") +
  map_label(place |> filter(name == "Yemen volcanics"), size = 2.7, fontface = "italic", hjust = 1) +
  geom_text(data = place |> filter(kind == "sea"), aes(X, Y, label = name), colour = "#46697a", size = 3.6,
            family = FONT, fontface = "italic", angle = 52) +
  coord_sf(xlim = win[c("xmin", "xmax")], ylim = win[c("ymin", "ymax")], expand = FALSE, crs = RS_CRS) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(plot.margin = margin(0, 4, 0, 0))
if (interactive()) print(p_map)     # preview in RStudio; a bare p_map crashes Rscript (no font on the PDF device)
# Right-hand column, part 1: the stratigraphic key (oldest at the bottom, as in rock)
key_df <- data.frame(class = factor(CLASSES, levels = CLASSES), age = CLASS_AGE, y = seq_along(CLASSES))
p_key <- ggplot(key_df) +
  geom_tile(aes(0.5, y, fill = class), width = 0.8, height = 0.8, colour = alpha(INK, 0.5), linewidth = 0.25) +
  geom_text(aes(1.05, y + 0.14, label = class), hjust = 0, size = 3.3, family = FONT, fontface = "bold", colour = INK) +
  geom_text(aes(1.05, y - 0.22, label = age), hjust = 0, size = 2.8, family = FONT, colour = alpha(INK, 0.75)) +
  scale_fill_manual(values = CLASS_COL, guide = "none") +
  scale_x_continuous(limits = c(0, 4.6), expand = c(0, 0)) +
  scale_y_continuous(expand = c(0.02, 0)) +
  labs(title = "Rock age (youngest at the top)") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 2, 2, 2))

# Part 2: the same classes as two 100% columns, Arabian versus African side of the rift
bar_df <- side_tbl |> mutate(side = factor(side, levels = c("Arabian side", "African side")),
                             lab = ifelse(pct >= 4, sprintf("%.0f%%", pct), ""))
tot_df <- side_tbl |> distinct(side, mapped_km2) |> mutate(side = factor(side, levels = levels(bar_df$side)),
                                                           lab = paste0(format(round(mapped_km2, -3), big.mark = ","), " km²"))
p_bars <- ggplot(bar_df, aes(side, pct)) +
  geom_col(aes(fill = class), width = 0.7, colour = alpha(INK, 0.45), linewidth = 0.2, position = position_stack(reverse = TRUE)) +
  geom_text(aes(label = lab, group = class, colour = class %in% c("Quaternary cover", "Paleogene - Neogene")),
            position = position_stack(vjust = 0.5, reverse = TRUE), size = 3.1, family = FONT, fontface = "bold") +
  geom_text(data = tot_df, aes(side, -4, label = lab), size = 2.6, family = FONT, colour = alpha(INK, 0.7), inherit.aes = FALSE) +
  scale_fill_manual(values = CLASS_COL, guide = "none") +
  scale_colour_manual(values = c("TRUE" = INK, "FALSE" = "white"), guide = "none") +
  scale_y_continuous(expand = c(0, 0), limits = c(-8, 101)) +
  labs(title = "Share of mapped land, by rock age", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.x = element_text(size = 8.6, face = "bold", colour = INK, margin = margin(t = 4)),
        plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 2))

pb  <- function(s) pct(s, "Precambrian basement")
sed <- function(s) sum(side_tbl$pct[side_tbl$side == s & side_tbl$class %in% c("Paleozoic", "Mesozoic", "Paleogene - Neogene", "Quaternary cover")])
vol <- function(s) pct(s, "Cenozoic volcanic")
subtitle <- sprintf(paste0("The Arabian and Nubian shields are one Precambrian terrane that the Red Sea rift split in two. ",
                           "Basement rock is exposed over %.0f%% of the mapped land on the Arabian side and %.0f%% on the African side, ",
                           "where Paleozoic-to-Quaternary sedimentary cover takes %.0f%% (Arabian side: %.0f%%). ",
                           "Cenozoic volcanic rock covers %.0f%% and %.0f%%."),
                    pb("Arabian side"), pb("African side"), sed("African side"), sed("Arabian side"),
                    vol("Arabian side"), vol("African side"))

right_col <- p_key / p_bars + plot_layout(heights = c(1.15, 1.6))
combined  <- (p_map | right_col) + plot_layout(widths = c(2.5, 1)) +
  plot_annotation(
    title    = "One Shield, Split by a Sea",
    subtitle = paste(strwrap(subtitle, 86), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: Macrostrat (CC-BY 4.0) serving the CGMW/BRGM 1:10,000,000 Geological Map of Africa (Thieblemont, 2016); AWS Terrain Tiles (hillshade); Natural Earth.",
                      "\nUnits classed by the midpoint of their age range; Cenozoic volcanic = volcanic units no older than 66 Ma (the Arabian ones are called harrats).",
                      "\nGeneralised 1:10M geology: boundaries are approximate. Shares are of land with a mapped unit, within the map window only.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert Conformal Conic centred on the Red Sea (14N, 24N)"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 9.5, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(18, 14, 12, 14)))
combined
# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "polygons", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map | (p_key / plot_spacer() + plot_layout(heights = c(1.15, 1.6)))) + plot_layout(widths = c(2.5, 1)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "One Shield, Split by a Sea",
  area = "Red Sea region: Nile valley to western Arabia, Eritrea/Ethiopia to Sinai (31.5-45E, 10.5-27N)",
  question = "How is Precambrian basement distributed on the two sides of the Red Sea rift, and how do the sedimentary cover and Cenozoic lava fields relate to the rift margins?",
  main_data = "Macrostrat vector tiles (CC-BY 4.0) serving the CGMW/BRGM 1:10,000,000 Geological Map of Africa (2016)",
  secondary = "AWS Terrain Tiles via elevatr (hillshade); Natural Earth countries",
  period = "Geological map compilation (not time-specific)",
  crs = "Lambert Conformal Conic (lat_1=14, lat_2=24, lat_0=19, lon_0=38.5); areas in LAEA (38.5E, 19N)",
  resolution = "Map scale 1:10,000,000; hillshade ~2.5 km; statistics on a 2 km grid",
  packages = "sf, terra, dplyr, ggplot2, patchwork, rnaturalearth, elevatr, ragg",
  limitations = "Generalised 1:10M geology (boundaries approximate, small outcrops lost); classes from age-range midpoints are coarse; the source map does not cover the eastern Arabian Peninsula, so the study area stops near 45E; the more detailed USGS OFR 97-470 map could not be fetched by script; country-based side split and the rectangular window set the statistics' domain."
)
