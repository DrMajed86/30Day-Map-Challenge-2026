# ==============================================================================
# Day 23: Taste
# Where Arabica coffee's climate envelope holds today, and how much of it an ensemble of five climate models
# (SSP2-4.5, 2041-2060) removes.
# Scientific question: which regions currently meet Arabica's climatic envelope, and how much suitable area
# is projected to be lost by mid-century?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_23_taste.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("ragg")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 23
THEME <- "Taste"

# Rule-based envelope (documented in the caption and the metadata sheet):
#   mean annual temperature 18-23 C  (optimum 18-23 C: Camargo 1985 and Teketay 1999, as quoted by Frontiers in Plant Science 2020, doi 10.3389/fpls.2020.01113)
#   annual precipitation 1200-2500 mm (a deliberately broad band over the values reported in the sources I read: 1200-1800, 1250-2500, 1400-2000, 1500-2500 mm)
#   coldest-month mean minimum >= 5 C (MY screening choice, not from a source: keeps out frost-prone subtropical cells)
T_LO <- 18; T_HI <- 23; P_LO <- 1200; P_HI <- 2500; TMIN_LO <- 5
LAT_LIM <- 35                                   # analysis window from the plan: 35 S to 35 N
GCMS <- c("ACCESS-CM2", "MRI-ESM2-0", "MIROC6", "CanESM5", "IPSL-CM6A-LR")   # five of the 10-arcmin WorldClim CMIP6 downscaled sets
SSP <- "245"; PERIOD <- "2041-2060"
VOTE_STABLE <- 4; VOTE_LOST <- 1                # stable: >= 4 of 5 models keep a cell suitable; lost: <= 1 of 5
R_E <- 6371008.8
CRS_EE <- sprintf("+proj=eqearth +lon_0=0 +R=%f +units=m +no_defs", R_E)
PAPER <- "#f6f1e6"; INK <- "#2a1d14"
COL <- c(stable = "#4a2c1b", uncertain = "#a77a50", lost = "#b3212a", gain = "#5f8f6a")

# ==============================================================================
# 03. DATA: WorldClim 2.1 baseline (1970-2000) and CMIP6 downscaled futures, 10 arc-minutes
# ==============================================================================
clim_dir <- raw_path("climate", "worldclim21"); dir.create(clim_dir, recursive = TRUE, showWarnings = FALSE)
ensure_curl <- function(dest, url, note) {
  if (!file.exists(dest)) {
    message("Downloading: ", url)
    st <- system2("curl", c("-L", "-f", "-s", "-S", "-o", shQuote(dest), shQuote(url)))
    if (st != 0 || !file.exists(dest)) stop("download failed: ", url)
    log_data(dest, url, DAY, note)
  }
  invisible(dest)
}
base_zip <- file.path(clim_dir, "wc2.1_10m_bio.zip")
ensure_curl(base_zip, "https://geodata.ucdavis.edu/climate/worldclim/2_1/base/wc2.1_10m_bio.zip", "WorldClim 2.1 bioclimatic variables, 10 arc-min, 1970-2000 (Fick and Hijmans 2017)")
need_bio <- c(1, 6, 12)
for (b in need_bio) {
  f <- sprintf("wc2.1_10m_bio_%d.tif", b)
  if (!file.exists(file.path(clim_dir, f))) unzip(base_zip, files = f, exdir = clim_dir)
}
fut_file <- function(m) file.path(clim_dir, sprintf("wc2.1_10m_bioc_%s_ssp%s_%s.tif", m, SSP, PERIOD))
for (m in GCMS) ensure_curl(fut_file(m), sprintf("https://geodata.ucdavis.edu/cmip6/10m/%s/ssp%s/wc2.1_10m_bioc_%s_ssp%s_%s.tif", m, SSP, m, SSP, PERIOD),
                            sprintf("WorldClim CMIP6 downscaled bioclim, %s, SSP%s, %s, 10 arc-min", m, SSP, PERIOD))

win <- ext(-180, 180, -LAT_LIM, LAT_LIM)
cur <- rast(file.path(clim_dir, sprintf("wc2.1_10m_bio_%d.tif", need_bio))); names(cur) <- c("t", "tmin", "p"); cur <- crop(cur, win)
fut <- lapply(GCMS, function(m) { r <- rast(fut_file(m))[[need_bio]]; names(r) <- c("t", "tmin", "p"); crop(r, win) }); names(fut) <- GCMS
stopifnot(all(sapply(fut, function(r) all(dim(r) == dim(cur)))))

# ==============================================================================
# 04. ANALYSIS
# ==============================================================================
suit <- function(t, tmin, p, tlo = T_LO, thi = T_HI, plo = P_LO, phi = P_HI, fr = TMIN_LO) as.numeric(t >= tlo & t <= thi & p >= plo & p <= phi & tmin >= fr)
tv <- values(cur$t)[, 1]; tminv <- values(cur$tmin)[, 1]; pv <- values(cur$p)[, 1]
FT <- sapply(GCMS, function(m) values(fut[[m]]$t)[, 1]); FTMIN <- sapply(GCMS, function(m) values(fut[[m]]$tmin)[, 1]); FP <- sapply(GCMS, function(m) values(fut[[m]]$p)[, 1])
# only cells with data in the baseline and in all five futures are analysed (coastal cells differ between the land masks)
land <- !is.na(tv) & !is.na(tminv) & !is.na(pv) & rowSums(is.na(FT)) == 0 & rowSums(is.na(FTMIN)) == 0 & rowSums(is.na(FP)) == 0
message(sprintf("Cells with baseline data: %d; analysed in all six climates: %d", sum(!is.na(tv)), sum(land)))
area_km2 <- values(cellSize(cur$t, unit = "km"))[, 1]
S0 <- suit(tv, tminv, pv); S0[!land] <- NA
SF <- sapply(seq_along(GCMS), function(i) suit(FT[, i], FTMIN[, i], FP[, i])); colnames(SF) <- GCMS
votes <- rowSums(SF)
Tmed <- apply(FT, 1, median); Pmed <- apply(FP, 1, median); TMINmed <- apply(FTMIN, 1, median)

cls <- rep(NA_character_, length(S0))                    # stable / uncertain / lost for today's suitable cells; gain for new ones
now <- which(S0 == 1)
cls[now] <- ifelse(votes[now] >= VOTE_STABLE, "stable", ifelse(votes[now] <= VOTE_LOST, "lost", "uncertain"))
gain_i <- which(S0 == 0 & votes >= VOTE_STABLE); cls[gain_i] <- "gain"
A <- function(i) sum(area_km2[i], na.rm = TRUE) / 1e6    # million km2
res_area <- c(today = A(now), stable = A(which(cls == "stable")), uncertain = A(which(cls == "uncertain")), lost = A(which(cls == "lost")), gain = A(gain_i))
message(sprintf("Suitable today %.2f M km2; stable %.2f; uncertain %.2f; lost %.2f (%.0f%%); gain %.2f", res_area["today"], res_area["stable"], res_area["uncertain"], res_area["lost"], 100 * res_area["lost"] / res_area["today"], res_area["gain"]))
# per-model retained / lost / gained (for the spread among models)
per_model <- do.call(rbind, lapply(seq_along(GCMS), function(i) {
  f <- SF[, i]; data.frame(model = GCMS[i], suitable = A(which(f == 1)), retained = A(which(S0 == 1 & f == 1)), lost = A(which(S0 == 1 & f == 0)), gained = A(which(S0 == 0 & f == 1)), dT = weighted.mean(FT[land, i] - tv[land], area_km2[land], na.rm = TRUE))
}))
per_model$lost_pct <- 100 * per_model$lost / res_area["today"]
print(per_model)

# Why cells are lost (median future climate)
lost_i <- which(cls == "lost")
why <- ifelse(Tmed[lost_i] > T_HI, "heat", ifelse(Pmed[lost_i] < P_LO | Pmed[lost_i] > P_HI, "rain", "other"))
why_area <- tapply(area_km2[lost_i], why, sum, na.rm = TRUE) / 1e6; print(why_area)

# Sensitivity of the headline (ensemble-median climate, three runs of the envelope)
sens <- function(label, tlo = T_LO, thi = T_HI, plo = P_LO, phi = P_HI, fr = TMIN_LO) {
  s0 <- suit(tv, tminv, pv, tlo, thi, plo, phi, fr); s0[!land] <- NA
  sf <- suit(Tmed, TMINmed, Pmed, tlo, thi, plo, phi, fr)
  data.frame(setting = label, today = A(which(s0 == 1)), lost_pct = 100 * A(which(s0 == 1 & sf == 0)) / A(which(s0 == 1)), gain = A(which(s0 == 0 & sf == 1)))
}
SENS <- rbind(sens("central (18-23 C, 1200-2500 mm, Tmin >= 5 C)"), sens("narrow temperature (18-21 C)", thi = 21), sens("wide temperature (15-24 C)", tlo = 15, thi = 24),
              sens("no frost screen", fr = -99), sens("strict frost screen (Tmin >= 8 C)", fr = 8), sens("narrow rain (1500-2000 mm)", plo = 1500, phi = 2000))
print(SENS)

# Sanity check against well-known Arabica districts (approximate locations I chose; no production data are used)
REF <- data.frame(
  place = c("Jimma, Ethiopia", "Yirgacheffe, Ethiopia", "Nyeri, Kenya", "Mbale (Mt Elgon), Uganda", "Medellin, Colombia", "Varginha, Brazil", "Huehuetenango, Guatemala", "Tarrazu, Costa Rica",
            "Jazan highlands, Saudi Arabia", "Chikmagalur, India", "Tana Toraja, Indonesia", "Da Lat, Vietnam", "Blue Mountains, Jamaica", "Chanchamayo, Peru"),
  lon = c(36.83, 38.20, 36.95, 34.18, -75.57, -45.43, -91.47, -84.00, 43.10, 75.77, 119.85, 108.44, -76.65, -75.30),
  lat = c(7.67, 6.16, -0.42, 1.08, 6.25, -21.55, 15.32, 9.65, 17.25, 13.32, -3.00, 11.94, 18.08, -11.05))
s_r <- cur$t; values(s_r) <- ifelse(is.na(S0), NA, S0)
ref_cell <- extract(s_r, REF[, c("lon", "lat")])[, 2]
ref_near <- sapply(seq_len(nrow(REF)), function(i) { cc <- cellFromXY(s_r, cbind(REF$lon[i], REF$lat[i])); nb <- c(cc, adjacent(s_r, cc, directions = 8, include = FALSE)[, 2]); as.numeric(any(values(s_r)[nb, 1] == 1, na.rm = TRUE)) })
REF$cell <- ref_cell; REF$near <- ref_near
wide0 <- suit(tv, tminv, pv, 15, 24); wide_r <- cur$t; values(wide_r) <- ifelse(land, wide0, NA); REF$cell_wide <- extract(wide_r, REF[, c("lon", "lat")])[, 2]
REF$t <- extract(cur$t, REF[, c("lon", "lat")])[, 2]; REF$p <- extract(cur$p, REF[, c("lon", "lat")])[, 2]
print(REF)
message(sprintf("Reference districts inside the envelope: %d of %d at the cell, %d of %d within one cell", sum(REF$cell == 1, na.rm = TRUE), nrow(REF), sum(REF$near == 1), nrow(REF)))
message(sprintf("Wide envelope (15-24 C): %d of %d at the cell", sum(REF$cell_wide == 1, na.rm = TRUE), nrow(REF)))

# ==============================================================================
# 05. COUNTRIES: how today's suitable area fares in each country
# ==============================================================================
ne <- st_read(file.path(raw_path("global", "natural_earth"), "ne_110m_admin_0_countries.shp"), quiet = TRUE)
ne$idx <- seq_len(nrow(ne))
cid <- rasterize(vect(ne), cur$t, field = "idx"); cidv <- values(cid)[, 1]
ctab <- do.call(rbind, lapply(sort(unique(na.omit(cidv))), function(k) {
  i <- which(cidv == k & !is.na(cls) & cls != "gain")
  if (length(i) == 0) return(NULL)
  w <- tapply(area_km2[i], cls[i], sum)
  get <- function(n) if (n %in% names(w)) w[[n]] else 0
  lost_i <- i[cls[i] == "lost"]
  heat <- sum(area_km2[lost_i][Tmed[lost_i] > T_HI])
  data.frame(country = ne$ADMIN[ne$idx == k], today = sum(w) / 1e6, stable = get("stable") / 1e6, uncertain = get("uncertain") / 1e6, lost = get("lost") / 1e6, heat = heat / 1e6)
}))
ctab <- ctab[order(-ctab$today), ]
print(head(ctab, 15))

# ==============================================================================
# 06. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
code <- rep(NA_real_, length(S0)); code[land] <- 5
code[which(cls == "stable")] <- 1; code[which(cls == "uncertain")] <- 2; code[which(cls == "lost")] <- 3; code[which(cls == "gain")] <- 4
r_code <- cur$t; values(r_code) <- code
r_ee <- project(r_code, CRS_EE, method = "near", res = 15000)
map_df <- as.data.frame(r_ee, xy = TRUE, na.rm = TRUE); names(map_df)[3] <- "code"
pal_map <- c(COL[["stable"]], COL[["uncertain"]], COL[["lost"]], COL[["gain"]], "#e7dcc3")
map_df$fill <- pal_map[round(map_df$code)]

LON_MAP <- c(-115, 160)                         # the map drops the open Pacific on both sides
box <- st_set_crs(lonlat_box(LON_MAP[1], LON_MAP[2], -LAT_LIM, LAT_LIM, n = 200), NA); st_crs(box) <- 4326
frame_ee <- st_transform(box, CRS_EE)
ne_clip <- suppressWarnings(st_intersection(st_make_valid(st_geometry(ne)), st_geometry(box)))
ne_ee <- st_transform(ne_clip, CRS_EE)
bb <- st_bbox(frame_ee)
lat_y <- function(l) sf_project("EPSG:4326", CRS_EE, cbind(0, l))[, 2]
ref_xy <- sf_project("EPSG:4326", CRS_EE, as.matrix(REF[, c("lon", "lat")])); REF$x <- ref_xy[, 1]; REF$y <- ref_xy[, 2]
REF$short <- c("Jimma", "Yirgacheffe", "Nyeri", "Mbale", "Medellin", "Varginha", "Huehuetenango", "Tarrazu", "Jazan", "Chikmagalur", "Toraja", "Da Lat", "Blue Mtns", "Chanchamayo")
key_xy <- sf_project("EPSG:4326", CRS_EE, cbind(-27, -14))[1, ]
tropics <- data.frame(y = lat_y(c(-23.44, 0, 23.44)), lab = c("Tropic of Capricorn", "Equator", "Tropic of Cancer"))

# four zoom windows, each 2.2e6 m square in Equal Earth (about 20 degrees at the equator)
ZW <- data.frame(id = 1:4, name = c("Central America and Andes", "Brazil", "Eastern Africa", "Mainland Southeast Asia"), lon = c(-82, -46, 38, 102), lat = c(9, -20, 4, 16))
zc <- sf_project("EPSG:4326", CRS_EE, as.matrix(ZW[, c("lon", "lat")])); ZW$cx <- zc[, 1]; ZW$cy <- zc[, 2]; HALF <- 1.1e6
ZW$title <- paste0(ZW$id, "  ", ZW$name)
zoom_df <- do.call(rbind, lapply(seq_len(nrow(ZW)), function(i) { d <- map_df[abs(map_df$x - ZW$cx[i]) <= HALF + 2e4 & abs(map_df$y - ZW$cy[i]) <= HALF + 2e4, ]; d$panel <- ZW$title[i]; d }))
zoom_ref <- do.call(rbind, lapply(seq_len(nrow(ZW)), function(i) { d <- REF[abs(REF$x - ZW$cx[i]) <= HALF & abs(REF$y - ZW$cy[i]) <= HALF, ]; if (nrow(d)) d$panel <- ZW$title[i]; d }))
zoom_lim <- do.call(rbind, lapply(seq_len(nrow(ZW)), function(i) data.frame(panel = ZW$title[i], x = ZW$cx[i] + c(-HALF, HALF), y = ZW$cy[i] + c(-HALF, HALF))))
for (d in c("zoom_df", "zoom_ref", "zoom_lim")) { x <- get(d); x$panel <- factor(x$panel, levels = ZW$title); assign(d, x) }
zoom_box <- data.frame(xmin = ZW$cx - HALF, xmax = ZW$cx + HALF, ymin = ZW$cy - HALF, ymax = ZW$cy + HALF, id = ZW$id)

p_map <- ggplot() +
  geom_sf(data = frame_ee, fill = "#fbf8f1", colour = NA) +
  geom_raster(data = map_df, aes(x, y, fill = fill)) +
  geom_sf(data = ne_ee, fill = NA, colour = alpha(INK, 0.18), linewidth = 0.1) +
  geom_hline(data = tropics, aes(yintercept = y), colour = alpha(INK, 0.35), linewidth = 0.2, linetype = "22") +
  geom_text(data = tropics, aes(x = bb["xmin"] + 4e5, y = y, label = lab), hjust = 0, vjust = -0.5, size = 1.9, family = FONT, colour = alpha(INK, 0.6)) +
  geom_rect(data = zoom_box, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax), fill = NA, colour = INK, linewidth = 0.3) +
  geom_text(data = zoom_box, aes(x = xmin + 8e4, y = ymax - 8e4, label = id), hjust = 0, vjust = 1, size = 2.6, family = FONT, fontface = "bold", colour = INK) +
  geom_point(data = REF, aes(x, y), shape = 21, size = 1.0, fill = "white", colour = INK, stroke = 0.3) +
  annotate("point", x = key_xy[1], y = key_xy[2], shape = 21, size = 1.0, fill = "white", colour = INK, stroke = 0.3) +
  annotate("text", x = key_xy[1] + 1.8e5, y = key_xy[2], label = "14 well-known Arabica\ndistricts (approximate)", hjust = 0, size = 1.8, family = FONT, colour = alpha(INK, 0.8), lineheight = 0.95) +
  geom_sf(data = frame_ee, fill = NA, colour = INK, linewidth = 0.25) +
  scale_fill_identity() +
  coord_sf(crs = CRS_EE, xlim = c(bb["xmin"], bb["xmax"]), ylim = c(bb["ymin"], bb["ymax"]), expand = FALSE, datum = NA) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 0))
MAP_H <- 7.4 * as.numeric(bb["ymax"] - bb["ymin"]) / as.numeric(bb["xmax"] - bb["xmin"])   # inches the strip needs at 7.4 in wide

ne_path <- do.call(rbind, lapply(seq_len(nrow(ZW)), function(i) {
  g <- suppressWarnings(st_crop(st_make_valid(ne_ee), xmin = ZW$cx[i] - HALF, xmax = ZW$cx[i] + HALF, ymin = ZW$cy[i] - HALF, ymax = ZW$cy[i] + HALF))
  g <- st_cast(g, "POLYGON", warn = FALSE); g <- g[!st_is_empty(g)]
  m <- st_coordinates(g); data.frame(x = m[, "X"], y = m[, "Y"], grp = paste(i, m[, "L1"], m[, "L2"]), panel = factor(ZW$title[i], levels = ZW$title))
}))
p_zoom <- ggplot() +
  geom_blank(data = zoom_lim, aes(x, y)) +
  geom_rect(data = data.frame(panel = factor(ZW$title, levels = ZW$title)), aes(xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf), fill = "#fbf8f1") +
  geom_raster(data = zoom_df, aes(x, y, fill = fill)) +
  geom_path(data = ne_path, aes(x, y, group = grp), colour = alpha(INK, 0.3), linewidth = 0.12) +
  geom_point(data = zoom_ref, aes(x, y), shape = 21, size = 1.6, fill = "white", colour = INK, stroke = 0.4) +
  ggrepel::geom_text_repel(data = zoom_ref, aes(x, y, label = short), size = 1.9, family = FONT, colour = INK, min.segment.length = 0.1, segment.size = 0.2, box.padding = 0.25, bg.color = alpha("white", 0.7), bg.r = 0.12, seed = 7) +
  facet_wrap(~panel, nrow = 1, scales = "free") +
  scale_fill_identity() +
  coord_cartesian(expand = FALSE) +
  theme_void(base_family = FONT) +
  theme(plot.background = element_rect(fill = PAPER, colour = NA), strip.text = element_text(size = 6.3, face = "bold", colour = INK, hjust = 0, margin = margin(b = 2)),
        aspect.ratio = 1, panel.border = element_rect(colour = INK, fill = NA, linewidth = 0.25), panel.spacing = unit(0.1, "in"), plot.margin = margin(0, 0, 0, 0))

# legend strip
share <- function(x) sprintf("%.2f", x)
leg <- data.frame(x = c(0.0, 1.45, 2.9, 4.35, 5.8), fill = c(COL[["stable"]], COL[["uncertain"]], COL[["lost"]], COL[["gain"]], "#e7dcc3"),
  l1 = c("Stays suitable", "Split verdict", "Lost", "Newly suitable", "Outside the envelope"),
  l2 = c(sprintf("4-5 of 5 models, %s M km2", share(res_area["stable"])), sprintf("2-3 of 5 models, %s M km2", share(res_area["uncertain"])),
         sprintf("0-1 of 5 models, %s M km2", share(res_area["lost"])), sprintf("4-5 of 5 models, %s M km2", share(res_area["gain"])), "land, today and later"))
p_leg <- ggplot(leg) +
  geom_rect(aes(xmin = x, xmax = x + 0.13, ymin = 0.17, ymax = 0.4, fill = fill), colour = alpha(INK, 0.4), linewidth = 0.15) +
  geom_text(aes(x + 0.19, 0.4, label = l1), hjust = 0, vjust = 1, size = 2.3, family = FONT, fontface = "bold", colour = INK) +
  geom_text(aes(x + 0.19, 0.17, label = l2), hjust = 0, vjust = 0, size = 1.8, family = FONT, colour = alpha(INK, 0.75)) +
  scale_fill_identity() + coord_cartesian(xlim = c(0, 7.7), ylim = c(0.08, 0.46), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 0))

# Chart A: fate of today's suitable area in the 12 countries with the most of it
short <- c("Democratic Republic of the Congo" = "DR Congo", "United States of America" = "USA")
top <- head(ctab, 12); top$name <- ifelse(top$country %in% names(short), short[top$country], top$country)
top$name <- factor(top$name, levels = rev(top$name))
long <- rbind(data.frame(name = top$name, cls = "stable", v = top$stable), data.frame(name = top$name, cls = "uncertain", v = top$uncertain), data.frame(name = top$name, cls = "lost", v = top$lost))
long$cls <- factor(long$cls, levels = c("lost", "uncertain", "stable"))
top$lab <- sprintf("%.0f%% lost", 100 * top$lost / top$today)
p_A <- ggplot(long, aes(v, name, fill = cls)) +
  geom_col(width = 0.72) +
  geom_text(data = top, aes(x = today, y = name, label = lab), inherit.aes = FALSE, hjust = -0.08, size = 1.95, family = FONT, colour = INK) +
  scale_fill_manual(values = c(stable = COL[["stable"]], uncertain = COL[["uncertain"]], lost = COL[["lost"]]), guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.22)), labels = function(x) x) +
  labs(title = "Where the envelope lies today, and its fate", subtitle = "million km2 meeting the envelope today, 12 countries with the most (climate, not production)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid = element_blank(), panel.grid.major.x = element_line(colour = alpha(INK, 0.08), linewidth = 0.25),
        axis.text = element_text(colour = INK, size = 6.3), plot.title = element_text(size = 7.8, colour = INK, face = "bold"), plot.subtitle = element_text(size = 6.0, colour = alpha(INK, 0.7), margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Chart B: how much is lost depends on the model and on the envelope
mod_lab <- c("ACCESS-CM2" = "ACCESS-CM2", "MRI-ESM2-0" = "MRI-ESM2-0", "MIROC6" = "MIROC6", "CanESM5" = "CanESM5", "IPSL-CM6A-LR" = "IPSL-CM6A-LR")
B <- rbind(data.frame(grp = "Climate model (central envelope)", lab = per_model$model, v = per_model$lost_pct),
           data.frame(grp = "Envelope setting (median of the five models)", lab = c("central", "narrow T 18-21", "wide T 15-24", "no frost screen", "strict frost (Tmin 8)", "narrow rain 1500-2000"), v = SENS$lost_pct))
B$lab <- factor(B$lab, levels = rev(B$lab)); B$grp <- factor(B$grp, levels = unique(B$grp))
p_B <- ggplot(B, aes(v, lab)) +
  geom_vline(xintercept = 100 * res_area["lost"] / res_area["today"], colour = COL[["lost"]], linewidth = 0.35, linetype = "22") +
  geom_segment(aes(x = 0, xend = v, yend = lab), colour = alpha(INK, 0.3), linewidth = 0.3) +
  geom_point(size = 1.9, colour = INK) +
  geom_text(aes(label = sprintf("%.0f%%", v)), hjust = -0.4, size = 1.95, family = FONT, colour = INK) +
  facet_wrap(~grp, ncol = 1, scales = "free_y") +
  scale_x_continuous(limits = c(0, 100), breaks = c(0, 50, 100), labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.08))) +
  labs(title = "How much of today's area is lost", subtitle = sprintf("dashed: ensemble vote (%.0f%%)", 100 * res_area["lost"] / res_area["today"]), x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid = element_blank(), panel.grid.major.x = element_line(colour = alpha(INK, 0.08), linewidth = 0.25),
        axis.text = element_text(colour = INK, size = 6.0), strip.text = element_text(hjust = 0, size = 6.0, colour = alpha(INK, 0.85), face = "italic"), plot.title = element_text(size = 7.8, colour = INK, face = "bold"),
        plot.subtitle = element_text(size = 6.0, colour = alpha(INK, 0.7), margin = margin(b = 3)), plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# ==============================================================================
# 07. COMPOSE AND EXPORT
# ==============================================================================
lost_pct <- 100 * res_area["lost"] / res_area["today"]
subtitle <- sprintf(paste0("Arabica's climate envelope (mean annual temperature 18-23 C, 1,200-2,500 mm of rain a year, mild winters) covers %.1f million km2 of the tropics today. ",
                           "Under a middle-of-the-road scenario (SSP2-4.5, 2041-2060) %.0f%% of that area drops out in at least four of five climate models, nearly all of it to heat; %.0f%% more is contested between models. ",
                           "Single models range from %.0f%% to %.0f%% lost, and %.1f million km2 of cooler land becomes newly suitable. This is a climate screen, not a production map."),
                    res_area["today"], lost_pct, 100 * res_area["uncertain"] / res_area["today"], min(per_model$lost_pct), max(per_model$lost_pct), res_area["gain"])
combined <- (p_map / p_leg / p_zoom / (p_A | p_B)) + plot_layout(heights = c(MAP_H, 0.38, 1.95, 2.35))
combined <- combined + plot_layout() +
  plot_annotation(
    title    = "Will the Coffee Belt Survive Mid-Century?",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: WorldClim 2.1 bioclimatic variables, 1970-2000 (Fick and Hijmans 2017); WorldClim CMIP6 downscaled bioclimatic variables, SSP2-4.5, 2041-2060, five models (", paste(GCMS, collapse = ", "), "), all 10 arc-minute cells; Natural Earth 1:110m countries. ",
                                           "Envelope: temperature 18-23 C (Camargo 1985; Teketay 1999, as quoted in Frontiers in Plant Science 2020); rainfall 1,200-2,500 mm, a broad band over the ranges reported in the sources I read; coldest-month mean minimum of at least 5 C is my own screening choice. ",
                                           "Stays suitable: a suitable cell that at least four of five models keep suitable; lost: one model or none does. ",
                                           "A 10 arc-minute cell (about 18 km) averages away mountains, where coffee grows in narrow elevation bands: the envelope holds at ", sum(REF$cell == 1, na.rm = TRUE), " of ", sum(!is.na(REF$cell)), " well-known Arabica districts I picked (approximate locations; ", sum(REF$cell_wide == 1, na.rm = TRUE), " with a 15-24 C band) and misses highland districts such as Yirgacheffe, Nyeri and Tarrazu, and Saudi Arabia's irrigated Jazan terraces. ",
                                           "Soil, elevation, frost frequency, dry-season length, disease, irrigation, shade and breeding are not modelled; five models and one scenario do not span the uncertainty. Equal Earth projection; the map omits longitudes west of 115 W and east of 160 E."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "taste", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_leg / p_zoom) + plot_layout(heights = c(MAP_H, 0.38, 1.95)), DAY, THEME, bg = PAPER, fg = PAL$ink)

write_metadata(
  day = DAY, theme = THEME, title = "Will the Coffee Belt Survive Mid-Century?",
  area = "Tropics and subtropics, 35 S to 35 N, all longitudes",
  question = "Which regions currently meet Arabica's climatic envelope, and how much suitable area is projected to be lost by mid-century?",
  main_data = "WorldClim 2.1 bioclimatic variables (bio1, bio6, bio12), 1970-2000, 10 arc-minutes (Fick and Hijmans 2017), geodata.ucdavis.edu",
  secondary = "WorldClim CMIP6 downscaled bioclimatic variables, SSP2-4.5, 2041-2060, five models (ACCESS-CM2, MRI-ESM2-0, MIROC6, CanESM5, IPSL-CM6A-LR); Natural Earth 1:110m countries",
  period = "baseline 1970-2000; scenario 2041-2060 (SSP2-4.5)",
  crs = paste("Analysis in lon/lat (EPSG:4326) with spherical cell areas from terra::cellSize; map in", CRS_EE),
  resolution = "10 arc-minutes (about 18 km at the equator)",
  packages = "terra, sf, ggplot2, patchwork, ragg",
  limitations = paste("Rule-based climate envelope, not a validated model or a production map: mean annual temperature 18-23 C (Camargo 1985; Teketay 1999, as quoted by Frontiers in Plant Science 2020, doi 10.3389/fpls.2020.01113; DaMatta and Ramalho 2006 give an optimum of 18-21 C), annual rainfall 1200-2500 mm (a deliberately broad band over values I found in sources that disagree: 1200-1800, 1250-2500, 1400-2000, 1500-2500 mm; I did not locate one authoritative citation), and a coldest-month mean minimum of at least 5 C that is my own screening choice.",
                      sprintf("The envelope holds at %d of %d well-known Arabica districts (approximate locations I chose; %d with a wider 15-24 C band) and misses cool highland districts (Yirgacheffe 16.0 C, Nyeri 16.4 C, Tarrazu 15.8 C at their 10-arcmin cells) and Saudi Arabia's irrigated Jazan terraces (25.5 C, 110 mm), because a 10-arcmin cell averages away mountains.", sum(REF$cell == 1, na.rm = TRUE), sum(!is.na(REF$cell)), sum(REF$cell_wide == 1, na.rm = TRUE)),
                      "Five of the available CMIP6 models and one scenario (SSP2-4.5) do not span the uncertainty; two of the five (CanESM5, IPSL-CM6A-LR) are high-sensitivity models. Single-model losses range from 39% to 66% of today's area; the headline 45% is the share lost in at least four of five models. WorldClim's future surfaces are statistically downscaled changes added to the same baseline.",
                      "Soil, elevation, frost frequency, dry-season length, rainfall seasonality, disease (leaf rust), irrigation, shade, breeding and CO2 effects are not modelled. 'Newly suitable' land is climatically fitting only; it may be unsuitable for other reasons, or already used. Country rankings are by area meeting the climate envelope, not by coffee production (Angola, DR Congo and Zambia rank high on climate alone)."))
