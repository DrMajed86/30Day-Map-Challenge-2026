# ==============================================================================
# Day 26: Water
# Where the Aral Sea went: JRC Global Surface Water transitions (1984-1999 versus 2000-2021) set against the 1960 shoreline
# (the 53.4 m level of the 1960 sea, read from the Copernicus DEM).
# Scientific question: how much of the former Aral Sea bed has switched from permanent water to land since 1984?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_26_water.R
# (first: bash scripts/day_26_fetch_dem.sh)
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("ragg", "ggrepel")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 26
THEME <- "Water"
CRS_AEA <- "+proj=aea +lat_0=44 +lon_0=60 +lat_1=41 +lat_2=47 +datum=WGS84 +units=m +no_defs"
LEVEL_1960 <- 53.4                    # m, water level of the Aral Sea in 1960 (Applied Water Science 2012, doi 10.1007/s13201-012-0048-z); 68,000 km2 then
LEVEL_SENS <- c(-1.5, 1.5)            # DEM and the 1960 survey use different vertical datums: test the level +/- 1.5 m
SEED <- c(59.5, 45.0)                 # a point in the middle of the old sea (lon, lat)
PAPER <- "#f5f0e4"; INK <- "#2a2218"
# JRC transition classes (1984-1999 versus 2000-2021) and the colours used
CLS <- data.frame(code = 0:10,
  name = c("No water", "Permanent", "New permanent", "Lost permanent", "Seasonal", "New seasonal", "Lost seasonal", "Seasonal to permanent", "Permanent to seasonal", "Ephemeral permanent", "Ephemeral seasonal"),
  col = c("#eee6d2", "#0b2f73", "#14869f", "#dc9a45", "#8fb9e3", "#7fd0d6", "#ecc88c", "#2f66b0", "#4a78c4", "#cfd9d8", "#dfe3d6"), stringsAsFactors = FALSE)
COL_DRY60 <- "#cdbb8c"                # land inside the 1960 shoreline that GSW sees as dry already in 1984-1999

# ==============================================================================
# 03. DATA
# ==============================================================================
f_dem <- proc_path(DAY, "dem_aea_100m.tif"); f_tr <- proc_path(DAY, "transitions_aea_100m.tif")
if (!file.exists(f_tr) || !file.exists(proc_path(DAY, ".dem_done"))) stop("Run scripts/day_26_fetch_dem.sh first")
log_once <- function(file, source, note) if (!any(grepl(basename(file), readLines("docs/data_log.csv", warn = FALSE), fixed = TRUE))) log_data(file, source, DAY, note)
log_once("transitions_aral_57_63E_43_47p5N.tif", "https://storage.googleapis.com/global-surface-water/downloads2021/transitions/transitions_{50E,60E}_50Nv1_4_2021.tif (window 57-63 E, 43-47.5 N read with GDAL)", "JRC Global Surface Water v1.4 transitions, 1984-1999 versus 2000-2021 (Pekel et al. 2016), two 10-degree tiles, window kept")
log_once("dem_aea_100m.tif", "https://copernicus-dem-30m.s3.amazonaws.com/ (Copernicus DEM GLO-30 tiles N43-N47, E057-E062, streamed with GDAL, averaged to 100 m, Albers equal-area)", "Copernicus DEM GLO-30 (ESA / Airbus; AWS Open Data), 30 tiles, about 1.2 GB read, 100 m window kept")
dem <- rast(f_dem); dem[dem == -9999] <- NA
tr <- rast(f_tr); names(tr) <- "cls"
stopifnot(all(dim(dem)[1:2] == dim(tr)[1:2]))
CELL_KM2 <- prod(res(tr)) / 1e6                                       # 100 m x 100 m, equal-area projection
message(sprintf("Window %d x %d cells of %.0f m = %.0f x %.0f km", ncol(tr), nrow(tr), res(tr)[1], ncol(tr) * res(tr)[1] / 1e3, nrow(tr) * res(tr)[1] / 1e3))

# ==============================================================================
# 04. ANALYSIS
# ==============================================================================
seed_xy <- sf_project("EPSG:4326", CRS_AEA, matrix(SEED, 1))
seed_cell <- cellFromXY(dem, seed_xy)
sea_mask <- function(level) {
  m <- dem <= level
  p <- patches(m, directions = 4, zeroAsNA = TRUE)
  p == p[seed_cell][[1]]
}
sea <- lapply(c(0, LEVEL_SENS) + LEVEL_1960 * c(1, 1, 1), sea_mask)     # central level, then the two datum-sensitivity levels
names(sea) <- c("central", "low", "high")
sea[["low"]] <- sea_mask(LEVEL_1960 + LEVEL_SENS[1]); sea[["high"]] <- sea_mask(LEVEL_1960 + LEVEL_SENS[2])
area_of <- function(m) sum(values(m) == 1, na.rm = TRUE) * CELL_KM2
A_sea <- sapply(sea, area_of)
message(sprintf("1960 sea read from the DEM (connected area below %.1f m): %.0f km2 (%.1f m: %.0f; %.1f m: %.0f); published 1960 area 68,000 km2",
                LEVEL_1960, A_sea["central"], LEVEL_1960 + LEVEL_SENS[1], A_sea["low"], LEVEL_1960 + LEVEL_SENS[2], A_sea["high"]))
mask60 <- sea[["central"]]

trv <- values(tr)[, 1]; m60 <- values(mask60)[, 1] == 1; m60[is.na(m60)] <- FALSE
dv <- values(dem)[, 1]
# area by transition class: whole window, and inside the 1960 shoreline
T_all <- tapply(rep(CELL_KM2, length(trv)), factor(trv, levels = 0:10), sum); T_all[is.na(T_all)] <- 0
T_60  <- tapply(rep(CELL_KM2, sum(m60)), factor(trv[m60], levels = 0:10), sum); T_60[is.na(T_60)] <- 0
CT <- data.frame(code = 0:10, name = CLS$name, window_km2 = as.numeric(T_all), sea60_km2 = as.numeric(T_60)); print(CT)
perm_e1 <- c(1, 3, 8)                                                  # permanent water in 1984-1999
perm_e2 <- c(1, 2, 7)                                                  # permanent water in 2000-2021
P1_60 <- sum(T_60[as.character(perm_e1)]); P2_60 <- sum(T_60[as.character(perm_e2)])
lost3 <- T_60["3"]; lost6 <- T_60["6"]; dry_before <- T_60["0"] + T_60["9"] + T_60["10"]
message(sprintf("Inside the 1960 shoreline (%.0f km2): permanent water in 1984-1999 %.0f km2 (%.0f%%), in 2000-2021 %.0f km2 (%.0f%%); lost permanent %.0f km2; lost seasonal %.0f km2; no water in either epoch %.0f km2 (%.0f%%)",
                sum(T_60), P1_60, 100 * P1_60 / sum(T_60), P2_60, 100 * P2_60 / sum(T_60), lost3, lost6, T_60["0"], 100 * T_60["0"] / sum(T_60)))
message(sprintf("Of the permanent water of 1984-1999 inside the 1960 shoreline, %.0f%% is no longer permanent water (lost %.0f%%, turned seasonal %.0f%%)", 100 * (1 - P1_60 * 0 - (T_60["1"] + 0) / P1_60), 100 * T_60["3"] / P1_60, 100 * T_60["8"] / P1_60))
# the same numbers for the other two shoreline levels
sens <- do.call(rbind, lapply(names(sea), function(k) { mm <- values(sea[[k]])[, 1] == 1; mm[is.na(mm)] <- FALSE; tt <- tapply(rep(CELL_KM2, sum(mm)), factor(trvs <- trv[mm], levels = 0:10), sum); tt[is.na(tt)] <- 0
  data.frame(level = k, sea_km2 = sum(tt), perm_e1 = sum(tt[as.character(perm_e1)]), lost_perm_pct = 100 * tt["3"] / sum(tt[as.character(perm_e1)]), still_perm_pct_of_sea = 100 * sum(tt[as.character(perm_e2)]) / sum(tt), dry_before_pct_of_sea = 100 * tt["0"] / sum(tt)) }))
print(sens)

# depth below the 1960 level of land that is dry today: when did each depth band dry?
dry_now <- m60 & trv %in% c(0, 3, 6, 9, 10) & is.finite(dv)
depth <- LEVEL_1960 - dv
state <- ifelse(trv %in% c(3, 6), "dried 1984-2021", "dry already in 1984-1999")
bands <- c(0, 2, 5, 10, 15, 20, 25, 30, 60)
bl <- cut(depth[dry_now], bands, right = FALSE)
DB <- as.data.frame(table(band = bl, state = state[dry_now])); DB$km2 <- DB$Freq * CELL_KM2
print(DB)

# ==============================================================================
# 05. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
tr2 <- aggregate(tr, 2, "modal"); dem2 <- aggregate(dem, 2, "mean"); m60_2 <- aggregate(mask60, 2, "modal")
cl2 <- values(tr2)[, 1]; cl2[is.na(cl2)] <- 0
in60 <- values(m60_2)[, 1] == 1; in60[is.na(in60)] <- FALSE
base_col <- CLS$col[match(cl2, CLS$code)]
base_col[cl2 == 0 & in60] <- COL_DRY60
# relief shading for the land (the bed is almost flat, so the vertical scale is strongly exaggerated)
dz <- dem2 * 30
sl <- terrain(dz, v = "slope", unit = "radians"); asp <- terrain(dz, v = "aspect", unit = "radians")
hs <- values(shade(sl, asp, angle = 40, direction = 300))[, 1]; hs[is.na(hs)] <- sin(40 * pi / 180)
f <- pmin(1.12, pmax(0.82, 1 + 0.9 * (hs - sin(40 * pi / 180))))
land <- !(cl2 %in% c(1, 2, 4, 5, 7, 8))
f[!land] <- 1 + 0.25 * (f[!land] - 1)
rgbm <- col2rgb(base_col)
hex <- rgb(pmin(255, rgbm[1, ] * f), pmin(255, rgbm[2, ] * f), pmin(255, rgbm[3, ] * f), maxColorValue = 255)
img <- matrix(hex, nrow = nrow(tr2), ncol = ncol(tr2), byrow = TRUE)
ex <- ext(tr2); xl <- c(xmin(ex), xmax(ex)); yl <- c(ymin(ex), ymax(ex))

# 1960 shoreline: outline of the connected area below 53.4 m (islands inside are kept as rings)
pol <- as.polygons(m60_2, dissolve = TRUE); pol <- st_as_sf(pol); pol <- pol[pol[[1]] == 1, ]
polys <- st_cast(st_make_valid(st_simplify(st_geometry(pol), dTolerance = 300)), "POLYGON", warn = FALSE)
ring_km2 <- function(m) abs(sum(m[-nrow(m), 1] * m[-1, 2] - m[-1, 1] * m[-nrow(m), 2])) / 2 / 1e6
shore_df <- do.call(rbind, lapply(seq_along(polys), function(i) {
  cc <- st_coordinates(polys[i]); do.call(rbind, lapply(split(seq_len(nrow(cc)), cc[, "L1"]), function(ix) {
    m <- cc[ix, c("X", "Y")]; ex <- cc[ix[1], "L1"] == 1
    if (ring_km2(m) < if (ex) 100 else 60) NULL else data.frame(x = m[, 1], y = m[, 2], g = paste(i, cc[ix[1], "L1"]))   # drop slivers and small ponds, keep the shore and the large islands
  }))
}))
# graticule and places
grat <- do.call(rbind, c(lapply(58:62, function(l) { p <- sf_project("EPSG:4326", CRS_AEA, cbind(l, seq(43, 47.7, length.out = 60))); data.frame(x = p[, 1], y = p[, 2], g = paste("lon", l)) }),
                         lapply(44:47, function(l) { p <- sf_project("EPSG:4326", CRS_AEA, cbind(seq(56.5, 63.5, length.out = 60), l)); data.frame(x = p[, 1], y = p[, 2], g = paste("lat", l)) })))
glab <- rbind(data.frame(lab = paste0(58:62, "°E"), t = sf_project("EPSG:4326", CRS_AEA, cbind(58:62, 43.05)), kind = "lon"),
              data.frame(lab = paste0(44:47, "°N"), t = sf_project("EPSG:4326", CRS_AEA, cbind(58, 44:47)), kind = "lat"))
names(glab)[2:3] <- c("x", "y")
pp <- st_read("data/raw/europe_africa/natural_earth/ne_10m_populated_places/ne_10m_populated_places.shp", quiet = TRUE)
pp <- pp[pp$NAME %in% c("Muynoq", "Aral", "Qunghirot"), ]
pxy <- sf_project("EPSG:4326", CRS_AEA, st_coordinates(pp)); places <- data.frame(name = ifelse(pp$NAME == "Aral", "Aralsk", pp$NAME), x = pxy[, 1], y = pxy[, 2])
lk <- suppressWarnings(st_read("data/raw/europe_africa/natural_earth/ne_10m_lakes/ne_10m_lakes.shp", quiet = TRUE)); lk <- lk[!is.na(lk$name) & lk$name %in% c("North Aral Sea"), ]
lxy <- sf_project("EPSG:4326", CRS_AEA, st_coordinates(suppressWarnings(st_centroid(st_geometry(lk))))); lakes <- data.frame(name = lk$name, x = lxy[, 1], y = lxy[, 2])

p_map <- ggplot() +
  annotation_raster(img, xmin = xl[1], xmax = xl[2], ymin = yl[1], ymax = yl[2], interpolate = FALSE) +
  geom_path(data = grat, aes(x, y, group = g), colour = alpha(INK, 0.22), linewidth = 0.15, linetype = "22") +
  geom_path(data = shore_df, aes(x, y, group = g), colour = INK, linewidth = 0.3) +
  geom_text(data = glab[glab$kind == "lon", ], aes(x, y + 6e3, label = lab), size = 1.9, family = FONT, colour = alpha(INK, 0.7), vjust = 0) +
  geom_text(data = glab[glab$kind == "lat", ], aes(xl[1] + 5e3, y + 4e3, label = lab), size = 1.9, family = FONT, colour = alpha(INK, 0.7), hjust = 0, vjust = 0) +
  geom_point(data = places, aes(x, y), shape = 21, size = 1.2, fill = PAPER, colour = INK, stroke = 0.4) +
  ggrepel::geom_text_repel(data = places, aes(x, y, label = name), size = 2.2, family = FONT, fontface = "bold", colour = INK, bg.color = alpha(PAPER, 0.8), bg.r = 0.12, nudge_x = -1.2e4, nudge_y = -1.2e4, seed = 3, min.segment.length = 0.1) +
  geom_text(data = lakes, aes(x, y, label = name), size = 2.0, family = FONT, fontface = "italic", colour = alpha(PAPER, 0.95)) +
  annotate("text", x = mean(xl) - 2.5e4, y = mean(yl) - 4e4, label = sprintf("permanent water of 1984-1999\nthat is land today:\n%s km2", format(round(T_60["3"], -2), big.mark = ",")), size = 2.8, family = FONT, fontface = "bold", colour = "#3b2606", lineheight = 1.0) +
  annotate("segment", x = xl[1] + 15e3, xend = xl[1] + 115e3, y = yl[2] - 15e3, yend = yl[2] - 15e3, colour = INK, linewidth = 0.4) +
  annotate("text", x = xl[1] + 15e3, y = yl[2] - 21e3, label = "100 km", hjust = 0, vjust = 1, size = 2.0, family = FONT, colour = INK) +
  coord_fixed(xlim = xl, ylim = yl, expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), panel.border = element_rect(colour = INK, fill = NA, linewidth = 0.3), plot.margin = margin(0, 0, 0, 0))

# side panel: what happened to the 1960 sea, class by class (km2 and share of the 1960 sea)
sea_km2 <- sum(T_60)
SP <- data.frame(
  lab = c("Still permanent water, 2000-2021", "Permanent water turned seasonal", "Other seasonal or new water", "Permanent water lost since 1984-1999", "Seasonal water lost", "Dry in both periods (or ephemeral)"),
  km2 = c(sum(T_60[c("1", "2", "7")]), T_60["8"], sum(T_60[c("4", "5")]), T_60["3"], T_60["6"], sum(T_60[c("0", "9", "10")])),
  col = c(CLS$col[2], CLS$col[9], CLS$col[5], CLS$col[4], CLS$col[7], COL_DRY60))
stopifnot(abs(sum(SP$km2) - sea_km2) < 1)
SP$pct <- 100 * SP$km2 / sea_km2; SP$y <- rev(seq_len(nrow(SP))) * 0.46 + 1.3
p_side <- ggplot(SP) +
  geom_rect(aes(xmin = 0, xmax = 0.17, ymin = y - 0.13, ymax = y + 0.13, fill = col), colour = alpha(INK, 0.35), linewidth = 0.15) +
  geom_text(aes(0.25, y + 0.06, label = lab), hjust = 0, vjust = 0, size = 2.0, family = FONT, colour = INK) +
  geom_text(aes(0.25, y - 0.03, label = sprintf("%s km2   %.0f%%", format(round(km2, -1), big.mark = ","), pct)), hjust = 0, vjust = 1, size = 2.1, family = FONT, fontface = "bold", colour = INK) +
  annotate("text", x = 0, y = 5.2, label = sprintf("%s km2", format(round(sea_km2, -2), big.mark = ",")), hjust = 0, vjust = 1, size = 5.2, family = FONT, fontface = "bold", colour = INK) +
  annotate("text", x = 0, y = 4.72, label = "inside the 1960 shoreline,\nread from the DEM at 53.4 m\n(published area: 68,000 km2)", hjust = 0, vjust = 1, size = 2.0, family = FONT, colour = alpha(INK, 0.8), lineheight = 1.0) +
  annotate("text", x = 0, y = 1.0, label = sprintf("Of the permanent water of 1984-1999 inside\nthe shoreline (%s km2), %.0f%% was\npermanent water no longer in 2000-2021.", format(round(P1_60, -2), big.mark = ","), 100 * T_60["3"] / P1_60 + 100 * T_60["8"] / P1_60 * 0 ), hjust = 0, vjust = 1, size = 2.0, family = FONT, colour = INK, lineheight = 1.05) +
  scale_fill_identity() + coord_cartesian(xlim = c(0, 2.3), ylim = c(0, 5.3), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 4))

# depth chart: land inside the 1960 shoreline that is dry today, by depth below the 1960 level
DB$band_lab <- factor(sub(",", "-", gsub("[\\[\\)]", "", as.character(DB$band))), levels = unique(sub(",", "-", gsub("[\\[\\)]", "", as.character(DB$band)))))
DB <- DB[as.character(DB$band) != "[30,60)", ]
DB$state <- factor(DB$state, levels = c("dry already in 1984-1999", "dried 1984-2021"))
p_depth <- ggplot(DB, aes(band_lab, km2, fill = state)) +
  geom_col(width = 0.72) +
  geom_text(data = aggregate(km2 ~ band_lab, DB, sum), aes(band_lab, km2, label = format(round(km2, -2), big.mark = ",")), inherit.aes = FALSE, vjust = -0.5, size = 1.9, family = FONT, colour = INK) +
  scale_fill_manual(values = c("dry already in 1984-1999" = COL_DRY60, "dried 1984-2021" = CLS$col[4]), name = NULL) +
  scale_y_continuous(labels = function(x) format(x, big.mark = ","), expand = expansion(mult = c(0, 0.14))) +
  labs(title = "The shallow rim dried first", subtitle = "km2 of the 1960 sea that is land today, by depth below the 1960 level (m); water that remains lies deeper than 30 m or in the western trough", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid = element_blank(), panel.grid.major.y = element_line(colour = alpha(INK, 0.08), linewidth = 0.25), axis.text = element_text(colour = INK, size = 6.0),
        legend.position = c(0.2, 0.8), legend.key.size = unit(0.12, "in"), legend.text = element_text(size = 6.0), plot.title = element_text(size = 7.8, face = "bold", colour = INK),
        plot.subtitle = element_text(size = 6.0, colour = alpha(INK, 0.7), margin = margin(b = 4)), plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 4))

# ==============================================================================
# 06. COMPOSE AND EXPORT
# ==============================================================================
MAP_W <- 5.0; MAP_H <- MAP_W * diff(yl) / diff(xl)
subtitle <- sprintf(paste0("Landsat records show that of the %s km2 of permanent water that the Aral Sea held in 1984-1999 within its 1960 shoreline, %.0f%% was land in 2000-2021 (%s km2 lost outright). ",
                           "Only %.0f%% of the 1960 sea is permanent water in 2000-2021, and %.0f%% shows no lasting water at all in 1984-2021, so it had dried before the record begins. ",
                           "The 1960 shoreline is the %.1f m contour of a satellite elevation model; it encloses %s km2, close to the published 68,000 km2 (%s to %s km2 if the datum is off by %.1f m)."),
                    format(round(P1_60, -2), big.mark = ","), 100 * T_60["3"] / P1_60, format(round(T_60["3"], -2), big.mark = ","), 100 * sum(T_60[c("1", "2", "7")]) / sea_km2, 100 * sum(T_60[c("0", "9", "10")]) / sea_km2,
                    LEVEL_1960, format(round(A_sea["central"], -2), big.mark = ","), format(round(A_sea["low"], -2), big.mark = ","), format(round(A_sea["high"], -2), big.mark = ","), abs(LEVEL_SENS[1]))
combined <- ((p_map | p_side) + plot_layout(widths = c(MAP_W, 2.3))) / p_depth + plot_layout(heights = c(MAP_H, 1.75))
combined <- combined +
  plot_annotation(
    title    = "Where the Aral Sea Went",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: JRC Global Surface Water v1.4 transitions (Pekel et al. 2016; European Commission Joint Research Centre), 1984-1999 versus 2000-2021 Landsat epochs, 30 m, mode-resampled to 100 m; Copernicus DEM GLO-30 (ESA, Airbus; AWS Open Data) averaged to 100 m; Natural Earth for place and lake names; 1960 water level 53.4 m and area 68,000 km2 from Applied Water Science 2012 (doi 10.1007/s13201-012-0048-z). ",
                                           "Shoreline: the connected area at or below 53.4 m around a point in the old sea, in Albers equal-area (central meridian 60 E). Soviet height datums differ from the DEM's, so the level is uncertain by about 1.5 m. ",
                                           "'Lost permanent' is permanent water in 1984-1999 and no water in 2000-2021; the record starts in 1984, so the sea that had already dried by then cannot be dated. ",
                                           "Depths are metres below 53.4 m on land that is dry today (DEM on a dry bed, which dust, salt crusts and dune cover can alter by metres), so cells still under water are left out. The relief shading is exaggerated 30 times."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "water", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map, DAY, THEME, bg = PAPER, fg = PAL$ink)

write_metadata(
  day = DAY, theme = THEME, title = "Where the Aral Sea Went",
  area = "Aral Sea basin, 435 x 460 km window (about 57-63 E, 43-47.1 N)",
  question = "How much of the former Aral Sea bed has switched from permanent water to land since 1984?",
  main_data = "JRC Global Surface Water v1.4 transitions (Pekel et al. 2016), 30 m, 1984-1999 versus 2000-2021",
  secondary = "Copernicus DEM GLO-30 (the 1960 shoreline as the 53.4 m contour and bed depths); Natural Earth populated places and lakes (names only)",
  period = "1984-2021 (two epochs: 1984-1999, 2000-2021); 1960 shoreline from published level",
  crs = CRS_AEA,
  resolution = "30 m source, mode- and mean-resampled to 100 m (analysis) and 200 m (drawing)",
  packages = "terra, sf, ggplot2, ggrepel, patchwork, ragg; GDAL command line",
  limitations = paste("GSW's record begins in 1984 and compares two epochs, so it cannot show when water was lost within an epoch, and the part of the sea that had dried before 1984 (about 27% of the 1960 area here) cannot be dated.",
                      sprintf("The 1960 shoreline is the connected area at or below %.1f m in the Copernicus DEM (EGM2008 heights), a different vertical datum from the Soviet survey: it gives %s km2 against a published 68,000 km2, and %s to %s km2 for a datum shift of 1.5 m, which changes the dry-before-1984 share between %.0f%% and %.0f%% of the sea but leaves the loss of permanent water at about 83%%.",
                              LEVEL_1960, format(round(A_sea["central"]), big.mark = ","), format(round(A_sea["low"]), big.mark = ","), format(round(A_sea["high"]), big.mark = ","), sens$dry_before_pct_of_sea[sens$level == "low"], sens$dry_before_pct_of_sea[sens$level == "high"]),
                      "The 1960 level (53.4 m) and area (68,000 km2) come from a secondary paper (Applied Water Science 2012), not from a primary survey I could check.",
                      "Bed depths use the DEM on land that is dry today; dust, salt crusts and dunes alter the bed surface, and the DEM is a surface model acquired 2011-2015. Cells still under water are excluded from the depth chart because the DEM then gives the water surface, not the bed.",
                      "Classes 9 and 10 (ephemeral) are grouped with dry land. The window also holds other water (Amu Darya delta lakes, Syr Darya wetlands) that is outside the 1960 shoreline and not counted."))
