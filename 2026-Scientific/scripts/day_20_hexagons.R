# ==============================================================================
# Day 20: Hexagons
# California wildfire recurrence on an H3 hexagon grid, 1950 to 2025.
# Scientific question: where has fire recurred most often, and how much of each hexagon has burned?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_20_hexagons.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)
need("httr", "jsonlite", "h3jsr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 20
THEME <- "Hexagons"

CRS_CA   <- "EPSG:3310"                       # NAD83 / California Albers (equal area)
H3_RES   <- 5                                 # H3 resolution 5: hexagons of about 253 km2 on average
YEAR0    <- 1950
CELL_M   <- 500                               # raster used to count overlapping fires
MIN_IN   <- 0.5                               # a hexagon is kept if at least this share of it lies inside California
SIMPLIFY <- 150                               # m, geometry tolerance requested from the server
FRAP <- "https://services1.arcgis.com/jUJYIo9tSA7EHvfZ/arcgis/rest/services/California_Historic_Fire_Perimeters/FeatureServer/0/query"

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
ca_dir  <- raw_path("north_america", "california_fire"); dir.create(ca_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir  <- raw_path("europe_africa", "natural_earth")
f_frap  <- file.path(ca_dir, "calfire_frap_perimeters_simplified_3310.rds")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# CAL FIRE FRAP historical fire perimeters (public ArcGIS feature service), geometry simplified by the server to
# about 150 m, returned in California Albers. Natural Earth for the state outline and place names.
# ==============================================================================
ensure_file(file.path(ne_dir, "ne_10m_admin_1_states_provinces.zip"), "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_admin_1_states_provinces.zip", DAY, "Natural Earth 1:10m admin-1 states and provinces")
ensure_file(file.path(ne_dir, "ne_10m_populated_places.zip"), "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_populated_places.zip", DAY, "Natural Earth 1:10m populated places")
if (!file.exists(f_frap)) {
  n <- jsonlite::fromJSON(httr::content(httr::GET(FRAP, query = list(where = "1=1", returnCountOnly = "true", f = "json")), "text", encoding = "UTF-8"))$count
  message(n, " fire perimeters in the service")
  pages <- lapply(seq(0, n - 1, by = 500), function(off) {
    for (i in 1:4) {
      r <- tryCatch(httr::GET(FRAP, query = list(where = "1=1", outFields = "OBJECTID,YEAR_,FIRE_NAME,AGENCY,ALARM_DATE,OBJECTIVE,GIS_ACRES,COMPLEX_NAME,COMPLEX_ID,CAUSE", outSR = 3310, maxAllowableOffset = SIMPLIFY,
                                                    resultOffset = off, resultRecordCount = 500, orderByFields = "OBJECTID", f = "geojson"), httr::timeout(180)), error = function(e) NULL)
      if (!is.null(r) && httr::status_code(r) == 200) {
        g <- tryCatch(suppressWarnings(sf::st_read(httr::content(r, "text", encoding = "UTF-8"), quiet = TRUE)), error = function(e) NULL)
        if (!is.null(g)) return(g)
      }
      Sys.sleep(3 * i)
    }
    stop("FRAP page failed at offset ", off)
  })
  frap <- do.call(rbind, pages); frap <- st_set_crs(frap, st_crs(pages[[1]]))
  saveRDS(frap, f_frap)
  log_data(f_frap, "CAL FIRE FRAP California Historic Fire Perimeters (ArcGIS feature service, geometry simplified 150 m, EPSG:3310)", DAY, sprintf("%d perimeters", nrow(frap)))
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
frap <- readRDS(f_frap)
message(sprintf("FRAP: %d perimeters, years %d-%d; CRS %s", nrow(frap), min(frap$YEAR_, na.rm = TRUE), max(frap$YEAR_, na.rm = TRUE), st_crs(frap)$input))
if (is.na(st_crs(frap)$epsg) || st_crs(frap)$epsg != 3310) frap <- st_transform(st_set_crs(frap, 3310), 3310)
frap <- st_make_valid(frap)
frap <- suppressWarnings(st_collection_extract(frap, "POLYGON")); frap <- frap[!st_is_empty(frap), ]     # make_valid can leave lines and points behind
dup_id <- frap$OBJECTID[duplicated(frap$OBJECTID)]                                                   # records that were split into several parts: merge them back
if (length(dup_id)) {
  split_rows <- frap[frap$OBJECTID %in% dup_id, ]
  merged <- split_rows |> group_by(OBJECTID) |> summarise(YEAR_ = first(YEAR_), FIRE_NAME = first(FIRE_NAME), AGENCY = first(AGENCY), ALARM_DATE = first(ALARM_DATE), OBJECTIVE = first(OBJECTIVE),
                                                          GIS_ACRES = first(GIS_ACRES), COMPLEX_NAME = first(COMPLEX_NAME), COMPLEX_ID = first(COMPLEX_ID), CAUSE = first(CAUSE), .groups = "drop")
  frap <- rbind(frap[!frap$OBJECTID %in% dup_id, names(merged)], merged)
}
frap <- st_cast(st_make_valid(frap), "MULTIPOLYGON")
n0 <- nrow(frap)
# Wildfire perimeters only: drop prescribed/resource-benefit burns (OBJECTIVE 2); keep suppression (1) and unclassified old records
frap <- frap[is.na(frap$OBJECTIVE) | frap$OBJECTIVE != 2, ]; n1 <- nrow(frap)
# A complex's own perimeter can sit beside its component fires: drop the whole-complex record when components exist
has_comp <- frap$COMPLEX_NAME %in% frap$COMPLEX_NAME[!is.na(frap$COMPLEX_NAME) & toupper(frap$FIRE_NAME) != toupper(frap$COMPLEX_NAME)]
drop_cx <- !is.na(frap$COMPLEX_NAME) & toupper(frap$FIRE_NAME) == toupper(frap$COMPLEX_NAME) & has_comp
frap <- frap[!drop_cx, ]; n2 <- nrow(frap)
# Exact duplicates (same name, year, acres)
frap <- frap[!duplicated(st_drop_geometry(frap[, c("FIRE_NAME", "YEAR_", "GIS_ACRES")])), ]; n3 <- nrow(frap)
frap <- frap[!is.na(frap$YEAR_) & frap$YEAR_ >= YEAR0, ]; n4 <- nrow(frap)
message(sprintf("Perimeters: %d all; %d without prescribed burns; %d without whole-complex duplicates; %d without exact duplicates; %d from %d on", n0, n1, n2, n3, n4, YEAR0))

states <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_admin_1_states_provinces.zip")), quiet = TRUE) |> st_make_valid()
ca <- states[states$name == "California" & states$admin == "United States of America", ] |> st_transform(CRS_CA)
ca_km2 <- as.numeric(st_area(ca)) / 1e6
message(sprintf("California (Natural Earth outline): %.0f km2", ca_km2))
pp <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE)

# --- H3 hexagons over California ---
ca_ll <- st_transform(ca, 4326); ca_buf <- st_buffer(ca_ll, 0.4)
cells <- unique(unlist(h3jsr::polygon_to_cells(ca_buf, res = H3_RES)))
hx <- h3jsr::cell_to_polygon(cells, simple = FALSE); hx$h3 <- cells
hx <- st_transform(hx, CRS_CA); hx$area_km2 <- as.numeric(st_area(hx)) / 1e6
ix <- suppressWarnings(st_intersection(hx["h3"], st_union(ca))); ix$a <- as.numeric(st_area(ix)) / 1e6
hx$in_ca <- tapply(ix$a, ix$h3, sum)[hx$h3]; hx$in_ca[is.na(hx$in_ca)] <- 0
message(sprintf("%d H3 res-%d cells over a buffered California; hexagon area %.0f-%.0f km2 (mean %.0f)", nrow(hx), H3_RES, min(hx$area_km2), max(hx$area_km2), mean(hx$area_km2)))

# ==============================================================================
# 06-07. ANALYSIS
# Overlapping fire perimeters are counted on a 500 m raster inside California; each hexagon then gets
#   F   share of its California land burned at least once since 1950,
#   R   mean number of times the burned cells burned (recurrence),
#   cum cumulative burn multiple (burned area summed over fires / hexagon area = F x R),
#   n   number of distinct fire perimeters touching the hexagon.
# ==============================================================================
hx <- hx[hx$in_ca / hx$area_km2 >= MIN_IN, ]; hx$id <- seq_len(nrow(hx))
message(sprintf("%d hexagons kept (at least %.0f%% inside California)", nrow(hx), MIN_IN * 100))
bb <- st_bbox(ca)
grid <- rast(xmin = floor(bb["xmin"] / CELL_M) * CELL_M - 20000, xmax = ceiling(bb["xmax"] / CELL_M) * CELL_M + 20000, ymin = floor(bb["ymin"] / CELL_M) * CELL_M - 20000, ymax = ceiling(bb["ymax"] / CELL_M) * CELL_M + 20000,
             resolution = CELL_M, crs = CRS_CA)
mask_ca <- rasterize(vect(ca), grid, field = 1, background = 0)
hexr <- rasterize(vect(hx), grid, field = "id")
count_fires <- function(f) { if (nrow(f) == 0) return(grid * 0); rasterize(vect(f), grid, field = 1, fun = "sum", background = 0) }
f_cnt <- file.path(proc_dir, "fire_count_1950_2025_500m.tif")
if (!file.exists(f_cnt)) writeRaster(count_fires(frap), f_cnt, overwrite = TRUE, datatype = "INT2U")
cnt <- rast(f_cnt)
cnt_old <- count_fires(frap[frap$YEAR_ < 2000, ]); cnt_new <- count_fires(frap[frap$YEAR_ >= 2000, ])
v <- data.frame(hex = values(hexr)[, 1], inca = values(mask_ca)[, 1], n = values(cnt)[, 1], old = values(cnt_old)[, 1], new = values(cnt_new)[, 1])
v <- v[!is.na(v$hex) & v$inca == 1, ]
hs <- v |> group_by(hex) |> summarise(cells = n(), b1 = sum(n >= 1), b2 = sum(n >= 2), b3 = sum(n >= 3), sum_n = sum(n), mx = max(n), .groups = "drop")
hx <- left_join(hx, hs, by = c("id" = "hex"))
hx$F <- hx$b1 / hx$cells; hx$R <- ifelse(hx$b1 > 0, hx$sum_n / hx$b1, NA); hx$cum <- hx$sum_n / hx$cells; hx$F2 <- hx$b2 / hx$cells
touch <- st_intersects(hx, frap); hx$n_fires <- lengths(touch)
cell_km2 <- CELL_M^2 / 1e6
inside <- v; tot_cells <- nrow(inside)
message(sprintf("Statewide (raster, %.0f km2 of California): burned at least once since %d: %.1f%%; twice or more: %.1f%%; three or more: %.1f%%; max overlap count %d",
                tot_cells * cell_km2, YEAR0, mean(inside$n >= 1) * 100, mean(inside$n >= 2) * 100, mean(inside$n >= 3) * 100, max(inside$n)))
new_b <- inside$new >= 1
message(sprintf("Area burned in %d-%d: %.1f%% of California; of it, %.1f%% had also burned in %d-1999", 2000, max(frap$YEAR_), mean(new_b) * 100, mean(inside$old[new_b] >= 1) * 100, YEAR0))
message(sprintf("Hexagons: %d; %.0f%% have no mapped fire since %d; median F among burned hexagons %.2f; hexagons with F >= 0.5: %d; with R >= 1.5: %d",
                nrow(hx), mean(hx$b1 == 0) * 100, YEAR0, median(hx$F[hx$b1 > 0]), sum(hx$F >= 0.5), sum(hx$R >= 1.5, na.rm = TRUE)))
print(summary(hx[, c("F", "R", "cum", "n_fires")] |> st_drop_geometry()))

# By decade: number of perimeters and area (GIS_ACRES, as recorded) -- also shows how complete the early record is
frap$decade <- floor(frap$YEAR_ / 10) * 10
dec <- frap |> st_drop_geometry() |> group_by(decade) |> summarise(fires = n(), km2 = sum(GIS_ACRES, na.rm = TRUE) * 0.00404686, median_km2 = median(GIS_ACRES, na.rm = TRUE) * 0.00404686, .groups = "drop")
print(as.data.frame(dec))
share_recent <- sum(dec$km2[dec$decade >= 2010]) / sum(dec$km2) * 100
message(sprintf("Share of the area recorded as burned since %d that burned in %d onward (summed, with overlaps): %.0f%%", YEAR0, 2010, share_recent))

# Hot spots: hexagons with the highest cumulative burn multiple, named after the nearest populated place
top <- hx[order(-hx$cum), ][1:8, ]
ppu <- st_transform(pp, CRS_CA); cen <- st_centroid(top)
nn <- st_nearest_feature(cen, ppu); top$near <- ppu$NAME[nn]; top$d_km <- as.numeric(st_distance(cen, ppu[nn, ], by_element = TRUE)) / 1000
print(st_drop_geometry(top)[, c("h3", "F", "R", "cum", "n_fires", "near", "d_km")])

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# Each hexagon is drawn twice: a faint full outline, and an ember hexagon inside it whose AREA is proportional to the share
# burned (F) and whose COLOUR is the recurrence (R, mean times burned where it burned).
# ==============================================================================
CHAR <- "#0b0908"; INKL <- "#efe6d8"
EMB <- c("#6e2412", "#c4401a", "#f07a20", "#ffb347", "#ffe08a", "#fff6dc")      # recurrence 1 to 3.2 and beyond
Rlim <- c(1, 3.2)
ramp_e <- colorRamp(EMB)
ember_col <- function(R) rgb(ramp_e(pmin(pmax((R - Rlim[1]) / diff(Rlim), 0), 1)) / 255)

cen <- st_centroid(st_geometry(hx))
shrink <- function(g, c, k) (g - c) * k + c
inner <- st_sfc(Map(function(g, c, k) if (is.na(k) || k <= 0) st_polygon() else shrink(g, c, k), st_geometry(hx), cen, sqrt(hx$F)), crs = st_crs(hx))
hx_in <- st_sf(hx[, c("h3", "F", "R", "cum", "n_fires")] |> st_drop_geometry(), geometry = inner)
hx_in <- hx_in[!st_is_empty(hx_in) & hx_in$F > 0, ]; hx_in$col <- ember_col(hx_in$R)
hx_in <- hx_in[order(hx_in$R), ]                                                  # hotter hexagons on top

# Hot-spot labels
top6 <- hx[order(-hx$cum), ][1:6, ]; ppu <- st_transform(pp, CRS_CA)
tc <- st_centroid(top6); nn <- st_nearest_feature(tc, ppu); top6$d_km <- as.numeric(st_distance(tc, ppu[nn, ], by_element = TRUE)) / 1000
top6$lab <- as.character(1:6); tcx <- st_coordinates(tc); top6$x <- tcx[, 1]; top6$y <- tcx[, 2]

# Key hexagons for the legend panel (outline + ember at 10, 50 and 100% burned)
hexpoly <- function(cx, cy, r) { a <- (0:5) * pi / 3 + pi / 6; data.frame(x = cx + r * cos(a), y = cy + r * sin(a)) }
leg_f <- data.frame(F = c(0.1, 0.5, 1), cx = c(1, 3.2, 5.4)); leg_pts <- do.call(rbind, lapply(seq_len(3), function(i) { d <- hexpoly(leg_f$cx[i], 1.6, 0.95 * sqrt(leg_f$F[i])); d$id <- i; d$kind <- "ember"; d }))
leg_out <- do.call(rbind, lapply(seq_len(3), function(i) { d <- hexpoly(leg_f$cx[i], 1.6, 0.95); d$id <- i; d }))

dec$label <- sprintf("%ds", dec$decade)
dec$yrs <- ifelse(dec$decade == 2020, 6, 10)

# ==============================================================================
# 09. MAP
# ==============================================================================
cb <- st_bbox(hx)
p_map <- ggplot() +
  geom_sf(data = hx, fill = NA, colour = alpha("#6b5a50", 0.28), linewidth = 0.12) +
  geom_sf(data = hx_in, aes(fill = col), colour = NA) + scale_fill_identity() +
  geom_sf(data = ca, fill = NA, colour = alpha(INKL, 0.35), linewidth = 0.25) +
  geom_label_repel(data = top6, aes(x, y, label = lab), size = 2.3, family = FONT, fontface = "bold", colour = CHAR, fill = alpha(INKL, 0.95), linewidth = 0, label.padding = unit(0.15, "lines"), min.segment.length = 0, segment.colour = alpha(INKL, 0.7), segment.size = 0.2,
                  box.padding = 0.5, point.padding = 0.2, nudge_x = ifelse(top6$x < mean(cb[c("xmin", "xmax")]), -70000, 70000), seed = 20) +
  coord_sf(xlim = c(cb["xmin"] - 20000, cb["xmax"] + 20000), ylim = c(cb["ymin"] - 20000, cb["ymax"] + 20000), expand = FALSE, crs = CRS_CA, datum = NA) +
  theme_map(bg = CHAR, fg = INKL, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Legend: nested hexagons and the recurrence colour bar
kt <- seq(0, 1, length.out = 100)
p_leg <- ggplot() +
  geom_polygon(data = leg_out, aes(x, y, group = id), fill = NA, colour = alpha("#8a766a", 0.7), linewidth = 0.3) +
  geom_polygon(data = leg_pts, aes(x, y, group = id), fill = "#f07a20") +
  annotate("text", x = leg_f$cx, y = 0.35, label = c("10%", "50%", "100%"), size = 2.2, family = FONT, colour = INKL) +
  annotate("text", x = 3.2, y = 0.05, label = "hexagon area burned since 1950 (inner hexagon area)", size = 2.2, family = FONT, colour = INKL, vjust = 1) +
  geom_tile(aes(x = seq(0.2, 6.2, length.out = 100), y = -0.75), fill = rgb(ramp_e(kt) / 255), width = 6 / 99, height = 0.32) +
  annotate("text", x = c(0.2, 3.2, 6.2), y = -1.15, label = c("1", "2", "3+"), size = 2.2, family = FONT, colour = INKL, vjust = 1) +
  annotate("text", x = 3.2, y = -1.55, label = "colour: times the burned land has burned (mean)", size = 2.2, family = FONT, colour = INKL, vjust = 1) +
  scale_x_continuous(limits = c(-0.2, 6.6), expand = c(0, 0)) + scale_y_continuous(limits = c(-1.9, 2.8), expand = c(0, 0)) + coord_fixed() +
  theme_void() + theme(plot.background = element_rect(fill = CHAR, colour = NA), plot.margin = margin(0, 2, 0, 2))

# Hot-spot list
hs_df <- data.frame(y = rev(seq_len(6)), txt = sprintf("%d   near %s (%.0f km): %.1f times over, %d fires", 1:6, ppu$NAME[nn], top6$d_km, top6$cum, top6$n_fires))
p_hot <- ggplot(hs_df, aes(0, y, label = txt)) + geom_text(hjust = 0, size = 2.15, family = FONT, colour = INKL) +
  labs(title = "Most-burned hexagons", subtitle = "times over = summed fire area / hexagon area") +
  scale_x_continuous(limits = c(0, 10), expand = c(0, 0)) + scale_y_continuous(limits = c(0.5, 6.5), expand = c(0, 0)) +
  theme_void(base_family = FONT) + theme(plot.title = element_text(size = 7.8, colour = INKL), plot.subtitle = element_text(size = 6.2, colour = alpha(INKL, 0.7), margin = margin(b = 5)), plot.background = element_rect(fill = CHAR, colour = NA), plot.margin = margin(2, 2, 2, 2))

right <- p_leg / p_hot + plot_layout(heights = c(1.5, 1))

# Decades
p_dec <- ggplot(dec, aes(label, km2 / 1000)) +
  geom_col(aes(fill = km2 / yrs), width = 0.7) + scale_fill_gradientn(colours = EMB[2:5], limits = c(800, 6000), oob = scales::squish, guide = "none") +
  geom_text(aes(label = sprintf("%.0f", km2 / 1000)), vjust = -0.4, size = 2.3, family = FONT, colour = INKL) +
  geom_text(aes(y = 0, label = sprintf("%.1f", median_km2)), vjust = 1.7, size = 2.0, family = FONT, colour = alpha(INKL, 0.7)) +
  scale_y_continuous(expand = expansion(mult = c(0.08, 0.14))) +
  labs(title = "Area in mapped fire perimeters, by decade (1,000 km²)", subtitle = "small figures under the bars: median perimeter size, km²; 2020s cover six years", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid = element_blank(), axis.text.x = element_text(colour = INKL, size = 6.5), axis.text.y = element_blank(),
        plot.title = element_text(size = 7.8, colour = INKL), plot.subtitle = element_text(size = 6.2, colour = alpha(INKL, 0.7), margin = margin(b = 4)),
        plot.background = element_rect(fill = CHAR, colour = NA), panel.background = element_rect(fill = CHAR, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Recurrence against burned share, by hexagon
sc <- st_drop_geometry(hx)[!is.na(hx$R), ]
p_sc <- ggplot(sc, aes(F * 100, R, colour = R)) +
  geom_point(size = 0.9, alpha = 0.8, stroke = 0) + scale_colour_gradientn(colours = EMB, limits = Rlim, oob = scales::squish, guide = "none") +
  scale_x_continuous(breaks = c(0, 25, 50, 75, 100), expand = c(0.01, 0.01)) +
  labs(title = "Each hexagon: share burned and recurrence", subtitle = "recurrence is the mean count over burned land, so it needs a burned hexagon", x = "% of the hexagon burned since 1950", y = "mean times burned") +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 6.3), axis.title = element_text(size = 6.3, colour = alpha(INKL, 0.8)),
        plot.title = element_text(size = 7.8, colour = INKL), plot.subtitle = element_text(size = 6.2, colour = alpha(INKL, 0.7), margin = margin(b = 4)),
        plot.background = element_rect(fill = CHAR, colour = NA), panel.background = element_rect(fill = CHAR, colour = NA), plot.margin = margin(2, 8, 2, 2))

n_f <- sum(hx$b1 == 0)
subtitle <- sprintf(paste0("%.0f%% of California lies inside a mapped wildfire perimeter from %d to 2025, %.1f%% inside two or more, %.1f%% inside three or more. The fire has not stayed on new ground: ",
                           "of the %.0f%% of the state that burned since 2000, %.0f%% had also burned in %d-1999. The hexagons below (H3, 242-292 km², mean %.0f km²) show where, and %.0f%% of them have no mapped fire at all. ",
                           "The recorded burned area per decade went from 8,000-13,000 km² (1950s-1990s) to 26,000-35,000 km² since 2000, but the early record keeps only larger fires, so those decades are not like for like."),
                    mean(inside$n >= 1) * 100, YEAR0, mean(inside$n >= 2) * 100, mean(inside$n >= 3) * 100, mean(new_b) * 100, mean(inside$old[new_b] >= 1) * 100, YEAR0, mean(hx$area_km2), n_f / nrow(hx) * 100)

bottom <- (p_dec | p_sc) + plot_layout(widths = c(1.2, 1))
combined <- (((p_map | right) + plot_layout(widths = c(2.25, 1))) / bottom) + plot_layout(heights = c(5.4, 1.85)) +
  plot_annotation(
    title    = "A Honeycomb of Embers",
    subtitle = paste(strwrap(subtitle, 106), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: CAL FIRE FRAP California historic fire perimeters (public ArcGIS service; wildfire records only, ", n0 - n1, " prescribed or resource-benefit records and ", n1 - n2,
                                           " whole-complex duplicates removed; geometry simplified to about 150 m); Natural Earth 1:10m state outline and places. Hexagons: H3 resolution ", H3_RES, ", ", nrow(hx),
                                           " kept (at least half inside California). Fire overlaps counted on a 500 m grid; 'burned' means inside a mapped perimeter, which can include unburned islands. ",
                                           "Perimeters mapped by different agencies for the same fire could add to a count; the two top hexagons I checked were separate fires. Pre-1980 records are patchy and keep larger fires only."), 150), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: NAD83 / California Albers (EPSG:3310)"),
    theme = theme(
      plot.background = element_rect(fill = CHAR, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INKL, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INKL, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INKL, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "hexagons", width = 8, height = 10, bg = CHAR)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map | (p_leg / plot_spacer() + plot_layout(heights = c(1.5, 1)))) + plot_layout(widths = c(2.25, 1)), DAY, THEME, bg = CHAR, fg = "#f2f2ee", work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "A Honeycomb of Embers",
  area = "California",
  question = "Where has fire recurred most often, and how much of each hexagon has burned, since 1950?",
  main_data = "CAL FIRE FRAP California historic fire perimeters (public ArcGIS feature service, geometry simplified by the server to about 150 m), 1950-2025",
  secondary = "Natural Earth 1:10m state outline and populated places; H3 hexagon grid via h3jsr",
  period = "1950 to 2025 (the service's latest records)",
  crs = "NAD83 / California Albers (EPSG:3310)",
  resolution = sprintf("H3 resolution 5 hexagons (242-292 km2, mean %.0f km2 here; the nominal global mean is 253 km2); overlap counts on a 500 m grid", mean(hx$area_km2)),
  packages = "sf, terra, dplyr, ggplot2, patchwork, ggrepel, h3jsr, httr, jsonlite, ragg",
  limitations = paste("The FRAP record is patchy before about 1980 and keeps larger fires only (median perimeter 1.7 km2 in the 1950s, 0.1 km2 in the 2020s), so decades and early recurrence are not like for like; the 2020s cover six years. 'Burned' means inside a mapped perimeter, which includes unburned islands, and perimeter accuracy and generalisation vary (the server simplified geometry to about 150 m).",
                      sprintf("Wildfire records only: %d prescribed or resource-benefit (OBJECTIVE 2) records, %d whole-complex records with components present and exact duplicates were dropped, which is my cleaning rule. Perimeters of the same fire mapped by different agencies could still add to a count; the two top hexagons were checked and were separate fires (Dolan, Gorda-Rat, Gallery, Marble-Cone and Kirk near Big Sur; Park, Gun II, Barkley and Campbell near Chico).", n0 - n1, n1 - n2),
                      "Hexagons are H3 cells on a sphere projected to California Albers, so their areas differ by up to about 20% and the 253 km2 nominal size does not hold; hexagons less than half inside California were dropped and fractions use the California part only. California is the Natural Earth outline (409,742 km2, land and inland water). Recurrence is the mean overlap count over burned cells at 500 m, so it is undefined for unburned hexagons. 'Near X' is the nearest Natural Earth populated place, not a place-name for the fire area."))
