# ==============================================================================
# Day 16: Collaborative map
# Port-au-Prince after the 12 January 2010 earthquake: how fast a volunteer crowd drew the city in OpenStreetMap.
# Scientific question: how quickly did a distributed community map a city after a disaster, where was it
# mapped first, and how much of the population did that early map cover?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_16_collaborative_map.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("httr", "jsonlite", "viridisLite")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 16
THEME <- "Collaborative map"

CRS_UTM <- "EPSG:32618"                                          # WGS 84 / UTM zone 18N
WIN_LL  <- c(west = -72.62, south = 18.38, east = -72.15, north = 18.67)
QUAKE   <- as.Date("2010-01-12")
SNAP    <- as.Date(c("2010-01-12", "2010-01-16", "2010-01-20", "2010-02-12", "2012-01-12", "2026-01-01"))
CELL_M  <- 250                                                   # grid cell for density and coverage
TILES   <- c(nx = 6, ny = 4)                                     # ohsome requests are tiled to keep each answer small
OHSOME  <- "https://api.ohsome.org/v1"
CUM_START <- "2007-10-08"                                        # start of the OSM history in ohsome

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
hti_dir <- raw_path("north_america", "haiti_osm"); dir.create(hti_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir  <- raw_path("europe_africa", "natural_earth")
f_pop   <- file.path(hti_dir, "hti_ppp_2010.tif")
f_eq    <- file.path(hti_dir, "usgs_usp000h60h.geojson")
f_ts    <- file.path(hti_dir, "ohsome_timeseries.csv")
f_users <- file.path(hti_dir, "ohsome_cumulative_mappers.csv")
f_bld   <- function(d) file.path(hti_dir, sprintf("buildings_bbox_centres_%s.csv", d))
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# OpenStreetMap history through the ohsome API (HeiGIT). The public server refuses /elements/centroid
# and /elements/geometry from this machine (HTTP 403), but /elements/bbox works: for a building the
# centre of its bounding box is its position to within a few metres.
# ==============================================================================
ohsome <- function(endpoint, params, tries = 3, as_file = NULL) {
  for (i in seq_len(tries)) {
    r <- tryCatch(httr::POST(paste0(OHSOME, endpoint), body = params, encode = "form", httr::timeout(280), httr::user_agent("Mozilla/5.0 (map challenge)"),
                             if (!is.null(as_file)) httr::write_disk(as_file, overwrite = TRUE)), error = function(e) NULL)
    if (!is.null(r) && httr::status_code(r) == 200) return(if (is.null(as_file)) jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8")) else as_file)
    Sys.sleep(4 * i)
  }
  stop("ohsome request failed: ", endpoint, " ", paste(unlist(params), collapse = " | "))
}
bb_param <- function(w, s, e, n) sprintf("%.5f,%.5f,%.5f,%.5f", w, s, e, n)
BB_ALL <- bb_param(WIN_LL["west"], WIN_LL["south"], WIN_LL["east"], WIN_LL["north"])
F_BLD  <- "building=* and geometry:polygon"
F_ROAD <- "highway=* and geometry:line"

# --- building bounding-box centres at each snapshot, tile by tile ---
fetch_buildings <- function(d) {
  f <- f_bld(d)
  if (file.exists(f) && file.size(f) > 20) return(invisible(f))
  xs <- seq(WIN_LL["west"], WIN_LL["east"], length.out = TILES["nx"] + 1); ys <- seq(WIN_LL["south"], WIN_LL["north"], length.out = TILES["ny"] + 1)
  out <- list()
  for (i in seq_len(TILES["nx"])) for (j in seq_len(TILES["ny"])) {
    tmp <- tempfile(fileext = ".json")
    ohsome("/elements/bbox", list(bboxes = bb_param(xs[i], ys[j], xs[i + 1], ys[j + 1]), filter = F_BLD, time = d), as_file = tmp)
    g <- tryCatch(suppressWarnings(sf::st_read(tmp, quiet = TRUE)), error = function(e) NULL)
    unlink(tmp)
    if (is.null(g) || nrow(g) == 0) next
    xy <- as.data.frame(sf::st_coordinates(g)); names(xy)[ncol(xy)] <- "k"
    ctr <- xy |> group_by(k) |> summarise(lon = (min(X) + max(X)) / 2, lat = (min(Y) + max(Y)) / 2, .groups = "drop")
    out[[length(out) + 1]] <- data.frame(osm_id = as.character(sf::st_drop_geometry(g)[[1]]), lon = ctr$lon, lat = ctr$lat)
  }
  res <- if (length(out)) distinct(do.call(rbind, out)) else data.frame(osm_id = character(), lon = numeric(), lat = numeric())
  write.csv(res, f, row.names = FALSE)
  log_data(f, sprintf("ohsome API (HeiGIT) /elements/bbox, OpenStreetMap contributors (ODbL): building polygons at %s, bbox centres", d), DAY, sprintf("%d buildings", nrow(res)))
  invisible(f)
}
for (d in as.character(SNAP)) fetch_buildings(d)

# --- time series: buildings and road length (daily for the first 11 weeks, then monthly) ---
if (!file.exists(f_ts)) {
  t1 <- "2010-01-10/2010-03-31/P1D"; t2 <- "2010-04-01/2026-07-01/P1M"
  get_series <- function(ep, filt) do.call(rbind, lapply(c(t1, t2), function(tt) {
    r <- ohsome(ep, list(bboxes = BB_ALL, filter = filt, time = tt))$result; data.frame(date = as.Date(substr(r$timestamp, 1, 10)), value = r$value)
  }))
  b <- get_series("/elements/count", F_BLD); rd <- get_series("/elements/length", F_ROAD)
  ts <- data.frame(date = b$date, buildings = b$value, road_km = rd$value / 1000)
  write.csv(ts, f_ts, row.names = FALSE)
  log_data(f_ts, "ohsome API (HeiGIT), OpenStreetMap contributors (ODbL): building count and highway length time series", DAY, "daily to 31 Mar 2010, monthly after")
}
# --- cumulative number of distinct mappers (building or highway edits) since the start of OSM history ---
if (!file.exists(f_users)) {
  cut <- sort(unique(c(as.Date(c("2010-01-12", "2010-01-13", "2010-01-14", "2010-01-16", "2010-01-18", "2010-01-20", "2010-01-25", "2010-02-01", "2010-02-12", "2010-03-01", "2010-04-01",
                                 "2010-07-12", "2011-01-12", "2012-01-12", "2014-01-12", "2016-01-12", "2018-01-12", "2020-01-12", "2022-01-12", "2024-01-12", "2026-01-01")), SNAP)))
  u <- do.call(rbind, lapply(cut, function(d) {
    r <- ohsome("/users/count", list(bboxes = BB_ALL, filter = "building=* or highway=*", time = paste(CUM_START, as.character(d), sep = ",")))$result
    data.frame(date = d, mappers = r$value[1])
  }))
  write.csv(u, f_users, row.names = FALSE)
  log_data(f_users, "ohsome API (HeiGIT), OpenStreetMap contributors (ODbL): distinct users with building or highway edits since 2007-10-08", DAY, "cumulative to each date")
}

ensure_file(f_pop, "https://data.worldpop.org/GIS/Population/Global_2000_2020/2010/HTI/hti_ppp_2010.tif", DAY, "WorldPop Haiti 2010 population per ~100 m pixel (unconstrained, 2020 release series)")
ensure_file(f_eq, "https://earthquake.usgs.gov/fdsnws/event/1/query?eventid=usp000h60h&format=geojson", DAY, "USGS ComCat: M7.0 Haiti earthquake, 12 Jan 2010")
ensure_file(file.path(ne_dir, "ne_10m_land.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_land.zip", DAY, "Natural Earth 1:10m land")
ensure_file(file.path(ne_dir, "ne_10m_populated_places.zip"), "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_populated_places.zip", DAY, "Natural Earth 1:10m populated places")

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
win_poly <- st_as_sfc(st_bbox(c(xmin = WIN_LL[["west"]], xmax = WIN_LL[["east"]], ymin = WIN_LL[["south"]], ymax = WIN_LL[["north"]]), crs = 4326))
win_utm  <- st_transform(win_poly, CRS_UTM); wb <- st_bbox(win_utm)
grid <- rast(xmin = floor(wb["xmin"] / CELL_M) * CELL_M, xmax = ceiling(wb["xmax"] / CELL_M) * CELL_M, ymin = floor(wb["ymin"] / CELL_M) * CELL_M, ymax = ceiling(wb["ymax"] / CELL_M) * CELL_M,
             resolution = CELL_M, crs = CRS_UTM)

# Buildings per cell at each snapshot
bld <- lapply(as.character(SNAP), function(d) {
  b <- read.csv(f_bld(d))
  if (nrow(b) == 0) return(list(n = 0, count = integer(ncell(grid))))
  p <- st_coordinates(st_transform(st_as_sf(b, coords = c("lon", "lat"), crs = 4326), CRS_UTM))
  cl <- cellFromXY(grid, p); cl <- cl[!is.na(cl)]
  list(n = nrow(b), count = tabulate(cl, ncell(grid)))
})
names(bld) <- as.character(SNAP)
message("Buildings at snapshots: ", paste(sprintf("%s=%d", names(bld), vapply(bld, `[[`, 0, "n")), collapse = "; "))

# WorldPop residents per 250 m cell (binned by pixel centre, so the total is conserved)
pop_r <- rast(f_pop); pop_r <- crop(pop_r, ext(WIN_LL["west"], WIN_LL["east"], WIN_LL["south"], WIN_LL["north"]))
pdf <- as.data.frame(pop_r, xy = TRUE, na.rm = TRUE); names(pdf)[3] <- "pop"
pxy <- st_coordinates(st_transform(st_as_sf(pdf, coords = c("x", "y"), crs = 4326), CRS_UTM))
pcell <- cellFromXY(grid, pxy); ok <- !is.na(pcell)
pop_cell <- tapply(pdf$pop[ok], pcell[ok], sum); popv <- numeric(ncell(grid)); popv[as.integer(names(pop_cell))] <- pop_cell
message(sprintf("WorldPop residents in the window: %.2f million (%d populated 250 m cells)", sum(popv) / 1e6, sum(popv > 0)))

eq <- st_read(f_eq, quiet = TRUE); eq_utm <- st_transform(eq, CRS_UTM); eq_xy <- st_coordinates(eq_utm)
message(sprintf("USGS event: M%.1f, %s, %s UTC", eq$mag, eq$place, format(as.POSIXct(eq$time / 1000, origin = "1970-01-01", tz = "UTC"))))

land <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_land.zip")), quiet = TRUE) |> st_make_valid()
land <- st_intersection(land, win_poly) |> st_transform(CRS_UTM)
pp <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE)
pp <- st_crop(pp, st_bbox(win_poly)); print(st_drop_geometry(pp)[, c("NAME", "POP_MAX")])

ts <- read.csv(f_ts); ts$date <- as.Date(ts$date)
us <- read.csv(f_users); us$date <- as.Date(us$date)

# ==============================================================================
# 06-07. ANALYSIS
# ==============================================================================
popfrac <- function(count) sum(popv[count > 0]) / sum(popv) * 100                 # residents in a cell with at least one mapped building
areafrac <- function(count) sum(count > 0 & popv > 0) / sum(popv > 0) * 100       # populated cells with at least one mapped building
snap_tab <- data.frame(date = SNAP, day = as.numeric(SNAP - QUAKE), buildings = vapply(bld, `[[`, 0, "n"),
                       res_cov = vapply(bld, function(b) popfrac(b$count), 0), cell_cov = vapply(bld, function(b) areafrac(b$count), 0))
snap_tab$mappers <- us$mappers[match(snap_tab$date, us$date)]
snap_tab$road_km <- ts$road_km[match(snap_tab$date, ts$date)]
print(snap_tab)

# Fastest day, and the share of the first month's mapping done in the first week
ts$gain <- c(NA, diff(ts$buildings)) / c(NA, as.numeric(diff(ts$date)))
fast <- ts[which.max(ts$gain), ]
b_at <- function(d) ts$buildings[ts$date == as.Date(d)]
share_wk <- (b_at("2010-01-20") - b_at("2010-01-12")) / (b_at("2010-02-12") - b_at("2010-01-12")) * 100
message(sprintf("Fastest day: %s, +%.0f buildings per day. First 8 days = %.0f%% of the first month's net gain. Mappers: %s",
                fast$date, fast$gain, share_wk, paste(sprintf("%s:%d", us$date[us$date %in% SNAP], us$mappers[us$date %in% SNAP]), collapse = " ")))

# Who was mapped first? Class of the first snapshot in which each populated cell has a building
first_idx <- rep(NA_integer_, ncell(grid))
for (k in rev(seq_along(SNAP))) first_idx[bld[[k]]$count > 0] <- k
popcells <- which(popv > 0)
fc <- data.frame(first = factor(first_idx[popcells], levels = seq_along(SNAP), labels = format(SNAP, "%d %b %Y")), pop = popv[popcells])
fc$first <- addNA(fc$first)
first_tab <- fc |> group_by(first) |> summarise(cells = n(), residents_k = sum(pop) / 1000, med_pop_cell = median(pop), mean_pop_cell = mean(pop), .groups = "drop")
print(as.data.frame(first_tab))
early <- first_idx[popcells] <= 3 & !is.na(first_idx[popcells])          # mapped by 20 January 2010
rho <- suppressWarnings(cor(popv[popcells], ifelse(is.na(first_idx[popcells]), length(SNAP) + 1, first_idx[popcells]), method = "spearman"))
message(sprintf("Cells mapped by 20 Jan 2010: median %.0f residents per cell vs %.0f for the rest (Spearman rho cell population vs mapping order = %.2f)",
                median(popv[popcells][early]), median(popv[popcells][!early]), rho))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
NIGHT <- "#06080f"; INKL <- "#ece8dc"; SEA <- "#06080f"; LANDC <- "#0d1424"; GHOST <- "#17233a"
xy_all <- xyFromCell(grid, 1:ncell(grid))
ghost <- data.frame(x = xy_all[popv > 0, 1], y = xy_all[popv > 0, 2])
lab_snap <- function(k) {
  s <- snap_tab[k, ]
  head <- if (s$day == 0) "12 Jan 2010: the quake" else if (s$day < 365) sprintf("%s  (+%d days)", format(s$date, "%d %b %Y"), s$day) else sprintf("%s  (+%.0f years)", format(s$date, "%d %b %Y"), s$day / 365.25)
  sprintf("%s\n%s buildings  |  %s mappers\n%.0f%% of residents covered", head, format(s$buildings, big.mark = ","), format(s$mappers, big.mark = ","), s$res_cov)
}
snap_lab <- vapply(seq_along(SNAP), lab_snap, "")
cells_df <- do.call(rbind, lapply(seq_along(SNAP), function(k) {
  cn <- bld[[k]]$count; i <- which(cn > 0)
  if (!length(i)) return(NULL)
  data.frame(x = xy_all[i, 1], y = xy_all[i, 2], n = cn[i], panel = factor(snap_lab[k], levels = snap_lab))
}))
cells_df$z <- log10(pmin(cells_df$n, 60))
wmap <- st_bbox(win_utm)
panel_df <- data.frame(panel = factor(snap_lab, levels = snap_lab), x0 = wmap[["xmin"]], x1 = wmap[["xmax"]], y0 = wmap[["ymin"]], y1 = wmap[["ymax"]])
eq_df <- data.frame(x = eq_xy[1], y = eq_xy[2])
RAMP <- viridisLite::inferno(256, begin = 0.18, end = 1)

wmap <- st_bbox(win_utm)
lab_pp <- pp[pp$NAME %in% c("Port-au-Prince", "Carrefour", "Delmas", "Pétion-Ville", "Léogâne", "Leogane", "Petionville", "Cité Soleil"), ]
lab_pp <- cbind(lab_pp, st_coordinates(st_transform(lab_pp, CRS_UTM)))
lab_pp$NAME <- ifelse(lab_pp$NAME == "Petionville", "Pétion-Ville", ifelse(lab_pp$NAME == "Leogane", "Léogâne", lab_pp$NAME))
lab_df <- cbind(as.data.frame(lab_pp)[, c("NAME", "X", "Y")], panel = factor(snap_lab[1], levels = snap_lab))

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_rect(data = panel_df, aes(xmin = x0, xmax = x1, ymin = y0, ymax = y1), fill = SEA) +
  geom_sf(data = land, fill = LANDC, colour = alpha(INKL, 0.18), linewidth = 0.12) +
  geom_tile(data = ghost, aes(x, y), width = CELL_M, height = CELL_M, fill = GHOST) +
  geom_tile(data = cells_df, aes(x, y, fill = z), width = CELL_M, height = CELL_M) +
  scale_fill_gradientn(colours = RAMP, limits = c(0, log10(60)), guide = "none") +
  geom_point(data = eq_df, aes(x, y), shape = 21, size = 2.3, stroke = 0.5, colour = "#7ee0ff", fill = NA) +
  geom_point(data = eq_df, aes(x, y), shape = 3, size = 1.4, stroke = 0.4, colour = "#7ee0ff") +
  geom_text(data = lab_df, aes(X, Y, label = NAME), size = 1.9, family = FONT, colour = alpha(INKL, 0.85), vjust = -0.7) +
  facet_wrap(~panel, nrow = 2) +
  coord_sf(xlim = c(wmap["xmin"], wmap["xmax"]), ylim = c(wmap["ymin"], wmap["ymax"]), expand = FALSE, crs = CRS_UTM, datum = NA) +
  theme_void(base_family = FONT) +
  theme(strip.text = element_text(hjust = 0, size = 6.4, colour = INKL, lineheight = 1.2, margin = margin(b = 3, t = 2)),
        panel.spacing = unit(0.5, "lines"), plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(0, 0, 0, 0))

# Key
kz <- seq(0, log10(60), length.out = 200)
p_key <- ggplot() +
  geom_raster(aes(x = seq(0, 3, length.out = 200), y = 1, fill = kz)) + scale_fill_gradientn(colours = RAMP, limits = c(0, log10(60)), guide = "none") +
  annotate("text", x = c(0, 3 * log10(10) / log10(60), 3), y = 0.1, label = c("1", "10", "60+"), size = 2.3, family = FONT, colour = INKL, vjust = 1) +
  annotate("text", x = 3.2, y = 1, label = "mapped buildings per 250 m cell", size = 2.4, family = FONT, colour = INKL, hjust = 0) +
  annotate("tile", x = 7.4, y = 1, width = 0.18, height = 0.9, fill = GHOST) +
  annotate("text", x = 7.6, y = 1, label = "inhabited, not yet mapped (WorldPop 2010)", size = 2.4, family = FONT, colour = INKL, hjust = 0) +
  annotate("point", x = 12.3, y = 1, shape = 21, size = 2, stroke = 0.5, colour = "#7ee0ff") +
  annotate("text", x = 12.5, y = 1, label = "epicentre (USGS)", size = 2.4, family = FONT, colour = INKL, hjust = 0) +
  scale_x_continuous(limits = c(-0.1, 14.6), expand = c(0, 0)) + scale_y_continuous(limits = c(-0.5, 1.6), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(0, 4, 0, 4))

# Growth curves, time on a log axis so the first days are visible beside the 16 years
ts$dd <- as.numeric(ts$date - QUAKE) + 1
us$dd <- as.numeric(us$date - QUAKE) + 1
snap_tab$dd <- snap_tab$day + 1
snap_tab$k <- seq_len(nrow(snap_tab))
tsp <- ts[ts$dd >= 1 & ts$buildings > 0, ]
p_ts <- ggplot() +
  geom_vline(data = snap_tab, aes(xintercept = dd), colour = alpha(INKL, 0.2), linewidth = 0.25, linetype = "22") +
  geom_line(data = tsp, aes(dd, buildings), colour = "#ffb347", linewidth = 0.8) +
  geom_line(data = us[us$dd >= 1, ], aes(dd, mappers), colour = "#7ee0ff", linewidth = 0.8) +
  geom_label(data = snap_tab, aes(dd, 1.6, label = k), size = 2.2, family = FONT, fontface = "bold", colour = NIGHT, fill = INKL, linewidth = 0, label.padding = unit(0.12, "lines")) +
  annotate("text", x = 18, y = 3.2e5, label = "buildings mapped", colour = "#ffb347", size = 2.5, family = FONT, hjust = 0, fontface = "bold") +
  annotate("text", x = 22, y = 28, label = "cumulative mappers", colour = "#7ee0ff", size = 2.5, family = FONT, hjust = 0, fontface = "bold") +
  scale_x_log10(breaks = c(1, 4, 9, 32, 120, 365, 1500, 5800), labels = c("12 Jan\n2010", "+3 d", "+8 d", "+1 mo", "+4 mo", "+1 yr", "+4 yr", "+16 yr"), expand = expansion(mult = c(0.01, 0.03))) +
  scale_y_log10(breaks = c(1, 10, 100, 1000, 1e4, 1e5), labels = c("1", "10", "100", "1k", "10k", "100k"), limits = c(1, 6e5), expand = c(0, 0)) +
  labs(title = "Growth since the quake (log time, log count)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 6.2), plot.title = element_text(size = 8.2, colour = INKL, margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Coverage of residents at each snapshot
p_cov <- ggplot(snap_tab, aes(factor(k), res_cov)) +
  geom_col(fill = "#ffb347", width = 0.62) +
  geom_text(aes(label = sprintf("%.0f%%", res_cov)), vjust = -0.4, size = 2.5, family = FONT, colour = INKL) +
  scale_x_discrete(labels = function(x) c("12 Jan\n2010", "+4 d", "+8 d", "+1 mo", "+2 yr", "+16 yr")[as.integer(x)]) +
  scale_y_continuous(limits = c(0, 118), breaks = c(0, 50, 100), expand = c(0, 0)) +
  labs(title = "Residents in a 250 m cell with a mapped building (%)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(), panel.grid.major.y = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 6.2), plot.title = element_text(size = 8.2, colour = INKL, margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 6))

s3 <- snap_tab[3, ]; s6 <- snap_tab[6, ]
n16 <- first_tab[2, ]
b2014 <- ts$buildings[ts$date == as.Date("2014-01-01")]; b2017 <- ts$buildings[ts$date == as.Date("2017-01-01")]
subtitle <- sprintf(paste0("Before the earthquake, OpenStreetMap held %d buildings in this window. By 16 January, four days on, %s volunteers had traced %s; by 20 January, %s buildings and %s km of road. ",
                           "The first %s cells to fill (%.0f%% of populated cells) held %.0f%% of the residents WorldPop places here, a median %s per cell against %.0f for cells never mapped. ",
                           "Growth then slowed: %s buildings by 12 February, %s two years on, and %s today (%s in 2014, %s in 2017, so most of the map is later work)."),
                    snap_tab$buildings[1], format(snap_tab$mappers[2], big.mark = ","), format(snap_tab$buildings[2], big.mark = ","), format(s3$buildings, big.mark = ","), format(round(s3$road_km), big.mark = ","),
                    format(n16$cells, big.mark = ","), n16$cells / length(popcells) * 100, snap_tab$res_cov[2], format(round(n16$med_pop_cell), big.mark = ","), first_tab$med_pop_cell[nrow(first_tab)],
                    format(snap_tab$buildings[4], big.mark = ","), format(snap_tab$buildings[5], big.mark = ","), format(snap_tab$buildings[6], big.mark = ","), format(b2014, big.mark = ","), format(b2017, big.mark = ","))

bottom <- (p_ts | p_cov) + plot_layout(widths = c(1.35, 1))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(3.5, 0.3, 2.6)) +
  plot_annotation(
    title    = "Eight Days to Put a City on the Map",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: OpenStreetMap contributors (ODbL), history via the ohsome API (HeiGIT); WorldPop 2010 population (modelled); USGS earthquake catalogue; Natural Earth 1:10m.",
                      "\nBuildings are the centre of each building's bounding box. 'Mappers' are distinct users who edited a building or highway in the window since 2007. Counts show what was mapped,",
                      "\nnot how many buildings exist (early tracing from imagery may merge blocks). A cell counts as covered with one mapped building, a generous test; residents are modelled.",
                      "\nStraight edges in the 2012 panel look like boundaries of mapping tasks, not of the city (not verified). OSM history is the public ohsome database as of mid-2026.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: WGS 84 / UTM zone 18N (EPSG:32618)"),
    theme = theme(
      plot.background = element_rect(fill = NIGHT, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INKL, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INKL, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INKL, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "collaborative_map", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(3.5, 0.3)), DAY, THEME, bg = NIGHT, fg = "#f2f2ee", work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Eight Days to Put a City on the Map",
  area = "Port-au-Prince and Leogane, Haiti (72.62-72.15W, 18.38-18.67N)",
  question = "How fast did a distributed volunteer community map a city in OpenStreetMap after the 12 January 2010 earthquake, where was it mapped first, and how much of the population did that early map cover?",
  main_data = "OpenStreetMap history via the ohsome API (HeiGIT): building polygons (bbox centres) at six snapshots, building count and highway length series, cumulative distinct mappers",
  secondary = "WorldPop 2010 population (~100 m, modelled); USGS ComCat event usp000h60h (epicentre); Natural Earth 1:10m land and populated places",
  period = "12 Jan 2010 to 1 Jan 2026 (snapshots 12 Jan, 16 Jan, 20 Jan, 12 Feb 2010, 12 Jan 2012, 1 Jan 2026)",
  crs = "WGS 84 / UTM zone 18N (EPSG:32618)",
  resolution = "250 m grid cells; buildings as bbox centres",
  packages = "sf, terra, dplyr, ggplot2, patchwork, viridisLite, httr, jsonlite, ragg",
  limitations = "ohsome refuses /elements/centroid and /elements/geometry from this machine (HTTP 403), so each building is the centre of its bounding box (a few metres from its centroid, negligible at 250 m). Counts show what was mapped, not how many buildings exist: early tracing from imagery may merge blocks, later work adds detail and imports. A cell counts as covered with a single mapped building, a generous test, and WorldPop is modelled (the 2010 raster comes from a model I did not check for dependence on OSM-derived covariates, so overlap is not an independent test). Mappers are distinct users who edited a building or highway in the window since 2007, not volunteers recruited because of the quake, and include later maintenance. Window edges are arbitrary and include sea; Natural Earth land is generalised. Straight edges in the 2012 panel look like mapping-task boundaries (not verified); the bright 60+ cells in the north of the 2026 panel were not examined. Road length counts every highway=* line (tracks and footways included). No claim about why the 2014-2017 growth happened: the series shows it, the cause was not looked up."
)
