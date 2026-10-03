# ==============================================================================
# Day 30: Pen & paper
# Hamilton, Ontario, drawn as a field-notebook sketch: contours, hachures down the Niagara Escarpment face, OSM waterfalls
# and streams, and a cross-section in the margin. Every line is computed from the DEM, then wobbled to look hand-inked.
# Scientific question: how does the Niagara Escarpment divide Hamilton into an upper plateau and a lower plain, and
# where do its waterfalls cluster?
# Data are fetched first by:  bash scripts/day_30_fetch_dem.sh   (the OpenStreetMap files are fetched by this script)
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_30_pen_paper.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("data.table", "jsonlite", "ragg", "ggrepel")
library(data.table)
set.seed(30)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 30
THEME <- "Pen & paper"
UTM   <- 32617                                   # UTM zone 17N
LL    <- c(w = -80.10, e = -79.70, s = 43.15, n = 43.35)   # map window
HAND  <- "Bradley Hand"                          # hand lettering (macOS system font)
INKC  <- "#26262e"; BLUE <- "#245f8d"; SEPIA <- "#6b4f33"; PAPERC <- "#f4eee0"
CI    <- 20                                      # contour interval, m
FACE_SLOPE <- 12; FACE_RELIEF <- 40; FACE_R <- 500   # escarpment face: slope >= 12 deg where relief within 500 m is >= 40 m (my choice)
NEAR  <- 500                                     # a waterfall "on the face" if within 500 m of the face cells
PW <- 8; PH <- 10                                # page, inches
MX <- 0.5; MW <- 7.0                             # map left edge and width on the page

# ==============================================================================
# 03. DATA: Copernicus DEM (streamed by the helper), OpenStreetMap waterfalls, streams, places
# ==============================================================================
dem_f <- proc_path(DAY, "dem_utm17_30m.tif")
if (!file.exists(dem_f)) stop("run  bash scripts/day_30_fetch_dem.sh  first")
OSM_DIR <- raw_path("north_america", "hamilton_osm"); dir.create(OSM_DIR, recursive = TRUE, showWarnings = FALSE)
OVERPASS <- "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
BOX <- "(43.10,-80.20,43.40,-79.60)"
ensure_overpass <- function(dest, query, note) {
  if (file.exists(dest) && file.size(dest) > 300) return(invisible(dest))
  for (i in 1:5) {
    st <- system2("curl", c("-s", "-m", "110", "-A", shQuote("Mozilla/5.0"), "--data-urlencode", shQuote(paste0("data=", query)), shQuote(OVERPASS), "-o", shQuote(dest), "-w", shQuote("%{http_code}")), stdout = TRUE)
    if (identical(st, "200")) break
    Sys.sleep(6)
  }
  if (!identical(st, "200")) stop("Overpass failed: ", note)
  log_data(dest, paste("Overpass API (maps.mail.ru mirror), OpenStreetMap contributors (ODbL):", note), DAY, sprintf("%.1f MB", file.size(dest) / 1e6))
  invisible(dest)
}
f_fall <- file.path(OSM_DIR, "waterfalls.json"); f_str <- file.path(OSM_DIR, "waterways.json"); f_plc <- file.path(OSM_DIR, "places2.json")
ensure_overpass(f_fall, paste0('[out:json][timeout:50];(node["waterway"="waterfall"]', BOX, ';way["waterway"="waterfall"]', BOX, ');out geom tags;'), "waterfalls (waterway=waterfall)")
ensure_overpass(f_str, paste0('[out:json][timeout:60];way["waterway"~"^(stream|river|canal)$"]', BOX, ';out geom tags;'), "streams, rivers and canals")
ensure_overpass(f_plc, paste0('[out:json][timeout:30];node["place"]["name"~"^(Dundas|Ancaster|Waterdown|Stoney Creek|Binbrook|Mount Hope|Greensville|Winona|Lynden|Carlisle)$"]', BOX, ';out;'), "named communities")
f_plc1 <- file.path(OSM_DIR, "places.json")
ensure_overpass(f_plc1, paste0('[out:json][timeout:30];node["place"~"^(city|town|village)$"]["name"]', BOX, ';out;'), "cities, towns and villages")
if (!file.exists(proc_path(DAY, ".logged"))) {
  log_data("data/processed/day_30/dem_utm17_30m.tif", "https://copernicus-dem-30m.s3.amazonaws.com/ (Copernicus DEM GLO-30 tiles N43 W081 and N43 W080, streamed with GDAL, bilinear to 30 m, UTM 17N)", DAY, "Copernicus DEM GLO-30 (ESA / Airbus; AWS Open Data), window 80.2-79.6 W, 43.1-43.4 N, 1638 x 1132 cells")
  file.create(proc_path(DAY, ".logged"))
}
dem <- rast(dem_f)
message(sprintf("DEM: %d x %d cells at %.0f m; %.1f-%.1f m", ncol(dem), nrow(dem), res(dem)[1], global(dem, "min")[1, 1], global(dem, "max")[1, 1]))

fall_raw <- jsonlite::fromJSON(f_fall, simplifyVector = FALSE)$elements
FALL <- rbindlist(lapply(fall_raw, function(e) {
  ll <- if (e$type == "node") c(e$lon, e$lat) else colMeans(do.call(rbind, lapply(e$geometry, function(g) c(g$lon, g$lat))))
  data.table(id = e$id, name = if (is.null(e$tags$name)) NA_character_ else e$tags$name, lon = ll[1], lat = ll[2], height = if (is.null(e$tags$height)) NA_real_ else suppressWarnings(as.numeric(e$tags$height)))
}))
plc <- rbindlist(lapply(c(f_plc, f_plc1), function(f) rbindlist(lapply(jsonlite::fromJSON(f, simplifyVector = FALSE)$elements, function(e) data.table(name = e$tags$name, lon = e$lon, lat = e$lat)))))
plc <- unique(plc, by = "name")[name %in% c("Hamilton", "Dundas", "Ancaster", "Stoney Creek", "Waterdown", "Mount Hope", "Burlington")]
sfp <- function(d) { p <- st_transform(st_as_sf(d, coords = c("lon", "lat"), crs = 4326), UTM); cbind(d, st_coordinates(p)) }
FALL <- sfp(FALL); plc <- sfp(plc)

# ==============================================================================
# 04. THE MAP FRAME AND THE TERRAIN
# ==============================================================================
corn <- st_transform(lonlat_box(LL["w"], LL["e"], LL["s"], LL["n"], 20), UTM); bb <- st_bbox(corn)
X0 <- as.numeric(bb["xmin"]); X1 <- as.numeric(bb["xmax"]); Y0 <- as.numeric(bb["ymin"]); Y1 <- as.numeric(bb["ymax"])
MH <- MW * (Y1 - Y0) / (X1 - X0)                 # map height on the page, inches
MY <- 4.2                                        # map bottom edge on the page, inches
S <- MW / (X1 - X0)                              # inches per metre
P <- function(x, y) cbind(MX + (x - X0) * S, MY + (y - Y0) * S)   # ground metres to page inches
message(sprintf("Map frame: %.1f x %.1f km on %.1f x %.2f in; 1 km = %.3f in", (X1 - X0) / 1000, (Y1 - Y0) / 1000, MW, MH, 1000 * S))
FALL <- FALL[X >= X0 & X <= X1 & Y >= Y0 & Y <= Y1]
plc <- plc[X >= X0 & X <= X1 & Y >= Y0 & Y <= Y1]
message("Waterfalls mapped in OpenStreetMap inside the window: ", nrow(FALL), " (", sum(!is.na(FALL$name)), " named, ", sum(!is.na(FALL$height)), " with a height tag)")

dems <- focal(dem, w = 5, fun = "mean", na.policy = "omit", fillvalue = NA)       # 150 m smoothing for contours and gradients
dems <- ifel(is.na(dems), dem, dems)
gx <- focal(dems, w = matrix(c(0, 0, 0, -1, 0, 1, 0, 0, 0), 3, 3, byrow = TRUE) / 60)   # dz/dx, east positive
gy <- focal(dems, w = matrix(c(0, 1, 0, 0, 0, 0, 0, -1, 0), 3, 3, byrow = TRUE) / 60)   # dz/dy, north positive
slope <- atan(sqrt(gx^2 + gy^2)) * 180 / pi
lake <- dem < 74.5                               # Copernicus flattens water bodies to one level (73.5 m)
# --- escarpment face: steep ground inside a high-relief neighbourhood ---
k <- 2 * round(FACE_R / 30) + 1
loc_relief <- focal(dems, w = k, fun = "max", na.rm = TRUE) - focal(dems, w = k, fun = "min", na.rm = TRUE)
face <- (slope >= FACE_SLOPE) & (loc_relief >= FACE_RELIEF) & !lake
d_face <- distance(ifel(face, 1, NA))            # metres to the nearest face cell
inwin <- crop(dem, ext(X0, X1, Y0, Y1))
face_w <- crop(face, ext(X0, X1, Y0, Y1)); lake_w <- crop(lake, ext(X0, X1, Y0, Y1)); dface_w <- crop(d_face, ext(X0, X1, Y0, Y1))
land_cells <- sum(values(!lake_w)); area_near <- sum(values(dface_w <= NEAR & !lake_w)) / land_cells
message(sprintf("Face cells: %d (%.1f km2 of %.0f km2 land); within %d m of the face: %.0f%% of the land", sum(values(face_w)), sum(values(face_w)) * 0.0009, land_cells * 0.0009, NEAR, 100 * area_near))
FALL[, dface := extract(d_face, cbind(X, Y))[, 1]]
FALL[, z := extract(dem, cbind(X, Y))[, 1]]
n_near <- sum(FALL$dface <= NEAR); share_near <- n_near / nrow(FALL)
message(sprintf("Waterfalls within %d m of the face: %d of %d (%.0f%%), against %.0f%% of the land area; median distance %.0f m; median elevation %.0f m", NEAR, n_near, nrow(FALL), 100 * share_near, 100 * area_near, median(FALL$dface), median(FALL$z)))
# a permutation check: how often do the same number of points placed at random on land fall this close?
cand <- which(values(!lake_w)[, 1]); dv <- values(dface_w)[, 1]
perm <- replicate(5000, mean(dv[sample(cand, nrow(FALL))] <= NEAR))
message(sprintf("Random placement on land: mean %.0f%% within %d m, 99.9th percentile %.0f%%; observed %.0f%%", 100 * mean(perm), NEAR, 100 * quantile(perm, 0.999), 100 * share_near))
hts <- FALL[!is.na(height)]; message(sprintf("OSM heights: %d tagged, median %.0f m, tallest %s %.0f m", nrow(hts), median(hts$height), hts[which.max(height), name], max(hts$height)))
# relief across the face and the two surfaces
face_ids <- which(values(face_w)[, 1] == 1)
rel_face <- values(crop(loc_relief, ext(X0, X1, Y0, Y1)))[face_ids, 1]
zv <- values(inwin)[, 1]; zl <- zv[zv > 74.5]
message(sprintf("Local relief over face cells: median %.0f m, 90th percentile %.0f m", median(rel_face), quantile(rel_face, 0.9)))
message(sprintf("Land elevations in the window: 10th pct %.0f m, median %.0f m, 90th pct %.0f m; highest %.0f m", quantile(zl, 0.1), median(zl), quantile(zl, 0.9), max(zl)))

# ==============================================================================
# 05. HAND-INKING HELPERS
# ==============================================================================
wob <- function(m, amp = 14, step = 80) {        # resample a polyline every `step` m and push each vertex off the line by a smooth random walk
  if (nrow(m) < 2) return(m)
  d <- c(0, cumsum(sqrt(diff(m[, 1])^2 + diff(m[, 2])^2))); if (max(d) < step) return(m)
  s <- unique(c(seq(0, max(d), by = step), max(d)))
  x <- approx(d, m[, 1], s)$y; y <- approx(d, m[, 2], s)$y; n <- length(s)
  sm <- function() { z <- rnorm(n + 6); as.numeric(stats::filter(z, rep(1 / 4, 4), sides = 2))[3:(n + 2)] * amp * 1.6 }
  cbind(x + sm(), y + sm())
}
clip_xy <- function(m) { ok <- m[, 1] >= X0 & m[, 1] <= X1 & m[, 2] >= Y0 & m[, 2] <= Y1; if (!any(ok)) return(NULL)
  g <- cumsum(c(1, diff(ok) != 0)); parts <- split(seq_len(nrow(m)), g); parts <- parts[sapply(parts, function(i) ok[i[1]])]
  lapply(parts, function(i) m[i, , drop = FALSE]) }
to_df <- function(lst, extra) rbindlist(lapply(seq_along(lst), function(i) { p <- P(lst[[i]][, 1], lst[[i]][, 2]); data.table(x = p[, 1], y = p[, 2], g = i, extra) }))

# ==============================================================================
# 06. CONTOURS, HACHURES, STREAMS, SHORE
# ==============================================================================
lev <- seq(80, 320, CI)
cont <- as.contour(crop(dems, ext(X0 - 800, X1 + 800, Y0 - 800, Y1 + 800)), levels = lev)
cs <- st_as_sf(cont); cs <- st_cast(st_cast(cs, "MULTILINESTRING"), "LINESTRING", warn = FALSE)
message("Contour lines: ", nrow(cs), " pieces at ", CI, " m, ", min(lev), "-", max(lev), " m")
CL <- list(); HL <- list()
HS <- 60                                        # hachure spacing along a contour, m
for (i in seq_len(nrow(cs))) {
  m <- st_coordinates(cs[i, ])[, 1:2, drop = FALSE]; lv <- cs$level[i]
  if (nrow(m) < 4) next
  # hachures from the unwobbled line
  d <- c(0, cumsum(sqrt(diff(m[, 1])^2 + diff(m[, 2])^2)))
  if (max(d) > 2 * HS) {
    s <- seq(HS / 2, max(d), by = HS); px <- approx(d, m[, 1], s)$y; py <- approx(d, m[, 2], s)$y
    g1 <- extract(gx, cbind(px, py))[, 1]; g2 <- extract(gy, cbind(px, py))[, 1]; sl <- atan(sqrt(g1^2 + g2^2)) * 180 / pi
    keep <- !is.na(sl) & sl >= 8 & px >= X0 - 100 & px <= X1 + 100 & py >= Y0 - 100 & py <= Y1 + 100
    if (any(keep)) {
      nx <- -g1[keep] / sqrt(g1[keep]^2 + g2[keep]^2); ny <- -g2[keep] / sqrt(g1[keep]^2 + g2[keep]^2)       # downslope unit vector
      len <- pmin(190, 70 + 4.2 * sl[keep]) * ifelse(seq_along(nx) %% 2 == 0, 1, 0.55)                       # steeper ground: longer strokes, alternate short ones
      jx <- rnorm(length(nx), 0, 8); jy <- rnorm(length(nx), 0, 8)
      HL[[length(HL) + 1]] <- data.table(x = px[keep] + jx, y = py[keep] + jy, xend = px[keep] + jx + nx * len, yend = py[keep] + jy + ny * len)
    }
  }
  w <- wob(m[seq(1, nrow(m), by = 2), , drop = FALSE], amp = 11, step = 90)
  for (pc in clip_xy(w)) CL[[length(CL) + 1]] <- list(m = pc, lv = lv)
}
cont_df <- rbindlist(lapply(seq_along(CL), function(i) { p <- P(CL[[i]]$m[, 1], CL[[i]]$m[, 2]); data.table(x = p[, 1], y = p[, 2], g = i, idx = CL[[i]]$lv %% 100 == 0) }))
hach <- rbindlist(HL); hp1 <- P(hach$x, hach$y); hp2 <- P(hach$xend, hach$yend)
hach <- data.table(x = hp1[, 1], y = hp1[, 2], xend = hp2[, 1], yend = hp2[, 2])
hach <- hach[x >= MX & x <= MX + MW & y >= MY & y <= MY + MH & xend >= MX & xend <= MX + MW & yend >= MY & yend <= MY + MH]
message(sprintf("Contour pieces drawn: %d; hachure strokes: %s", length(CL), format(nrow(hach), big.mark = ",")))

# streams: ways of at least 1.2 km, plus every named river
sj <- jsonlite::fromJSON(f_str, simplifyVector = FALSE)$elements
SL <- list(); SW <- numeric()
for (e in sj) {
  g <- e$geometry; if (is.null(g) || length(g) < 2) next
  m <- cbind(sapply(g, function(p) p$lon), sapply(g, function(p) p$lat))
  mu <- st_coordinates(st_transform(st_sfc(st_linestring(m), crs = 4326), UTM))[, 1:2, drop = FALSE]
  L <- sum(sqrt(diff(mu[, 1])^2 + diff(mu[, 2])^2)); nm <- !is.null(e$tags$name)
  if (L < 1200 && !(nm && L > 600)) next
  for (pc in clip_xy(wob(mu, amp = 16, step = 110))) { SL[[length(SL) + 1]] <- pc; SW <- c(SW, if (identical(e$tags$waterway, "river") || identical(e$tags$waterway, "canal")) 1 else 0) }
}
str_df <- rbindlist(lapply(seq_along(SL), function(i) { p <- P(SL[[i]][, 1], SL[[i]][, 2]); data.table(x = p[, 1], y = p[, 2], g = i, big = SW[i] == 1) }))
message("Stream pieces drawn: ", length(SL))

# water: the DEM's flattened water bodies (Lake Ontario, Hamilton Harbour, the larger ponds)
wp <- as.polygons(crop(ifel(lake, 1, NA), ext(X0 - 600, X1 + 600, Y0 - 600, Y1 + 600)), dissolve = TRUE)
wsf <- st_cast(st_as_sf(wp), "POLYGON", warn = FALSE); wsf$a <- as.numeric(st_area(wsf)) / 1e6
wsf <- wsf[wsf$a >= 0.12, ]
message(sprintf("Water polygons kept: %d (largest %.0f km2)", nrow(wsf), max(wsf$a)))
WL <- list(); WF <- list()
for (i in seq_len(nrow(wsf))) {
  rings <- st_coordinates(wsf[i, ]); for (r in unique(rings[, "L1"])) {
    m <- rings[rings[, "L1"] == r, 1:2, drop = FALSE]
    w <- wob(m, amp = 14, step = 100)
    for (pc in clip_xy(w)) WL[[length(WL) + 1]] <- pc
    WF[[length(WF) + 1]] <- w
  }
}
shore_df <- rbindlist(lapply(seq_along(WL), function(i) { p <- P(WL[[i]][, 1], WL[[i]][, 2]); data.table(x = p[, 1], y = p[, 2], g = i) }))
# ripple marks: short wavy strokes scattered on the water
wsel <- st_union(wsf); rp <- st_coordinates(st_sample(st_crop(wsel, xmin = X0, xmax = X1, ymin = Y0, ymax = Y1), 260, type = "random"))
rp <- rp[rp[, 1] >= X0 + 400 & rp[, 1] <= X1 - 400 & rp[, 2] >= Y0 + 300 & rp[, 2] <= Y1 - 300, , drop = FALSE]
ripples <- rbindlist(lapply(seq_len(nrow(rp)), function(i) { t <- seq(-1, 1, length.out = 9); l <- 420 * runif(1, 0.6, 1.2)
  p <- P(rp[i, 1] + t * l / 2, rp[i, 2] + 55 * sin(t * pi * 1.5)); data.table(x = p[, 1], y = p[, 2], g = i) }))

# ==============================================================================
# 07. GROUND: pencil-wash tint, soft shading and paper grain, as one raster in page coordinates
# ==============================================================================
zt <- aggregate(crop(dems, ext(X0, X1, Y0, Y1)), 2, "mean"); zt <- disagg(zt, 1)
hs <- shade(terrain(crop(dems, ext(X0 - 200, X1 + 200, Y0 - 200, Y1 + 200)), "slope", unit = "radians"), terrain(crop(dems, ext(X0 - 200, X1 + 200, Y0 - 200, Y1 + 200)), "aspect", unit = "radians"), angle = 40, direction = 315)
hs <- resample(hs, zt, "bilinear")
zmat <- as.matrix(zt, wide = TRUE); hmat <- as.matrix(hs, wide = TRUE); lmat <- as.matrix(resample(as.numeric(crop(lake, ext(X0, X1, Y0, Y1))), zt, "near"), wide = TRUE) > 0.5
ramp <- colorRamp(c("#dcd9c4", "#e4e2c6", "#ece3c0", "#f0e6cc", "#eadcba"), space = "Lab")
tint <- ramp(pmin(1, pmax(0, (zmat - 80) / 220))) / 255
hh <- (hmat - 0.5) * 0.35
rgbm <- array(0, c(nrow(zmat), ncol(zmat), 3))
for (b in 1:3) rgbm[, , b] <- pmin(1, pmax(0, matrix(tint[, b], nrow(zmat)) + hh * 0.9))
for (b in 1:3) rgbm[, , b] <- ifelse(is.na(lmat), FALSE, lmat) * c(0.80, 0.88, 0.93)[b] + (1 - ifelse(is.na(lmat), FALSE, lmat)) * ifelse(is.na(rgbm[, , b]), 0.93, rgbm[, , b])
ground <- as.raster(rgbm)
# paper grain over the whole page: low-frequency blotches plus fine speckle
gw <- 640; gh <- 800
sm2 <- function(m, k) { f <- rep(1 / k, k); t(apply(t(apply(m, 1, function(v) as.numeric(stats::filter(v, f, circular = TRUE)))), 1, function(v) as.numeric(stats::filter(v, f, circular = TRUE)))) }
lo <- sm2(matrix(rnorm((gw %/% 4) * (gh %/% 4)), gh %/% 4), 5)
lo <- (lo - mean(lo)) / sd(lo)
lo_big <- lo[pmin(nrow(lo), ceiling(seq_len(gh) / 4)), pmin(ncol(lo), ceiling(seq_len(gw) / 4))]
fine <- matrix(rnorm(gw * gh), gh)
g <- 1 + 0.005 * lo_big + 0.013 * fine
col <- col2rgb(PAPERC) / 255
grain <- array(0, c(gh, gw, 3)); for (b in 1:3) grain[, , b] <- pmin(1, pmax(0, col[b] * g))
grain_r <- as.raster(grain)

# ==============================================================================
# 08. WATERFALL SYMBOLS AND LABELS
# ==============================================================================
FALL[, `:=`(gxv = extract(gx, cbind(X, Y))[, 1], gyv = extract(gy, cbind(X, Y))[, 1])]
FALL[, nrm := sqrt(gxv^2 + gyv^2)]
FALL[nrm < 1e-6 | is.na(nrm), `:=`(gxv = 0, gyv = 1, nrm = 1)]
FALL[, `:=`(dx = -gxv / nrm, dy = -gyv / nrm)]             # downslope direction at the fall
sym <- rbindlist(lapply(seq_len(nrow(FALL)), function(i) {
  f <- FALL[i]; px <- f$X; py <- f$Y; dx <- f$dx; dy <- f$dy; ox <- -dy; oy <- dx   # (ox, oy) runs along the brink
  brink <- data.table(x = px - ox * 100, y = py - oy * 100, xend = px + ox * 100, yend = py + oy * 100)
  falls <- rbindlist(lapply(c(-70, 0, 70), function(o) data.table(x = px + ox * o, y = py + oy * o, xend = px + ox * o + dx * 230, yend = py + oy * o + dy * 230)))
  cbind(rbind(brink, falls), id = i)
}))
s1 <- P(sym$x, sym$y); s2 <- P(sym$xend, sym$yend); sym <- data.table(x = s1[, 1], y = s1[, 2], xend = s2[, 1], yend = s2[, 2], id = sym$id)
fp <- P(FALL$X, FALL$Y); FALL[, `:=`(px = fp[, 1], py = fp[, 2])]
LABF <- FALL[!is.na(name) & !is.na(height) & height >= 15]
message("Labelled falls (OSM height of 15 m or more): ", paste(sprintf("%s %.0f m", LABF$name, LABF$height), collapse = "; "))
plp <- P(plc$X, plc$Y); plc[, `:=`(px = plp[, 1], py = plp[, 2])]

LABS <- rbind(LABF[, .(px, py, lab = sprintf("%s\n%.0f m", name, height), col = "#0e4a80", face = "plain")],
              plc[, .(px, py, lab = name, col = INKC, face = "bold")])
llp <- function(lon, lat) { u <- st_coordinates(st_transform(st_sfc(st_point(c(lon, lat)), crs = 4326), UTM)); P(u[1], u[2])[1, ] }
lk <- llp(-79.742, 43.318); hh_ <- llp(-79.838, 43.288)
fc <- as.data.table(xyFromCell(face_w, which(values(face_w)[, 1] == 1)))
tgt_u <- st_coordinates(st_transform(st_sfc(st_point(c(-79.862, 43.2375)), crs = 4326), UTM))
fc[, d := sqrt((x - tgt_u[1])^2 + (y - tgt_u[2])^2)]
esc_tgt <- P(fc[which.min(d), x], fc[which.min(d), y])[1, ]; esc_txt <- esc_tgt + c(-0.95, -0.7)
# ==============================================================================
# 09. CROSS-SECTION through the escarpment: a straight north-south line, 10 x vertical exaggeration
# ==============================================================================
SEC_LON <- -79.905
sec_ll <- cbind(rep(SEC_LON, 2), c(43.335, 43.150))
sec_u <- st_coordinates(st_transform(st_sfc(st_linestring(sec_ll), crs = 4326), UTM))[, 1:2]
n_s <- 400; sx <- seq(sec_u[1, 1], sec_u[2, 1], length.out = n_s); sy <- seq(sec_u[1, 2], sec_u[2, 2], length.out = n_s)
sd <- c(0, cumsum(sqrt(diff(sx)^2 + diff(sy)^2))); sz <- extract(dems, cbind(sx, sy))[, 1]
SEC_L <- max(sd); VE <- 15
message(sprintf("Section: %.1f km at %.3f W, elevation %.0f-%.0f m", SEC_L / 1000, -SEC_LON, min(sz), max(sz)))
# brow: the point of steepest ground along the profile; foot and top: where the slope falls below 3 degrees either side of the steep run
sl_p <- atan(abs(diff(sz) / diff(sd))) * 180 / pi
steep <- which(sl_p >= 6); runs <- split(steep, cumsum(c(1, diff(steep) > 3)))
big <- runs[[which.max(sapply(runs, length))]]
i_foot <- min(big); i_top <- max(big) + 1
message(sprintf("Escarpment on the section: foot at %.0f m (%.1f km from the north end), top at %.0f m (%.1f km); rise %.0f m over %.0f m of ground (mean %.1f deg, steepest %.0f deg)",
                sz[i_foot], sd[i_foot] / 1000, sz[i_top], sd[i_top] / 1000, sz[i_top] - sz[i_foot], sd[i_top] - sd[i_foot], atan((sz[i_top] - sz[i_foot]) / (sd[i_top] - sd[i_foot])) * 180 / pi, max(sl_p)))
SX0 <- 0.75; SW <- 6.5; SBASE <- 2.45              # section: left edge, width, datum line height (page inches)
secx <- SX0 + sd / SEC_L * SW; z0 <- 60
secy <- SBASE + (sz - z0) * VE * (SW / SEC_L)
sec_line <- as.data.table(wob(cbind(secx * 1000, secy * 1000), amp = 1.1, step = 20) / 1000)    # wobble in milli-inches
setnames(sec_line, c("x", "y"))
hatch_x <- seq(SX0, SX0 + SW, by = 0.075); hatch_y <- approx(secx, secy, hatch_x)$y
hatch <- data.table(x = hatch_x + rnorm(length(hatch_x), 0, 0.006), xend = hatch_x + rnorm(length(hatch_x), 0.03, 0.006), y = hatch_y - 0.015, yend = pmax(SBASE - 0.05, hatch_y - runif(length(hatch_x), 0.12, 0.3)))
secfalls <- FALL[, .(name, X, Y)]; secfalls[, `:=`(t = ((X - sx[1]) * (sx[n_s] - sx[1]) + (Y - sy[1]) * (sy[n_s] - sy[1])) / SEC_L^2 * SEC_L, off = abs((X - sx[1]) * (sy[n_s] - sy[1]) - (Y - sy[1]) * (sx[n_s] - sx[1])) / SEC_L)]
secfalls <- secfalls[off <= 900 & t >= 0 & t <= SEC_L]
message("Waterfalls within 900 m of the section line: ", paste(sprintf("%s (%.0f m)", ifelse(is.na(secfalls$name), "unnamed", secfalls$name), secfalls$off), collapse = "; "))
# where the section sits on the map
sec_p <- P(sec_u[, 1], sec_u[, 2])

# ==============================================================================
# 10. PAGE
# ==============================================================================
frame_pts <- function(x0, y0, x1, y1, amp = 0.012) { n <- 40
  p <- rbind(cbind(seq(x0, x1, length.out = n), y0), cbind(x1, seq(y0, y1, length.out = n)), cbind(seq(x1, x0, length.out = n), y1), cbind(x0, seq(y1, y0, length.out = n)))
  p + cbind(as.numeric(stats::filter(rnorm(nrow(p) + 4), rep(1 / 5, 5), sides = 2))[3:(nrow(p) + 2)], as.numeric(stats::filter(rnorm(nrow(p) + 4), rep(1 / 5, 5), sides = 2))[3:(nrow(p) + 2)]) * amp * 3 }
fr1 <- as.data.table(frame_pts(MX, MY, MX + MW, MY + MH)); fr2 <- as.data.table(frame_pts(MX - 0.03, MY - 0.03, MX + MW + 0.03, MY + MH + 0.03)); setnames(fr1, c("x", "y")); setnames(fr2, c("x", "y"))
# scale bar: 5 km, drawn as a ruler
sb_x0 <- MX + 0.28; sb_y <- MY + 0.3; sb_len <- 5000 * S
sb <- data.table(x = sb_x0 + c(0, 1, 2, 3, 4, 5) * 1000 * S, y = sb_y, xend = sb_x0 + c(0, 1, 2, 3, 4, 5) * 1000 * S, yend = sb_y + c(0.08, 0.05, 0.05, 0.05, 0.05, 0.08))
# north arrow
na_x <- MX + MW - 0.35; na_y <- MY + 0.25
# in-map section line

notes <- c(
  sprintf("%d of %d waterfalls that OpenStreetMap maps in this window stand within %d m of the escarpment face,", n_near, nrow(FALL), NEAR),
  sprintf("ground that is only %.0f%% of the land. Random placement of %d points reaches %.0f%% at most.", 100 * area_near, nrow(FALL), 100 * quantile(perm, 0.999)),
  sprintf("On the %.1f km section the face alone climbs %.0f m (%.0f to %.0f m) in %.1f km of ground; the plain below runs %.0f-%.0f m, the plateau above %.0f-%.0f m.", SEC_L / 1000, sz[i_top] - sz[i_foot], sz[i_foot], sz[i_top], (sd[i_top] - sd[i_foot]) / 1000, min(sz), sz[i_foot], sz[i_top], max(sz)))
foot <- paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\nData: Copernicus DEM GLO-30 (ESA / Airbus), 30 m; OpenStreetMap contributors (ODbL): waterfalls, streams, place names, Overpass mirror, retrieved ", format(Sys.Date()), "\nMap and analysis: ", AUTHOR)
fine_print <- paste(strwrap(paste0(
  "Contours every ", CI, " m (heavier every 100 m) come from the DEM smoothed over 150 m; hachure strokes run down the steepest slope on ground of 8 degrees or more. Every line is wobbled by a random walk of 10-20 m to look hand-drawn, so positions are good to about 30 m at best. ",
  "Escarpment face = slope of ", FACE_SLOPE, " degrees or more where relief within ", FACE_R, " m is ", FACE_RELIEF, " m or more (my thresholds); it includes the steep sides of ravines and some quarry walls and railway cuttings. ",
  "OpenStreetMap lists ", nrow(FALL), " waterfalls here, some of them cascades of a metre or two and some drawn from volunteer-entered heights; the list is not a survey, and the 'clustering' compares those points with the face, not with every real fall. ",
  "Water is the DEM's flattened level (73.5 m). Streams of 1.2 km or more only. The section is drawn at ", VE, " times vertical exaggeration along ", sprintf("%.3f", -SEC_LON), "°W. UTM zone 17N."), 175), collapse = "\n")

p <- ggplot() +
  annotation_raster(grain_r, 0, PW, 0, PH, interpolate = TRUE) +
  annotation_raster(ground, MX, MX + MW, MY, MY + MH, interpolate = TRUE) +
  geom_path(data = cont_df[idx == FALSE], aes(x, y, group = g), colour = alpha(SEPIA, 0.55), linewidth = 0.16, lineend = "round") +
  geom_path(data = cont_df[idx == TRUE], aes(x, y, group = g), colour = alpha(SEPIA, 0.85), linewidth = 0.3, lineend = "round") +
  geom_segment(data = hach, aes(x, y, xend = xend, yend = yend), colour = alpha(INKC, 0.8), linewidth = 0.17, lineend = "round") +
  geom_path(data = str_df[big == FALSE], aes(x, y, group = g), colour = alpha(BLUE, 0.85), linewidth = 0.3, lineend = "round") +
  geom_path(data = str_df[big == TRUE], aes(x, y, group = g), colour = alpha(BLUE, 0.9), linewidth = 0.55, lineend = "round") +
  geom_path(data = ripples, aes(x, y, group = g), colour = alpha(BLUE, 0.55), linewidth = 0.2, lineend = "round") +
  geom_path(data = shore_df, aes(x, y, group = g), colour = alpha(INKC, 0.9), linewidth = 0.45, lineend = "round") +
  geom_segment(data = sym, aes(x, y, xend = xend, yend = yend, group = id), colour = "#0e4a80", linewidth = 0.3, lineend = "round") +
  geom_point(data = FALL, aes(px, py), shape = 21, fill = alpha("white", 0.0), colour = alpha("#0e4a80", 0), size = 0.1) +
  # section line on the map
  geom_path(data = data.table(x = sec_p[, 1], y = sec_p[, 2]), aes(x, y), colour = "#b5362f", linewidth = 0.45, linetype = "22") +
  annotate("text", x = sec_p[1, 1] + 0.1, y = sec_p[1, 2] - 0.12, label = "N", colour = "#b5362f", family = HAND, size = 3.6) +
  annotate("text", x = sec_p[2, 1] + 0.1, y = sec_p[2, 2] + 0.12, label = "S", colour = "#b5362f", family = HAND, size = 3.6) +
  # frame, scale, north arrow
  geom_path(data = fr1, aes(x, y), colour = INKC, linewidth = 0.55) + geom_path(data = fr2, aes(x, y), colour = alpha(INKC, 0.55), linewidth = 0.25) +
  geom_segment(data = sb, aes(x, y, xend = xend, yend = yend), colour = INKC, linewidth = 0.45) +
  annotate("segment", x = sb_x0, xend = sb_x0 + sb_len, y = sb_y, yend = sb_y, colour = INKC, linewidth = 0.55) +
  annotate("text", x = sb_x0 + sb_len / 2, y = sb_y - 0.1, label = "5 km", family = HAND, size = 3.1, colour = INKC) +
  annotate("segment", x = na_x, xend = na_x, y = na_y, yend = na_y + 0.38, colour = INKC, linewidth = 0.6, arrow = arrow(length = unit(0.07, "in"), type = "closed")) +
  annotate("text", x = na_x, y = na_y + 0.5, label = "N", family = HAND, fontface = "bold", size = 4, colour = INKC) +
  # lettering on the map
  ggrepel::geom_text_repel(data = LABS, aes(px, py, label = lab, colour = col, fontface = face), family = HAND, size = 2.8, lineheight = 0.9,
                           segment.size = 0.2, segment.colour = alpha(INKC, 0.6), min.segment.length = 0.05, box.padding = 0.3, point.padding = 0.2, seed = 30, max.overlaps = Inf,
                           bg.colour = alpha(PAPERC, 0.8), bg.r = 0.09, force = 2.5, xlim = c(MX + 0.1, MX + MW - 0.1), ylim = c(MY + 0.1, MY + MH - 0.1)) +
  scale_colour_identity() +
  annotate("text", x = lk[1], y = lk[2], label = "Lake Ontario", family = HAND, size = 4.4, colour = BLUE, fontface = "italic", angle = 78) +
  annotate("text", x = hh_[1], y = hh_[2], label = "Hamilton Harbour", family = HAND, size = 3.6, colour = BLUE, fontface = "italic", angle = 20) +
  annotate("segment", x = esc_txt[1], xend = esc_tgt[1], y = esc_txt[2] + 0.07, yend = esc_tgt[2] - 0.03, colour = INKC, linewidth = 0.4, arrow = arrow(length = unit(0.06, "in"), type = "closed")) +
  annotate("text", x = esc_txt[1], y = esc_txt[2], label = "the escarpment face", family = HAND, fontface = "bold", size = 3.4, colour = INKC) +
  # title block
  annotate("text", x = 0.5, y = 9.68, label = "Hamilton: the escarpment drawn by hand", family = HAND, fontface = "bold", size = 8.6, colour = INKC, hjust = 0) +
  annotate("text", x = 0.5, y = 9.38, label = "how the Niagara Escarpment splits the city into an upper plateau and a lower plain, and where the waterfalls gather", family = HAND, size = 3.5, colour = alpha(INKC, 0.85), hjust = 0) +
  # section
  geom_segment(aes(x = SX0, xend = SX0 + SW, y = SBASE, yend = SBASE), colour = alpha(INKC, 0.7), linewidth = 0.3) +
  geom_segment(data = hatch, aes(x, y, xend = xend, yend = yend), colour = alpha(SEPIA, 0.55), linewidth = 0.15, lineend = "round") +
  geom_path(data = sec_line, aes(x, y), colour = INKC, linewidth = 0.55, lineend = "round") +
  annotate("text", x = SX0, y = 3.98, label = "Cross-section along the red dashed line, north to south, vertical exaggeration × 15", family = HAND, size = 3.5, colour = INKC, hjust = 0) +
  annotate("text", x = SX0 - 0.03, y = SBASE - 0.14, label = "datum 60 m", family = HAND, size = 2.7, colour = alpha(INKC, 0.8), hjust = 0) +
  annotate("text", x = SX0, y = secy[1] + 0.3, label = "N", family = HAND, size = 3.3, colour = "#b5362f", fontface = "bold") +
  annotate("text", x = SX0 + SW, y = secy[n_s] + 0.3, label = "S", family = HAND, size = 3.3, colour = "#b5362f", fontface = "bold") +
  annotate("text", x = secx[round(i_foot * 0.5)], y = SBASE + 0.8, label = sprintf("Hamilton Harbour and the lower plain\n%.0f-%.0f m", min(sz[1:i_foot][sz[1:i_foot] > 74.5], na.rm = TRUE), sz[i_foot]), family = HAND, size = 2.9, colour = INKC, lineheight = 0.9) +
  annotate("text", x = secx[i_foot] + 0.1, y = secy[i_top] + 0.38, label = sprintf("the face: +%.0f m in %.1f km", sz[i_top] - sz[i_foot], (sd[i_top] - sd[i_foot]) / 1000), family = HAND, size = 2.9, colour = INKC, hjust = 1) +
  annotate("text", x = (secx[i_top] + SX0 + SW) / 2, y = secy[i_top] + 0.4, label = sprintf("the upper plateau (\"the Mountain\")\n%.0f-%.0f m", quantile(sz[i_top:n_s], 0.05), max(sz[i_top:n_s])), family = HAND, size = 2.9, colour = INKC, lineheight = 0.9) +
  # notes
  annotate("text", x = 0.5, y = 2.0, label = paste(strwrap(paste(notes, collapse = " "), 104), collapse = "\n"), family = HAND, size = 3.15, colour = INKC, hjust = 1 - 1, vjust = 1, lineheight = 1.15) +
  annotate("text", x = 0.5, y = 1.27, label = fine_print, family = FONT, size = 1.9, colour = alpha(INKC, 0.7), hjust = 0, vjust = 1, lineheight = 1.2) +
  annotate("text", x = 0.5, y = 0.33, label = foot, family = FONT, size = 2.0, colour = alpha(INKC, 0.8), hjust = 0, vjust = 0.5, lineheight = 1.25) +
  coord_fixed(xlim = c(0, PW), ylim = c(0, PH), expand = FALSE) + theme_void() + theme(plot.margin = margin(0, 0, 0, 0))
# waterfall glyphs in the section
if (nrow(secfalls)) {
  zf <- approx(sd, sz, secfalls$t)$y; fx <- SX0 + secfalls$t / SEC_L * SW; fy <- SBASE + (zf - z0) * VE * (SW / SEC_L)
  gl <- rbindlist(lapply(seq_along(fx), function(i) data.table(x = fx[i] + c(-0.04, -0.015, 0.015, 0.04), xend = fx[i] + c(-0.04, -0.015, 0.015, 0.04), y = fy[i] + 0.02, yend = fy[i] + 0.1)))
  p <- p + geom_segment(data = gl, aes(x, y, xend = xend, yend = yend), colour = "#0e4a80", linewidth = 0.35, lineend = "round")
}
if (interactive()) print(p)
save_map(p, DAY, "pen_paper", width = PW, height = PH, bg = PAPERC)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p + coord_fixed(xlim = c(0.35, 7.65), ylim = c(2.12, 9.3), expand = FALSE), DAY, THEME, bg = PAPERC, fg = INKC, trim = FALSE, title_font = HAND, work = 7.3, wdpi = 300)

# ==============================================================================
# 11. METADATA
# ==============================================================================
write_metadata(
  day = DAY, theme = THEME, title = "Hamilton: the escarpment drawn by hand",
  area = "Hamilton, Ontario, 80.1-79.7 W, 43.15-43.35 N (about 32 x 22 km)",
  question = "How does the Niagara Escarpment divide Hamilton into an upper plateau and a lower plain, and where do its waterfalls cluster?",
  main_data = "Copernicus DEM GLO-30 (ESA / Airbus), two 1 degree tiles streamed with GDAL, bilinear to 30 m in UTM 17N",
  secondary = "OpenStreetMap (ODbL): waterfalls (waterway=waterfall), streams, rivers, canals, place names, via an Overpass mirror",
  period = "DEM: Copernicus GLO-30 product; OSM: retrieved on the analysis date", crs = "UTM zone 17N (EPSG:32617)", resolution = "30 m DEM; contours every 20 m from a 150 m smoothing",
  packages = "terra, sf, data.table, jsonlite, ggplot2, ggrepel, ragg", size = "8 x 10 in @ 300 dpi",
  limitations = paste0("All linework is deliberately wobbled (10-20 m), so it is a sketch, not a survey; the escarpment face is defined by my thresholds (slope >= ", FACE_SLOPE, " deg, relief >= ", FACE_RELIEF, " m within ", FACE_R, " m) and includes ravine sides and some man-made cuts; OSM waterfalls are volunteer-mapped, include small cascades, and the heights are volunteer-entered; the DEM is a surface model (trees, buildings) at 30 m and flattens water to 73.5 m; the section is one straight line and is exaggerated 10 times; no geology is drawn, so the plateau and plain are defined by elevation only"))
