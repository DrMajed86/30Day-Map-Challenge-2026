# ==============================================================================
# Day 15: Inside out
# The mountain under the mountain: the crustal root beneath the Himalaya and Tibet.
# Scientific question: how deep is the crust beneath the Himalaya and the Tibetan Plateau compared
# with the Indian shield, and how well does topography match the Airy-isostatic expectation?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_15_inside_out.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("elevatr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 15
THEME <- "Inside out"

WIN   <- c(xmin = 72, xmax = 96, ymin = 20, ymax = 40)     # study window (lon/lat)
LINE_LON <- 86.0                                           # the cross-section follows this meridian
LINE_LAT <- c(24.5, 36.5)                                  # from the Ganges plain to the Kunlun
STEP_DEG <- 0.02                                           # sample spacing along the line
DEM_Z <- 7
CRS_AEA <- "+proj=aea +lat_1=24 +lat_2=36 +lat_0=30 +lon_0=84 +datum=WGS84 +units=m +no_defs"   # Albers equal-area, South Asia
PLAIN_MAX_KM <- 0.5                                        # cells below this elevation calibrate the reference crust (T0)

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
cr_dir   <- raw_path("asia", "crust1"); dir.create(cr_dir, recursive = TRUE, showWarnings = FALSE)
f_tgz    <- file.path(cr_dir, "crust1.0.tar.gz")
f_dem    <- raw_path("asia", sprintf("himalaya_dem_aws_z%d.tif", DEM_Z))
ne_dir   <- raw_path("europe_africa", "natural_earth")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# CRUST1.0 (Laske, Masters, Ma and Pasyanos 2013): 1 x 1 degree model of the crust, nine boundaries and
# densities per cell; AWS terrain tiles for the high-resolution relief.
# ==============================================================================
ensure_file(f_tgz, "https://igppweb.ucsd.edu/~gabi/crust1/crust1.0.tar.gz", DAY, "CRUST1.0, UCSD/IGPP (Laske et al. 2013)")
if (!file.exists(file.path(cr_dir, "crust1.bnds"))) utils::untar(f_tgz, exdir = cr_dir)
if (!file.exists(f_dem)) {
  loc <- data.frame(x = c(WIN["xmin"] - 1, WIN["xmax"] + 1), y = c(WIN["ymin"] - 1, WIN["ymax"] + 1))
  r <- elevatr::get_elev_raster(loc, prj = "EPSG:4326", z = DEM_Z, src = "aws", verbose = FALSE)
  writeRaster(rast(r), f_dem, overwrite = TRUE)
  log_data(f_dem, sprintf("AWS Terrain Tiles (Mapzen) via elevatr, zoom %d", DEM_Z), DAY, "Himalaya / Tibet window")
}

# ==============================================================================
# 05. CLEAN DATA: CRUST1.0 layers as rasters (rows from 89.5N, columns from 179.5W)
# Boundary k (km, relative to sea level, positive up): 1 top of water, 2 bottom of water, 3 bottom of ice,
# 4-6 bottoms of the three sediment layers, 7-9 bottoms of the three crystalline-crust layers (9 = Moho).
# ==============================================================================
b   <- matrix(scan(file.path(cr_dir, "crust1.bnds"), quiet = TRUE), ncol = 9, byrow = TRUE)
rho <- matrix(scan(file.path(cr_dir, "crust1.rho"), quiet = TRUE), ncol = 9, byrow = TRUE)
mk <- function(v) { r <- rast(nrows = 180, ncols = 360, xmin = -180, xmax = 180, ymin = -90, ymax = 90, crs = "EPSG:4326"); values(r) <- v; r }
B <- lapply(1:9, function(k) mk(b[, k])); names(B) <- paste0("b", 1:9)
RHO <- lapply(1:9, function(k) mk(rho[, k])); names(RHO) <- paste0("rho", 1:9)
dem <- rast(f_dem)

# ==============================================================================
# 06. SPATIAL PROCESSING: the profile
# ==============================================================================
lat_s <- seq(LINE_LAT[1], LINE_LAT[2], by = STEP_DEG)
pts <- data.frame(lon = LINE_LON, lat = lat_s)
pts$km <- c(0, cumsum(111.19 * diff(lat_s)))                            # distance along the meridian
ex <- function(r) terra::extract(r, as.matrix(pts[, c("lon", "lat")]), method = "bilinear")[, 1]
for (k in 1:9) pts[[paste0("b", k)]] <- ex(B[[k]])
for (k in 6:9) pts[[paste0("rho", k)]] <- ex(RHO[[k]])
pts$dem <- terra::extract(dem, as.matrix(pts[, c("lon", "lat")]), method = "bilinear")[, 1] / 1000    # km
pts$surface <- pts$b1                                                   # CRUST1 surface (1 degree mean)
pts$moho <- -pts$b9                                                     # depth below sea level, km
pts$crust_thk <- pts$b1 - pts$b9                                        # crustal thickness incl. water, as given

# ==============================================================================
# 07. ANALYSIS: Airy isostasy
# Root = h * rho_c / (rho_m - rho_c); Moho depth D = T0 + root. T0 is calibrated on the plains in the same window,
# the densities come from CRUST1.0 itself (thickness-weighted crystalline crust; upper-mantle density below the Moho).
# ==============================================================================
win_ext <- ext(WIN["xmin"], WIN["xmax"], WIN["ymin"], WIN["ymax"])
cells <- as.data.frame(c(B$b1, B$b2, B$b6, B$b7, B$b8, B$b9, RHO$rho6, RHO$rho7, RHO$rho8, RHO$rho9) |> crop(win_ext), xy = TRUE)
names(cells) <- c("lon", "lat", "b1", "b2", "b6", "b7", "b8", "b9", "r6", "r7", "r8", "r9")
cells$land <- cells$b1 > 0 & abs(cells$b1 - cells$b2) < 1e-6              # no water layer
cells$moho <- -cells$b9
t1 <- cells$b6 - cells$b7; t2 <- cells$b7 - cells$b8; t3 <- cells$b8 - cells$b9
cells$rho_c <- (cells$r6 * t1 + cells$r7 * t2 + cells$r8 * t3) / (t1 + t2 + t3)
land <- cells[cells$land, ]
plateau <- land[land$b1 >= 4, ]
RHO_C <- mean(plateau$rho_c); RHO_M <- mean(plateau$r9)
plains <- land[land$b1 <= PLAIN_MAX_KM, ]
T0 <- median(plains$moho)
airy <- function(h, rc = RHO_C, rm = RHO_M, t0 = T0) t0 + pmax(h, 0) * rc / (rm - rc)
land$airy <- airy(land$b1); land$resid <- land$moho - land$airy
pts$airy <- airy(pts$surface)
pts$resid <- pts$moho - pts$airy
message(sprintf("CRUST1 densities over the plateau (elevation >= 4 km): crystalline crust %.2f g/cm3, mantle %.2f g/cm3 -> root = %.1f x elevation", RHO_C, RHO_M, RHO_C / (RHO_M - RHO_C)))
message(sprintf("Reference crust T0 = %.1f km (median Moho depth of %d land cells below %.1f km elevation)", T0, nrow(plains), PLAIN_MAX_KM))
sd_resid <- sd(land$resid); r2 <- cor(land$airy, land$moho)^2
message(sprintf("%d land cells: Airy predicts the observed Moho within +/- %.1f km (1 sd), R2 = %.2f; median residual %+.1f km; share within 5 km: %.0f%%",
                nrow(land), sd_resid, r2, median(land$resid), mean(abs(land$resid) <= 5) * 100))
slope_obs <- coef(lm(moho ~ b1, data = land[land$b1 > 1, ]))[2]
message(sprintf("Observed slope of Moho depth with elevation (cells above 1 km): %.1f km/km; Airy: %.1f km/km", slope_obs, RHO_C / (RHO_M - RHO_C)))
# Profile summary
i_front <- which(pts$surface > 1)[1]; i_pl <- which(pts$surface > 4)[1]
pl_part <- pts[pts$surface >= 4, ]; sh_part <- pts[pts$surface <= PLAIN_MAX_KM & pts$km < pts$km[i_front], ]
message(sprintf("Profile: front (surface > 1 km) at %.0f km (%.1fN); plateau (> 4 km) from %.0f km (%.1fN); plains mean Moho %.1f km, plateau mean Moho %.1f km (mean elevation %.1f km)",
                pts$km[i_front], pts$lat[i_front], pts$km[i_pl], pts$lat[i_pl], mean(sh_part$moho), mean(pl_part$moho), mean(pl_part$surface)))
vis <- mean(pl_part$surface) / (mean(pl_part$surface) + mean(pl_part$moho)) * 100
message(sprintf("Of the crust's thickness (surface to Moho) under the plateau part of the profile, %.0f%% lies above sea level", vis))
res_pl <- mean(pl_part$resid); message(sprintf("Mean residual on the plateau part of the profile: %+.1f km (observed minus Airy)", res_pl))
# Sensitivity of the Airy prediction to the assumed density contrast (+/- 0.1 g/cm3 on the crust)
sens <- sapply(c(-0.1, 0.1), function(d) mean(airy(pl_part$surface, rc = RHO_C + d)))
message(sprintf("Airy Moho on the plateau: %.1f km (crust density %.2f), %.1f km (-0.1), %.1f km (+0.1); observed %.1f km", mean(pl_part$airy), RHO_C, sens[1], sens[2], mean(pl_part$moho)))
front <- pts[pts$surface > 1 & pts$surface < 4, ]; plat_s <- pts[pts$surface >= 4 & pts$km <= 900, ]; plat_n <- pts[pts$surface >= 4 & pts$km > 900, ]
res_front <- mean(front$resid); res_ps <- mean(plat_s$resid); res_pn <- mean(plat_n$resid)
message(sprintf("Residual (observed Moho minus Airy): Himalayan front %+.1f km; southern plateau (to 900 km) %+.1f km; northern plateau %+.1f km", res_front, res_ps, res_pn))
saveRDS(list(T0 = T0, RHO_C = RHO_C, RHO_M = RHO_M), file.path(proc_dir, "airy_params.rds"))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"
# Maps in Albers: relief (1.5 km) and Moho depth (CRUST1, interpolated for display)
box <- st_transform(lonlat_box(WIN["xmin"], WIN["xmax"], WIN["ymin"], WIN["ymax"], n = 120), CRS_AEA); vb <- st_bbox(box)
g <- rast(ext(vb["xmin"], vb["xmax"], vb["ymin"], vb["ymax"]), resolution = 2000, crs = CRS_AEA)
dem_p <- project(dem, g, method = "bilinear")
dem_m <- dem_p / 1000
slope <- terrain(dem_p, "slope", unit = "radians"); aspect <- terrain(dem_p, "aspect", unit = "radians")
hs <- shade(slope, aspect, angle = 40, direction = 315)
tint <- colorRamp(c("#3d7a4f", "#9bb26a", "#e4d9a0", "#c9a36b", "#8f6a45", "#b8a28f", "#f4f1ec"))
elev_norm <- pmin(pmax(values(dem_m)[, 1], 0), 7) / 7
elev_norm[is.na(elev_norm)] <- 0
rgbm <- tint(elev_norm) / 255
shade_f <- 0.55 + 0.45 * ifelse(is.na(values(hs)[, 1]), 0.7, values(hs)[, 1])
shade_f <- pmin(shade_f, 1)
cl <- function(v) pmin(pmax(v, 0), 1)
col <- rgb(cl(rgbm[, 1] * shade_f * 1.12), cl(rgbm[, 2] * shade_f * 1.12), cl(rgbm[, 3] * shade_f * 1.12))
cdf <- as.data.frame(g, xy = TRUE, na.rm = FALSE)[, 1:2]; cdf$col <- col; cdf <- cdf[!is.na(values(dem_m)[, 1]), ]

moho_p <- project(-B$b9, g, method = "bilinear")
moho_p <- mask(moho_p, project(rast(f_dem) * 0 + 1, g, method = "near"))
mdf <- as.data.frame(moho_p, xy = TRUE, na.rm = TRUE); names(mdf)[3] <- "moho"
mcont <- as.contour(moho_p, levels = c(40, 50, 60, 70)) |> st_as_sf(); mcont$lev <- as.numeric(mcont$level)
MOHO_COLS <- c("#fdf3c4", "#f3b97f", "#da7a6b", "#a63f80", "#4a1d6b")
m_lim <- c(30, 80)

line_p <- st_transform(st_sfc(st_linestring(cbind(LINE_LON, LINE_LAT)), crs = 4326), CRS_AEA)
ends <- st_coordinates(st_transform(st_sfc(st_multipoint(cbind(rep(LINE_LON, 2), LINE_LAT)), crs = 4326), CRS_AEA))
tick_km <- seq(0, max(pts$km), by = 250)
ticks_ll <- do.call(rbind, lapply(tick_km, function(k) data.frame(km = k, lon = LINE_LON, lat = LINE_LAT[1] + k / 111.19)))
ticks_p <- st_coordinates(st_transform(st_as_sf(ticks_ll, coords = c("lon", "lat"), crs = 4326), CRS_AEA))

pl <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE) |>
  filter(NAME %in% c("Kathmandu", "Lhasa", "Patna", "Varanasi", "Shigatse", "Xigaze", "Leh")) |> st_transform(CRS_AEA)
pl <- cbind(pl, st_coordinates(pl))
everest <- st_coordinates(st_transform(st_sfc(st_point(c(86.925, 27.988)), crs = 4326), CRS_AEA))

# ==============================================================================
# 09. FIGURE
# ==============================================================================
base_map <- function() list(coord_sf(xlim = c(vb["xmin"], vb["xmax"]), ylim = c(vb["ymin"], vb["ymax"]), expand = FALSE, crs = CRS_AEA, datum = NA),
                            theme_map(bg = PAPER, fg = INK, base = 9), theme(plot.margin = margin(0, 2, 0, 2), plot.title = element_text(size = 9.5, face = "bold", margin = margin(b = 3))))
line_layers <- function() list(
  geom_sf(data = line_p, colour = "white", linewidth = 1.3), geom_sf(data = line_p, colour = INK, linewidth = 0.55),
  annotate("text", x = ends[1, 1], y = ends[1, 2] - 70000, label = "A", fontface = "bold", size = 3.4, family = FONT, colour = INK),
  annotate("text", x = ends[2, 1], y = ends[2, 2] + 70000, label = "B", fontface = "bold", size = 3.4, family = FONT, colour = INK))

p_relief <- ggplot() +
  geom_raster(data = cdf, aes(x, y, fill = col)) + scale_fill_identity() +
  line_layers() +
  geom_point(aes(everest[1], everest[2]), shape = 17, size = 1.8, colour = INK) +
  annotate("text", x = everest[1] + 40000, y = everest[2] + 45000, label = "Everest", hjust = 0, size = 2.4, family = FONT, fontface = "italic", colour = INK) +
  geom_point(data = pl, aes(X, Y), size = 0.9, colour = INK) +
  geom_text(data = pl, aes(X, Y, label = NAME), nudge_x = ifelse(pl$NAME %in% c("Kathmandu", "Varanasi"), -25000, 25000), nudge_y = ifelse(pl$NAME == "Patna", -50000, 40000), hjust = ifelse(pl$NAME %in% c("Kathmandu", "Varanasi"), 1, 0), size = 2.3, family = FONT, fontface = "italic", colour = INK) +
  labs(title = "What you see: the surface") + base_map()

p_moho <- ggplot() +
  geom_raster(data = mdf, aes(x, y, fill = moho)) +
  scale_fill_gradientn(colours = MOHO_COLS, limits = m_lim, oob = scales::squish, name = "Depth to Moho (km)",
                       guide = guide_colourbar(direction = "horizontal", barwidth = unit(1.5, "in"), barheight = unit(0.09, "in"), title.position = "top", ticks.colour = INK, frame.colour = NA)) +
  geom_sf(data = mcont[mcont$lev %in% c(40, 60), ], colour = alpha("white", 0.8), linewidth = 0.25) +
  line_layers() +
  labs(title = "What you don't: the crust's base") + base_map() +
  theme(legend.position = "inside", legend.position.inside = c(0.36, 0.07), legend.title = element_text(size = 7, family = FONT), legend.text = element_text(size = 6.5, family = FONT))

# --- cross-section ---
sec <- pts
sec$top <- sec$b3                                                            # surface after water/ice (land: the CRUST1 surface)
sec_long <- data.frame(km = sec$km, top = pmax(sec$b1, sec$dem), sed = sec$b6, uc = sec$b7, mc = sec$b8, lc = sec$b9)
Y_MIN <- -86; Y_MAX <- 9
mid_x <- function(a, b) (a + b) / 2
LAYER_COLS <- c("Sediments" = "#e9d59d", "Upper crust" = "#d9a58c", "Middle crust" = "#bd7f70", "Lower crust" = "#8e5252", "Upper mantle" = "#6f7a5a")
shape <- function(upper, lower) data.frame(x = c(sec$km, rev(sec$km)), y = c(upper, rev(lower)))
polys <- rbind(
  cbind(shape(sec$b3, sec$b6), layer = "Sediments"),
  cbind(shape(sec$b6, sec$b7), layer = "Upper crust"),
  cbind(shape(sec$b7, sec$b8), layer = "Middle crust"),
  cbind(shape(sec$b8, sec$b9), layer = "Lower crust"),
  cbind(shape(sec$b9, rep(Y_MIN, nrow(sec))), layer = "Upper mantle"))
polys$layer <- factor(polys$layer, levels = names(LAYER_COLS))
airy_line <- data.frame(km = sec$km, y = -sec$airy)
# labels along the profile (positions from the profile itself)
x_front <- pts$km[i_front]; x_pl <- pts$km[i_pl]
p_sec <- ggplot() +
  geom_polygon(data = polys, aes(x, y, fill = layer), colour = NA) +
  scale_fill_manual(values = LAYER_COLS, name = NULL) +
  geom_line(data = sec, aes(km, b9), colour = "white", linewidth = 0.9) +
  geom_line(data = airy_line, aes(km, y), colour = INK, linewidth = 0.8, linetype = "22") +
  geom_ribbon(data = data.frame(km = sec$km, lo = -airy(sec$surface, rc = RHO_C - 0.1), hi = -airy(sec$surface, rc = RHO_C + 0.1)), aes(km, ymin = lo, ymax = hi), fill = INK, alpha = 0.12) +
  geom_line(data = sec_long, aes(km, top), colour = INK, linewidth = 0.5) +
  geom_hline(yintercept = 0, colour = "#2c6e9b", linewidth = 0.35, linetype = "dotted") +
  annotate("text", x = 15, y = 3.1, label = "sea level", hjust = 0, size = 2.3, family = FONT, colour = "#2c6e9b") +
  annotate("text", x = mid_x(0, x_front), y = -77, label = "Ganges plain\nIndian shield", size = 2.7, family = FONT, fontface = "bold", colour = "white", lineheight = 0.95) +
  annotate("text", x = mid_x(x_front, x_pl), y = -77, label = "Himalaya", size = 2.7, family = FONT, fontface = "bold", colour = "white") +
  annotate("text", x = mid_x(x_pl, max(pts$km)) - 150, y = -77, label = "Tibetan Plateau", size = 2.7, family = FONT, fontface = "bold", colour = "white") +
  annotate("text", x = 30, y = -84, label = "white line: Moho (CRUST1.0)     dashed: Airy prediction (grey band: \u00b10.1 g/cm\u00b3 in crust density)", hjust = 0, size = 2.3, family = FONT, colour = "white") +
  annotate("text", x = 22, y = Y_MAX - 2, label = "A", fontface = "bold", size = 3.2, family = FONT, colour = INK) +
  annotate("text", x = max(pts$km) - 22, y = Y_MAX - 2, label = "B", fontface = "bold", size = 3.2, family = FONT, colour = INK) +
  scale_x_continuous(breaks = seq(0, 1250, 250), labels = function(v) paste0(v, " km"), expand = c(0, 0)) +
  scale_y_continuous(breaks = seq(0, -80, by = -20), labels = function(v) paste0(-v, " km"), limits = c(Y_MIN, Y_MAX), expand = c(0, 0)) +
  labs(title = "Inside out: the cross-section from A to B along 86\u00b0E (vertical exaggeration about 6\u00d7)", x = NULL, y = "Depth below sea level") +
  theme_minimal(base_family = FONT, base_size = 9) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.12), linewidth = 0.25), plot.title = element_text(size = 9.5, face = "bold", colour = INK),
        axis.text = element_text(size = 7.5, colour = INK), axis.title.y = element_text(size = 7.5, colour = alpha(INK, 0.8)), legend.position = "bottom", legend.text = element_text(size = 7.5),
        legend.key.size = unit(0.7, "lines"), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# --- scatter: elevation against Moho depth, every land cell in the window ---
set.seed(15)
sc <- land
xs <- seq(0, 6, length.out = 50)
band <- data.frame(h = xs, lo = airy(xs, rc = RHO_C - 0.1), hi = airy(xs, rc = RHO_C + 0.1), mid = airy(xs))
p_sc <- ggplot(sc, aes(b1, moho)) +
  geom_ribbon(data = band, aes(h, ymin = lo, ymax = hi), inherit.aes = FALSE, fill = INK, alpha = 0.14) +
  geom_point(size = 0.55, alpha = 0.55, colour = "#a63f80") +
  geom_line(data = band, aes(h, mid), inherit.aes = FALSE, colour = INK, linewidth = 0.7, linetype = "22") +
  annotate("text", x = 0.2, y = 76, label = sprintf("%s land cells\nAiry within \u00b1%.0f km (1 sd)\nR\u00b2 = %.2f", format(nrow(sc), big.mark = ","), sd_resid, r2), hjust = 0, vjust = 1, size = 2.5, family = FONT, colour = INK, lineheight = 1) +
  scale_x_continuous(breaks = 0:6, labels = function(v) paste0(v, " km")) + scale_y_continuous(limits = c(20, 80), labels = function(v) paste0(v, " km")) +
  labs(title = "Every land cell: elevation and Moho depth", x = "CRUST1 elevation", y = "Depth to Moho") +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.12), linewidth = 0.25), plot.title = element_text(size = 8.8, face = "bold", colour = INK),
        axis.text = element_text(size = 7.2, colour = INK), axis.title = element_text(size = 7.3, colour = alpha(INK, 0.8)), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

wrapfun <- function(s, w = 62) paste(unlist(lapply(strsplit(s, "\n", fixed = TRUE)[[1]], function(l) if (nchar(l) == 0) "" else paste(strwrap(l, w), collapse = "\n"))), collapse = "\n")
p_txt <- ggplot() +
  annotate("text", x = 0, y = 1, hjust = 0, vjust = 1, size = 2.4, family = FONT, colour = INK, lineheight = 1.2,
           label = wrapfun(sprintf(paste0("Plain: Moho about %.0f km down. Plateau: about %.0f km, under a surface %.1f km above the sea, so only %.0f%% of the crust's thickness stands above sea level.\n\n",
                                          "Airy isostasy with CRUST1's own densities (crust %.2f, mantle %.2f g/cm\u00b3) predicts %.0f km (%.0f\u2013%.0f for \u00b10.1 in crust density); the observed Moho is %.0f km %s it.\n\n",
                                          "Residual along the line: %+.0f km at the Himalayan front, %+.0f km on the southern plateau, %+.0f km on the northern: all within one standard deviation of the scatter (\u00b1%.0f km), so hints, not findings."),
                                   mean(sh_part$moho), mean(pl_part$moho), mean(pl_part$surface), vis, RHO_C, RHO_M, mean(pl_part$airy), sens[1], sens[2], abs(res_pl),
                                   ifelse(res_pl < 0, "shallower than", "deeper than"), res_front, res_ps, res_pn, sd_resid), 74)) +
  scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(4, 2, 2, 8))

subtitle <- sprintf(paste0("The Himalaya and Tibet are held up from below. CRUST1.0 puts the base of the crust at about %.0f km beneath the Indian plain and about %.0f km beneath the plateau, ",
                           "a root %.1f times the height it carries; simple Airy isostasy, calibrated only on the plains, reproduces the Moho depth of %.0f%% of land cells in this window to within 5 km."),
                    mean(sh_part$moho), mean(pl_part$moho), (mean(pl_part$moho) - T0) / mean(pl_part$surface), mean(abs(land$resid) <= 5) * 100)
top <- (p_relief | p_moho)
bot <- (p_sc | p_txt) + plot_layout(widths = c(1, 1.15))
combined <- (top / p_sec / bot) + plot_layout(heights = c(3.15, 2.85, 2.05)) +
  plot_annotation(
    title = "The Mountain Under the Mountain",
    subtitle = paste(strwrap(subtitle, 100), collapse = "\n"),
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                     "\nData: CRUST1.0 (Laske, Masters, Ma and Pasyanos 2013, UCSD IGPP; 1\u00b0 cells, interpolated along the line and for display); relief from AWS Terrain Tiles.",
                     "\nAiry model: root = h \u00d7 \u03c1crust / (\u03c1mantle \u2212 \u03c1crust); reference crust T0 calibrated on plains below 0.5 km; shaded band = \u00b10.1 g/cm\u00b3 in crust density.",
                     "\nA model, not a measurement: CRUST1 is itself an interpolation of seismic surveys with large errors where data are sparse, so agreement with isostasy is not independent proof.",
                     "\nMap and analysis: ", AUTHOR, "   |   Projection: Albers equal-area (24\u00b0N, 36\u00b0N; centred 84\u00b0E, 30\u00b0N)"),
    theme = theme(plot.background = element_rect(fill = PAPER, colour = NA),
                  plot.title = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
                  plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
                  plot.caption = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
                  plot.margin = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "inside_out", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(((p_relief | p_moho) / p_sec) + plot_layout(heights = c(1.15, 1)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.2)

write_metadata(
  day = DAY, theme = THEME, title = "The Mountain Under the Mountain",
  area = "Ganges plain to the Kunlun along 86E (24.5-36.5N); map window 72-96E, 20-40N",
  question = "How deep is the crust beneath the Himalaya and the Tibetan Plateau compared with the Indian shield, and how well does topography match the Airy-isostatic expectation?",
  main_data = "CRUST1.0 (Laske, Masters, Ma and Pasyanos 2013): boundaries and densities of nine layers on a 1 x 1 degree grid",
  secondary = "AWS Terrain Tiles z7 for relief and the high-resolution surface; Natural Earth populated places",
  period = "Static models (CRUST1.0 released 2013)",
  crs = "Albers equal-area (24N, 36N; 84E, 30N) for the maps; distance along 86E for the section",
  resolution = "CRUST1.0 1 degree (about 100 km); relief 1.5 km",
  packages = "terra, sf, dplyr, ggplot2, patchwork, elevatr, ragg",
  limitations = "CRUST1.0 is a 1-degree model assembled from seismic refraction, receiver-function and surface-wave data, with large uncertainty (several km on the Moho) where data are sparse, and it smooths the range, so the section's crustal boundaries are interpolated and much smoother than the real Himalayan structure; the section uses CRUST1's own surface and shows the high-resolution surface line on top. Agreement with isostasy is not independent proof, because I did not check which CRUST1 cells are directly constrained by seismic data. Airy isostasy is a simple local-compensation model; real Tibet is partly supported by the strength of the lithosphere and by dynamic and flexural effects, and the Indian plate under-thrusts the Himalaya, so a residual is expected and not an error. The reference crust T0 is calibrated on the plains of this window, which assumes they are in Airy balance; densities are CRUST1's own thickness-weighted values. One meridian (86E) crosses the arc obliquely; it is a single profile. No plate-boundary layer was used (no verified dataset)."
)
