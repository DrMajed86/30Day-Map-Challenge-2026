# ==============================================================================
# Day 19: Smell
# Downwind of the Houston Ship Channel: where the summer wind carries reported hydrogen sulfide releases.
# Scientific question: which neighbourhoods lie downwind of the facilities that report releasing a
# recognisably odorous compound (hydrogen sulfide), given the measured summer wind?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_19_smell.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)
need("httr", "jsonlite")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 19
THEME <- "Smell"

CRS_UTM  <- "EPSG:32615"                                         # WGS 84 / UTM zone 15N
MAP_LL   <- c(west = -95.72, south = 29.30, east = -94.78, north = 29.97)   # map window
SRC_PAD  <- 0.35                                                  # degrees of margin in which facilities still count as sources
POP_LL   <- c(west = -96.10, south = 28.95, east = -94.40, north = 30.35)   # block-point window for the population tally
TRI_YEAR <- 2024                                                  # reporting year (2023 is used as a check)
CELL_M   <- 500                                                   # model grid
SUMMER   <- 6:8                                                   # June to August
W_YEARS  <- 2019:2024                                             # wind record
STATIONS <- c("HOU", "EFD", "IAH", "GLS", "LVJ", "DWH", "SGR")    # ASOS airports with hourly wind in the area
KERNEL_DEG <- 8                                                   # width of the direction smoothing, degrees
SIGMAZ_CAP <- 800                                                 # m, vertical spread cannot exceed this (mixing-layer lid)
LB_YR_TO_UG_S <- 453.59237 * 1e6 / (365.25 * 86400)               # pounds per year to micrograms per second
# Chemicals in the comparison set: reported to TRI in this region, widely described as having noticeable odours.
# This is my selection from general knowledge; I have not checked it against an odour-threshold table.
ODOR_SET <- c("Ammonia", "Acetaldehyde", "Formaldehyde", "Acrolein", "Carbon disulfide", "Styrene", "Acrylonitrile", "Vinyl acetate",
              "Methyl methacrylate", "Propionaldehyde", "Acrylic acid", "Phenol", "Chlorine", "Propylene oxide")

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
hou_dir <- raw_path("north_america", "houston"); dir.create(hou_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir  <- raw_path("europe_africa", "natural_earth")
f_tri   <- function(y) file.path(hou_dir, sprintf("tri_TX_%d.csv", y))
f_wind  <- function(s) file.path(hou_dir, sprintf("wind_%s.csv", s))
f_blk   <- file.path(hou_dir, "census2020_blocks_points_houston.csv")
f_osm_roads <- file.path(hou_dir, "osm_motorways.json"); f_osm_water <- file.path(hou_dir, "osm_waterways.json"); f_osm_places <- file.path(hou_dir, "osm_places.json")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# ==============================================================================
for (y in c(TRI_YEAR, 2023)) ensure_file(f_tri(y), sprintf("https://data.epa.gov/efservice/downloads/tri/mv_tri_basic_download/%d_TX/csv", y), DAY,
                                        sprintf("EPA Toxics Release Inventory basic data, Texas, reporting year %d (Envirofacts download)", y))
for (s in STATIONS) ensure_file(f_wind(s), sprintf("https://mesonet.agron.iastate.edu/cgi-bin/request/asos.py?station=%s&data=sknt&data=drct&year1=%d&month1=1&day1=1&year2=%d&month2=12&day2=31&tz=Etc/UTC&format=onlycomma&latlon=yes&missing=M&trace=T&direct=no&report_type=3", s, min(W_YEARS), max(W_YEARS)),
                                DAY, sprintf("Iowa Environmental Mesonet ASOS hourly wind, %s, %d-%d", s, min(W_YEARS), max(W_YEARS)))
ensure_file(file.path(ne_dir, "ne_10m_land.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_land.zip", DAY, "Natural Earth 1:10m land")

# Census 2020 block internal points and POP100 through TIGERweb (no geometry; points are enough for a population tally)
TIGER <- "https://tigerweb.geo.census.gov/arcgis/rest/services/Census2020/Tracts_Blocks/MapServer/2/query"
if (!file.exists(f_blk)) {
  env <- sprintf("%f,%f,%f,%f", POP_LL["west"], POP_LL["south"], POP_LL["east"], POP_LL["north"])
  r <- httr::POST(TIGER, body = list(where = "1=1", geometry = env, geometryType = "esriGeometryEnvelope", inSR = 4326, spatialRel = "esriSpatialRelIntersects", returnIdsOnly = "true", f = "json"), encode = "form", httr::timeout(120))
  ids <- unlist(jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8"))$objectIds)
  message(length(ids), " census blocks in the population window")
  out <- lapply(split(ids, ceiling(seq_along(ids) / 3000)), function(ch) {
    for (i in 1:3) {
      rr <- tryCatch(httr::POST(TIGER, body = list(objectIds = paste(ch, collapse = ","), outFields = "GEOID,POP100,INTPTLON,INTPTLAT", returnGeometry = "false", f = "json"), encode = "form", httr::timeout(180)), error = function(e) NULL)
      if (!is.null(rr) && httr::status_code(rr) == 200) { j <- jsonlite::fromJSON(httr::content(rr, "text", encoding = "UTF-8")); if (!is.null(j$features)) return(j$features$attributes) }
      Sys.sleep(3)
    }
    stop("TIGERweb request failed")
  })
  blk <- do.call(rbind, out); write.csv(blk, f_blk, row.names = FALSE)
  log_data(f_blk, "US Census Bureau TIGERweb Census2020 blocks layer: GEOID, POP100 (2020 Census), internal point", DAY, sprintf("%d blocks", nrow(blk)))
}

# OpenStreetMap context (Overpass mirror): motorways, named rivers and canals (the Ship Channel), places
OVERPASS <- "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
# The mirror's gateway times out near 50 s, so each request covers one tile and the answers are merged.
tile_boxes <- function(nx = 3, ny = 3) {
  xs <- seq(MAP_LL["west"] - 0.05, MAP_LL["east"] + 0.05, length.out = nx + 1); ys <- seq(MAP_LL["south"] - 0.05, MAP_LL["north"] + 0.05, length.out = ny + 1)
  do.call(rbind, lapply(1:nx, function(i) do.call(rbind, lapply(1:ny, function(j) data.frame(w = xs[i], e = xs[i + 1], s = ys[j], n = ys[j + 1])))))
}
overpass_get <- function(template, dest, note, nx = 3, ny = 3) {
  if (file.exists(dest) && file.size(dest) > 500) return(invisible(dest))
  tb <- tile_boxes(nx, ny); els <- list()
  for (k in seq_len(nrow(tb))) {
    q <- sprintf(template, sprintf("(%g,%g,%g,%g)", tb$s[k], tb$w[k], tb$n[k], tb$e[k])); ok <- FALSE
    for (i in 1:5) {
      r <- tryCatch(httr::POST(OVERPASS, body = list(data = q), encode = "form", httr::timeout(120), httr::user_agent("Mozilla/5.0")), error = function(e) NULL)
      if (!is.null(r) && httr::status_code(r) == 200) { els <- c(els, jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8"), simplifyVector = FALSE)$elements); ok <- TRUE; break }
      Sys.sleep(5)
    }
    if (!ok) stop("Overpass request failed: ", note, " tile ", k)
  }
  ids <- vapply(els, function(e) paste(e$type, e$id), ""); els <- els[!duplicated(ids)]
  writeLines(jsonlite::toJSON(list(elements = els), auto_unbox = TRUE, null = "null"), dest)
  log_data(dest, paste("Overpass API (maps.mail.ru mirror, tiled), OpenStreetMap contributors (ODbL):", note), DAY, sprintf("%d elements", length(els)))
}
overpass_get('[out:json][timeout:50];way["highway"~"^(motorway|trunk)$"]%s;out geom tags;', f_osm_roads, "motorways and trunk roads")
overpass_get('[out:json][timeout:50];way["waterway"~"^(river|canal)$"]["name"]%s;out geom tags;', f_osm_water, "named rivers and canals")
overpass_get('[out:json][timeout:50];node["place"~"^(city|town|suburb|village)$"]["name"]%s;out;', f_osm_places, "places (city, town, suburb, village)")

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
# --- TRI: air releases (fugitive + stack, pounds) per facility for hydrogen sulfide and for the comparison set ---
num <- function(x) { v <- suppressWarnings(as.numeric(x)); ifelse(is.na(v), 0, v) }
read_tri <- function(y) {
  d <- read.csv(f_tri(y), check.names = FALSE, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
  names(d) <- sub("^[0-9]+\\. ", "", names(d))
  d$air_lb <- ifelse(d$`UNIT OF MEASURE` == "Pounds", num(d$`5.1 - FUGITIVE AIR`) + num(d$`5.2 - STACK AIR`), 0)
  d$lat <- num(d$LATITUDE); d$lon <- num(d$LONGITUDE)
  d
}
src_win <- c(MAP_LL["west"] - SRC_PAD, MAP_LL["south"] - SRC_PAD, MAP_LL["east"] + SRC_PAD, MAP_LL["north"] + SRC_PAD)
facilities <- function(y, chems) {
  d <- read_tri(y); d <- d[d$CHEMICAL %in% chems & d$lon >= src_win[1] & d$lon <= src_win[3] & d$lat >= src_win[2] & d$lat <= src_win[4], ]
  d |> group_by(TRIFD, `FACILITY NAME`, CITY) |> summarise(lat = first(lat), lon = first(lon), lb = sum(air_lb), .groups = "drop") |> filter(lb > 0)
}
h2s24 <- facilities(TRI_YEAR, "Hydrogen sulfide"); h2s23 <- facilities(2023, "Hydrogen sulfide")
set24 <- facilities(TRI_YEAR, ODOR_SET)
message(sprintf("Hydrogen sulfide, RY%d: %d facilities, %.0f lb to air (RY2023: %d, %.0f lb). Comparison set: %d facilities, %.0f lb",
                TRI_YEAR, nrow(h2s24), sum(h2s24$lb), nrow(h2s23), sum(h2s23$lb), nrow(set24), sum(set24$lb)))
print(as.data.frame(h2s24[order(-h2s24$lb), c("FACILITY NAME", "CITY", "lb")][1:10, ]))
by_chem <- read_tri(TRI_YEAR) |> filter(CHEMICAL %in% ODOR_SET, lon >= src_win[1], lon <= src_win[3], lat >= src_win[2], lat <= src_win[4]) |> group_by(CHEMICAL) |> summarise(lb = sum(air_lb)) |> arrange(desc(lb))
print(as.data.frame(by_chem))

# --- Wind: summer hours per station, as a smoothed density of 1/speed over the direction the wind blows FROM ---
read_wind <- function(s) {
  w <- read.csv(f_wind(s), stringsAsFactors = FALSE, na.strings = c("M", ""))
  w$t <- as.POSIXct(w$valid, tz = "UTC"); w <- w[!is.na(w$sknt) & !is.na(w$drct), ]
  w <- w[as.integer(format(w$t, "%m")) %in% SUMMER, ]
  list(w = w, lon = w$lon[1], lat = w$lat[1])
}
winds <- setNames(lapply(STATIONS, read_wind), STATIONS)
phi <- 0:359
dens_from <- function(w) {                       # g(phi): (1/N) sum_h (1/u_h) K(phi - phi_h), per radian
  u <- pmax(w$sknt * 0.514444, 1); calm <- w$sknt == 0; N <- nrow(w); sg <- KERNEL_DEG * pi / 180
  ph <- w$drct[!calm] * pi / 180; ww <- 1 / u[!calm]
  g <- vapply(phi * pi / 180, function(p) sum(ww * exp(-0.5 * (atan2(sin(p - ph), cos(p - ph)) / sg)^2)) / (sg * sqrt(2 * pi)), 0) / N
  g + sum(calm) / N * 1 / (2 * pi)               # calm hours: speed floor 1 m/s, no preferred direction
}
gst <- lapply(winds, function(x) dens_from(x$w))
wsum <- do.call(rbind, lapply(names(winds), function(s) { w <- winds[[s]]$w; data.frame(station = s, n = nrow(w), calm_pct = mean(w$sknt == 0) * 100, mean_kt = mean(w$sknt), pct_from_SE_S = mean(w$drct >= 112.5 & w$drct <= 202.5 & w$sknt > 0) * 100) }))
print(wsum)

land <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_land.zip")), quiet = TRUE) |> st_make_valid()
map_ll <- st_as_sfc(st_bbox(c(xmin = MAP_LL[["west"]] - 0.2, xmax = MAP_LL[["east"]] + 0.2, ymin = MAP_LL[["south"]] - 0.2, ymax = MAP_LL[["north"]] + 0.2), crs = 4326))
land_u <- st_intersection(land, map_ll) |> st_transform(CRS_UTM)

# OSM geometry
osm_lines <- function(f, keep = NULL) {
  j <- jsonlite::fromJSON(f, simplifyVector = FALSE)$elements
  g <- lapply(j, function(e) { if (length(e$geometry) < 2) return(NULL); xy <- do.call(rbind, lapply(e$geometry, function(p) c(p$lon, p$lat))); st_sf(name = if (is.null(e$tags$name)) NA_character_ else e$tags$name, geometry = st_sfc(st_linestring(xy), crs = 4326)) })
  do.call(rbind, g[!vapply(g, is.null, TRUE)])
}
roads <- osm_lines(f_osm_roads) |> st_transform(CRS_UTM); water <- osm_lines(f_osm_water) |> st_transform(CRS_UTM)
pj <- jsonlite::fromJSON(f_osm_places, simplifyVector = FALSE)$elements
places <- do.call(rbind, lapply(pj, function(e) data.frame(name = e$tags$name, place = e$tags$place, lon = e$lon, lat = e$lat, pop = suppressWarnings(as.numeric(if (is.null(e$tags$population)) NA else e$tags$population)))))
message("OSM: ", nrow(roads), " road ways, ", nrow(water), " waterway ways, ", nrow(places), " places")

# --- Population: Census 2020 block points binned to the model grid ---
blk <- read.csv(f_blk); blk <- blk[!is.na(blk$INTPTLON), ]
bxy <- st_coordinates(st_transform(st_as_sf(blk, coords = c("INTPTLON", "INTPTLAT"), crs = 4326), CRS_UTM))
message(sprintf("%d block points, %.2f million residents in the population window", nrow(blk), sum(blk$POP100) / 1e6))

# ==============================================================================
# 06-07. ANALYSIS
# Sector-averaged long-term Gaussian plume, ground-level release and receptor, neutral stability (Briggs urban, class D):
#   C(x, y) = sqrt(2/pi) * Q * g(phi_from) / (sigma_z(r) * r),  g from the nearest station's summer winds.
# A screening index for comparison between places, not a concentration forecast: no plume rise, one stability class,
# no terrain, no sea breeze structure beyond what the station records, summer winds with a yearly release rate.
# ==============================================================================
mb <- st_bbox(st_transform(st_as_sfc(st_bbox(c(xmin = MAP_LL[["west"]], xmax = MAP_LL[["east"]], ymin = MAP_LL[["south"]], ymax = MAP_LL[["north"]]), crs = 4326)), CRS_UTM))
grid <- rast(xmin = floor(mb["xmin"] / CELL_M) * CELL_M, xmax = ceiling(mb["xmax"] / CELL_M) * CELL_M, ymin = floor(mb["ymin"] / CELL_M) * CELL_M, ymax = ceiling(mb["ymax"] / CELL_M) * CELL_M, resolution = CELL_M, crs = CRS_UTM)
gxy <- xyFromCell(grid, 1:ncell(grid))
st_utm <- st_transform(st_as_sf(data.frame(station = STATIONS, lon = vapply(winds, `[[`, 0, "lon"), lat = vapply(winds, `[[`, 0, "lat")), coords = c("lon", "lat"), crs = 4326), CRS_UTM)

index_field <- function(fac, station_override = NULL) {
  fu <- st_transform(st_as_sf(fac, coords = c("lon", "lat"), crs = 4326), CRS_UTM); fxy <- st_coordinates(fu)
  near <- if (is.null(station_override)) st_nearest_feature(fu, st_utm) else rep(match(station_override, STATIONS), nrow(fu))
  C <- numeric(nrow(gxy))
  for (i in seq_len(nrow(fu))) {
    dx <- gxy[, 1] - fxy[i, 1]; dy <- gxy[, 2] - fxy[i, 2]; r <- pmax(sqrt(dx^2 + dy^2), CELL_M)
    from <- (atan2(dx, dy) * 180 / pi + 180) %% 360                              # direction the wind must come from to carry the release to this cell
    g <- gst[[near[i]]][(round(from) %% 360) + 1]
    sz <- pmin(0.14 * r * (1 + 0.0003 * r)^-0.5, SIGMAZ_CAP)
    C <- C + sqrt(2 / pi) * fac$lb[i] * LB_YR_TO_UG_S * g / (sz * r)
  }
  C
}
C_h2s <- index_field(h2s24)
C_set <- index_field(set24)
C_h2s23 <- index_field(h2s23)
C_h2s_one <- index_field(h2s24, "EFD")                  # one station (Ellington) for every facility
pop_cell <- tabulate(cellFromXY(grid, bxy)[!is.na(cellFromXY(grid, bxy))], ncell(grid))  # block points inside the map window only
pc <- cellFromXY(grid, bxy); okp <- !is.na(pc)
popv <- numeric(ncell(grid)); tt <- tapply(blk$POP100[okp], pc[okp], sum); popv[as.integer(names(tt))] <- tt
P <- sum(popv); message(sprintf("Residents inside the map window: %.2f million", P / 1e6))

# Index levels (screening units, ug/m3-equivalent) and the residents at or above them
cmax <- max(C_h2s)
lv <- c(0.1, 0.03, 0.01)
ptab <- function(C, th) sum(popv[C >= th]) / 1e6
message(sprintf("Peak H2S index %.2f (fenceline cell). Residents in cells with index >= %s: %s million (of %.2f million in the window)", cmax, paste(lv, collapse = " / "), paste(sprintf("%.2f", sapply(lv, function(t) ptab(C_h2s, t))), collapse = " / "), P / 1e6))
wq <- function(C, p) { o <- order(C); cs <- cumsum(popv[o]) / sum(popv); C[o][findInterval(p, cs) + 1] }
message("Population-weighted quantiles of the H2S index (10/50/90/99%): ", paste(sprintf("%.4f", wq(C_h2s, c(0.1, 0.5, 0.9, 0.99))), collapse = " / "))

# Residents near H2S facilities, from distances alone (no model)
fu <- st_transform(st_as_sf(h2s24, coords = c("lon", "lat"), crs = 4326), CRS_UTM); fxy <- st_coordinates(fu)
dmin <- apply(gxy, 1, function(p) min(sqrt((p[1] - fxy[, 1])^2 + (p[2] - fxy[, 2])^2))) / 1000
near_tab <- sapply(c(2, 5, 10), function(k) sum(popv[dmin <= k]) / 1e6)
message(sprintf("Residents within 2 / 5 / 10 km of a hydrogen-sulfide-reporting facility: %s million", paste(sprintf("%.2f", near_tab), collapse = " / ")))

# Wind factor: the index with the measured winds divided by the index with the same speeds blowing equally from every direction
index_iso <- function(fac) {
  fu <- st_transform(st_as_sf(fac, coords = c("lon", "lat"), crs = 4326), CRS_UTM); fxy <- st_coordinates(fu); near <- st_nearest_feature(fu, st_utm)
  C <- numeric(nrow(gxy))
  for (i in seq_len(nrow(fu))) {
    dx <- gxy[, 1] - fxy[i, 1]; dy <- gxy[, 2] - fxy[i, 2]; r <- pmax(sqrt(dx^2 + dy^2), CELL_M); sz <- pmin(0.14 * r * (1 + 0.0003 * r)^-0.5, SIGMAZ_CAP)
    C <- C + sqrt(2 / pi) * fac$lb[i] * LB_YR_TO_UG_S * mean(gst[[near[i]]]) / (sz * r)
  }
  C
}
C_iso <- index_iso(h2s24); WF <- C_h2s / C_iso
inh <- popv > 0 & dmin <= 10
message(sprintf("Wind factor among the %.2f million residents within 10 km of a facility: median %.2f; share of them with factor >= 1.5: %.0f%%, <= 0.67: %.0f%%",
                sum(popv[inh]) / 1e6, median(rep(WF[inh], popv[inh])), sum(popv[inh & WF >= 1.5]) / sum(popv[inh]) * 100, sum(popv[inh & WF <= 0.67]) / sum(popv[inh]) * 100))
inh5 <- popv > 0 & dmin <= 5
message(sprintf("Within 5 km (%.2f million): median %.2f; >= 1.5: %.0f%%; <= 0.67: %.0f%%", sum(popv[inh5]) / 1e6, median(rep(WF[inh5], popv[inh5])), sum(popv[inh5 & WF >= 1.5]) / sum(popv[inh5]) * 100, sum(popv[inh5 & WF <= 0.67]) / sum(popv[inh5]) * 100))
# How different are the variants?
cmp <- function(a, b) cor(rank(a[popv > 0]), rank(b[popv > 0]))
message(sprintf("Spearman rank correlation over inhabited cells: H2S vs comparison set %.2f; RY2024 vs RY2023 %.2f; nearest-station vs Ellington-only %.2f", cmp(C_h2s, C_set), cmp(C_h2s, C_h2s23), cmp(C_h2s, C_h2s_one)))
top_h2s <- popv > 0 & C_h2s >= quantile(C_h2s[popv > 0], 0.9)
overlap <- function(Cb) { tb <- popv > 0 & Cb >= quantile(Cb[popv > 0], 0.9); sum(top_h2s & tb) / sum(top_h2s) * 100 }
message(sprintf("Of the inhabited cells in the top decile of the H2S index, %.0f%% are also in the top decile of the comparison set, %.0f%% for RY2023, %.0f%% for Ellington-only wind", overlap(C_set), overlap(C_h2s23), overlap(C_h2s_one)))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
PAPER <- "#f6f3ea"; SEAC <- "#e1e8ea"; INK <- PAL$ink
# Sulfur ramp for the index: pale yellow to deep olive-green; transparency rises with the index, so weak drift is a faint haze
lv_min <- log10(0.002); lv_max <- log10(3)
rg <- data.frame(x = gxy[, 1], y = gxy[, 2], C = C_h2s); rg <- rg[rg$C >= 0.002, ]
tt <- pmin(pmax((log10(rg$C) - lv_min) / (lv_max - lv_min), 0), 1)
ramp <- colorRamp(c("#f5e36b", "#e0b92b", "#b08d12", "#6b7a1c", "#1f4a2a"))
rg$col <- rgb(ramp(tt) / 255, alpha = 0.97 * tt^0.75)

pg <- data.frame(x = gxy[, 1], y = gxy[, 2], pop = popv); pg <- pg[pg$pop > 0, ]
pg$col <- rgb(0.30, 0.34, 0.40, alpha = pmin(0.62, 0.06 + 0.56 * sqrt(pg$pop / 1500)))      # residents per 500 m cell: grey-blue, darker where more people live
cr <- rast(grid); values(cr) <- C_h2s
ct <- tryCatch(st_as_sf(as.contour(cr, levels = c(0.01, 0.03, 0.1))), error = function(e) NULL)

short_names <- c("EXXONMOBIL REFINING" = "ExxonMobil Baytown", "DEER PARK REFINING" = "Deer Park Refining", "BLANCHARD" = "Blanchard, Texas City", "HOUSTON REFINING" = "Houston Refining",
                 "VALERO REFINING" = "Valero, Texas City", "TARGA MONT" = "Targa, Mont Belvieu", "CHEVRON PHILLIPS CHEMICAL CO LP SWEENY" = "Chevron Phillips, Sweeny", "PHILLIPS 66" = "Phillips 66, Old Ocean", "SWEENY" = "Sweeny complex", "EURECAT" = "Eurecat", "ARKEMA" = "Arkema")
short <- function(n) vapply(toupper(n), function(x) { k <- names(short_names)[vapply(names(short_names), grepl, TRUE, x = x)]; if (length(k)) unname(short_names[k[1]]) else tools::toTitleCase(tolower(x)) }, "", USE.NAMES = FALSE)
fac <- cbind(h2s24, st_coordinates(fu)); names(fac)[names(fac) == "X"] <- "x"; names(fac)[names(fac) == "Y"] <- "y"
fac$short <- short(fac$`FACILITY NAME`)
fin <- fac$x >= mb["xmin"] & fac$x <= mb["xmax"] & fac$y >= mb["ymin"] & fac$y <= mb["ymax"]
fac_lab <- fac[fin & fac$lb >= 5000, ]

pl_want <- c("Houston", "Baytown", "Pasadena", "Deer Park", "Galena Park", "La Porte", "Channelview", "Texas City", "Pearland", "League City", "Seabrook", "Mont Belvieu", "Friendswood", "Webster", "Dickinson", "Sheldon", "Crosby", "Bayou Vista", "Clear Lake Shores", "Kemah", "South Houston", "Cloverleaf", "Jacinto City", "Missouri City", "Bellaire", "Atascocita")
pl <- places[places$name %in% setdiff(pl_want, c("Deer Park", "Texas City", "Baytown", "Mont Belvieu")), ]; pl <- pl[!duplicated(pl$name), ]
plx <- st_coordinates(st_transform(st_as_sf(pl, coords = c("lon", "lat"), crs = 4326), CRS_UTM)); pl$x <- plx[, 1]; pl$y <- plx[, 2]
pl <- pl[pl$x >= mb["xmin"] & pl$x <= mb["xmax"] & pl$y >= mb["ymin"] & pl$y <= mb["ymax"], ]
sc <- water[grepl("Ship Channel|Buffalo Bayou|Galveston Bay|Clear Creek|San Jacinto", water$name), ]

# Prevailing direction the wind blows from (circular mean over the two Ship Channel airports, summer, calm excluded)
wsc <- rbind(winds$HOU$w, winds$EFD$w); wsc <- wsc[wsc$sknt > 0, ]
mean_from <- (atan2(mean(sin(wsc$drct * pi / 180)), mean(cos(wsc$drct * pi / 180))) * 180 / pi) %% 360
dirs16 <- c("N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW")
rose <- data.frame(dir = factor(dirs16, levels = dirs16), pct = tabulate((round(wsc$drct / 22.5) %% 16) + 1, 16) / nrow(wsc) * 100)
message(sprintf("Prevailing summer wind at HOU+EFD blows from %.0f degrees (%s); %.0f%% of non-calm hours from SE to S", mean_from, dirs16[(round(mean_from / 22.5) %% 16) + 1], mean(wsc$drct >= 112.5 & wsc$drct <= 202.5) * 100))
arrow_len <- 6500; ang_to <- ((mean_from + 180) %% 360) * pi / 180
arrow_df <- data.frame(x0 = mb["xmin"] + 5200, y0 = mb["ymin"] + 5800); arrow_df$x1 <- arrow_df$x0 + arrow_len * sin(ang_to); arrow_df$y1 <- arrow_df$y0 + arrow_len * cos(ang_to)

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_rect(aes(xmin = mb["xmin"], xmax = mb["xmax"], ymin = mb["ymin"], ymax = mb["ymax"]), fill = SEAC) +
  geom_sf(data = land_u, fill = PAPER, colour = alpha(INK, 0.25), linewidth = 0.15) +
  geom_sf(data = water, colour = alpha("#6f9db8", 0.30), linewidth = 0.14) +
  geom_sf(data = sc, colour = alpha("#4f86a8", 0.9), linewidth = 0.5) +
  geom_sf(data = roads, colour = alpha(INK, 0.13), linewidth = 0.14) +
  geom_raster(data = pg, aes(x, y, fill = col)) +
  geom_raster(data = rg, aes(x, y, fill = col)) + scale_fill_identity() +
  { if (!is.null(ct)) geom_sf(data = ct, colour = alpha("#1f3d22", 0.55), linewidth = 0.15) } +
  geom_point(data = fac[fin, ], aes(x, y, size = lb), shape = 21, fill = alpha("#1f3d22", 0.9), colour = "white", stroke = 0.3) +
  scale_size_area(max_size = 5.5, guide = "none") +
  geom_text_repel(data = fac_lab, aes(x, y, label = short), size = 2.15, family = FONT, fontface = "bold", colour = "#1f3d22", min.segment.length = 0.1, segment.colour = alpha("#1f3d22", 0.6),
                  segment.size = 0.2, box.padding = 0.5, point.padding = 0.3, bg.colour = alpha(PAPER, 0.85), bg.r = 0.12, seed = 19) +
  geom_text(data = pl, aes(x, y, label = name), size = 2.0, family = FONT, colour = alpha(INK, 0.7), fontface = "italic") +
  geom_segment(data = arrow_df, aes(x = x0, y = y0, xend = x1, yend = y1), arrow = arrow(length = unit(0.12, "in"), type = "closed"), linewidth = 0.8, colour = INK) +
  annotate("text", x = arrow_df$x0 - 1200, y = arrow_df$y0 - 2400, label = sprintf("summer wind blows\nmostly toward %s", dirs16[(round(((mean_from + 180) %% 360) / 22.5) %% 16) + 1]), size = 2.2, family = FONT, colour = INK, hjust = 0, lineheight = 0.95) +
  coord_sf(xlim = c(mb["xmin"], mb["xmax"]), ylim = c(mb["ymin"], mb["ymax"]), expand = FALSE, crs = CRS_UTM, datum = NA) +
  theme_map(bg = PAPER, fg = INK, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Key (two rows): gradient bar and contours; facility symbol and population shading
kt <- seq(0, 1, length.out = 120)
p_key <- ggplot() +
  geom_tile(aes(x = seq(0, 4.2, length.out = 120), y = 0.74, fill = rgb(ramp(kt) / 255, alpha = 0.97 * kt^0.75)), width = 4.2 / 119, height = 0.34) + scale_fill_identity() +
  annotate("text", x = c(0.05, 2.1, 4.15), y = 0.50, label = c("0.002", "0.1", "3"), size = 2.1, family = FONT, colour = INK, vjust = 1, hjust = c(0, 0.5, 1)) +
  annotate("text", x = 4.6, y = 0.74, label = "screening index for hydrogen sulfide (relative, µg/m³-equivalent); contours at 0.01, 0.03 and 0.1", size = 2.3, family = FONT, colour = INK, hjust = 0) +
  annotate("point", x = 0.5, y = 0.14, shape = 21, size = 2.4, fill = alpha("#1f3d22", 0.9), colour = "white") +
  annotate("text", x = 1.0, y = 0.14, label = "facility, area proportional to pounds released to air in 2024", size = 2.3, family = FONT, colour = INK, hjust = 0) +
  annotate("tile", x = 11.1, y = 0.14, width = 0.6, height = 0.26, fill = rgb(0.30, 0.34, 0.40, 0.5)) +
  annotate("text", x = 11.7, y = 0.14, label = "where people live (Census 2020, darker = more per 500 m cell)", size = 2.3, family = FONT, colour = INK, hjust = 0) +
  scale_x_continuous(limits = c(-0.1, 22.2), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 2, 0, 2))

# Bottom left: summer wind rose (direction the wind blows FROM)
p_rose <- ggplot(rose, aes(dir, pct)) +
  geom_col(width = 0.9, fill = "#a99a1c", colour = PAPER, linewidth = 0.2) +
  coord_polar(start = -pi / 16) +
  scale_y_continuous(limits = c(0, max(rose$pct) * 1.05)) +
  labs(title = "Where summer wind comes from (%)", subtitle = "bars point to where it blows from; Hobby and Ellington, Jun-Aug 2019-24", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), axis.text.x = element_text(size = 6.2, colour = INK), axis.text.y = element_blank(), panel.grid = element_line(colour = alpha(INK, 0.12), linewidth = 0.25),
        plot.title = element_text(size = 7.8, colour = INK), plot.subtitle = element_text(size = 6.2, colour = alpha(INK, 0.75), margin = margin(b = 0)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 2))

# Bottom middle: the largest hydrogen sulfide releases
fb <- h2s24[order(-h2s24$lb), ][1:9, ]; fb$short <- make.unique(short(fb$`FACILITY NAME`)); fb$short <- factor(fb$short, levels = rev(fb$short))
p_fac <- ggplot(fb, aes(lb / 1000, short)) +
  geom_col(fill = "#5f7a22", width = 0.66) +
  geom_text(aes(label = sprintf("%.1f", lb / 1000)), hjust = -0.15, size = 2.2, family = FONT, colour = INK) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.18))) +
  labs(title = "Largest releases to air (1,000 lb)", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 8) +
  theme(axis.text.y = element_text(size = 6.2, colour = INK, hjust = 1, margin = margin(r = 3)), plot.title = element_text(size = 7.8, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 4, 2, 2))

# Bottom right: residents within 10 km of a facility by wind factor
wf_bins <- cut(WF[inh], c(0, 0.5, 0.67, 1, 1.5, 2, Inf), labels = c("<0.5", "0.5-0.67", "0.67-1", "1-1.5", "1.5-2", ">2"), right = FALSE)
wfd <- data.frame(bin = levels(wf_bins), k = as.numeric(tapply(popv[inh], wf_bins, sum)) / 1000); wfd$k[is.na(wfd$k)] <- 0; wfd$bin <- factor(wfd$bin, levels = levels(wf_bins))
wfd$col <- c("#c9c4a8", "#c9c4a8", "#c9c4a8", "#a99a1c", "#5f7a22", "#254a2a")
p_wf <- ggplot(wfd, aes(bin, k, fill = col)) +
  geom_col(width = 0.7) + scale_fill_identity() +
  geom_text(aes(label = sprintf("%.0f", k)), vjust = -0.4, size = 2.2, family = FONT, colour = INK) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Residents within 10 km, by wind factor", subtitle = "thousands; above 1 the wind favours carrying releases there", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(), panel.grid.major.y = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INK, size = 6.3), plot.title = element_text(size = 7.8, colour = INK), plot.subtitle = element_text(size = 6.2, colour = alpha(INK, 0.75), margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

top5 <- sum(sort(h2s24$lb, decreasing = TRUE)[1:5]) / sum(h2s24$lb) * 100
subtitle <- sprintf(paste0("In %d, %d facilities in the Houston-Galveston area reported %s lb of hydrogen sulfide (the rotten-egg gas) released to air, %.0f%% of it from five refineries and gas plants. ",
                           "Summer winds at Houston's airports come from the south-east or south in about half of all hours, so releases drift north-west over the east side of the city. ",
                           "%.1f million of the %.1f million residents in this window live within 10 km of a reporting facility. A wind factor compares the modelled exposure with what it would be if the wind blew equally from every direction: ",
                           "for %.0f%% of those residents it is 1.5 or more, for %.0f%% 0.67 or less. A screening index, not a measure of smell: TRI records pounds released per year, not odour."),
                    TRI_YEAR, nrow(h2s24), format(round(sum(h2s24$lb), -2), big.mark = ","), top5, sum(popv[inh]) / 1e6, P / 1e6,
                    sum(popv[inh & WF >= 1.5]) / sum(popv[inh]) * 100, sum(popv[inh & WF <= 0.67]) / sum(popv[inh]) * 100)

bottom <- (p_rose | p_fac | p_wf) + plot_layout(widths = c(1, 1.1, 1.15))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(4.3, 0.42, 1.9)) +
  plot_annotation(
    title    = "Downwind of the Ship Channel",
    subtitle = paste(strwrap(subtitle, 106), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: EPA Toxics Release Inventory, reporting year ", TRI_YEAR, " (hydrogen sulfide, fugitive plus stack air releases, facility coordinates as reported); Iowa Environmental Mesonet ASOS hourly wind, seven airports, summers ",
                                           min(W_YEARS), "-", max(W_YEARS), "; US Census 2020 block populations (TIGERweb); OpenStreetMap contributors (ODbL); Natural Earth. ",
                                           "The index is a long-term sector-averaged Gaussian plume for ground-level releases, neutral air, summer winds, nearest-airport winds: no plume rise, terrain, sea-breeze structure or stability, and it is not checked against odour complaints or monitors. ",
                                           "Annual releases are spread evenly over the year. The comparison set of other odorous chemicals (my selection, not checked against thresholds) gives a similar pattern (rank correlation ",
                                           sprintf("%.2f", cmp(C_h2s, C_set)), "). Residents are Census 2020 block points binned to 500 m."), 150), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: WGS 84 / UTM zone 15N"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "smell", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(4.3, 0.42)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Downwind of the Ship Channel",
  area = "Houston Ship Channel, Galveston Bay and Texas City (95.72-94.78W, 29.30-29.97N)",
  question = "Which neighbourhoods lie downwind of the facilities that report releasing hydrogen sulfide to air, given the measured summer wind?",
  main_data = sprintf("EPA Toxics Release Inventory reporting year %d (Texas, Envirofacts download): hydrogen sulfide, fugitive plus stack air releases; Iowa Environmental Mesonet ASOS hourly wind, 7 airports, summers %d-%d", TRI_YEAR, min(W_YEARS), max(W_YEARS)),
  secondary = "US Census 2020 block internal points and POP100 (TIGERweb); OpenStreetMap motorways, waterways and places (Overpass mirror, tiled); Natural Earth 1:10m land",
  period = sprintf("TRI reporting year %d (RY2023 as a check); wind June-August %d-%d; population Census 2020", TRI_YEAR, min(W_YEARS), max(W_YEARS)),
  crs = "WGS 84 / UTM zone 15N (EPSG:32615)",
  resolution = "500 m model grid",
  packages = "sf, terra, dplyr, ggplot2, patchwork, ggrepel, httr, jsonlite, ragg",
  limitations = paste("This is a screening index, not a measure of smell and not validated: no odour complaints, odour thresholds or ambient H2S monitors were used. TRI records pounds released per year; facility coordinates are as reported; releases are spread evenly over the year and over fugitive and stack sources, with no plume rise.",
                      "The dispersion is a long-term sector-averaged Gaussian plume for a ground-level release and receptor in neutral stability (Briggs urban class D), with vertical spread capped at 800 m, driven by summer wind from the nearest of seven airport stations (no Baytown station returned data); it ignores terrain, stability, the sea-breeze and diurnal structure that matter for real odour episodes, and short-term peaks that cause smell are not represented by long-term means. Peak cells sit in the fenceline cell (500 m minimum distance).",
                      "Hydrogen sulfide is the only chemical used for the main map because it needs no weighting between chemicals. The comparison set (14 other TRI chemicals: ammonia, styrene, acetaldehyde, formaldehyde and others) is my selection from general knowledge, not checked against odour thresholds, and its mass weights treat ammonia (2.2 million lb) like any other pound; its ranking of residents correlates 0.81 with the hydrogen sulfide index. Residents are block internal points binned to 500 m (people spread by block position, not by building). Facilities outside the map window still contribute plumes. The wind factor compares the modelled index with the index for uniform wind direction at the same speeds, so it measures wind direction alone."))
