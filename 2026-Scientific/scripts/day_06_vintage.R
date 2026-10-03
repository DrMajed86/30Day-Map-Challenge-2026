# ==============================================================================
# Day 06: Vintage
# The Red Sea drawn as a nineteenth-century oceanographic chart: soundings in
# fathoms, hachured shelf edges, water-lining, rhumb lines, a section across the
# sea. The look is period; the numbers are modern and exact.
# Scientific question: how does the Red Sea's bathymetry record the opening of a
# young ocean, with a deep axial trough flanked by shelves?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_06_vintage.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("httr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 6
THEME <- "Vintage"

WIN <- c(xmin = 31.8, xmax = 45.2, ymin = 11.4, ymax = 30.4)       # chart window (lon/lat)
FM  <- 1.8288                                                       # metres per fathom
CRS_MERC <- "EPSG:3395"       # World Mercator: the projection of period sea charts (constant-bearing lines are straight)

# Where the Red Sea proper starts: north of the Bab-el-Mandeb strait (the Gulf of Aden lies south of it)
RED_SEA_S <- 12.9

# NOAA ETOPO 2022, 30 arc-second bedrock, via the NCEI OPeNDAP service
ETOPO_BASE <- "https://www.ngdc.noaa.gov/thredds/dodsC/global/ETOPO2022/30s/30s_bed_elev_netcdf/ETOPO_2022_v1_30s_N90W180_bed.nc"
CELL <- 1 / 120               # 30 arc-seconds in degrees; pixel centres at -89.99583 + i/120 (lat) and -179.99583 + j/120 (lon)

# Ink and paper
INK   <- "#3a2a1c"; PAPER <- "#ecdfbd"; WASH <- "#6f8a96"
SERIF <- FONT_SERIF

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
f_bathy <- raw_path("polar_ocean", "etopo2022_30s_red_sea.tif")
dir.create(dirname(f_bathy), recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# The grid is requested through OPeNDAP as an ASCII subset (index ranges for the window).
# ==============================================================================
if (!file.exists(f_bathy)) {
  lat0 <- -90 + CELL / 2; lon0 <- -180 + CELL / 2
  i0 <- round((WIN["ymin"] - lat0) / CELL); i1 <- round((WIN["ymax"] - lat0) / CELL)
  j0 <- round((WIN["xmin"] - lon0) / CELL); j1 <- round((WIN["xmax"] - lon0) / CELL)
  url <- sprintf("%s.ascii?z.z[%d:1:%d][%d:1:%d]", ETOPO_BASE, i0, i1, j0, j1)
  message("Requesting ", (i1 - i0 + 1), " x ", (j1 - j0 + 1), " cells from NOAA NCEI ...")
  tmp <- tempfile(fileext = ".txt")
  r <- httr::GET(url, httr::write_disk(tmp, overwrite = TRUE), httr::timeout(600)); httr::stop_for_status(r)
  txt <- readLines(tmp); unlink(tmp)
  rows <- txt[grepl("^\\[[0-9]+\\],", txt)]
  m <- do.call(rbind, lapply(strsplit(sub("^\\[[0-9]+\\], ", "", rows), ", "), as.numeric))
  stopifnot(nrow(m) == i1 - i0 + 1, ncol(m) == j1 - j0 + 1)
  m <- m[nrow(m):1, ]                                       # array row 0 is the southern edge; rasters start at the north
  r <- rast(m, crs = "EPSG:4326",
            extent = ext(lon0 + (j0 - 0.5) * CELL, lon0 + (j1 + 0.5) * CELL, lat0 + (i0 - 0.5) * CELL, lat0 + (i1 + 0.5) * CELL))
  names(r) <- "z_m"
  writeRaster(r, f_bathy, overwrite = TRUE)
  log_data(f_bathy, paste0("NOAA NCEI ETOPO 2022 30 arc-second bedrock, OPeNDAP: ", ETOPO_BASE), DAY, "DOI 10.25921/fd45-gt74; window subset")
}
z <- rast(f_bathy)
message(sprintf("Grid %d x %d; %.0f to %.0f m", ncol(z), nrow(z), global(z, "min", na.rm = TRUE)[1, 1], global(z, "max", na.rm = TRUE)[1, 1]))

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
sea <- z < 0
depth_fm <- ifel(sea, -z / FM, NA)            # fathoms below sea level, sea cells only
names(depth_fm) <- "fm"

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
# Map plane: World Mercator in metres (regular grid for the wash)
dm <- project(z, CRS_MERC, res = 1500, method = "bilinear")
dm_fm <- ifel(dm < 0, -dm / FM, NA)

mer <- function(lon, lat) { n <- max(length(lon), length(lat)); lon <- rep_len(unname(lon), n); lat <- rep_len(unname(lat), n)
  p <- st_as_sf(data.frame(lon = lon, lat = lat), coords = c("lon", "lat"), crs = 4326) |> st_transform(CRS_MERC); st_coordinates(p) }
bb  <- rbind(mer(WIN["xmin"], WIN["ymin"]), mer(WIN["xmax"], WIN["ymax"]))
XLIM <- c(bb[1, 1], bb[2, 1]); YLIM <- c(bb[1, 2], bb[2, 2])

# Isobaths (fathoms), drawn from the 30 arc-second grid, lightly smoothed so the lines read as hand-drawn
zs <- focal(z, w = 3, fun = "mean", na.rm = TRUE)
FM_LEVELS <- c(10, 50, 100, 200, 500, 1000, 1500)
iso <- as.contour(zs, levels = -FM_LEVELS * FM) |> st_as_sf() |> st_set_crs(4326)
iso$fm <- -iso$level / FM
iso <- st_transform(iso, CRS_MERC)
coast <- as.contour(zs, levels = 0) |> st_as_sf() |> st_set_crs(4326) |> st_transform(CRS_MERC)

# Water-lining: faint lines in the water parallel to the coast, at 4, 8, 12 and 16 km from land
dland <- distance(ifel(sea, NA, 1))                       # metres to the nearest land cell, over the sea
wl <- as.contour(dland, levels = c(4000, 8000, 12000, 16000)) |> st_as_sf() |> st_set_crs(4326) |> st_transform(CRS_MERC)
wl$step <- match(wl$level, c(4000, 8000, 12000, 16000))

# Hachures: short ticks on the 100, 500 and 1000 fathom lines pointing downslope (toward deeper water)
ticks_along <- function(sf_lines, spacing, len) {
  out <- list()
  geoms <- st_cast(st_geometry(sf_lines), "LINESTRING")
  for (g in geoms) {
    xy <- st_coordinates(g)[, 1:2, drop = FALSE]
    if (nrow(xy) < 3) next
    seg <- sqrt(rowSums((xy[-1, , drop = FALSE] - xy[-nrow(xy), , drop = FALSE])^2))
    cum <- c(0, cumsum(seg)); total <- tail(cum, 1)
    if (total < spacing) next
    s <- seq(spacing / 2, total, by = spacing)
    k <- pmin(findInterval(s, cum), length(seg))
    f <- (s - cum[k]) / seg[k]
    px <- xy[k, 1] + f * (xy[k + 1, 1] - xy[k, 1]); py <- xy[k, 2] + f * (xy[k + 1, 2] - xy[k, 2])
    tx <- (xy[k + 1, 1] - xy[k, 1]) / seg[k]; ty <- (xy[k + 1, 2] - xy[k, 2]) / seg[k]
    out[[length(out) + 1]] <- cbind(px, py, nx = -ty, ny = tx)           # unit normal
  }
  m <- do.call(rbind, out); if (is.null(m)) return(NULL)
  # choose the normal that points to deeper water: compare depth a little to either side
  to_ll <- function(x, y) st_coordinates(st_transform(st_as_sf(data.frame(x = x, y = y), coords = c("x", "y"), crs = CRS_MERC), 4326))
  a <- terra::extract(z, to_ll(m[, 1] + m[, 3] * 3000, m[, 2] + m[, 4] * 3000))[, 1]
  b <- terra::extract(z, to_ll(m[, 1] - m[, 3] * 3000, m[, 2] - m[, 4] * 3000))[, 1]
  sgn <- ifelse(is.na(a) | is.na(b), 0, ifelse(a < b, 1, -1))            # a deeper (more negative) -> +normal
  keep <- sgn != 0
  data.frame(x = m[keep, 1], y = m[keep, 2], xend = m[keep, 1] + sgn[keep] * m[keep, 3] * len, yend = m[keep, 2] + sgn[keep] * m[keep, 4] * len)
}
hach <- do.call(rbind, lapply(c(100, 500, 1000), function(l) {
  t <- ticks_along(iso[iso$fm == l, ], spacing = 6500, len = 3800); if (!is.null(t)) t$fm <- l; t }))

# Soundings: a jittered grid of depths in fathoms over the sea, denser near the coast
set.seed(6)
make_grid <- function(step) {
  g <- expand.grid(x = seq(XLIM[1] + step / 2, XLIM[2], by = step), y = seq(YLIM[1] + step / 2, YLIM[2], by = step))
  g$x <- g$x + runif(nrow(g), -step * 0.3, step * 0.3); g$y <- g$y + runif(nrow(g), -step * 0.3, step * 0.3); g
}
g <- rbind(transform(make_grid(27000), tier = "main"))
v <- terra::extract(dm_fm, cbind(g$x, g$y))[, 1]
dl <- terra::extract(project(dland, CRS_MERC, res = 1500), cbind(g$x, g$y))[, 1]
g$fm <- v; g$dland <- dl
g <- g[!is.na(g$fm) & g$dland > 3500, ]
near <- make_grid(12000); near$fm <- terra::extract(dm_fm, cbind(near$x, near$y))[, 1]
near$dland <- terra::extract(project(dland, CRS_MERC, res = 1500), cbind(near$x, near$y))[, 1]
near <- near[!is.na(near$fm) & near$dland > 3500 & near$dland < 12000 & near$fm < 30, ]
snd <- rbind(g[, c("x", "y", "fm")], near[, c("x", "y", "fm")])
snd$lab <- ifelse(snd$fm < 10, sprintf("%.0f", snd$fm), sprintf("%.0f", snd$fm))
message(nrow(snd), " soundings")

# ==============================================================================
# 07. ANALYSIS
# ==============================================================================
# Red Sea proper: sea cells north of the strait. Cell areas on the sphere (cos latitude).
fm_ll <- depth_fm
lat_r <- init(fm_ll, "y")
area_km2 <- cellSize(fm_ll, unit = "km")
rs  <- !is.na(fm_ll) & lat_r >= RED_SEA_S
a_all <- global(area_km2 * rs, "sum", na.rm = TRUE)[1, 1]
share <- function(lo, hi) 100 * global(area_km2 * (rs & fm_ll >= lo & fm_ll < hi), "sum", na.rm = TRUE)[1, 1] / a_all
sh_shelf <- share(0, 100); sh_deep500 <- share(500, 1e9); sh_deep <- share(100, 1e9)
fmv <- values(fm_ll)[, 1]; rsv <- values(rs)[, 1]
imax <- which.max(ifelse(rsv, fmv, NA))
max_fm <- fmv[imax]; xy_max <- xyFromCell(fm_ll, imax)
message(sprintf("Red Sea area %.0f km2; shallower than 100 fm: %.0f%%; deeper than 500 fm: %.0f%%; deepest %.0f fm (%.0f m) at %.2fN %.2fE",
                a_all, sh_shelf, sh_deep500, max_fm, max_fm * FM, xy_max[2], xy_max[1]))

# Axial profile: deepest cell in every row (latitude), Gulf of Suez to the strait
prof <- do.call(rbind, lapply(seq_len(nrow(fm_ll)), function(i) {
  row <- values(fm_ll, row = i, nrows = 1)[, 1]
  lat <- yFromRow(fm_ll, i)
  if (lat < RED_SEA_S - 1.2 || all(is.na(row))) return(NULL)
  j <- which.max(row); data.frame(lat = lat, lon = xFromCol(fm_ll, j), fm = row[j])
}))
prof <- prof[prof$lat >= RED_SEA_S - 1.2, ]
# The sill: shallowest point of the axial profile between 12.3N and 14.5N (the Hanish sill / strait)
sill_rows <- prof[prof$lat > 12.3 & prof$lat < 14.5, ]
sill <- sill_rows[which.min(sill_rows$fm), ]
message(sprintf("Strait sill: %.0f fm (%.0f m) at %.2fN; axial trough max %.0f fm", sill$fm, sill$fm * FM, sill$lat, max(prof$fm)))

# Section across the sea along 20N
SEC_LAT <- 20
secx <- seq(35.6, 41.4, by = 0.01)               # the sea and both coastlines at 20N
secz <- terra::extract(z, cbind(secx, SEC_LAT))[, 1]
sec  <- data.frame(lon = secx, fm = -secz / FM)            # positive = below sea level, negative = above
# widths of the shelves (shallower than 100 fm) either side of the trough along the section
wet <- sec$fm > 0
trough_i <- which.max(sec$fm); trough_lon <- sec$lon[trough_i]
km_per_deg <- 111.32 * cos(SEC_LAT * pi / 180)
shelf_w <- function(side) {
  idx <- if (side == "w") which(sec$lon < trough_lon) else which(sec$lon > trough_lon)
  d <- sec[idx, ]; d <- d[wet[idx] & d$fm < 100, ]; nrow(d) * 0.01 * km_per_deg
}
w_afr <- shelf_w("w"); w_arab <- shelf_w("e")
message(sprintf("At %dN: trough %.0f fm at %.2fE; shelf (<100 fm) width African side %.0f km, Arabian side %.0f km", SEC_LAT, max(sec$fm), trough_lon, w_afr, w_arab))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
to_df <- function(sf_lines) {
  g <- st_cast(st_geometry(sf_lines), "LINESTRING")
  do.call(rbind, lapply(seq_along(g), function(i) { m <- st_coordinates(g[[i]])[, 1:2, drop = FALSE]
    data.frame(x = m[, 1], y = m[, 2], id = i, lvl = sf_lines[[ifelse(is.null(sf_lines$fm), 1, "fm")]][ifelse(length(g) == nrow(sf_lines), i, 1)]) }))
}
iso_df <- do.call(rbind, lapply(unique(iso$fm), function(l) {
  d <- st_cast(st_geometry(iso[iso$fm == l, ]), "LINESTRING")
  do.call(rbind, lapply(seq_along(d), function(i) { m <- st_coordinates(d[[i]])[, 1:2, drop = FALSE]
    data.frame(x = m[, 1], y = m[, 2], g = paste(l, i), fm = l) })) }))
coast_df <- do.call(rbind, lapply(seq_along(st_cast(st_geometry(coast), "LINESTRING")), function(i) {
  m <- st_coordinates(st_cast(st_geometry(coast), "LINESTRING")[[i]])[, 1:2, drop = FALSE]; data.frame(x = m[, 1], y = m[, 2], g = i) }))
wl_df <- do.call(rbind, lapply(seq_len(nrow(wl)), function(k) {
  d <- st_cast(st_geometry(wl[k, ]), "LINESTRING")
  do.call(rbind, lapply(seq_along(d), function(i) { m <- st_coordinates(d[[i]])[, 1:2, drop = FALSE]
    data.frame(x = m[, 1], y = m[, 2], g = paste(k, i), step = wl$step[k]) })) }))

wash_df <- as.data.frame(dm_fm, xy = TRUE, na.rm = TRUE); names(wash_df)[3] <- "fm"
wash_df$a <- pmin(0.06 + 0.5 * pmin(wash_df$fm, 1500) / 1500, 0.56)

# --- Border: alternating bars every 0.5 degree, with a thin outer rule ---
bar_w <- 0.14 * 111320                                             # strip width in metres
lon_ticks <- seq(ceiling(WIN["xmin"] * 2) / 2, floor(WIN["xmax"] * 2) / 2, by = 0.5)
lat_ticks <- seq(ceiling(WIN["ymin"] * 2) / 2, floor(WIN["ymax"] * 2) / 2, by = 0.5)
x_t <- mer(lon_ticks, WIN["ymin"])[, 1]; y_t <- mer(WIN["xmin"], lat_ticks)[, 2]
x_edges <- c(XLIM[1], x_t, XLIM[2]); y_edges <- c(YLIM[1], y_t, YLIM[2])
bars <- rbind(
  data.frame(xmin = x_edges[-length(x_edges)], xmax = x_edges[-1], ymin = YLIM[1], ymax = YLIM[1] + bar_w, k = seq_len(length(x_edges) - 1)),
  data.frame(xmin = x_edges[-length(x_edges)], xmax = x_edges[-1], ymin = YLIM[2] - bar_w, ymax = YLIM[2], k = seq_len(length(x_edges) - 1)),
  data.frame(xmin = XLIM[1], xmax = XLIM[1] + bar_w, ymin = y_edges[-length(y_edges)], ymax = y_edges[-1], k = seq_len(length(y_edges) - 1)),
  data.frame(xmin = XLIM[2] - bar_w, xmax = XLIM[2], ymin = y_edges[-length(y_edges)], ymax = y_edges[-1], k = seq_len(length(y_edges) - 1)))
bars$fill <- ifelse(bars$k %% 2 == 0, INK, PAPER)
lab_lon <- seq(ceiling(WIN["xmin"] / 2) * 2, floor(WIN["xmax"] / 2) * 2, by = 2)
lab_lat <- seq(ceiling(WIN["ymin"] / 2) * 2, floor(WIN["ymax"] / 2) * 2, by = 2)
# degree labels just inside the border
lon_lab <- data.frame(x = mer(lab_lon, WIN["ymin"])[, 1], y = YLIM[1] + bar_w * 1.9, t = sprintf("%d°E", lab_lon))
lat_lab <- data.frame(x = XLIM[1] + bar_w * 1.5, y = mer(WIN["xmin"], lab_lat)[, 2], t = sprintf("%d°N", lab_lat))
grat <- rbind(data.frame(x = mer(lab_lon, WIN["ymin"])[, 1], y = YLIM[1], xend = mer(lab_lon, WIN["ymin"])[, 1], yend = YLIM[2]),
              data.frame(x = XLIM[1], y = mer(WIN["xmin"], lab_lat)[, 2], xend = XLIM[2], yend = mer(WIN["xmin"], lab_lat)[, 2]))

# --- Compass rose with rhumb lines ---
rose_c <- mer(34.3, 15.9)[1, ]
R <- 62000
star <- function(r_long, r_short, n = 16) {            # 16-point star: cardinal, intercardinal, in-between
  ang <- seq(0, 2 * pi, length.out = n * 2 + 1)[-(n * 2 + 1)]
  rad <- rep(c(r_long, r_short * 0.38), n)
  k <- (seq_along(ang) - 1) %/% 2 %% 2                  # alternate point lengths a little
  data.frame(x = rose_c[1] + rad * sin(ang), y = rose_c[2] + rad * cos(ang))
}
pt_len <- rep(c(1, 0.33, 0.62, 0.33), 4)                # N, NNE, NE, ENE, E ... (16 points)
rose_poly <- do.call(rbind, lapply(1:16, function(i) {
  a0 <- (i - 1) * 2 * pi / 16; L <- R * pt_len[i]; w <- 2 * pi / 16 * 0.5
  rbind(data.frame(x = rose_c[1], y = rose_c[2], p = i, half = "l"),
        data.frame(x = rose_c[1] + L * sin(a0), y = rose_c[2] + L * cos(a0), p = i, half = "l"),
        data.frame(x = rose_c[1] + R * 0.28 * sin(a0 - w), y = rose_c[2] + R * 0.28 * cos(a0 - w), p = i, half = "l"))
}))
rose_poly_r <- do.call(rbind, lapply(1:16, function(i) {
  a0 <- (i - 1) * 2 * pi / 16; L <- R * pt_len[i]; w <- 2 * pi / 16 * 0.5
  rbind(data.frame(x = rose_c[1], y = rose_c[2], p = i),
        data.frame(x = rose_c[1] + L * sin(a0), y = rose_c[2] + L * cos(a0), p = i),
        data.frame(x = rose_c[1] + R * 0.28 * sin(a0 + w), y = rose_c[2] + R * 0.28 * cos(a0 + w), p = i))
}))
circ <- function(r) data.frame(x = rose_c[1] + r * sin(seq(0, 2 * pi, length.out = 200)), y = rose_c[2] + r * cos(seq(0, 2 * pi, length.out = 200)))
rhumb <- do.call(rbind, lapply(0:31, function(i) { a <- i * 2 * pi / 32
  data.frame(x = rose_c[1], y = rose_c[2], xend = rose_c[1] + 3.5e6 * sin(a), yend = rose_c[2] + 3.5e6 * cos(a)) }))

# --- Lettering ---
spaced <- function(s, extra = 1) vapply(s, function(t) paste(strsplit(t, "")[[1]], collapse = strrep(" ", extra)), "")
land_lab <- data.frame(t = c("EGYPT", "SINAI", "SUDAN", "ERITREA", "ETHIOPIA", "SAUDI  ARABIA", "YEMEN"),
                       lon = c(33.0, 33.9, 33.6, 38.6, 40.4, 42.6, 44.3), lat = c(26.3, 29.2, 20.6, 15.2, 12.0, 24.0, 15.5),
                       sz = c(3.4, 2.4, 3.6, 2.8, 3.0, 3.8, 2.8), ang = c(0, 0, 0, -35, 0, 0, 0))
land_lab <- cbind(land_lab, mer(land_lab$lon, land_lab$lat)); names(land_lab)[6:7] <- c("X", "Y")
land_lab$tt <- spaced(land_lab$t, 1)
sea_lab <- data.frame(t = c("R E D     S E A", "G. of Suez", "G. of Aqaba", "Bab-el-Mandeb", "G. of Aden"),
                      lon = c(37.6, 32.75, 34.9, 41.9, 44.3), lat = c(20.3, 28.5, 28.2, 12.7, 11.75),
                      sz = c(5.0, 2.2, 2.2, 2.2, 2.6), ang = c(-52, -60, -62, 0, 0))
sea_lab <- cbind(sea_lab, mer(sea_lab$lon, sea_lab$lat)); names(sea_lab)[6:7] <- c("X", "Y")
ports <- data.frame(t = c("Suez", "Aqaba", "Jeddah", "Port Sudan", "Massawa", "Hodeidah"),
                    lon = c(32.55, 35.0, 39.17, 37.22, 39.47, 42.95), lat = c(29.97, 29.53, 21.54, 19.62, 15.61, 14.8),
                    dx = c(0.12, 0.12, 0.15, -0.15, -0.15, 0.1), hj = c(0, 0, 0, 1, 1, 0))
ports <- cbind(ports, mer(ports$lon, ports$lat)); names(ports)[6:7] <- c("X", "Y")

# --- Aged paper: mottling, fine grain, foxing and a darker rim (an image drawn behind everything) ---
paper_img <- function(w = 1200, h = 1500) {
  set.seed(66)
  e    <- ext(0, 1, 0, 1)                                           # one shared extent, or the resampling returns NaN
  tgt  <- rast(nrows = h, ncols = w, extent = e)
  low  <- terra::resample(rast(matrix(rnorm(24 * 30), 30, 24), extent = e), tgt, method = "bilinear")
  mid  <- terra::resample(rast(matrix(rnorm(90 * 112), 112, 90), extent = e), tgt, method = "bilinear")
  fine <- matrix(rnorm(w * h), h, w)
  n <- matrix(values(low)[, 1], h, w, byrow = TRUE) * 0.28 + matrix(values(mid)[, 1], h, w, byrow = TRUE) * 0.2 + fine * 0.16
  yy <- matrix(rep(seq(-1, 1, length.out = h), w), h, w); xx <- matrix(rep(seq(-1, 1, length.out = w), each = h), h, w)
  vig <- pmax(0, (pmax(abs(xx), abs(yy)) - 0.62) / 0.38)^2                     # darker toward the edge
  base <- col2rgb(PAPER) / 255
  fox <- matrix(0, h, w)
  for (k in 1:26) { cx <- sample(w, 1); cy <- sample(h, 1); r <- sample(8:28, 1)
    ix <- pmax(1, cx - r):pmin(w, cx + r); iy <- pmax(1, cy - r):pmin(h, cy + r)
    d <- outer((iy - cy)^2, (ix - cx)^2, "+"); fox[iy, ix] <- fox[iy, ix] + pmax(0, 1 - d / r^2) * runif(1, 0.1, 0.3) }
  shade <- 1 - 0.09 * n - 0.26 * vig - 0.22 * fox
  img <- array(0, c(h, w, 3))
  img[, , 1] <- pmin(base[1] * shade, 1); img[, , 2] <- pmin(base[2] * shade * (1 - 0.05 * fox), 1); img[, , 3] <- pmin(base[3] * shade * (1 - 0.18 * fox - 0.15 * vig), 1)
  img
}

# ==============================================================================
# 09. MAP (chart + plate insets)
# ==============================================================================
clear <- theme(plot.background = element_blank(), panel.background = element_blank(), legend.position = "none")

p_chart <- ggplot() +
  geom_raster(data = wash_df, aes(x, y, alpha = a), fill = WASH, show.legend = FALSE) +
  scale_alpha_identity() +
  geom_segment(data = grat, aes(x = x, y = y, xend = xend, yend = yend), colour = INK, linewidth = 0.1, alpha = 0.35) +
  geom_segment(data = rhumb, aes(x = x, y = y, xend = xend, yend = yend), colour = INK, linewidth = 0.1, alpha = 0.22) +
  geom_path(data = wl_df, aes(x, y, group = g, alpha = NULL), colour = INK, linewidth = 0.1, alpha = 0.33) +
  geom_path(data = iso_df[iso_df$fm %in% c(10, 50, 200), ], aes(x, y, group = g), colour = INK, linewidth = 0.16, alpha = 0.7) +
  geom_path(data = iso_df[iso_df$fm %in% c(100, 500, 1000, 1500), ], aes(x, y, group = g, linewidth = factor(fm)), colour = INK) +
  scale_linewidth_manual(values = c("100" = 0.34, "500" = 0.3, "1000" = 0.34, "1500" = 0.4), guide = "none") +
  geom_segment(data = hach, aes(x = x, y = y, xend = xend, yend = yend), colour = INK, linewidth = 0.14) +
  geom_text(data = snd, aes(x, y, label = lab), size = 1.5, family = SERIF, fontface = "italic", colour = INK, alpha = 0.78) +
  geom_path(data = coast_df, aes(x, y, group = g), colour = INK, linewidth = 0.3) +
  # compass rose
  geom_polygon(data = rose_poly, aes(x, y, group = p), fill = INK, colour = INK, linewidth = 0.1) +
  geom_polygon(data = rose_poly_r, aes(x, y, group = p), fill = PAPER, colour = INK, linewidth = 0.1) +
  geom_path(data = circ(R * 1.08), aes(x, y), colour = INK, linewidth = 0.25) +
  geom_path(data = circ(R * 1.18), aes(x, y), colour = INK, linewidth = 0.12) +
  annotate("text", x = rose_c[1], y = rose_c[2] + R * 1.42, label = "N", family = SERIF, fontface = "bold", size = 3.2, colour = INK) +
  # lettering
  geom_text(data = land_lab, aes(X, Y, label = tt, size = sz, angle = ang), family = SERIF, colour = INK, alpha = 0.8) +
  scale_size_identity() +
  geom_text(data = sea_lab, aes(X, Y, label = t, size = sz, angle = ang), family = SERIF, fontface = "italic", colour = INK) +
  geom_point(data = ports, aes(X, Y), size = 0.5, colour = INK) +
  geom_text(data = ports, aes(X + dx * 111320, Y, label = t, hjust = hj), family = SERIF, fontface = "italic", size = 1.9, colour = INK) +
  # border
  geom_rect(data = bars, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax), fill = bars$fill, colour = INK, linewidth = 0.18) +
  geom_text(data = lon_lab, aes(x, y, label = t), family = SERIF, size = 1.8, colour = INK) +
  geom_text(data = lat_lab, aes(x, y, label = t), family = SERIF, size = 1.8, colour = INK, angle = 90) +
  annotate("rect", xmin = XLIM[1], xmax = XLIM[2], ymin = YLIM[1], ymax = YLIM[2], fill = NA, colour = INK, linewidth = 0.7) +
  coord_fixed(xlim = XLIM, ylim = YLIM, expand = FALSE) +
  theme_void(base_family = SERIF) + clear + theme(plot.margin = margin(2, 4, 2, 2))

# Plate insets share the sepia style
inset_theme <- theme_void(base_family = SERIF, base_size = 8) + clear +
  theme(plot.title = element_text(size = 8.4, face = "italic", colour = INK, hjust = 0.5, margin = margin(b = 3)),
        axis.text = element_text(size = 6.4, colour = INK), axis.ticks = element_line(colour = INK, linewidth = 0.25),
        axis.ticks.length = unit(1.4, "pt"), axis.line = element_line(colour = INK, linewidth = 0.3), plot.margin = margin(3, 6, 3, 4))

# Section across the sea along 20N (seabed hatched, sea washed)
sec_plot <- sec |> mutate(base = max(fm, na.rm = TRUE) * 1.04)
hatch_x <- seq(min(sec$lon), max(sec$lon), by = 0.035)
hatch <- data.frame(x = hatch_x, y0 = approx(sec$lon, sec$fm, hatch_x)$y)
hatch$y1 <- hatch$y0 + pmin(max(sec$fm) * 0.16, pmax(max(sec$fm) * 0.04, (max(sec$fm) * 1.1 - hatch$y0)))
trough_lab_fm <- max(sec$fm)
p_sec <- ggplot() +
  geom_ribbon(data = sec[sec$fm > 0, ], aes(lon, ymin = 0, ymax = fm), fill = WASH, alpha = 0.3) +
  geom_segment(data = hatch, aes(x = x, xend = x, y = y0, yend = y1), colour = INK, linewidth = 0.16) +
  geom_line(data = sec, aes(lon, fm), colour = INK, linewidth = 0.55) +
  geom_hline(yintercept = 0, colour = INK, linewidth = 0.25, linetype = "22") +
  annotate("text", x = trough_lon + 0.25, y = trough_lab_fm * 0.62, label = sprintf("axial trough\n%s fathoms", format(round(trough_lab_fm, -1), big.mark = ",")),
           hjust = 0, family = SERIF, fontface = "italic", size = 2.4, colour = INK, lineheight = 0.95) +
  annotate("text", x = 36.55, y = -150, label = "African shelf", family = SERIF, fontface = "italic", size = 2.3, colour = INK) +
  annotate("text", x = 39.95, y = -150, label = "Arabian shelf", family = SERIF, fontface = "italic", size = 2.3, colour = INK) +
  scale_y_reverse(limits = c(max(sec$fm) * 1.2, -190), breaks = seq(0, 1500, 500), labels = function(v) format(v, big.mark = ",")) +
  scale_x_continuous(breaks = seq(36, 41, 1), labels = function(v) paste0(v, "\u00b0E"), expand = c(0.01, 0)) +
  labs(title = sprintf("SECTION across the Red Sea in lat. %d°N", SEC_LAT)) +
  inset_theme + theme(axis.text.x = element_text(), axis.text.y = element_text(), axis.line.x = element_line(), axis.line.y = element_line(),
                      axis.ticks = element_line())

# Profile along the axis (deepest water in each parallel)
p_prof <- ggplot(prof, aes(lat, fm)) +
  geom_ribbon(aes(ymin = fm, ymax = max(fm) * 1.12), fill = NA) +
  geom_segment(data = prof[seq(1, nrow(prof), 4), ], aes(x = lat, xend = lat, y = fm, yend = max(prof$fm) * 1.1), colour = INK, linewidth = 0.1, alpha = 0.55) +
  geom_line(colour = INK, linewidth = 0.5) +
  geom_point(data = sill, size = 1.1, colour = INK) +
  annotate("text", x = sill$lat + 0.7, y = sill$fm - 130, label = sprintf("sill at the strait\n%.0f fathoms", sill$fm), hjust = 1, family = SERIF, fontface = "italic", size = 2.3, colour = INK, lineheight = 0.95) +
  scale_y_reverse(limits = c(max(prof$fm) * 1.12, -30), breaks = seq(0, 1500, 500), labels = function(v) format(v, big.mark = ",")) +
  scale_x_reverse(breaks = seq(14, 30, 4), labels = function(v) paste0(v, "°N"), expand = c(0.01, 0)) +
  labs(title = "PROFILE of the deepest water, Suez to the strait") +
  inset_theme + theme(axis.text.x = element_text(), axis.text.y = element_text(), axis.line.x = element_line(), axis.line.y = element_line(), axis.ticks = element_line())

# A short typeset note, as the legend/cartouche of the plate
note_txt <- paste0(
  "SOUNDINGS in fathoms (1 fathom = 1.83 m).\n",
  "Isobaths at 10, 50, 100, 200, 500, 1000\n",
  "and 1500 fathoms; the shelf edge (100)\n",
  "and deeper lines are hachured toward\n",
  "the deeper water. Mercator projection.\n\n",
  sprintf("The sea measures %s km\u00b2. Shelves under\n", format(round(a_all, -3), big.mark = ",")),
  sprintf("100 fathoms hold %.0f%% of it; water deeper\n", sh_shelf),
  sprintf("than 500 fathoms, %.0f%%. The deepest\n", sh_deep500),
  sprintf("sounding is %s fathoms (%s m),\n", format(round(max_fm), big.mark = ","), format(round(max_fm * FM, -1), big.mark = ",")),
  sprintf("in lat. %.1f\u00b0N. At 20\u00b0N the shelf is %.0f km\n", xy_max[2], w_afr),
  sprintf("wide on the African side and %.0f km on\n", w_arab),
  "the Arabian, either side of the trough.")
p_note <- ggplot() + annotate("text", x = 0, y = 1, label = note_txt, hjust = 0, vjust = 1, family = SERIF, size = 2.45, colour = INK, lineheight = 1.15) +
  xlim(0, 1) + ylim(0, 1) + theme_void() + clear + theme(plot.margin = margin(2, 4, 2, 6))

right <- (p_sec / p_prof / p_note) + plot_layout(heights = c(1.15, 1.15, 1.2))
title_txt <- "A CHART of the RED SEA"
subtitle <- paste(strwrap(paste0(
  "Drawn in the manner of a nineteenth-century Admiralty sounding chart from modern bathymetry. The young ocean's anatomy is plain: ",
  "shelves shallower than 100 fathoms hold ", sprintf("%.0f", sh_shelf), "% of the sea, a deep axial trough reaches ", format(round(max_fm), big.mark = ","),
  " fathoms, and a strait only ", sprintf("%.0f", sill$fm), " fathoms deep closes it off from the open ocean."), 96), collapse = "\n")

combined <- (p_chart | right) + plot_layout(widths = c(2.2, 1)) +
  plot_annotation(
    title = title_txt, subtitle = subtitle,
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                     "\nData: ETOPO 2022 30 arc-second bedrock (NOAA NCEI, DOI 10.25921/fd45-gt74). Style imitates period engraving; the soundings are modern and exact.",
                     "\nIsobaths from the grid, lightly smoothed; soundings are a jittered sample of the grid, not original survey lines. Names are modern.",
                     "\nMap and analysis: ", AUTHOR, "   |   Projection: World Mercator (EPSG:3395)"),
    theme = theme(plot.background = element_blank(),
                  plot.title = element_text(family = SERIF, face = "bold", size = 19, colour = INK, hjust = 0.5, margin = margin(b = 4)),
                  plot.subtitle = element_text(family = SERIF, face = "italic", size = 8.8, colour = INK, hjust = 0.5, lineheight = 1.15, margin = margin(b = 8)),
                  plot.caption = element_text(family = SERIF, size = 6.2, colour = alpha(INK, 0.8), hjust = 0, lineheight = 1.25),
                  plot.margin = margin(16, 14, 10, 14)))
combined
# ==============================================================================
# 10. EXPORT: paper image first, then the chart on top
# ==============================================================================
if (!nzchar(Sys.getenv("INSTA_ONLY"))) {
  out <- file.path("outputs", sprintf("day_%02d_%s.png", DAY, "vintage"))
  ragg::agg_png(out, width = 8, height = 10, units = "in", res = 300, background = PAPER)
  grid::grid.newpage()
  grid::grid.raster(paper_img(), width = grid::unit(1, "npc"), height = grid::unit(1, "npc"), interpolate = TRUE)
  print(combined, newpage = FALSE)
  invisible(dev.off())
  message("Saved: ", out)
}

# Instagram square (1080 x 1080 px): the chart and a title only; captions are in outputs/Instagram_captions.docx
# The chart is drawn at about its 8 x 10 in size on a transparent page, then fitted under the title on the paper image.
tmp_c <- tempfile(fileext = ".png")
ragg::agg_png(tmp_c, width = 5.3, height = 7.9, units = "in", res = 300, background = "transparent")
print(p_chart)
invisible(dev.off())
chart <- png::readPNG(tmp_c)
al <- chart[, , 4] > 0.02; rr <- range(which(rowSums(al) > 0)); cc <- range(which(colSums(al) > 0)); chart <- chart[rr[1]:rr[2], cc[1]:cc[2], , drop = FALSE]
PXI <- 1080; MG <- 36; TOP <- MG + 26 * 150 / 72 + 22
scI <- min((PXI - 2 * MG) / dim(chart)[2], (PXI - MG - TOP) / dim(chart)[1])
out_i <- file.path("outputs", paste0(insta_name(DAY, THEME), ".png"))
ragg::agg_png(out_i, width = PXI, height = PXI, res = 150, background = PAPER)
grid::grid.newpage()
grid::grid.raster(paper_img(1200, 1200), width = grid::unit(1, "npc"), height = grid::unit(1, "npc"), interpolate = TRUE)
grid::grid.text(insta_title(DAY, THEME), x = 0.5, y = grid::unit(1 - MG / PXI, "npc"), just = c("center", "top"), gp = grid::gpar(fontfamily = SERIF, fontface = "bold", fontsize = 26, col = INK))
grid::grid.raster(chart, x = 0.5, y = grid::unit(1 - (TOP + (PXI - MG - TOP) / 2) / PXI, "npc"), width = grid::unit(dim(chart)[2] * scI / PXI, "npc"), height = grid::unit(dim(chart)[1] * scI / PXI, "npc"), interpolate = TRUE)
invisible(dev.off())
message("Saved: ", out_i)

write_metadata(
  day = DAY, theme = THEME, title = "A Chart of the Red Sea",
  area = "Red Sea, Gulf of Suez and Aqaba to the Bab-el-Mandeb strait (31.8-45.2E, 11.4-30.4N)",
  question = "How does the Red Sea's bathymetry record the opening of a young ocean, with a deep axial trough flanked by shelves?",
  main_data = "NOAA NCEI ETOPO 2022 30 arc-second bedrock elevation (OPeNDAP subset)",
  secondary = "none (coast is the 0 m contour of the same grid)",
  period = "ETOPO 2022 compilation (not time-specific)",
  crs = "World Mercator (EPSG:3395), as period sea charts used",
  resolution = "30 arc-seconds (~0.9 km); isobaths smoothed with a 3x3 mean",
  packages = "terra, sf, dplyr, ggplot2, patchwork, httr, ragg",
  limitations = "ETOPO 2022 replaces GEBCO 2024 (GEBCO tiles are too large to fetch by script); 30 arc-second grid, not original survey soundings; soundings drawn are a jittered sample; isobaths are smoothed; the Red Sea / Gulf of Aden boundary is set at 12.9N; paper texture and engraving effects are procedural; modern place names."
)
