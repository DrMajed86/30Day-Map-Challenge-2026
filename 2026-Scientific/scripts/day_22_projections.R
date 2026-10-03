# ==============================================================================
# Day 22: Projections
# Tissot circles and area-scale surfaces for Mercator, Robinson, Equal Earth and Lambert azimuthal equal-area.
# Scientific question: how much do area and shape distort under each projection, and where?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_22_projections.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("ragg")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 22
THEME <- "Projections"

R_E        <- 6371008.8                     # mean Earth radius (m): every projection below is defined on this sphere
GEO        <- sprintf("+proj=longlat +R=%f +no_defs", R_E)
LAEA_LON   <- 20; LAEA_LAT <- 10            # centre of the Lambert azimuthal map; its antipode (160W, 10S) is open Pacific
LAT_MERC   <- 85                            # Mercator is cut at 85 degrees (it has no finite pole)
TISSOT_R   <- 6                             # angular radius of each Tissot circle (degrees)
TISSOT_LON <- seq(-165, 165, by = 30)
TISSOT_LAT <- c(-60, -30, 0, 30, 60)
PROJ_NAMES <- c("Mercator", "Robinson", "Equal Earth", "Lambert azimuthal")
CRS_LIST <- c(
  "Mercator"          = sprintf("+proj=merc +lon_0=0 +R=%f +units=m +no_defs", R_E),
  "Robinson"          = sprintf("+proj=robin +lon_0=0 +R=%f +units=m +no_defs", R_E),
  "Equal Earth"       = sprintf("+proj=eqearth +lon_0=0 +R=%f +units=m +no_defs", R_E),
  "Lambert azimuthal" = sprintf("+proj=laea +lat_0=%f +lon_0=%f +R=%f +units=m +no_defs", LAEA_LAT, LAEA_LON, R_E))
PAPER <- "#f6f3ec"; INK <- "#1b2430"
LOG2_LIM <- 4                               # colour scale runs from 1/16 to 16 times true area

# ==============================================================================
# 03. DATA: Natural Earth 1:110m countries
# ==============================================================================
ne_dir <- raw_path("global", "natural_earth"); dir.create(ne_dir, recursive = TRUE, showWarnings = FALSE)
ne_zip <- file.path(ne_dir, "ne_110m_admin_0_countries.zip")
ensure_file(ne_zip, "https://naciscdn.org/naturalearth/110m/cultural/ne_110m_admin_0_countries.zip", DAY, "Natural Earth 1:110m countries (public domain)")
if (!file.exists(file.path(ne_dir, "ne_110m_admin_0_countries.shp"))) unzip(ne_zip, exdir = ne_dir)
ne <- st_read(file.path(ne_dir, "ne_110m_admin_0_countries.shp"), quiet = TRUE)
suppressWarnings(st_crs(ne) <- GEO)                           # read the degrees as degrees on the sphere
message("Greenland present: ", any(ne$ADMIN == "Greenland"), "; Antarctica present: ", any(ne$ADMIN == "Antarctica"))

# Edges are densified to at most 1 degree so a projected outline follows the lon/lat lines rather than straight chords
dens_ring <- function(m, step) {
  n <- nrow(m)
  out <- lapply(seq_len(n - 1), function(i) {
    k <- max(1, ceiling(max(abs(m[i + 1, 1] - m[i, 1]), abs(m[i + 1, 2] - m[i, 2])) / step))
    t <- seq(0, 1, length.out = k + 1)[-(k + 1)]
    cbind(m[i, 1] + t * (m[i + 1, 1] - m[i, 1]), m[i, 2] + t * (m[i + 1, 2] - m[i, 2]))
  })
  rbind(do.call(rbind, out), m[n, , drop = FALSE])
}
dens_sfc <- function(g, step = 1) {
  st_sfc(lapply(g, function(geom) {
    if (inherits(geom, "POLYGON")) st_polygon(lapply(geom, dens_ring, step = step))
    else st_multipolygon(lapply(geom, function(p) lapply(p, dens_ring, step = step)))
  }), crs = st_crs(g))
}

# ==============================================================================
# 04. GEOGRAPHY: four silhouettes (Greenland, Africa, Antarctica, everything else)
# ==============================================================================
ne$grp <- ifelse(ne$ADMIN == "Greenland", "Greenland", ifelse(ne$ADMIN == "Antarctica", "Antarctica", ifelse(ne$CONTINENT == "Africa", "Africa", "Other")))
GRP <- c("Other", "Africa", "Greenland", "Antarctica")
geo_grp <- lapply(GRP, function(g) {
  x <- dens_sfc(st_geometry(ne)[ne$grp == g], 1)
  x <- st_make_valid(x)
  st_make_valid(st_union(x))
}); names(geo_grp) <- GRP
box85 <- st_set_crs(lonlat_box(-180, 180, -LAT_MERC, LAT_MERC, n = 120), GEO)
geo_merc <- lapply(geo_grp, function(g) st_make_valid(suppressWarnings(st_intersection(g, box85)))); names(geo_merc) <- GRP

project_grp <- function(pn) {
  src <- if (pn == "Mercator") geo_merc else geo_grp
  lapply(src, function(g) st_transform(g, CRS_LIST[[pn]]))
}
PG <- lapply(PROJ_NAMES, project_grp); names(PG) <- PROJ_NAMES

# Areas as drawn (map units squared) and true areas (Equal Earth is exactly equal-area on the sphere)
area_drawn <- sapply(PROJ_NAMES, function(pn) sapply(GRP, function(g) as.numeric(sum(st_area(PG[[pn]][[g]])))))
area_true  <- sapply(GRP, function(g) as.numeric(sum(st_area(st_transform(geo_grp[[g]], CRS_LIST[["Equal Earth"]])))))
message("True areas on the sphere (million km2): ", paste(names(area_true), sprintf("%.2f", area_true / 1e12), collapse = ", "))

# ==============================================================================
# 05. LOCAL DISTORTION: Jacobian of each projection on a half-degree lattice
# ==============================================================================
fwd <- function(crs, lon, lat) sf_project(GEO, crs, cbind(lon, lat), keep = TRUE)
distortion <- function(crs, lon, lat, h = 0.02) {
  lon <- pmin(pmax(lon, -179.95), 179.95); lat <- pmin(pmax(lat, -89.95), 89.95)
  a <- fwd(crs, lon + h, lat); b <- fwd(crs, lon - h, lat); c1 <- fwd(crs, lon, lat + h); d <- fwd(crs, lon, lat - h)
  k <- h * pi / 180
  cosphi <- cos(lat * pi / 180)
  ex <- (a[, 1] - b[, 1]) / (2 * k) / (R_E * cosphi); ey <- (a[, 2] - b[, 2]) / (2 * k) / (R_E * cosphi)   # image of a unit step east
  nx <- (c1[, 1] - d[, 1]) / (2 * k) / R_E;           ny <- (c1[, 2] - d[, 2]) / (2 * k) / R_E            # image of a unit step north
  q <- abs(ex * ny - nx * ey)                          # area scale = sigma1 * sigma2
  p <- ex^2 + ey^2 + nx^2 + ny^2                       # sigma1^2 + sigma2^2
  s1 <- (sqrt(p + 2 * q) + sqrt(pmax(p - 2 * q, 0))) / 2; s2 <- (sqrt(p + 2 * q) - sqrt(pmax(p - 2 * q, 0))) / 2
  data.frame(area = q, s1 = s1, s2 = s2, omega = 2 * asin(pmin(1, (s1 - s2) / (s1 + s2))) * 180 / pi)
}

lat_seq <- seq(-89.75, 89.75, by = 0.5); lon_seq <- seq(-179.75, 179.75, by = 0.5)
lat_full <- expand.grid(lon = lon_seq, lat = lat_seq)
metrics <- do.call(rbind, lapply(PROJ_NAMES, function(pn) {
  g <- if (pn == "Mercator") lat_full[abs(lat_full$lat) <= LAT_MERC, ] else lat_full
  d <- distortion(CRS_LIST[[pn]], g$lon, g$lat)
  w <- cos(g$lat * pi / 180); ok <- is.finite(d$area) & is.finite(d$omega) & d$area < 1e4
  lo <- d$area[ok]; ww <- w[ok]
  o <- order(lo); cw <- cumsum(ww[o]) / sum(ww)
  q <- function(p) lo[o][which(cw >= p)[1]]
  data.frame(proj = pn, spread = q(0.975) / q(0.025), a_lo = q(0.025), a_hi = q(0.975), a_med = q(0.5),
             omega_mean = sum(d$omega[ok] * ww) / sum(ww), omega_max = max(d$omega[ok]), cover = sum(ww) / sum(w[abs(g$lat) <= 90]))
}))
print(metrics)

# ==============================================================================
# 06. TISSOT CIRCLES: finite geodesic circles projected and measured
# ==============================================================================
circle_ll <- function(lon0, lat0, r_deg, n = 144) {
  d <- r_deg * pi / 180; th <- seq(0, 2 * pi, length.out = n + 1)
  p1 <- lat0 * pi / 180; l1 <- lon0 * pi / 180
  p2 <- asin(sin(p1) * cos(d) + cos(p1) * sin(d) * cos(th))
  l2 <- l1 + atan2(sin(th) * sin(d) * cos(p1), cos(d) - sin(p1) * sin(p2))
  cbind(lon = ((l2 * 180 / pi + 180) %% 360) - 180, lat = p2 * 180 / pi)
}
tis <- expand.grid(lon = TISSOT_LON, lat = TISSOT_LAT)
tis$id <- seq_len(nrow(tis))
true_cap <- 2 * pi * R_E^2 * (1 - cos(TISSOT_R * pi / 180))
# distance of each circle's centre from the Lambert antipode: no circle may contain it
antipode <- c(LAEA_LON - 180, -LAEA_LAT)
ang <- function(l1, p1, l2, p2) acos(pmin(1, pmax(-1, sin(p1 * pi / 180) * sin(p2 * pi / 180) + cos(p1 * pi / 180) * cos(p2 * pi / 180) * cos((l1 - l2) * pi / 180)))) * 180 / pi
stopifnot(all(ang(tis$lon, tis$lat, antipode[1], antipode[2]) > TISSOT_R + 1))

tis_rings <- lapply(seq_len(nrow(tis)), function(i) circle_ll(tis$lon[i], tis$lat[i], TISSOT_R))
tis_proj <- lapply(PROJ_NAMES, function(pn) lapply(tis_rings, function(r) sf_project(GEO, CRS_LIST[[pn]], r)))
names(tis_proj) <- PROJ_NAMES
tis_stats <- do.call(rbind, lapply(PROJ_NAMES, function(pn) do.call(rbind, lapply(seq_len(nrow(tis)), function(i) {
  m <- tis_proj[[pn]][[i]]; poly <- st_polygon(list(m))
  ctr <- st_coordinates(st_centroid(poly)); rr <- sqrt((m[, 1] - ctr[1])^2 + (m[, 2] - ctr[2])^2)
  data.frame(proj = pn, id = i, area_ratio = as.numeric(st_area(poly)) / true_cap, axis_ratio = max(rr) / min(rr))
}))))
tis_sum <- do.call(rbind, lapply(PROJ_NAMES, function(pn) { d <- tis_stats[tis_stats$proj == pn, ]; data.frame(proj = pn, ar_min = min(d$area_ratio), ar_max = max(d$area_ratio), ax_max = max(d$axis_ratio), ax_med = median(d$axis_ratio)) }))
print(tis_sum)

# ==============================================================================
# 07. SURFACES: area scale on a pixel grid in each projection
# ==============================================================================
pal <- scale_pal("anomaly", 256)
col_of <- function(a) { z <- pmin(pmax(log2(a), -LOG2_LIM), LOG2_LIM); pal[pmax(1, pmin(256, round((z + LOG2_LIM) / (2 * LOG2_LIM) * 255) + 1))] }
outline_of <- function(pn) {
  if (pn == "Lambert azimuthal") { a <- seq(0, 2 * pi, length.out = 361); return(data.frame(x = 2 * R_E * cos(a), y = 2 * R_E * sin(a))) }
  lat1 <- if (pn == "Mercator") LAT_MERC else 90
  b <- st_set_crs(st_set_crs(lonlat_box(-180, 180, -lat1, lat1, n = 150), NA), GEO)
  xy <- sf_project(GEO, CRS_LIST[[pn]], st_coordinates(b)[, 1:2]); data.frame(x = xy[, 1], y = xy[, 2])
}
OUTL <- lapply(PROJ_NAMES, outline_of); names(OUTL) <- PROJ_NAMES
EXT <- lapply(OUTL, function(o) list(x = range(o$x), y = range(o$y)))
surface_of <- function(pn, nx = 760) {
  crs <- CRS_LIST[[pn]]; ex <- EXT[[pn]]
  ny <- round(nx * diff(ex$y) / diff(ex$x))
  g <- expand.grid(x = seq(ex$x[1], ex$x[2], length.out = nx), y = seq(ex$y[1], ex$y[2], length.out = ny))
  ll <- sf_project(crs, GEO, as.matrix(g), keep = TRUE)
  ok <- is.finite(ll[, 1]) & is.finite(ll[, 2]) & abs(ll[, 1]) <= 180 & abs(ll[, 2]) <= 90
  if (pn == "Mercator") ok <- ok & abs(ll[, 2]) <= LAT_MERC
  if (pn == "Lambert azimuthal") ok <- ok & (g$x^2 + g$y^2) < (2 * R_E * 0.9995)^2
  if (pn %in% c("Robinson", "Equal Earth", "Lambert azimuthal")) {
    # LAEA wraps longitude about its own centre, so test the round trip instead of the longitude range
    bk <- matrix(NA_real_, nrow(g), 2); bk[ok, ] <- sf_project(GEO, crs, ll[ok, , drop = FALSE], keep = TRUE)
    ok <- ok & is.finite(bk[, 1]) & abs(bk[, 1] - g$x) < 2000 & abs(bk[, 2] - g$y) < 2000
  }
  g$a <- NA_real_; g$a[ok] <- distortion(crs, ll[ok, 1], ll[ok, 2])$area
  g <- g[ok & is.finite(g$a), ]
  g$fill <- col_of(g$a); g$proj <- pn
  g
}
SURF <- lapply(PROJ_NAMES, surface_of); names(SURF) <- PROJ_NAMES


# ==============================================================================
# 08. CARTOGRAPHIC LAYOUT: one ggplot in inch coordinates (7.5 wide), a cell per projection
# ==============================================================================
W <- 7.5; LEG_H <- 0.42; H1 <- 2.9; H2 <- 2.05
H <- LEG_H + H1 + H2
CELL <- list(
  "Mercator"          = list(x0 = 0.0, y0 = LEG_H + H2, w = 3.7, h = H1),
  "Lambert azimuthal" = list(x0 = 3.8, y0 = LEG_H + H2, w = 3.7, h = H1),
  "Robinson"          = list(x0 = 0.0, y0 = LEG_H,      w = 3.7, h = H2),
  "Equal Earth"       = list(x0 = 3.8, y0 = LEG_H,      w = 3.7, h = H2))
HEAD <- 0.34; FOOT <- 0.28
fit <- function(pn) {
  cl <- CELL[[pn]]; ex <- EXT[[pn]]
  bx <- c(cl$x0 + 0.05, cl$x0 + cl$w - 0.05); by <- c(cl$y0 + FOOT, cl$y0 + cl$h - HEAD)
  s <- min(diff(bx) / diff(ex$x), diff(by) / diff(ex$y))
  xm <- mean(ex$x); ym <- mean(ex$y)
  list(s = s, tx = function(x) mean(bx) + (x - xm) * s, ty = function(y) mean(by) + (y - ym) * s, bx = bx, by = by)
}
FIT <- lapply(PROJ_NAMES, fit); names(FIT) <- PROJ_NAMES

poly_df <- function(g, f, key) {
  g <- st_cast(st_make_valid(g), "POLYGON", warn = FALSE)
  if (length(g) == 0) return(NULL)
  m <- st_coordinates(g)
  data.frame(x = f$tx(m[, "X"]), y = f$ty(m[, "Y"]), ring = m[, "L1"], poly = m[, "L2"], key = key)
}
land_df <- do.call(rbind, lapply(PROJ_NAMES, function(pn) do.call(rbind, lapply(GRP, function(g) { d <- poly_df(PG[[pn]][[g]], FIT[[pn]], g); if (is.null(d)) NULL else { d$proj <- pn; d$id <- paste(pn, g, d$poly); d$sub <- paste(d$id, d$ring); d } }))))
land_df$kind <- ifelse(land_df$key == "Other", "other", "hi")

surf_df <- do.call(rbind, lapply(PROJ_NAMES, function(pn) { s <- SURF[[pn]]; f <- FIT[[pn]]; data.frame(x = f$tx(s$x), y = f$ty(s$y), fill = s$fill, proj = pn) }))
outl_df <- do.call(rbind, lapply(PROJ_NAMES, function(pn) { o <- OUTL[[pn]]; f <- FIT[[pn]]; data.frame(x = f$tx(o$x), y = f$ty(o$y), proj = pn) }))
tis_df <- do.call(rbind, lapply(PROJ_NAMES, function(pn) do.call(rbind, lapply(seq_len(nrow(tis)), function(i) { m <- tis_proj[[pn]][[i]]; f <- FIT[[pn]]; data.frame(x = f$tx(m[, 1]), y = f$ty(m[, 2]), id = paste(pn, i), proj = pn) }))))

# Labels: Africa and Antarctica inside their shapes; Greenland to its right
main_pt <- function(g) { p <- st_cast(st_make_valid(g), "POLYGON", warn = FALSE); a <- as.numeric(st_area(p)); st_coordinates(st_point_on_surface(p[which.max(a)]))[1, ] }
lab_df <- do.call(rbind, lapply(PROJ_NAMES, function(pn) {
  f <- FIT[[pn]]; wide <- pn %in% c("Robinson", "Equal Earth")
  af <- main_pt(PG[[pn]][["Africa"]]); an <- main_pt(PG[[pn]][["Antarctica"]]); anb <- st_bbox(PG[[pn]][["Antarctica"]]); gr <- st_bbox(PG[[pn]][["Greenland"]]); grc <- main_pt(PG[[pn]][["Greenland"]])
  data.frame(proj = pn, label = c("Africa", "Antarctica", "Greenland"),
             x = c(f$tx(af[1]), if (wide) f$tx(mean(anb[c("xmin", "xmax")])) else f$tx(an[1]), f$tx(gr["xmax"]) + 0.05), y = c(f$ty(af[2]), if (wide) f$ty(anb["ymin"]) - 0.015 else f$ty(an[2]), f$ty(grc[2]) - if (pn %in% c("Robinson", "Equal Earth")) 0.07 else 0),
             hj = c(0.5, 0.5, 0), col = c(PAPER, if (wide) INK else PAPER, INK), vj = c(0.5, if (wide) 1 else 0.5, 0.5))
}))

# Headers and footers
hdr <- data.frame(proj = PROJ_NAMES,
  title = c("Mercator", "Robinson", "Equal Earth", "Lambert azimuthal equal-area"),
  sub = c("conformal: local shape kept, area inflated toward the poles (cut at 85 degrees)",
          "compromise: neither area nor shape is true anywhere in particular",
          "equal-area: every area true, shapes sheared toward the poles",
          sprintf("equal-area, centred on %d%sE %d%sN: areas true, shapes stretch away from the centre", LAEA_LON, "°", LAEA_LAT, "°")))
hdr$x <- sapply(PROJ_NAMES, function(pn) CELL[[pn]]$x0 + 0.05); hdr$y <- sapply(PROJ_NAMES, function(pn) CELL[[pn]]$y0 + CELL[[pn]]$h - 0.04)
fmt_x <- function(v) ifelse(v < 10, sprintf("%.2f", v), ifelse(v < 100, sprintf("%.0f", v), sprintf("%.0f", v)))
ft <- merge(tis_sum, metrics, by = "proj")
ft$text <- sapply(seq_len(nrow(ft)), function(i) {
  dev <- max(abs(c(ft$ar_min[i], ft$ar_max[i]) - 1))
  ar <- if (dev < 0.03) sprintf("circles drawn within %.0f%% of true area", max(1, ceiling(dev * 100))) else sprintf("circles drawn at %.1f to %.1f times true area", ft$ar_min[i], ft$ar_max[i])
  ax <- if (ft$ax_max[i] < 1.05) "all stay round" else sprintf("longest axis up to %s times the shortest", if (ft$ax_max[i] >= 10) sprintf("%.0f", ft$ax_max[i]) else sprintf("%.1f", ft$ax_max[i]))
  paste0(ar, "; ", ax)
})
ft$x <- sapply(ft$proj, function(pn) CELL[[pn]]$x0 + 0.05); ft$y <- sapply(ft$proj, function(pn) CELL[[pn]]$y0 + 0.02)
hdr <- merge(hdr, ft[, c("proj", "text", "x", "y")], by = "proj", suffixes = c("", "_f"))

# Colour key
key_n <- 256
key_df <- data.frame(x = seq(2.0, 5.5, length.out = key_n), y = 0.27, fill = pal)
key_tk <- data.frame(x = 2.0 + (c(-4, -2, 0, 2, 4) + 4) / 8 * 3.5, lab = c("1/16", "1/4", "true", "4x", "16x or more"))

surf_layers <- lapply(PROJ_NAMES, function(pn) geom_raster(data = surf_df[surf_df$proj == pn, ], aes(x, y, fill = fill)))   # one regular grid per projection
p_top <- ggplot() +
  surf_layers +
  geom_polygon(data = land_df[land_df$kind == "other", ], aes(x, y, group = sub), fill = "#4f4a40", alpha = 0.55, colour = NA) +
  geom_polygon(data = land_df[land_df$kind == "hi", ], aes(x, y, group = sub), fill = INK, alpha = 0.9, colour = NA) +
  geom_path(data = tis_df, aes(x, y, group = id), colour = INK, linewidth = 0.2) +
  geom_polygon(data = tis_df, aes(x, y, group = id), fill = PAPER, alpha = 0.4, colour = NA) +
  geom_path(data = outl_df, aes(x, y, group = proj), colour = INK, linewidth = 0.25) +
  geom_text(data = lab_df, aes(x, y, label = label, hjust = hj, vjust = vj, colour = col), size = 2.0, family = FONT, fontface = "bold") +
  geom_text(data = hdr, aes(x, y, label = title), hjust = 0, vjust = 1, size = 3.0, family = FONT, fontface = "bold", colour = INK) +
  geom_text(data = hdr, aes(x, y - 0.14, label = sub), hjust = 0, vjust = 1, size = 1.95, family = FONT, colour = alpha(INK, 0.75)) +
  geom_text(data = hdr, aes(x_f, y_f, label = text), hjust = 0, vjust = 0, size = 1.85, family = FONT, colour = alpha(INK, 0.75), fontface = "italic") +
  geom_tile(data = key_df, aes(x, y, fill = fill), height = 0.1, width = 3.5 / 255) +
  geom_text(data = key_tk, aes(x, 0.17, label = lab), vjust = 1, size = 1.9, family = FONT, colour = INK) +
  annotate("text", x = 1.95, y = 0.27, label = "Area on the map,\nrelative to true area:", hjust = 1, size = 1.95, family = FONT, colour = INK, lineheight = 0.95) +
  scale_fill_identity() + scale_colour_identity() +
  coord_fixed(xlim = c(0, W), ylim = c(0, H), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 0))

# ==============================================================================
# 09. CHARTS: four measures per projection
# ==============================================================================
ad <- area_drawn
gl_pct <- ad["Greenland", ] / ad["Africa", ] * 100; gl_true <- area_true["Greenland"] / area_true["Africa"] * 100
an_pct <- ad["Antarctica", ] / ad["Africa", ] * 100; an_true <- area_true["Antarctica"] / area_true["Africa"] * 100
mt <- merge(metrics, tis_sum, by = "proj")
mt <- mt[match(PROJ_NAMES, mt$proj), ]
M <- data.frame(
  proj = factor(rep(PROJ_NAMES, 4), levels = rev(PROJ_NAMES)),
  metric = factor(rep(c("a", "b", "c", "d"), each = 4)),
  value = c(as.numeric(gl_pct[PROJ_NAMES]), as.numeric(an_pct[PROJ_NAMES]), mt$spread, mt$omega_mean),
  base  = rep(c(gl_true, an_true, 1, 0), each = 4))
M$label <- c(sprintf("%.0f%%", M$value[1:4]), sprintf("%.0f%%", M$value[5:8]), sprintf("%s\u00d7", ifelse(M$value[9:12] < 10, sprintf("%.1f", M$value[9:12]), sprintf("%.0f", M$value[9:12]))), sprintf("%.0f\u00b0", M$value[13:16]))
M$label[9:12] <- ifelse(M$value[9:12] < 1.05, "1\u00d7 (none)", M$label[9:12])
M$label[13:16] <- ifelse(M$value[13:16] < 0.5, "0\u00b0", M$label[13:16])
facet_lab <- c(a = paste0("Greenland as % of Africa\n(true: ", sprintf("%.0f", gl_true), "%)"), b = paste0("Antarctica as % of Africa\n(true: ", sprintf("%.0f", an_true), "%)"),
               c = "Area-scale spread\n(95% of the Earth, times)", d = "Mean shape distortion\n(angular deformation)")
M$metric_lab <- factor(facet_lab[as.character(M$metric)], levels = facet_lab)
p_bot <- ggplot(M, aes(value, proj)) +
  geom_vline(aes(xintercept = base), colour = PAL$cool, linewidth = 0.4, linetype = "22") +
  geom_segment(aes(x = base, xend = value, yend = proj), colour = alpha(INK, 0.35), linewidth = 0.35) +
  geom_point(size = 1.9, colour = INK) +
  geom_text(aes(label = label), hjust = -0.35, size = 2.0, family = FONT, colour = INK) +
  facet_wrap(~metric_lab, nrow = 1, scales = "free_x") +
  scale_x_continuous(expand = expansion(mult = c(0.04, 0.42))) +
  labs(x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid = element_blank(), panel.grid.major.y = element_line(colour = alpha(INK, 0.07), linewidth = 0.25),
        axis.text.x = element_blank(), axis.text.y = element_text(colour = INK, size = 5.8), strip.text = element_text(size = 6.2, colour = INK, hjust = 0, lineheight = 1.05),
        panel.spacing.x = unit(0.28, "in"), plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(4, 8, 2, 2))

# ==============================================================================
# 10. COMPOSE AND EXPORT
# ==============================================================================
gl_merc <- gl_pct["Mercator"]; gl_ee <- gl_pct["Equal Earth"]
subtitle <- sprintf(paste0("The same sixty circles of 6 degrees radius on four maps of one sphere. A circle that stays round means the projection keeps local shape; a circle that grows or shrinks, or a tinted background, means it distorts area. ",
                           "In Mercator Greenland is drawn at %.0f%% of Africa's area; on the sphere it is %.0f%%. Antarctica, cut at 85 degrees, is drawn at %.0f%% of Africa's area against %.0f%% in these data. ",
                           "Across 95%% of the Earth's surface Mercator's area scale varies %.0f-fold and Robinson's %.1f-fold. The two equal-area maps hold it constant and bend shape instead: mean angular deformation is %.0f degrees for Equal Earth and %.0f for Lambert, against 0 for Mercator."),
                    gl_merc, gl_true, an_pct["Mercator"], an_true, mt$spread[1], mt$spread[2], mt$omega_mean[3], mt$omega_mean[4])

combined <- (p_top / p_bot) + plot_layout(heights = c(H, 1.15)) +
  plot_annotation(
    title    = "How Big Is Greenland, Really?",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: Natural Earth 1:110m countries (public domain); Tissot circles, distortion and areas computed here, on a sphere of radius 6,371.0088 km (no ellipsoid). ",
                                           "Surface: area scale = determinant of each projection's local Jacobian per unit of true area (1 = true), numerically on a 0.02-degree step; angular deformation = 2 asin((a - b)/(a + b)) from its singular values a, b. ",
                                           "Spread = ratio of the 97.5th to the 2.5th percentile of area scale, weighted by true area; Mercator measured between 85 N and 85 S (99.6% of the sphere). ",
                                           "Greenland, Africa and Antarctica are the Natural Earth country polygons, edges densified to 1 degree; Antarctica under Mercator is the part north of 85 S, so its drawn size depends on that cut; the 1:110m Antarctica is 12.2 million km2 against about 14 million published. ",
                                           "Each projection is shown at PROJ's standard scale on the sphere, then fitted to its panel: panel sizes do not compare. Lambert azimuthal is centred on ", LAEA_LON, "E ", LAEA_LAT, "N and its distortion changes with the centre."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "projections", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_top, DAY, THEME, bg = PAPER, fg = PAL$ink)

write_metadata(
  day = DAY, theme = THEME, title = "How Big Is Greenland, Really?",
  area = "Global (four projections of the whole sphere)",
  question = "How much do area and shape distort under Mercator, Robinson, Equal Earth and Lambert azimuthal equal-area, and where?",
  main_data = "Natural Earth 1:110m admin-0 countries (public domain), naciscdn.org",
  secondary = "Computed Tissot circles (60 geodesic circles of 6 degrees radius) and numerical Jacobians; no external data",
  period = "not applicable",
  crs = paste(sprintf("%s: %s", names(CRS_LIST), CRS_LIST), collapse = "; "),
  resolution = "0.5-degree lattice for distortion statistics; 760-pixel-wide surface rasters; 1:110m polygons densified to 1 degree",
  packages = "sf, ggplot2, patchwork, ragg",
  limitations = paste("Everything is computed on a sphere of radius 6,371.0088 km, not the WGS84 ellipsoid (differences are well under 1% in area).",
                      "Natural Earth 1:110m is a coarse generalisation, so country areas differ from published figures by a few percent; Greenland, Africa and Antarctica areas come from those polygons. Antarctica under Mercator is only the part north of 85 S, so its drawn size is set by that cut (Mercator has no finite pole).",
                      "Each projection is at the standard scale PROJ gives on a sphere, so area scale is relative to that scale (Robinson's scale is not 1 anywhere in particular); the spread measure is scale-free, the colour surface is not.",
                      "Lambert azimuthal distortion depends on its centre (here 20 E, 10 N); a different centre moves the badly stretched rim. Panels are fitted to their boxes, so panel sizes do not compare. The 6-degree circles are finite, not infinitesimal, so their measured areas differ slightly from the local scale where it changes quickly across a circle."))
