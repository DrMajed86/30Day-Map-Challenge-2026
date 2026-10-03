# ==============================================================================
# Day 07: 10 minute map
# One thread of blue through the desert: how tightly do the cities of Egypt and
# Sudan hug the Nile? Everything comes from Natural Earth, with almost no
# preprocessing, so the whole map can be rebuilt in about ten minutes.
# Scientific question: what share of the populated places in Egypt and Sudan lie
# within a few kilometres of the Nile?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_07_10_minute_map.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 7
THEME <- "10 minute map"

WIN_LL   <- c(xmin = 22, xmax = 42, ymin = -3, ymax = 33)           # Nile basin window
CRS_NILE <- laea_at(lon = 31, lat = 15)                              # equal-area, centred on the Nile basin
BANDS_KM <- c(5, 10, 25)                                             # distance thresholds to the river (km)
STUDY    <- c("Egypt", "Sudan")                                      # countries the statistic is about
NILE_NAMES <- c("Nile", "White Nile", "Blue Nile", "Atbarah")        # Natural Earth name_en values that make up the Nile system

INK <- "#1d2a36"; PAPER <- "#f6f3ec"; RIVER <- "#1f6f9a"; CLAY <- "#c25a3a"

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
ne <- function(layer) file.path(raw_path("europe_africa", "natural_earth"), layer, paste0(layer, ".shp"))
# (The five Natural Earth 10 m zips were downloaded once from https://naciscdn.org/naturalearth/10m/ ; see docs/data_log.csv)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# ==============================================================================
if (!file.exists(ne("ne_10m_rivers_lake_centerlines"))) {
  for (f in c("physical/ne_10m_rivers_lake_centerlines", "physical/ne_10m_lakes", "cultural/ne_10m_populated_places", "cultural/ne_10m_admin_0_countries")) {
    nm <- basename(f); zip <- file.path(raw_path("europe_africa", "natural_earth"), paste0(nm, ".zip"))
    ensure_file(zip, sprintf("https://naciscdn.org/naturalearth/10m/%s.zip", f), DAY, "Natural Earth 10m (public domain)")
    unzip(zip, exdir = file.path(raw_path("europe_africa", "natural_earth"), nm))
  }
}
rivers    <- st_read(ne("ne_10m_rivers_lake_centerlines"), quiet = TRUE)
lakes     <- st_read(ne("ne_10m_lakes"), quiet = TRUE)
places    <- st_read(ne("ne_10m_populated_places"), quiet = TRUE)
countries <- st_read(ne("ne_10m_admin_0_countries"), quiet = TRUE)

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
win_ll <- lonlat_box(WIN_LL["xmin"], WIN_LL["xmax"], WIN_LL["ymin"], WIN_LL["ymax"], n = 60)
nile   <- rivers |> filter(name_en %in% NILE_NAMES) |> st_transform(CRS_NILE)
nile$w <- ifelse(nile$name_en == "Nile", 1.5, ifelse(nile$name_en %in% c("White Nile", "Blue Nile"), 1.1, 0.7))
lakes  <- lakes[lengths(st_intersects(lakes, win_ll)) > 0, ] |> st_transform(CRS_NILE)
countries <- countries[lengths(st_intersects(countries, win_ll)) > 0, ] |> st_transform(CRS_NILE)
places <- places |> st_transform(CRS_NILE)
places <- places[lengths(st_intersects(places, st_transform(win_ll, CRS_NILE))) > 0, ]

# ==============================================================================
# 06-07. SPATIAL PROCESSING AND ANALYSIS: distance from each place to the nearest Nile line
# ==============================================================================
nile_u <- st_union(st_geometry(nile))
places$d_km <- as.numeric(st_distance(places, nile_u)) / 1000
study_all <- places[places$ADM0NAME %in% STUDY, ]
# Natural Earth's Nile line ends at about 30.1N (Cairo) and has no Delta branches, so Delta towns would look
# "far" from a river they sit on. Places of Lower Egypt (north of the line's end) are therefore set aside.
LINE_END_N <- round(max(st_coordinates(st_transform(nile[nile$name_en == "Nile", ], 4326))[, 2]), 1)
delta  <- study_all$ADM0NAME == "Egypt" & study_all$LATITUDE > LINE_END_N + 0.1
study  <- study_all[!delta, ]
n_delta <- sum(delta); pop_delta <- sum(study_all$POP_MAX[delta])
message(sprintf("Nile line ends at %.1fN; %d Lower Egypt places (%.1f million) set aside", LINE_END_N, n_delta, pop_delta / 1e6))
tab <- do.call(rbind, lapply(BANDS_KM, function(b) data.frame(
  band = b,
  places = 100 * mean(study$d_km <= b),
  people = 100 * sum(study$POP_MAX[study$d_km <= b]) / sum(study$POP_MAX))))
by_country <- do.call(rbind, lapply(STUDY, function(cn) { s <- study[study$ADM0NAME == cn, ]
  data.frame(country = cn, n = nrow(s), within10 = 100 * mean(s$d_km <= 10), people10 = 100 * sum(s$POP_MAX[s$d_km <= 10]) / sum(s$POP_MAX)) }))
print(tab); print(by_country)
n_study <- nrow(study)

# ==============================================================================
# 08-09. CARTOGRAPHY AND MAP
# ==============================================================================
near <- places$d_km <= 10
places$cls <- ifelse(!places$ADM0NAME %in% STUDY, "outside", ifelse(places$ADM0NAME == "Egypt" & places$LATITUDE > LINE_END_N + 0.1, "delta", ifelse(near, "near", "far")))
bb <- st_bbox(st_transform(win_ll, CRS_NILE))

lab_names <- c("Cairo", "Alexandria", "Aswan", "Luxor", "Khartoum", "Omdurman", "Port Sudan", "Juba", "Wadi Halfa", "Dongola")
labs <- places[places$NAME %in% lab_names & places$ADM0NAME %in% c(STUDY, "South Sudan"), ]
labs <- labs[!duplicated(labs$NAME), ]; labs <- cbind(labs, st_coordinates(labs))

p_map <- ggplot() +
  geom_sf(data = countries, fill = NA, colour = alpha(INK, 0.18), linewidth = 0.2) +
  geom_sf(data = st_buffer(nile_u, 10000), fill = alpha(RIVER, 0.12), colour = NA) +             # the 10 km corridor
  geom_sf(data = lakes, fill = alpha(RIVER, 0.3), colour = RIVER, linewidth = 0.15) +
  geom_sf(data = nile, aes(linewidth = w), colour = RIVER, lineend = "round") + scale_linewidth_identity() +
  geom_sf(data = places[places$cls == "outside", ], aes(size = POP_MAX), colour = alpha(INK, 0.3), shape = 16) +
  geom_sf(data = places[places$cls == "delta", ], aes(size = POP_MAX), colour = alpha(INK, 0.55), shape = 21, fill = NA, stroke = 0.5) +
  geom_sf(data = places[places$cls == "far", ], aes(size = POP_MAX), colour = CLAY, shape = 21, fill = alpha(CLAY, 0.15), stroke = 0.6) +
  geom_sf(data = places[places$cls == "near", ], aes(size = POP_MAX), colour = INK, shape = 16, alpha = 0.85) +
  scale_size_area(max_size = 6, breaks = c(1e5, 1e6, 1e7), labels = c("100 thousand", "1 million", "10 million"), name = "Population (Natural Earth, largest estimate)") +
  ggrepel::geom_text_repel(data = labs, aes(X, Y, label = NAME), size = 2.5, family = FONT, fontface = "bold", colour = INK,
                           min.segment.length = 0, segment.size = 0.2, box.padding = 0.35, seed = 7, max.overlaps = Inf) +
  coord_sf(xlim = bb[c("xmin", "xmax")], ylim = bb[c("ymin", "ymax")], expand = FALSE, crs = CRS_NILE) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(plot.margin = margin(0, 4, 0, 0), legend.position = "none")

# Right column: the answer as three paired bars
CL <- c("within 5 km", "5-25 km", "25-100 km", "over 100 km")
study$dcl <- cut(study$d_km, c(-Inf, 5, 25, 100, Inf), labels = CL)
bar <- rbind(
  data.frame(lab = CL, v = as.numeric(table(study$dcl)) / nrow(study) * 100, what = "Share of places"),
  data.frame(lab = CL, v = as.numeric(tapply(study$POP_MAX, study$dcl, sum, default = 0)) / sum(study$POP_MAX) * 100, what = "Share of people"))
bar$lab <- factor(bar$lab, levels = CL)
print(bar)
p_bar <- ggplot(bar, aes(lab, v, fill = what)) +
  geom_col(position = position_dodge(width = 0.75), width = 0.68) +
  geom_text(aes(label = sprintf("%.0f%%", v)), position = position_dodge(width = 0.75), vjust = -0.4, size = 3, family = FONT, fontface = "bold", colour = INK) +
  scale_fill_manual(values = c("Share of places" = RIVER, "Share of people" = INK), name = NULL) +
  scale_y_continuous(limits = c(0, 100), expand = c(0, 0)) +
  labs(title = sprintf("Egypt (south of the Delta) and Sudan:\n%d populated places, by distance from the Nile", n_study), x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.x = element_text(size = 7.2, colour = INK, margin = margin(t = 3)), legend.position = "bottom", legend.text = element_text(size = 8),
        plot.title = element_text(size = 8.8, colour = INK, margin = margin(b = 4), lineheight = 1.05), plot.background = element_rect(fill = PAPER, colour = NA),
        plot.margin = margin(2, 4, 2, 4))

# Dot key as a small text-and-symbol panel
p_key <- ggplot() +
  annotate("point", x = 0.05, y = 0.85, size = 3.2, colour = INK, shape = 16) + annotate("text", x = 0.14, y = 0.85, label = "place within 10 km of the Nile", hjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("point", x = 0.05, y = 0.55, size = 3.2, colour = CLAY, shape = 21, fill = alpha(CLAY, 0.15), stroke = 0.7) + annotate("text", x = 0.14, y = 0.55, label = "place farther than 10 km", hjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("point", x = 0.05, y = 0.25, size = 3.2, colour = alpha(INK, 0.55), shape = 21, fill = NA, stroke = 0.6) + annotate("text", x = 0.14, y = 0.25, label = sprintf("Lower Egypt: %d places, not tested", n_delta), hjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("point", x = 0.05, y = -0.05, size = 2.6, colour = alpha(INK, 0.3), shape = 16) + annotate("text", x = 0.14, y = -0.05, label = "other countries (not counted)", hjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("text", x = 0.02, y = -0.42, vjust = 1, label = "Dot area is proportional to population.\nThe pale band is the 10 km corridor.", hjust = 0, size = 2.5, family = FONT, colour = alpha(INK, 0.75)) +
  xlim(0, 1) + ylim(-0.75, 1) + theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 2))

e <- by_country[by_country$country == "Egypt", ]; s <- by_country[by_country$country == "Sudan", ]
subtitle <- sprintf(paste0("Natural Earth's Nile line ends at Cairo, so the %d places of Lower Egypt are set aside. Of the other %d places in Egypt and Sudan, ",
                           "%.0f%% lie within 10 km of the Nile and its main tributaries, and they hold %.0f%% of the listed population. ",
                           "Those off the river are mostly Red Sea ports and towns of eastern and western Sudan."),
                    n_delta, n_study, tab$places[tab$band == 10], tab$people[tab$band == 10])

right <- (p_bar / p_key) + plot_layout(heights = c(3, 1.2))
combined <- (p_map | right) + plot_layout(widths = c(2.1, 1)) +
  plot_annotation(
    title = "A Thread of Blue, a String of Cities", subtitle = paste(strwrap(subtitle, 86), collapse = "\n"),
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                     "\nData: Natural Earth 1:10m rivers and lake centerlines, lakes, populated places and countries (public domain). Nothing else was used.",
                     "\nNatural Earth lists a rank-selected set of places, not a census (largest available population estimate); distance is straight line to the nearest Nile line of the 1:10M data, which has no Delta branches.",
                     "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert Azimuthal Equal Area centred on 31°E, 15°N"),
    theme = theme(plot.background = element_rect(fill = PAPER, colour = NA),
                  plot.title = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
                  plot.subtitle = element_text(family = FONT, size = 9.5, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
                  plot.caption = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
                  plot.margin = margin(18, 14, 12, 14)))
combined
# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "10_minute_map", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map | (p_key / plot_spacer() + plot_layout(heights = c(1.2, 3)))) + plot_layout(widths = c(2.1, 1)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)
write_metadata(
  day = DAY, theme = THEME, title = "A Thread of Blue, a String of Cities",
  area = "Nile basin (22-42E, 3S-33N)", question = "What share of the populated places in Egypt and Sudan lie within a few kilometres of the Nile?",
  main_data = "Natural Earth 1:10m rivers and lake centerlines, populated places", secondary = "Natural Earth lakes, countries",
  period = "Natural Earth version as downloaded 2026-10-02", crs = "Lambert Azimuthal Equal Area (31E, 15N)", resolution = "1:10,000,000",
  packages = "sf, dplyr, ggplot2, patchwork, ggrepel, ragg",
  limitations = "Natural Earth populated places are a rank-selected list, not a census; population is the largest available estimate; distances are straight-line to the generalised 1:10M river line; small n (72 places); the Nile system is defined by Natural Earth names (Nile, White Nile, Blue Nile, Atbara).")
