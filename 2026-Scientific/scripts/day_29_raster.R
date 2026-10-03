# ==============================================================================
# Day 29: Raster
# September Arctic sea-ice concentration in the 25 km pixels of the passive-microwave record, 1979 versus 2024.
# Scientific question: how much September sea-ice cover has the Arctic lost between 1979 and 2024, and where?
# Data are fetched first by:  bash scripts/day_29_fetch_nsidc.sh
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_29_raster.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("data.table", "ragg", "patchwork")
library(data.table); library(patchwork)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 29
THEME <- "Raster"
Y0 <- 1979; Y1 <- 2024; YLAST <- 2026
ICE <- 150                                       # 15 percent, in the files' tenths of a percent: the extent threshold
POLE <- 2510; COAST <- 2530; LAND <- 2540        # flag codes in the GeoTIFFs
PAPER <- PAL$paper; INK <- PAL$ink; MUTE <- PAL$mute
OCEAN <- "#08203a"; LANDC <- "#4b5058"; HOLE <- "#8a94a0"
COL_ICE <- c(OCEAN, "#1d4e7e", "#4f86b8", "#a9cbe6", "#f4f9ff")       # open water to full ice
COL_CHG <- c("#06182e", "#1d4e7e", "#6a9fcb", "#dbe7f1", "#f1cfa0", "#d9822b")   # -100 to +100 points
ZWIN <- 10                                       # zoom window, cells per side

# ==============================================================================
# 03. DATA: NSIDC Sea Ice Index v4.0 monthly September concentration GeoTIFFs and the published extent table
# ==============================================================================
DD <- raw_path("polar_ocean", "nsidc_g02135")
fs <- sprintf("%s/N_%d09_concentration_v4.0.tif", DD, Y0:YLAST)
if (!all(file.exists(fs)) || !file.exists(file.path(DD, "N_09_extent_v4.0.csv"))) stop("run  bash scripts/day_29_fetch_nsidc.sh  first")
if (!file.exists(proc_path(DAY, ".logged"))) {
  dir.create(dirname(proc_path(DAY, ".logged")), recursive = TRUE, showWarnings = FALSE)
  log_data(DD, "https://noaadata.apps.nsidc.org/NOAA/G02135/north/monthly/geotiff/09_Sep/N_{1979..2026}09_concentration_v4.0.tif", DAY, "NOAA/NSIDC Sea Ice Index v4.0 (G02135), Northern Hemisphere September concentration, 48 GeoTIFFs of 25 km pixels, 31 MB")
  log_data(file.path(DD, "N_09_extent_v4.0.csv"), "https://noaadata.apps.nsidc.org/NOAA/G02135/north/monthly/data/N_09_extent_v4.0.csv", DAY, "Published September extent and area series (million km2), used to check my own pixel counts")
  file.create(proc_path(DAY, ".logged"))
}
st <- rast(fs); names(st) <- paste0("y", Y0:YLAST)
message("Stack: ", paste(dim(st), collapse = " x "), ", cell ", paste(res(st), collapse = " x "), " m, CRS ", crs(st, describe = TRUE)$code, " (", crs(st, describe = TRUE)$name, ")")
M <- values(st)                                  # cells x years, integer codes
ca <- values(cellSize(st[[1]], unit = "km", transform = TRUE))[, 1]   # true area of each pixel, km2: 25 x 25 km only at 70 N, 386-664 km2 across the grid
message(sprintf("Pixel area on the ground: %.0f-%.0f km2 (nominal 625)", min(ca), max(ca)))
flags <- table(M[M > 1000]); print(flags)
conc <- M; conc[conc > 1000] <- NA               # tenths of a percent, NA where a flag
is_land <- rowSums(M == LAND | M == COAST) > 0
stopifnot(all(M[is_land, ] %in% c(LAND, COAST)))
message("Land/coast cells (the same in every year): ", sum(is_land))

# ==============================================================================
# 04. EXTENT AND AREA FROM THE PIXELS, CHECKED AGAINST THE PUBLISHED SERIES
# ==============================================================================
pub <- fread(file.path(DD, "N_09_extent_v4.0.csv")); setnames(pub, trimws(names(pub)))
pub[, src := trimws(source_dataset)]
ice <- (M >= ICE & M <= 1000) | M == POLE         # NSIDC counts the pole hole as ice-covered in extent
ext_px  <- colSums(ice * ca) / 1e6                              # million km2, pole hole counted as ice
ext_px2 <- colSums((M >= ICE & M <= 1000) * ca) / 1e6             # pole hole not counted
area_px <- colSums(ifelse(M <= 1000 & M >= ICE, M / 1000, 0) * ca, na.rm = TRUE) / 1e6
chk <- data.table(year = Y0:YLAST, ext_px, ext_px2, area_px)[pub, on = "year"]
message(sprintf("Extent from pixels vs published: max |diff| %.2f M km2 with pole hole counted as ice (%.2f without); mean diff %+.3f (%+.3f without)",
                max(abs(chk$ext_px - chk$extent)), max(abs(chk$ext_px2 - chk$extent)), mean(chk$ext_px - chk$extent), mean(chk$ext_px2 - chk$extent)))
message(sprintf("Area (15%%+ pixels, concentration-weighted) vs published area: max |diff| %.2f, mean %+.3f", max(abs(chk$area_px - chk$area)), mean(chk$area_px - chk$area)))
message("Published series changes source dataset: ", paste(pub[, .(first = min(year), last = max(year)), by = src][, sprintf("%s %d-%d", src, first, last)], collapse = "; "))
e0 <- pub[year == Y0, extent]; e1 <- pub[year == Y1, extent]; emin <- pub[which.min(extent)]
message(sprintf("Published extent: %d %.2f, %d %.2f M km2 (%.2f lost, %.0f%%); record low %d %.2f; %d %.2f", Y0, e0, Y1, e1, e0 - e1, 100 * (e0 - e1) / e0, emin$year, emin$extent, YLAST, pub[year == YLAST, extent]))
fit <- lm(extent ~ year, pub); sl <- coef(fit)[2] * 10; se <- summary(fit)$coefficients[2, 2] * 10
ref <- pub[year %in% 1981:2010, mean(extent)]
message(sprintf("Linear trend %d-%d: %.2f +/- %.2f M km2 per decade (naive standard error), %.1f%% of the 1981-2010 mean (%.2f) per decade; r2 %.2f", Y0, YLAST, sl, se, 100 * sl / ref, ref, summary(fit)$r.squared))

# ==============================================================================
# 05. THE TWO MAPS AND THE CHANGE
# ==============================================================================
c0 <- conc[, paste0("y", Y0)]; c1 <- conc[, paste0("y", Y1)]
m0 <- M[, paste0("y", Y0)];    m1 <- M[, paste0("y", Y1)]
ocean <- !is_land
pole_any <- (m0 == POLE | m1 == POLE) & ocean
both <- ocean & !pole_any & !is.na(c0) & !is.na(c1)
lost  <- both & c0 >= ICE & c1 < ICE
gain  <- both & c0 < ICE & c1 >= ICE
kept  <- both & c0 >= ICE & c1 >= ICE
dchg  <- (c1 - c0) / 10                                                    # percentage points, 2024 minus 1979
message(sprintf("Cells: lost ice (>=15%% in %d, <15%% in %d) %d = %s km2; gained %d; ice in both %d; open in both %d; pole hole in either year %d (%d in %d, %d in %d)",
                Y0, Y1, sum(lost), format(round(sum(ca[lost])), big.mark = ","), sum(gain), sum(kept), sum(both & c0 < ICE & c1 < ICE), sum(pole_any),
                sum(m0 == POLE), Y0, sum(m1 == POLE), Y1))
message(sprintf("Mean concentration change over cells that had ice in %d: %+.1f points; cells that lost at least 50 points: %d", Y0, mean(dchg[both & c0 >= ICE]), sum(both & dchg <= -50)))
mean_c0 <- mean(c0[ocean & c0 >= ICE & !is.na(c0)]) / 10; mean_c1 <- mean(c1[ocean & c1 >= ICE & !is.na(c1)]) / 10
message(sprintf("Mean concentration inside the ice edge: %.0f%% in %d, %.0f%% in %d", mean_c0, Y0, mean_c1, Y1))

# frame: every cell that held 15%+ ice in any September, plus a margin
xy <- xyFromCell(st, seq_len(ncell(st)))
ice01 <- (m0 >= ICE & m0 <= 1000) | (m1 >= ICE & m1 <= 1000)
HALF <- 3000000
out01 <- ice01 & (abs(xy[, 1]) > HALF | abs(xy[, 2]) > HALF)
message(sprintf("Frame cuts %d ice pixels (15%%+) of %d in %d or %d (%.2f%%), %.0f thousand km2", sum(out01), sum(ice01), Y0, Y1, 100 * mean(out01[ice01]), sum(ca[out01]) / 1000))
message(sprintf("Ice (15%%+) in %d or %d lies within %.0f km of the frame centre along an axis; frame half-width %.0f km", Y0, Y1, max(abs(xy[ice01, ])) / 1000, HALF / 1000))
# where the loss is: share of lost area by longitude sector
lp0 <- crds(project(vect(xy[lost, , drop = FALSE], crs = crs(st)), "EPSG:4326"))
pac <- abs(lp0[, 1]) >= 90                      # 90 E east through 180 to 90 W: the Pacific half
sh_pac <- sum(ca[lost][pac]) / sum(ca[lost])
sh_atl <- sum(ca[lost][abs(lp0[, 1]) < 60]) / sum(ca[lost])
message(sprintf("Share of lost area at longitudes 90 E through 180 to 90 W: %.0f%%; within 60 W-60 E: %.0f%%", 100 * sh_pac, 100 * sh_atl))
df <- data.table(x = xy[, 1], y = xy[, 2], m0, m1, c0 = c0 / 10, c1 = c1 / 10, d = dchg, land = is_land, pole0 = m0 == POLE, pole1 = m1 == POLE, both, kept)
df <- df[abs(x) <= HALF + 25000 & abs(y) <= HALF + 25000]
df[, `:=`(c0p = ifelse(land | pole0, NA, c0), c1p = ifelse(land | pole1, NA, c1))]
df[, dd := ifelse(both, d, NA_real_)]
df[, open_both := both & c0 < 15 & c1 < 15]

# zoom window: a 10 x 10 cell block, all ocean and data in both years, with the most mid-concentration cells in 2024 (the ice edge)
ix <- xyFromCell(st, seq_len(ncell(st)))
cx <- sort(unique(ix[, 1])); cy <- sort(unique(ix[, 2]))
best <- NULL
for (x0 in cx[cx >= -HALF & cx <= HALF - ZWIN * 25000]) for (y0 in cy[cy >= -HALF & cy <= HALF - ZWIN * 25000]) {
  b <- df[x >= x0 & x < x0 + ZWIN * 25000 & y >= y0 & y < y0 + ZWIN * 25000]
  if (nrow(b) != ZWIN * ZWIN || !all(b$both)) next
  sc <- sum(b$c1 > 15 & b$c1 < 85) + sum(b$c0 > 60) - 0.5 * abs(sum(b$c1 > 15) - sum(b$c1 < 15))
  if (is.null(best) || sc > best$sc) best <- list(x0 = x0, y0 = y0, sc = sc)
}
zb <- df[x >= best$x0 & x < best$x0 + ZWIN * 25000 & y >= best$y0 & y < best$y0 + ZWIN * 25000]
zc <- c(mean(range(zb$x)), mean(range(zb$y)))
zll <- vect(matrix(zc, ncol = 2), crs = crs(st)) |> project("EPSG:4326") |> crds()
message(sprintf("Zoom window centre %.1f N, %.1f E (%d x %d cells = %d km square): mean %d concentration %.0f%%, %d %.0f%%", zll[2], zll[1], ZWIN, ZWIN, ZWIN * 25, Y0, mean(zb$c0), Y1, mean(zb$c1)))

# graticule in the grid's projection
gr <- function() {
  lat <- do.call(rbind, lapply(c(70, 80), function(la) { l <- seq(-180, 180, length.out = 361); data.frame(g = paste0("lat", la), lon = l, lat = la) }))
  lon <- do.call(rbind, lapply(seq(-180, 150, by = 30), function(lo) data.frame(g = paste0("lon", lo), lon = lo, lat = seq(66, 89.5, length.out = 40))))
  d <- rbind(lat, lon); p <- crds(project(vect(as.matrix(d[, c("lon", "lat")]), crs = "EPSG:4326"), crs(st)))
  data.table(g = d$g, x = p[, 1], y = p[, 2])
}
G <- gr()[abs(x) <= HALF * 1.05 & abs(y) <= HALF * 1.05]
lp <- crds(project(vect(rbind(c(-135, 70), c(-135, 80)), crs = "EPSG:4326"), crs(st)))
ringlab <- data.table(lab = c("70°N", "80°N"), x = lp[, 1], y = lp[, 2])
ringlab <- ringlab[abs(x) < HALF & abs(y) < HALF]

# ==============================================================================
# 06. PANELS
# ==============================================================================
theme_r <- function(base = 8.5) theme_void(base_size = base, base_family = FONT) +
  theme(text = element_text(colour = INK), plot.title = element_text(size = 9.6, face = "bold", margin = margin(b = 1)),
        plot.subtitle = element_text(size = 7.2, margin = margin(b = 3)), plot.margin = margin(0, 3, 0, 3),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA),
        legend.position = "bottom", legend.title = element_text(size = 7), legend.text = element_text(size = 6.6), legend.margin = margin(t = 1))
frame <- function() list(
  geom_path(data = G[grepl("^lat", g)], aes(x, y, group = g), colour = alpha("white", 0.35), linewidth = 0.18),
  geom_path(data = G[grepl("^lon", g)], aes(x, y, group = g), colour = alpha("white", 0.22), linewidth = 0.15),
  coord_fixed(xlim = c(-HALF, HALF), ylim = c(-HALF, HALF), expand = FALSE))
base_conc <- function(col, ttl, sub, box = TRUE) {
  g <- ggplot() +
    geom_raster(data = df[!is.na(get(col))], aes(x, y, fill = get(col))) +
    geom_raster(data = df[land == TRUE], aes(x, y), fill = LANDC) +
    geom_raster(data = df[get(if (col == "c0p") "pole0" else "pole1") == TRUE], aes(x, y), fill = HOLE) +
    frame() +
    scale_fill_gradientn(colours = COL_ICE, limits = c(0, 100), name = "ice concentration (%)", breaks = c(0, 15, 50, 100),
                         guide = guide_colourbar(title.position = "top", barwidth = unit(1.55, "in"), barheight = unit(0.08, "in"), ticks.colour = INK, ticks.linewidth = 0.4, frame.colour = NA)) +
    labs(title = ttl, subtitle = sub) + theme_r()
  if (box) g <- g + annotate("rect", xmin = best$x0 - 12500, xmax = best$x0 + ZWIN * 25000 - 12500, ymin = best$y0 - 12500, ymax = best$y0 + ZWIN * 25000 - 12500, fill = NA, colour = "#f1a43a", linewidth = 0.5)
  g
}
mk_sub <- function(y) sprintf("extent %.2f million km²", pub[year == y, extent])
pA <- base_conc("c0p", sprintf("A  September %d", Y0), mk_sub(Y0))
pB <- base_conc("c1p", sprintf("B  September %d", Y1), mk_sub(Y1), box = FALSE)
lostn <- sum(lost); lostkm <- sum(ca[lost]) / 1e6
pC <- ggplot() +
  geom_raster(data = df[open_both == TRUE], aes(x, y), fill = "#e7ebef") +
  geom_raster(data = df[both == TRUE & open_both == FALSE], aes(x, y, fill = dd)) +
  geom_raster(data = df[land == TRUE], aes(x, y), fill = LANDC) +
  geom_raster(data = df[(pole0 | pole1) & land == FALSE], aes(x, y), fill = HOLE) +
  geom_raster(data = df[land == FALSE & !(pole0 | pole1) & is.na(dd)], aes(x, y), fill = HOLE) +
  geom_path(data = G[grepl("^lat", g)], aes(x, y, group = g), colour = alpha(INK, 0.25), linewidth = 0.18) +
  annotate("rect", xmin = best$x0 - 12500, xmax = best$x0 + ZWIN * 25000 - 12500, ymin = best$y0 - 12500, ymax = best$y0 + ZWIN * 25000 - 12500, fill = NA, colour = "#f1a43a", linewidth = 0.5) +
  coord_fixed(xlim = c(-HALF, HALF), ylim = c(-HALF, HALF), expand = FALSE) +
  scale_fill_gradientn(colours = COL_CHG, limits = c(-100, 100), breaks = c(-100, -50, 0, 50, 100), name = "change, 2024 minus 1979 (points)",
                       guide = guide_colourbar(title.position = "top", barwidth = unit(1.55, "in"), barheight = unit(0.08, "in"), ticks.colour = INK, ticks.linewidth = 0.4, frame.colour = NA)) +
  labs(title = "C  What changed", subtitle = sprintf("%s pixels (%.2f million km²) lost ice", format(lostn, big.mark = ","), lostkm)) + theme_r()
pD <- ggplot(zb, aes(x, y)) +
  geom_tile(aes(fill = d), width = 25000, height = 25000, colour = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%+.0f", d), colour = d < -45), size = 2.9, family = FONT) +
  scale_colour_manual(values = c(`TRUE` = "white", `FALSE` = INK), guide = "none") +
  scale_fill_gradientn(colours = COL_CHG, limits = c(-100, 100), guide = "none") +
  coord_fixed(expand = FALSE) +
  labs(title = "D  One window: 10 x 10 pixels", subtitle = sprintf("250 km square near %.0f°N; number = change, points", zll[2])) +
  theme_r() + theme(legend.position = "none", panel.border = element_rect(colour = "#f1a43a", fill = NA, linewidth = 0.8))

ser <- copy(pub)[, hl := year %in% c(Y0, Y1)]
pE <- ggplot(ser, aes(year, extent)) +
  geom_smooth(method = "lm", se = FALSE, colour = alpha(INK, 0.55), linewidth = 0.4, linetype = "dashed", formula = y ~ x) +
  geom_line(colour = "#1d4e7e", linewidth = 0.5) +
  geom_point(aes(colour = hl, size = hl)) +
  geom_text(data = ser[year == Y0], aes(label = sprintf("%d: %.2f", year, extent)), vjust = 0.5, hjust = 1.25, size = 2.4, family = FONT, colour = INK) +
  geom_text(data = ser[year == Y1], aes(label = sprintf("%d: %.2f", year, extent)), vjust = -2.4, hjust = 0.9, size = 2.4, family = FONT, colour = INK) +
  geom_text(data = ser[year == emin$year], aes(label = sprintf("lowest, %d: %.2f", year, extent)), vjust = 1.9, hjust = 0.5, size = 2.4, family = FONT, colour = INK) +
  annotate("text", x = 1979.5, y = 3.45, hjust = 0, vjust = 0.5, size = 2.3, family = FONT, colour = INK, lineheight = 1.3,
           label = sprintf("%.2f to %.2f million km² (%.0f%% less)\ntrend %.2f ± %.2f per decade\n(%.1f%% of the 1981-2010 mean)\ninside the ice edge, mean\nconcentration %.0f%% to %.0f%%\nmean change where ice\nin %d: %.0f points",
                           e0, e1, 100 * (e0 - e1) / e0, sl, se, 100 * sl / ref, mean_c0, mean_c1, Y0, mean(dchg[both & c0 >= ICE]))) +
  scale_colour_manual(values = c(`TRUE` = "#d9822b", `FALSE` = "#1d4e7e"), guide = "none") + scale_size_manual(values = c(`TRUE` = 1.6, `FALSE` = 0.7), guide = "none") +
  scale_x_continuous(breaks = seq(1980, 2020, 10), expand = expansion(add = c(8, 1.5))) +
  scale_y_continuous(limits = c(2.1, 8.6), breaks = 3:8) +
  labs(title = "E  September extent, 1979 to 2026", subtitle = "published series, million km²; dashed line = least-squares trend", x = NULL, y = NULL) +
  theme_minimal(base_size = 8, base_family = FONT) +
  theme(text = element_text(colour = INK), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 9.6, face = "bold", margin = margin(b = 1)), plot.subtitle = element_text(size = 7.2, margin = margin(b = 3)),
        axis.text = element_text(size = 7, colour = alpha(INK, 0.8)), plot.margin = margin(0, 6, 0, 3),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA))

# ==============================================================================
# 07. COMPOSE
# ==============================================================================
SQ <- (8 - 0.4 - 0.2) / 3                       # width of each map in the top row, inches
H1 <- SQ + 0.95; H2 <- 3.7
subtitle <- sprintf("September is the month of least ice. In %d the 25 km pixels held %.2f million km² of ice-covered ocean; in %d, %.2f: %.2f million km² (%.0f%%) fewer. %.0f%% of the pixels that lost their ice lie on the Pacific half of the ocean (90°E east to 90°W), only %.0f%% between 60°W and 60°E.",
                    Y0, e0, Y1, e1, e0 - e1, 100 * (e0 - e1) / e0, 100 * sh_pac, 100 * sh_atl)
caption_data <- paste0("Data: NOAA/NSIDC Sea Ice Index v4.0 (G02135, Fetterer et al.), monthly September sea-ice concentration GeoTIFFs and published extent table, 1979-2026; ",
  "passive-microwave concentration on the 25 km NSIDC polar stereographic grid (true square pixels, native projection, centred at 45°W, true scale at 70°N), grid and land mask of the product (no Natural Earth overlay). ",
  sprintf("The frame (±3,000 km) cuts %d of the %s ice pixels of the two years, isolated pixels in the far south. ", sum(out01), format(sum(ice01), big.mark = ",")), "Extent: pixels of 15% concentration or more; the series changes source dataset between years (NSIDC-0051 and NSIDC-0803), which I did not harmonise. ",
  sprintf("From the pixels (true ground area of each, 386-664 km² across the grid) I get the published September area to within %.2f million km² and the extent to within %.2f (pole hole counted as ice; the extent gap is not explained), so I plot the published series. ", max(abs(chk$area_px - chk$area)), max(abs(chk$ext_px - chk$extent))),
  sprintf("Pole hole: %d pixels without data in %d and %d in %d (grey), left out of the change map; %d pixels are masked in at least one of the two years. ", sum(m0 == POLE), Y0, sum(m1 == POLE), Y1, sum(pole_any)),
  "A 25 km pixel gives concentration, not thickness or age; values near the coast and at the ice edge are less reliable, and melt ponds and thin ice lower the estimated concentration in summer. ",
  sprintf("One September per year is a monthly mean and does not separate weather from trend; the dashed line is an ordinary least-squares fit (naive standard error, ±%.2f). Orange box marks the window in D.", se))
bottom <- (pD | pE) + plot_layout(widths = c(1, 1.3))
combined <- ((pA | pB | pC) / bottom) + plot_layout(heights = c(H1, H2)) +
  plot_annotation(
    title = "Arctic Sea Ice in 25 km Pixels",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n", paste(strwrap(caption_data, 168), collapse = "\n"), "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "raster", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((pA | pB) / (pC | pD), DAY, THEME, bg = PAPER, fg = PAL$ink)

# ==============================================================================
# 08. METADATA
# ==============================================================================
write_metadata(
  day = DAY, theme = THEME, title = "Arctic Sea Ice in 25 km Pixels",
  area = "Arctic Ocean and marginal seas, centred on the pole (frame half-width about 3,000 km)",
  question = "How much September sea-ice cover has the Arctic lost between 1979 and 2024, and where?",
  main_data = "NOAA/NSIDC Sea Ice Index v4.0 (G02135), monthly September concentration GeoTIFFs 1979-2026 (25 km), and the published September extent table",
  secondary = "None; land and pole hole come from the product's own flags",
  period = "September 1979-2026 (maps: 1979 and 2024)", crs = "NSIDC Sea Ice Polar Stereographic North (the product's grid; Hughes 1980 ellipsoid, 70 N true scale, 45 W), not EPSG:3413 as the plan said",
  resolution = "25 km pixels (304 x 448 grid)", packages = "terra, data.table, ggplot2, patchwork, ragg",
  limitations = paste0("Concentration, not thickness or age; monthly means; 15% extent threshold; pole hole of ", sum(m0 == POLE), " pixels in 1979 and ", sum(m1 == POLE), " in 2024 left out of the change map; published series changes source dataset (NSIDC-0051 to NSIDC-0803) and I did not harmonise it; trend is a naive least-squares fit; coastal and melt-season pixels are less reliable; flag codes (2510 pole hole, 2530 coast, 2540 land) were read from a third-party description and match the pixel counts"))
