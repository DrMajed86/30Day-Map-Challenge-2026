# ==============================================================================
# Day 02: Lines
# Where Atlantic tropical cyclones become major hurricanes.
# Scientific question: where along their tracks do Atlantic tropical cyclones
# reach major-hurricane strength (Saffir-Simpson Category 3+), and which coasts
# lie under those segments?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_02_lines.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(rnaturalearth)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 1 + 1
THEME <- "Lines"

SEASONS <- 1980:2024            # satellite era: intensity estimates are far more consistent
IBTRACS_URL <- paste0("https://www.ncei.noaa.gov/data/international-best-track-archive-for-climate-stewardship-ibtracs/",
                      "v04r01/access/csv/ibtracs.NA.list.v04r01.csv")

# Lambert Azimuthal Equal Area centred on the Atlantic basin: equal-area so that the
# apparent spread of tracks is not exaggerated toward high latitudes, as in Mercator.
ATL_CRS <- laea_at(lon = -58, lat = 27)

# Saffir-Simpson classes drawn on the map (USA_SSHS: -1 = tropical depression, 0 = tropical storm)
CLASSES <- c("TD / TS", "Cat 1-2", "Cat 3", "Cat 4", "Cat 5")

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
raw_file <- raw_path("north_america", "ibtracs_NA_v04r01.csv")

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# IBTrACS merges agency best tracks; the USA_* fields are the NHC best track.
# Row 1 of the CSV is a units row and is skipped.
# ==============================================================================
ensure_file(raw_file, IBTRACS_URL, DAY, "IBTrACS v04r01 North Atlantic, NOAA NCEI")

hdr <- names(utils::read.csv(raw_file, nrows = 1))
ib  <- utils::read.csv(raw_file, skip = 2, header = FALSE, col.names = hdr,
                       stringsAsFactors = FALSE, na.strings = "")

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
ib <- ib |>
  transmute(sid = SID, season = as.integer(SEASON), name = NAME,
            time = as.POSIXct(ISO_TIME, tz = "UTC"),
            lat = as.numeric(LAT), lon = as.numeric(LON),
            wind = suppressWarnings(as.numeric(USA_WIND)),
            sshs = suppressWarnings(as.integer(USA_SSHS))) |>
  filter(season %in% SEASONS, !is.na(lat), !is.na(lon), !is.na(sshs)) |>
  # keep the synoptic 6-hourly fixes only: the 3-hourly rows include interpolated landfall points
  filter(as.integer(format(time, "%H")) %in% c(0, 6, 12, 18)) |>
  arrange(sid, time)

# SSHS -5..-2 are unknown / post-tropical / subtropical / disturbance: not part of the tropical track
ib <- ib |> filter(sshs >= -1)

message(sprintf("%d storms, %d six-hourly fixes, seasons %d-%d",
                n_distinct(ib$sid), nrow(ib), min(SEASONS), max(SEASONS)))

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
# One line segment per consecutive pair of fixes (6 h apart), classed by the intensity at the start.
seg <- ib |>
  group_by(sid) |>
  mutate(lon2 = lead(lon), lat2 = lead(lat), t2 = lead(time)) |>
  ungroup() |>
  filter(!is.na(lon2), as.numeric(difftime(t2, time, units = "hours")) <= 6.5) |>
  mutate(class = case_when(sshs <= 0 ~ "TD / TS", sshs <= 2 ~ "Cat 1-2", sshs == 3 ~ "Cat 3",
                           sshs == 4 ~ "Cat 4", TRUE ~ "Cat 5"),
         class = factor(class, levels = CLASSES))

seg_geom <- st_sfc(mapply(function(a, b, c, d) st_linestring(rbind(c(a, b), c(c, d))),
                          seg$lon, seg$lat, seg$lon2, seg$lat2, SIMPLIFY = FALSE), crs = 4326)
seg_sf <- st_sf(class = seg$class, season = seg$season, geometry = seg_geom) |>
  st_transform(ATL_CRS)
seg_sf <- seg_sf[order(seg_sf$class), ]       # strongest segments drawn last, on top

# Where does each storm first reach Category 3? (the "onset of major strength")
onset <- ib |> filter(sshs >= 3) |> group_by(sid) |> slice_min(time, n = 1, with_ties = FALSE) |> ungroup()
onset_sf <- st_as_sf(onset, coords = c("lon", "lat"), crs = 4326, remove = FALSE) |> st_transform(ATL_CRS)

land <- ne_countries(scale = "medium", returnclass = "sf") |>
  st_crop(st_bbox(c(xmin = -135, xmax = 15, ymin = -10, ymax = 70), crs = st_crs(4326))) |>
  st_transform(ATL_CRS)

# Faint graticule every 10 degrees, built from densified lon/lat lines (no lwgeom needed)
grat <- c(lapply(seq(-110, -10, 10), function(l) st_linestring(cbind(l, seq(0, 60, length.out = 60)))),
          lapply(seq(0, 60, 10),     function(l) st_linestring(cbind(seq(-120, 0, length.out = 120), l)))) |>
  st_sfc(crs = 4326) |> st_transform(ATL_CRS)

win <- lonlat_box(-100, -17, 4, 58, n = 100) |> st_transform(ATL_CRS) |> st_bbox()

cities <- data.frame(name = c("Houston", "Miami"), lon = c(-95.37, -80.19), lat = c(29.76, 25.76)) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326, remove = FALSE) |> st_transform(ATL_CRS)
cities <- cbind(cities, st_coordinates(cities))

# ==============================================================================
# 07. ANALYSIS
# ==============================================================================
n_storms <- n_distinct(ib$sid)
max_cat  <- ib |> group_by(sid) |> summarise(mx = max(sshs), season = first(season))
n_hurr   <- sum(max_cat$mx >= 1)
n_major  <- sum(max_cat$mx >= 3)

# Where do storms first become major? West of 60W covers the Caribbean, Gulf of Mexico
# and the western subtropical Atlantic; the rest is the open tropical Atlantic.
west_share <- round(100 * mean(onset$lon < -60))
carib_gulf <- round(100 * mean(onset$lon > -100 & onset$lon < -60 & onset$lat < 31))
message(sprintf("storms %d | hurricanes %d | major %d | onset west of 60W: %d%% | Caribbean/Gulf box: %d%%",
                n_storms, n_hurr, n_major, west_share, carib_gulf))

# Major hurricanes per season (zero-filled)
per_season <- tibble(season = SEASONS) |>
  left_join(max_cat |> filter(mx >= 3) |> count(season), by = "season") |>
  mutate(n = tidyr::replace_na(n, 0L))
mean_major <- mean(per_season$n)

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- PAL$ink
OCEAN <- "#dfe9ee"; LANDC <- "#f6f2ea"; LANDLINE <- "#b9b5aa"

cat_cols <- c("TD / TS" = "#8fa7ba", "Cat 1-2" = "#e9a23b", "Cat 3" = "#e0602a",
              "Cat 4" = "#b0182c", "Cat 5" = "#5e0a45")
cat_lw   <- c("TD / TS" = 0.12, "Cat 1-2" = 0.2, "Cat 3" = 0.32, "Cat 4" = 0.42, "Cat 5" = 0.6)

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_sf(data = grat, colour = "white", linewidth = 0.25, alpha = 0.7) +
  geom_sf(data = land, fill = LANDC, colour = LANDLINE, linewidth = 0.2) +
  geom_sf(data = seg_sf, aes(colour = class, linewidth = class), alpha = 0.75, lineend = "round") +
  geom_sf(data = onset_sf, aes(shape = "Where a storm first reached Cat 3"), fill = "white",
          colour = INK, size = 1.15, stroke = 0.35) +
  geom_point(data = cities, aes(X, Y), shape = 18, size = 2.4, colour = INK) +
  lapply(seq_len(8), function(i) {                       # pale halo so labels stay legible over tracks
    a <- 2 * pi * i / 8
    geom_text(data = cities, aes(X + 28000 * cos(a), Y + 28000 * sin(a) + 150000, label = name),
              size = 3, family = FONT, fontface = "bold", colour = OCEAN)
  }) +
  geom_text(data = cities, aes(X, Y + 150000, label = name), size = 3,
            family = FONT, fontface = "bold", colour = INK) +
  scale_colour_manual(values = cat_cols, name = "Saffir-Simpson category", drop = FALSE,
                      guide = guide_legend(order = 1, nrow = 1, override.aes = list(linewidth = 1.6, alpha = 1))) +
  scale_linewidth_manual(values = cat_lw, guide = "none") +
  scale_shape_manual(values = c("Where a storm first reached Cat 3" = 21), name = NULL,
                     guide = guide_legend(order = 2, override.aes = list(size = 1.8))) +
  coord_sf(xlim = win[c("xmin", "xmax")], ylim = win[c("ymin", "ymax")], expand = FALSE, crs = ATL_CRS) +
  theme_map(bg = OCEAN, fg = INK, base = 10) +
  theme(legend.position = "bottom", legend.box = "horizontal", legend.margin = margin(t = 4),
        legend.title = element_text(face = "bold"))

p_bar <- ggplot(per_season, aes(season, n)) +
  geom_col(fill = cat_cols[["Cat 4"]], width = 0.72) +
  geom_hline(yintercept = mean_major, colour = INK, linewidth = 0.3, linetype = "22") +
  annotate("text", x = min(SEASONS) - 0.4, y = 3.7, hjust = 0, size = 2.6, family = FONT,
           colour = INK, label = sprintf("mean %.1f per season", mean_major)) +
  scale_x_continuous(breaks = seq(1980, 2020, 10), expand = c(0.01, 0)) +
  scale_y_continuous(breaks = c(3, 6, 9), expand = expansion(mult = c(0, 0.1))) +
  labs(title = "Major hurricanes (Category 3 or higher) per season", x = NULL, y = NULL) +
  theme_map(bg = OCEAN, fg = INK, base = 9) +
  theme(axis.text = element_text(colour = alpha(INK, 0.75), size = 7.5),
        axis.line.x = element_line(colour = alpha(INK, 0.5), linewidth = 0.3),
        panel.grid.major.y = element_line(colour = alpha("white", 0.9), linewidth = 0.3),
        plot.title = element_text(size = 9, face = "plain", margin = margin(b = 3)),
        plot.margin = margin(0, 8, 0, 8))

subtitle <- sprintf(paste0("%d tropical cyclones, %d–%d, drawn as 6-hourly track segments coloured by NHC best-track intensity. ",
                           "%d reached hurricane strength and %d became major hurricanes; %d%% of those first reached Category 3 ",
                           "west of 60°W, over the Caribbean, the Gulf of Mexico or the western Atlantic."),
                    n_storms, min(SEASONS), max(SEASONS), n_hurr, n_major, west_share)

combined <- (p_map / p_bar) + plot_layout(heights = c(3.4, 1)) +
  plot_annotation(
    title    = "Where the Atlantic's Storms Become Giants",
    subtitle = paste(strwrap(subtitle, 88), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: IBTrACS v04r01 North Atlantic (NOAA NCEI; Knapp et al. 2010), NHC best-track intensity; Natural Earth.",
                      "\nIntensity is 1-minute sustained wind from best-track analysis; pre-1980 seasons are excluded for consistency.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert Azimuthal Equal Area centred on 58°W, 27°N"),
    theme = theme(
      plot.background = element_rect(fill = OCEAN, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 9.5, colour = alpha(INK, 0.8), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.4, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(18, 14, 12, 14)))
combined
# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "lines", width = 8, height = 10, bg = OCEAN)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map, DAY, THEME, bg = OCEAN, fg = PAL$ink, work = 7)

write_metadata(
  day = DAY, theme = THEME, title = "Where the Atlantic's Storms Become Giants",
  area = "North Atlantic basin, Gulf of Mexico and Caribbean (101W-14W, 7N-49N)",
  question = "Where along their tracks do Atlantic tropical cyclones reach major-hurricane strength, and which coasts lie under those segments?",
  main_data = "IBTrACS v04r01 North Atlantic (NOAA NCEI), USA/NHC best-track fields",
  secondary = "Natural Earth 1:110m countries",
  period = sprintf("Seasons %d-%d", min(SEASONS), max(SEASONS)),
  crs = "Lambert Azimuthal Equal Area (lat_0=27, lon_0=-58, WGS84)",
  resolution = "6-hourly best-track fixes",
  packages = "sf, dplyr, tidyr, ggplot2, patchwork, rnaturalearth, ragg",
  limitations = "Best-track intensity is an analysis, not a direct measurement, and varies in quality; storms that were never tropical (post-tropical-only) are dropped; segment colour uses intensity at the start of each 6 h step; first-Cat-3 point is the first 6-hourly fix at or above Cat 3, not the true onset moment; no trend is inferred from the per-season bars."
)
