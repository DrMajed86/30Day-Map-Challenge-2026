# ==============================================================================
# Day 01: Points
# Japan's hidden slabs, drawn by earthquakes.
# Scientific question: how does earthquake depth trace the Pacific and Philippine
# Sea plates as they subduct beneath Japan?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_01_points.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(rnaturalearth)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 1
THEME <- "Points"

MIN_MAG   <- 4.5
YEARS     <- 1990:2025
# Query box (lon/lat). Wider than the map so no event is cut at an edge.
QBOX      <- c(xmin = 122, xmax = 152, ymin = 22, ymax = 48)

# Lambert Conformal Conic fitted to Japan (conformal, low distortion for an
# elongated mid-latitude region; the standard parallels bracket the main islands).
JAPAN_CRS <- "+proj=lcc +lat_1=30 +lat_2=42 +lat_0=36 +lon_0=137 +datum=WGS84 +units=m +no_defs"

# Cross-section band: northern Honshu, where the Pacific slab is best sampled
BAND <- list(lat = c(36, 42), lon = c(127, 146))

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
raw_file <- raw_path("asia", sprintf("usgs_comcat_japan_M%.1f_%d-%d.csv", MIN_MAG, min(YEARS), max(YEARS)))
dir.create(dirname(raw_file), recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# USGS ComCat FDSN event service: no registration, 20,000-event limit per query,
# so the catalogue is fetched one year at a time and cached as a single CSV.
# ==============================================================================
if (!file.exists(raw_file)) {
  fetch_year <- function(y) {
    url <- sprintf(paste0("https://earthquake.usgs.gov/fdsnws/event/1/query?format=csv",
                          "&starttime=%d-01-01&endtime=%d-12-31&minmagnitude=%s",
                          "&minlongitude=%s&maxlongitude=%s&minlatitude=%s&maxlatitude=%s",
                          "&orderby=time-asc"),
                   y, y, MIN_MAG, QBOX["xmin"], QBOX["xmax"], QBOX["ymin"], QBOX["ymax"])
    message("  ", y)
    utils::read.csv(url, stringsAsFactors = FALSE)
  }
  eq_raw <- do.call(rbind, lapply(YEARS, fetch_year))
  utils::write.csv(eq_raw, raw_file, row.names = FALSE)
  log_data(raw_file, "USGS ComCat FDSN event service (earthquake.usgs.gov/fdsnws/event/1)", DAY,
           sprintf("M>=%.1f, %d-%d, box %s", MIN_MAG, min(YEARS), max(YEARS), paste(QBOX, collapse = ",")))
}
eq_raw <- utils::read.csv(raw_file, stringsAsFactors = FALSE)

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
eq <- eq_raw |>
  filter(type == "earthquake", !is.na(depth), !is.na(mag), !is.na(latitude), !is.na(longitude)) |>
  # ComCat occasionally reports small negative depths (above the datum); treat as surface
  mutate(depth = pmax(depth, 0)) |>
  distinct(id, .keep_all = TRUE)

message(sprintf("Events kept: %d of %d rows (deepest %.0f km)", nrow(eq), nrow(eq_raw), max(eq$depth)))

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
eq_sf <- st_as_sf(eq, coords = c("longitude", "latitude"), crs = 4326, remove = FALSE) |>
  st_transform(JAPAN_CRS)

land <- ne_countries(scale = "medium", returnclass = "sf") |>
  st_crop(st_bbox(c(xmin = 115, xmax = 160, ymin = 18, ymax = 52), crs = st_crs(4326))) |>
  st_transform(JAPAN_CRS)

# Map window: projected bounding box of the lon/lat area we want to show
win <- lonlat_box(121, 153, 26, 45.5) |> st_transform(JAPAN_CRS) |> st_bbox()

# Band rectangle for the main map
band_poly <- lonlat_box(BAND$lon[1], BAND$lon[2], BAND$lat[1], BAND$lat[2], n = 40) |>
  st_transform(JAPAN_CRS)

# ==============================================================================
# 07. ANALYSIS
# ==============================================================================
# Plain descriptive statistics only: no model is fitted. Counts by depth class
# give the quantitative statement printed on the map.
eq$class <- cut(eq$depth, c(-Inf, 70, 300, Inf), labels = c("shallow", "intermediate", "deep"))
tab <- table(eq$class)
share_deep_inter <- round(100 * sum(tab[c("intermediate", "deep")]) / sum(tab), 1)
n_total <- nrow(eq)
max_depth <- round(max(eq$depth))
message("Depth classes: ", paste(names(tab), tab, collapse = " | "))

# Events in the cross-section band
eq_band <- eq |> filter(between(latitude, BAND$lat[1], BAND$lat[2]),
                        between(longitude, BAND$lon[1], BAND$lon[2]))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
# Draw order: shallow first, deep last, so the sparse deep events are not buried
# under the dense shallow ones and the slab edges stay visible.
eq_sf <- eq_sf[order(eq_sf$depth), ]

# One shared depth scale for the map and the section. Depth is compressed with a
# square root so the first 100 km (where most events are) still shows variation.
DEPTH_MAX <- 700
depth_breaks <- c(0, 30, 100, 200, 400, 600)
depth_cols   <- c("#f2c14e", "#e4824a", "#cc4466", "#8e3b9c", "#4a3fb5", "#3d8bd6")
depth_scale <- function(...) scale_colour_gradientn(
  colours = c(depth_cols, "#4cc9f0"),
  values = scales::rescale(sqrt(c(0, 30, 100, 200, 400, 600, DEPTH_MAX)), from = c(0, sqrt(DEPTH_MAX))),
  limits = c(0, DEPTH_MAX), trans = scales::trans_new("sqrt0", sqrt, function(x) x^2),
  breaks = depth_breaks, name = "Focal depth (km)", ...)

# Place names (lon/lat) projected for labels
labs_pt <- tibble::tribble(
  ~name,                ~lon,   ~lat,
  "Japan Trench",       148.2,  37.4,
  "Izu-Bonin Trench",   147.6,  30.2,
  "Nankai Trough",      136.6,  31.2,
  "Kuril Trench",       151.2,  41.2,
  "Sea of Japan",       133.0,  40.5
) |> st_as_sf(coords = c("lon", "lat"), crs = 4326) |> st_transform(JAPAN_CRS)
labs_pt <- cbind(labs_pt, st_coordinates(labs_pt))

star <- st_as_sf(data.frame(lon = 142.37, lat = 38.30), coords = c("lon", "lat"), crs = 4326) |>
  st_transform(JAPAN_CRS)
star_xy <- st_coordinates(star)

# ==============================================================================
# 09. MAP
# ==============================================================================
INK <- "#e9edf2"
LAND <- "#1b2433"; LAND_LINE <- "#37455c"

# Text with a dark halo (8 offset copies underneath) so labels stay legible over points
halo_text <- function(data, mapping, halo = 7000, ...) {
  offs <- expand.grid(dx = c(-1, 0, 1), dy = c(-1, 0, 1)); offs <- offs[!(offs$dx == 0 & offs$dy == 0), ]
  lapply(seq_len(nrow(offs)), function(i) {
    d <- data; d$X <- d$X + offs$dx[i] * halo; d$Y <- d$Y + offs$dy[i] * halo
    geom_text(data = d, mapping = mapping, colour = PAL$night, ...)
  })
}

p_map <- ggplot() +
  geom_sf(data = land, fill = LAND, colour = LAND_LINE, linewidth = 0.25) +
  geom_sf(data = eq_sf, aes(colour = depth, size = mag), alpha = 0.4, stroke = 0) +
  # coastline redrawn on top so Japan stays visible through the points
  geom_sf(data = land, fill = NA, colour = alpha("#ffffff", 0.45), linewidth = 0.22) +
  depth_scale(guide = guide_colourbar(barwidth = 12, barheight = 0.5, title.position = "top",
                                      ticks.colour = INK, frame.colour = NA)) +
  scale_size_area(max_size = 2.0, breaks = c(5, 6, 7), name = "Magnitude",
                  guide = guide_legend(override.aes = list(colour = INK, alpha = 0.8), title.position = "top")) +
  geom_sf(data = band_poly, fill = NA, colour = alpha(INK, 0.55), linewidth = 0.3, linetype = "22") +
  halo_text(labs_pt, aes(X, Y, label = name), size = 2.9, family = FONT, fontface = "italic") +
  geom_text(data = labs_pt, aes(X, Y, label = name), colour = INK, size = 2.9,
            family = FONT, fontface = "italic") +
  coord_sf(xlim = win[c("xmin", "xmax")], ylim = win[c("ymin", "ymax")], expand = FALSE, crs = JAPAN_CRS) +
  theme_map(bg = PAL$night, fg = INK, base = 10) +
  theme(legend.position = "bottom", legend.box = "horizontal",
        legend.title = element_text(colour = INK), legend.text = element_text(colour = INK),
        plot.title = element_text(colour = "white"))

# Cross-section: longitude versus depth, same colours. Depth axis points downward.
p_sec <- ggplot(eq_band |> arrange(depth), aes(longitude, depth, colour = depth, size = mag)) +
  geom_point(alpha = 0.5, stroke = 0) +
  annotate("text", x = 128.2, y = 60, label = "Sea of Japan / Primorye", colour = alpha(INK, 0.65), size = 2.5,
           family = FONT, hjust = 0, fontface = "italic") +
  annotate("text", x = 145.8, y = 60, label = "Japan Trench", colour = alpha(INK, 0.65), size = 2.5,
           family = FONT, hjust = 1, fontface = "italic") +
  annotate("text", x = 137, y = 470, label = "Pacific plate sinking westward", colour = alpha(INK, 0.8), size = 2.8,
           family = FONT, fontface = "italic") +
  depth_scale(guide = "none") +
  scale_size_area(max_size = 1.8, guide = "none") +
  scale_y_reverse(limits = c(DEPTH_MAX, 0), breaks = c(0, 200, 400, 600), labels = function(x) paste(x, "km")) +
  scale_x_continuous(breaks = c(130, 135, 140, 145), labels = function(x) paste0(x, "°E"), expand = c(0.01, 0)) +
  labs(title = sprintf("Section through %d–%d°N: depth against longitude", BAND$lat[1], BAND$lat[2]),
       x = NULL, y = NULL) +
  theme_map(bg = PAL$night, fg = INK, base = 9) +
  theme(axis.text = element_text(colour = alpha(INK, 0.75), size = 7.5),
        axis.line.x = element_line(colour = alpha(INK, 0.4), linewidth = 0.3),
        panel.grid.major.y = element_line(colour = alpha(INK, 0.12), linewidth = 0.2),
        plot.title = element_text(size = 9, face = "plain", colour = alpha(INK, 0.85),
                                  margin = margin(t = 2, b = 4)),
        plot.margin = margin(0, 8, 2, 8))

stat_line <- sprintf("%s earthquakes, M ≥ %.1f, 1990–2025. %s%% lie deeper than 70 km; the deepest reaches %d km.",
                     format(n_total, big.mark = ","), MIN_MAG, share_deep_inter, max_depth)

combined <- (p_map / p_sec) + plot_layout(heights = c(2.3, 1.1)) +
  plot_annotation(
    title    = "Japan's Hidden Plates, Drawn in Depth",
    subtitle = paste(strwrap(paste0(stat_line, " Colour is focal depth: where the Pacific and Philippine Sea plates ",
                                    "sink beneath Japan, the earthquakes deepen steadily away from each trench."), 84),
                     collapse = "\n"),
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                     "\nData: ", SRC_USGS_EQ, " (USGS, FDSN event service); Natural Earth coastline.",
                     " Depths are catalogue locations with typical uncertainties of several km;",
                     "\nthe 2011 Tōhoku sequence dominates the shallow events near 38°N.",
                     "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert Conformal Conic fitted to Japan"),
    theme = theme(
      plot.background = element_rect(fill = PAL$night, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = "white", margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 9.5, colour = alpha(INK, 0.8), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.4, colour = alpha(INK, 0.6), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(18, 14, 12, 14)))
combined
# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "points", width = 8, height = 10, bg = PAL$night)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map, DAY, THEME, bg = PAL$night, fg = "#f2f2ee")

write_metadata(
  day = DAY, theme = THEME, title = "Japan's Hidden Plates, Drawn in Depth",
  area = "Japan and surrounding trenches (125-149E, 26-47N)",
  question = "How does earthquake depth trace the Pacific and Philippine Sea plates as they subduct beneath Japan?",
  main_data = "USGS ComCat earthquake catalogue (FDSN event service), M>=4.5",
  secondary = "Natural Earth 1:110m/50m countries (coastline)",
  period = "1990-01-01 to 2025-12-31",
  crs = "Lambert Conformal Conic (lat_1=30, lat_2=42, lat_0=36, lon_0=137, WGS84)",
  resolution = "Point catalogue; depth uncertainty several km",
  packages = "sf, dplyr, ggplot2, patchwork, rnaturalearth, ragg",
  limitations = "Mixed contributing networks; shallow events concentrated by the 2011 Tohoku aftershock sequence; depths of shallow events are poorly constrained; M>=4.5 completeness varies slightly through time; no slab model is fitted."
)
