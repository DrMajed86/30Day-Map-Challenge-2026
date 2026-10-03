# ==============================================================================
# Day 14: Borgesian map
# Every building in Manhattan at its own footprint, coloured by the decade it was completed.
# A map that tries to hold the territory itself: 44,600 buildings, no basemap, printed large
# enough to be zoomed.
# Scientific question: how does the built fabric of Manhattan record growth by decade, and how
# much more orderly is the 1811 street grid (north of 14th Street) than the older city below it?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_14_borgesian.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("jsonlite")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 14
THEME <- "Borgesian map"

CRS_M <- "EPSG:32618"                                   # WGS84 / UTM 18N, metres (analysis and map)
FEATURE_BUILDING <- 2100                                # NYC feature code "Building"
P14 <- c(lon = -73.9910, lat = 40.7359)                 # Union Square: a point on 14th Street, the south edge of the 1811 grid
ALIGN_DEG <- 5                                          # an edge counts as grid-aligned within this angle of the street grid
DEC_FIRST <- 1840                                       # decade classes start here; earlier buildings share the first class
POSTER <- c(w = 16, h = 33)                             # inches, at 300 dpi

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
nyc_dir  <- raw_path("north_america", "nyc"); dir.create(nyc_dir, recursive = TRUE, showWarnings = FALSE)
f_bld    <- file.path(nyc_dir, "nyc_building_footprints_manhattan.geojson")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# NYC Open Data, "BUILDING" footprints (dataset 5zhs-2jue), Socrata API: every record whose BIN starts with 1
# (borough code 1 = Manhattan).
# ==============================================================================
if (!file.exists(f_bld)) {
  u <- paste0("https://data.cityofnewyork.us/resource/5zhs-2jue.geojson?$select=the_geom,bin,construction_year,height_roof,feature_code,last_status_type,name,base_bbl",
              "&$where=", utils::URLencode("bin >= 1000000 AND bin < 2000000", reserved = TRUE), "&$limit=60000")
  utils::download.file(u, f_bld, mode = "wb", quiet = TRUE)
  log_data(f_bld, "https://data.cityofnewyork.us/resource/5zhs-2jue (NYC Open Data, Building Footprints, Office of Technology and Innovation)", DAY, "Manhattan (BIN 1000000-1999999)")
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
raw <- st_read(f_bld, quiet = TRUE)
message(sprintf("%s footprints read", format(nrow(raw), big.mark = ",")))
bld <- raw[raw$feature_code == as.character(FEATURE_BUILDING), ] |> st_transform(CRS_M) |> st_make_valid()
bld <- bld[!st_is_empty(bld), ]
bld$year <- suppressWarnings(as.integer(bld$construction_year)); bld$year[!is.na(bld$year) & bld$year <= 0] <- NA
bld$height <- suppressWarnings(as.numeric(bld$height_roof)); bld$height[!is.na(bld$height) & bld$height <= 0] <- NA
bld$area <- as.numeric(st_area(bld))
message(sprintf("%s buildings (feature code %d); %s with a construction year (%.1f%%); other structures dropped: %d",
                format(nrow(bld), big.mark = ","), FEATURE_BUILDING, format(sum(!is.na(bld$year)), big.mark = ","), mean(!is.na(bld$year)) * 100, nrow(raw) - nrow(bld)))

# Decade classes
dec <- ifelse(is.na(bld$year), NA, pmax(floor(bld$year / 10) * 10, DEC_FIRST))
DEC_LEVELS <- seq(DEC_FIRST, 2020, by = 10)
DEC_LABS <- c(paste0("before ", DEC_FIRST + 10), paste0(DEC_LEVELS[-1], "s"))
bld$decade <- factor(dec, levels = DEC_LEVELS, labels = DEC_LABS)

# ==============================================================================
# 06-07. ANALYSIS
# ==============================================================================
# --- Street grid: dominant orientation of building edges north of 14th Street ---
co <- st_coordinates(st_geometry(bld))
fid_col <- ncol(co)                                   # last column: feature index (L1 = ring, L2 = polygon part, L3 = feature for MULTIPOLYGON)
ring_id <- apply(co[, 3:ncol(co), drop = FALSE], 1, paste, collapse = "_")
n <- nrow(co)
same <- ring_id[-1] == ring_id[-n]
dx <- diff(co[, 1]); dy <- diff(co[, 2])
seg <- data.frame(f = co[-n, fid_col][same], len = sqrt(dx^2 + dy^2)[same], az = (atan2(dx, dy) * 180 / pi)[same])
seg <- seg[seg$len >= 2, ]
cent <- st_coordinates(st_centroid(st_geometry(bld)))
p14 <- st_coordinates(st_transform(st_sfc(st_point(P14), crs = 4326), CRS_M))
# Axis of the avenues: first estimate with the whole island, then refine with the part north of 14th Street
az90 <- seg$az %% 90
mode_deg <- function(a, w) { h <- tapply(w, round(a * 2) / 2, sum); as.numeric(names(h)[which.max(h)]) }
theta0 <- mode_deg(az90, seg$len)
u_of <- function(x, y, th) x * sin(th * pi / 180) + y * cos(th * pi / 180)      # coordinate along the avenue axis (th = azimuth of the avenues)
u_c <- u_of(cent[, 1], cent[, 2], theta0); u_14 <- u_of(p14[1], p14[2], theta0)
north <- u_c >= u_14
seg$north <- north[seg$f]
theta <- mode_deg(az90[seg$north], seg$len[seg$north])
u_c <- u_of(cent[, 1], cent[, 2], theta); u_14 <- u_of(p14[1], p14[2], theta); north <- u_c >= u_14
bld$zone <- factor(ifelse(north, "North of 14th Street", "South of 14th Street"), levels = c("South of 14th Street", "North of 14th Street"))
seg$north <- north[seg$f]
seg$dev <- ((seg$az - theta + 45) %% 90) - 45                      # degrees from the nearest grid axis, -45..45
seg$adev <- abs(seg$dev)
aligned <- tapply(seg$len * (seg$adev <= ALIGN_DEG), seg$north, sum) / tapply(seg$len, seg$north, sum) * 100
message(sprintf("Grid axis (avenue azimuth in UTM 18N): %.1f deg; aligned share of edge length (within %d deg): south of 14th %.0f%%, north %.0f%%", theta, ALIGN_DEG, aligned["FALSE"], aligned["TRUE"]))
# Cumulative share of edge length within x degrees of the grid
xs <- seq(0, 45, by = 0.5)
ord_h <- do.call(rbind, lapply(c(TRUE, FALSE), function(nn) { s <- seg[seg$north == nn, ]
  data.frame(zone = ifelse(nn, "North of 14th Street", "South of 14th Street"), bin = xs, share = vapply(xs, function(x) sum(s$len[s$adev <= x]) / sum(s$len), 0)) }))

# --- Decades and age ---
zt <- bld |> st_drop_geometry() |> group_by(zone) |>
  summarise(n = n(), dated = sum(!is.na(year)), med_year = median(year, na.rm = TRUE), pre1900 = mean(year < 1900, na.rm = TRUE) * 100,
            pre1930 = mean(year < 1930, na.rm = TRUE) * 100, post1960 = mean(year >= 1960, na.rm = TRUE) * 100, .groups = "drop")
print(as.data.frame(zt))
dc <- bld |> st_drop_geometry() |> filter(!is.na(decade)) |> count(decade, zone) |> tidyr::complete(decade, zone, fill = list(n = 0))
yr_all <- bld$year[!is.na(bld$year)]
message(sprintf("Median year %d; %.0f%% completed 1880-1929; pre-1850: %d buildings; 2000 or later: %d (%.1f%%); round-year spikes (1900/1910/1920): %.0f%% of dated buildings",
                median(yr_all), mean(yr_all >= 1880 & yr_all <= 1929) * 100, sum(yr_all < 1850), sum(yr_all >= 2000), mean(yr_all >= 2000) * 100,
                mean(yr_all %in% c(1900, 1910, 1920)) * 100))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
NIGHT <- "#0a0d14"; INKL <- "#ece8de"; UNK <- "#4a5060"
PAL <- colorRampPalette(c("#ffe08a", "#ffa35c", "#ff5d73", "#c04bd0", "#6b5bff", "#2f8bff", "#26d0e0", "#4be3a8"))(length(DEC_LABS)); names(PAL) <- DEC_LABS
bld$col <- ifelse(is.na(bld$decade), UNK, PAL[as.character(bld$decade)])
bb <- st_bbox(bld); pad <- 350
vb <- c(bb["xmin"] - pad, bb["xmax"] + pad, bb["ymin"] - pad, bb["ymax"] + pad)

base_layers <- list(
  geom_sf(data = bld, aes(fill = col), colour = alpha(NIGHT, 0.9), linewidth = 0.04),
  scale_fill_identity())

# ==============================================================================
# 09. POSTER AND DETAIL
# ==============================================================================
# Side panels placed inside the empty lower-right of the island's bounding box
dc$decade <- factor(dc$decade, levels = DEC_LABS)
p_hist <- ggplot(dc, aes(n, decade, fill = decade, alpha = zone)) +
  geom_col(width = 0.82, position = "stack", show.legend = FALSE) +
  scale_fill_manual(values = PAL) + scale_alpha_manual(values = c("South of 14th Street" = 1, "North of 14th Street" = 0.62)) +
  scale_y_discrete(limits = rev(DEC_LABS)) + scale_x_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Buildings by decade completed", subtitle = "full colour south of 14th Street, faded north of it", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 11) +
  theme(text = element_text(colour = INKL), axis.text.y = element_text(size = 9.5, colour = INKL, hjust = 1, margin = margin(r = 5)),
        plot.title = element_text(size = 12.5, face = "bold", colour = INKL), plot.subtitle = element_text(size = 8.5, colour = alpha(INKL, 0.7), margin = margin(b = 6)),
        plot.margin = margin(0, 6, 0, 46), plot.background = element_rect(fill = alpha(NIGHT, 0.0), colour = NA))

ord_col <- c("South of 14th Street" = "#ffa35c", "North of 14th Street" = "#26d0e0")
p_ord <- ggplot(ord_h, aes(bin, share, colour = zone)) +
  geom_line(linewidth = 1.2) + geom_vline(xintercept = ALIGN_DEG, linetype = "22", colour = alpha(INKL, 0.5), linewidth = 0.3) +
  geom_point(data = ord_h[ord_h$bin == ALIGN_DEG, ], size = 3) +
  geom_text(data = ord_h[ord_h$bin == ALIGN_DEG, ], aes(label = sprintf("%.0f%%", share * 100)), hjust = -0.35, vjust = c(-0.5, 1.4), size = 3.6, family = FONT, fontface = "bold", show.legend = FALSE) +
  annotate("text", x = ALIGN_DEG + 1.2, y = 0.05, label = sprintf("%d\u00b0 from the grid", ALIGN_DEG), hjust = 0, size = 3.1, family = FONT, colour = alpha(INKL, 0.75)) +
  scale_colour_manual(values = ord_col, name = NULL) +
  scale_x_continuous(breaks = c(0, 15, 30, 45), labels = function(v) paste0(v, "\u00b0"), expand = c(0, 0)) + scale_y_continuous(labels = function(v) sprintf("%.0f%%", v * 100), limits = c(0, 1)) +
  labs(title = "How orderly are the edges?", subtitle = "Share of building-edge length lying within an angle of the street grid", x = "Angle from the nearest grid axis", y = NULL) +
  theme_minimal(base_family = FONT, base_size = 11) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 9), axis.title.x = element_text(size = 9, colour = alpha(INKL, 0.8)),
        plot.title = element_text(size = 12.5, face = "bold", colour = INKL), plot.subtitle = element_text(size = 8.5, colour = alpha(INKL, 0.7), margin = margin(b = 6)),
        legend.position = "bottom", legend.text = element_text(size = 9, colour = INKL), plot.background = element_rect(fill = alpha(NIGHT, 0.0), colour = NA),
        panel.background = element_rect(fill = NA, colour = NA))

width_m <- vb[2] - vb[1]; height_m <- vb[4] - vb[3]
map_w_in <- POSTER["w"] - 1.2
scale_den <- round(width_m / (map_w_in * 0.0254), -2)
foot <- function(extra = NULL) paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
  "\nData: NYC Open Data, Building Footprints (NYC Office of Technology and Innovation); footprints with feature code 'Building', completion year from the City's records.",
  if (!is.null(extra)) paste0("\n", extra),
  "\nMap and analysis: ", AUTHOR, "   |   Projection: UTM zone 18N (EPSG:32618)")

# --- the poster ---
p_map <- ggplot() + base_layers +
  coord_sf(xlim = vb[1:2], ylim = vb[3:4], expand = FALSE, crs = CRS_M, datum = NA) +
  theme_map(bg = NIGHT, fg = INKL, base = 14) + theme(plot.margin = margin(0, 0, 0, 0))
p_side <- (p_hist / p_ord) + plot_layout(heights = c(1.55, 1))
inset <- p_map + inset_element(p_side, left = 0.63, bottom = 0.03, right = 0.995, top = 0.40, align_to = "panel")

subtitle <- sprintf(paste0("%s buildings, each at its own footprint and shaded by the decade it was completed, with no street layer: the streets are the gaps. The island is a record of 1880–1929, ",
                           "when %.0f%% of its dated buildings went up; %.0f%% south of 14th Street were completed before 1900, against %.0f%% north of it. ",
                           "The 1811 grid shows in the edges: %.0f%% of building-edge length north of 14th Street lies within %d° of the grid, %.0f%% south of it."),
                    format(nrow(bld), big.mark = ","), mean(yr_all >= 1880 & yr_all <= 1929) * 100, zt$pre1900[zt$zone == "South of 14th Street"], zt$pre1900[zt$zone == "North of 14th Street"],
                    aligned["TRUE"], ALIGN_DEG, aligned["FALSE"])
poster <- inset + plot_annotation(
  title    = "Manhattan, Building by Building",
  subtitle = paste(strwrap(subtitle, 120), collapse = "\n"),
  caption  = foot(paste0(sprintf("Printed at about 1:%s; at 1:1 this map would measure %.1f km by %.1f km. Colour is the decade of completion; grey = no year recorded (%.1f%%).",
                                 format(scale_den, big.mark = ","), width_m / 1000, height_m / 1000, mean(is.na(bld$year)) * 100),
                         "\nYears for older buildings are often rounded (spikes at 1900, 1910 and 1920), so decades are the honest unit.")),
  theme = theme(plot.background = element_rect(fill = NIGHT, colour = NA),
                plot.title = element_text(family = FONT, face = "bold", size = 46, colour = INKL, margin = margin(b = 8)),
                plot.subtitle = element_text(family = FONT, size = 17, colour = alpha(INKL, 0.85), lineheight = 1.2, margin = margin(b = 16)),
                plot.caption = element_text(family = FONT, size = 11, colour = alpha(INKL, 0.7), hjust = 0, lineheight = 1.3),
                plot.margin = margin(36, 36, 28, 36)))
if (interactive()) print(poster)
save_map(poster, DAY, "borgesian", width = POSTER["w"], height = POSTER["h"], bg = NIGHT)

# --- a shareable 8 x 10 in detail: Lower Manhattan ---
dv <- st_bbox(st_transform(lonlat_box(-74.0225, -73.9825, 40.7005, 40.7335, n = 60), CRS_M))
p_det <- ggplot() + base_layers +
  coord_sf(xlim = c(dv["xmin"], dv["xmax"]), ylim = c(dv["ymin"], dv["ymax"]), expand = FALSE, crs = CRS_M, datum = NA) +
  theme_map(bg = NIGHT, fg = INKL, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))
# decade key for the detail
key <- data.frame(decade = factor(DEC_LABS, levels = DEC_LABS), x = (seq_along(DEC_LABS) - 1) %% 10, y = -((seq_along(DEC_LABS) - 1) %/% 10))
p_key <- ggplot(key) + geom_tile(aes(x, y, fill = decade), width = 0.9, height = 0.55) +
  geom_text(aes(x, y - 0.42, label = decade), size = 2.5, family = FONT, colour = INKL) + scale_fill_manual(values = PAL, guide = "none") +
  scale_x_continuous(expand = expansion(add = 0.5)) + scale_y_continuous(expand = expansion(add = c(0.7, 0.5))) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA))
det <- (p_det / p_key) + plot_layout(heights = c(6.4, 0.7)) + plot_annotation(
  title = "Lower Manhattan, Zoomed In",
  subtitle = paste(strwrap("The same map at street scale: the older, irregular fabric below 14th Street. Every footprint is drawn and coloured by the decade of completion. Pale yellow marks the oldest (before 1850), orange the 1860s and 1870s of the cast-iron blocks, and the blue and teal blocks at the left are Battery Park City, built on landfill from the 1970s.", 96), collapse = "\n"),
  caption = foot("Detail of the Day 14 poster. Years for older buildings are often rounded, so decades, not years."),
  theme = theme(plot.background = element_rect(fill = NIGHT, colour = NA),
                plot.title = element_text(family = FONT, face = "bold", size = 21, colour = INKL, margin = margin(b = 4)),
                plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INKL, 0.85), lineheight = 1.15, margin = margin(b = 8)),
                plot.caption = element_text(family = FONT, size = 6.2, colour = alpha(INKL, 0.65), hjust = 0, lineheight = 1.25),
                plot.margin = margin(16, 14, 12, 14)))
save_map(det, DAY, "borgesian_detail", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_det / p_key) + plot_layout(heights = c(6.4, 0.7)), DAY, THEME, bg = NIGHT, fg = INKL)

# ==============================================================================
# 10. METADATA
# ==============================================================================
write_metadata(
  day = DAY, theme = THEME, title = "Manhattan, Building by Building",
  area = "Manhattan, New York City (all footprints with a Manhattan BIN, including Governors and Roosevelt Islands)",
  question = "How does the built fabric of Manhattan record growth by decade, and how much more orderly is the 1811 street grid north of 14th Street than the older city below it?",
  main_data = "NYC Open Data, Building Footprints (5zhs-2jue): footprints with feature code 2100 (Building), construction_year, height_roof",
  secondary = "None. Grid angle estimated from the footprints' own edges; 14th Street located by the Union Square point (-73.9910, 40.7359).",
  period = "Footprints as published in 2026 (dataset updated 2026-09); completion years from 1710s to 2026",
  crs = "WGS84 / UTM zone 18N (EPSG:32618)",
  resolution = "Vector, photogrammetric footprints (stated +/- 2 ft for photogrammetric features)",
  packages = "sf, dplyr, tidyr, ggplot2, patchwork, jsonlite, ragg",
  size = sprintf("%.0f x %.0f in @ 300 dpi (poster); 8 x 10 in @ 300 dpi (detail)", POSTER["w"], POSTER["h"]),
  limitations = "Construction year is the City's recorded completion year of the current building, not the date of the site's first use; for older buildings many years are rounded (clear spikes at 1900, 1910 and 1920), so only decades are shown. About 1.6% of buildings have no year and are grey. Only feature code Building is drawn (garages, sheds, canopies, skybridges and placeholders are dropped, about 570 features). Buildings are footprints, not parcels or blocks; a building rebuilt on an older site shows only its present decade. 14th Street is taken as the south edge of the 1811 grid (the grid plan also covers some area south of it and the street pattern changes elsewhere); the grid angle is estimated from the data, and edge alignment is a simple measure that ignores curved or diagonal streets such as Broadway. Printed scale is nominal."
)
