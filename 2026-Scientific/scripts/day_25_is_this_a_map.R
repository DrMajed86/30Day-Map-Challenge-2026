# ==============================================================================
# Day 25: Is this a map?
# The Alps as 70 stacked west-east elevation profiles: no coastline, no border, no coordinates.
# Scientific question: can the geography of an entire mountain range be read from elevation profiles alone,
# and how much does a set of 70 lines throw away?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_25_is_this_a_map.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("ragg")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 25
THEME <- "Is this a map?"
N_PROF  <- 70                                   # profiles drawn
N_RANGE <- c(4890000, 5280000)                  # northing of the southern and northern profile (m, UTM 32N)
E_RANGE <- c(200000, 880000)                    # easting window (m)
STEP    <- 200                                  # sampling step along each profile (m)
VE      <- 6                                    # vertical exaggeration
# dark scheme shared with Day 24: near-black blue ground, pale lines, teal and amber accents
NIGHT <- PAL$night; WHITE <- "#ffffff"; LINE <- "#d5e7ee"; MUTED <- "#8fa6ba"; TEAL <- "#4fe6e0"; GLOW <- "#7ff5ee"; AMBER <- "#f5c542"
UTM <- "EPSG:32632"

# ==============================================================================
# 03. DATA: Copernicus DEM GLO-30 (AWS Open Data), streamed through GDAL into a 100 m UTM 32N window by scripts/day_25_fetch_dem.sh
# ==============================================================================
f_dem <- proc_path(DAY, "dem_utm32_100m.tif")
if (!file.exists(f_dem) || file.size(f_dem) < 1e6) stop("Run scripts/day_25_fetch_dem.sh first")
if (!any(grepl("dem_utm32_100m", readLines("docs/data_log.csv", warn = FALSE)))) {
  log_data(f_dem, "https://copernicus-dem-30m.s3.amazonaws.com/ (Copernicus DEM GLO-30 tiles N44-N47, E005-E013, streamed with GDAL, averaged to 100 m, UTM 32N)", DAY, "Copernicus DEM GLO-30 (ESA / Airbus; AWS Open Data), 36 tiles of 1 degree, about 1.4 GB read, only the 100 m window kept")
}
dem100 <- rast(f_dem); dem100[is.na(dem100)] <- 0
dem <- aggregate(dem100, fact = STEP / 100, fun = "mean")             # 200 m grid used for profiles and for the reconstruction test
message(sprintf("DEM window: %d x %d cells at %d m; elevation %.0f to %.0f m", ncol(dem), nrow(dem), STEP, global(dem, "min")[[1]], global(dem, "max")[[1]]))

# ==============================================================================
# 04. PROFILES AND PEAKS
# ==============================================================================
north <- seq(N_RANGE[1], N_RANGE[2], length.out = N_PROF)
xs <- seq(E_RANGE[1] + STEP / 2, E_RANGE[2] - STEP / 2, by = STEP)
prof <- sapply(north, function(y) terra::extract(dem, cbind(xs, y), method = "bilinear")[, 1])    # columns are profiles, southernmost first
prof[is.na(prof)] <- 0
message(sprintf("Profiles: %d lines, %.2f km apart, %d samples each (%.0f km)", N_PROF, diff(N_RANGE) / (N_PROF - 1) / 1000, nrow(prof), diff(E_RANGE) / 1000))

# Named summits (approximate lon/lat that I supply; the elevation is the DEM maximum within 3 km, a surface model that includes glacier ice)
PK <- data.frame(
  name = c("Mont Blanc", "Monte Rosa", "Matterhorn", "Finsteraarhorn", "Gran Paradiso", "Piz Bernina", "Ortler", "Grossglockner", "Triglav", "Jungfrau"),
  lon = c(6.8652, 7.8667, 7.6585, 8.1261, 7.2667, 9.9085, 10.5448, 12.6945, 13.8367, 7.9625),
  lat = c(45.8326, 45.9370, 45.9766, 46.5372, 45.5178, 46.3825, 46.5086, 47.0742, 46.3786, 46.5368))
pk_xy <- sf_project("EPSG:4326", UTM, as.matrix(PK[, c("lon", "lat")]))
PK$e0 <- pk_xy[, 1]; PK$n0 <- pk_xy[, 2]
pk_fix <- t(sapply(seq_len(nrow(PK)), function(i) {
  w <- crop(dem100, ext(PK$e0[i] - 3000, PK$e0[i] + 3000, PK$n0[i] - 3000, PK$n0[i] + 3000))
  m <- which.max(values(w)[, 1]); xy <- xyFromCell(w, m); c(xy[1, 1], xy[1, 2], values(w)[m, 1])
}))
PK$e <- pk_fix[, 1]; PK$n <- pk_fix[, 2]; PK$z <- pk_fix[, 3]
print(PK[, c("name", "e", "n", "z")])

# ==============================================================================
# 05. HOW MUCH DO 70 LINES THROW AWAY? Rebuild the surface from the profiles alone and compare with the DEM
# ==============================================================================
Z <- as.matrix(dem, wide = TRUE)                                      # rows north to south
row_n <- yFromRow(dem, seq_len(nrow(dem))); col_e <- xFromCol(dem, seq_len(ncol(dem)))
ci <- which(col_e >= E_RANGE[1] & col_e <= E_RANGE[2])
rebuild <- function(L) {
  ln <- seq(N_RANGE[1], N_RANGE[2], length.out = L)
  P <- sapply(ln, function(y) { r <- (max(row_n) - y) / STEP + 0.5; r0 <- floor(r); w <- r - r0; r0 <- pmin(pmax(r0, 1), nrow(Z) - 1); (1 - w) * Z[r0, ci] + w * Z[r0 + 1, ci] })   # profile values at the line positions
  inside <- which(row_n >= N_RANGE[1] & row_n <= N_RANGE[2])
  R <- matrix(NA_real_, length(inside), length(ci))
  for (k in seq_along(inside)) { y <- row_n[inside[k]]; j <- findInterval(y, ln, all.inside = TRUE); w <- (y - ln[j]) / (ln[j + 1] - ln[j]); R[k, ] <- (1 - w) * P[, j] + w * P[, j + 1] }
  T0 <- Z[inside, ci]
  err <- R - T0
  data.frame(lines = L, spacing_km = diff(N_RANGE) / (L - 1) / 1000, rmse = sqrt(mean(err^2)), mae = mean(abs(err)), within100 = 100 * mean(abs(err) <= 100),
             r2 = 1 - sum(err^2) / sum((T0 - mean(T0))^2), rmse_above3000 = sqrt(mean(err[T0 >= 3000]^2)))
}
REC <- do.call(rbind, lapply(c(10, 20, 35, 70, 140, 280), rebuild)); print(REC)
r70 <- REC[REC$lines == 70, ]

# How well does the nearest profile see each named summit? (height of the nearest profile at the summit's easting versus the summit)
seen <- t(sapply(seq_len(nrow(PK)), function(i) {
  j <- which.min(abs(north - PK$n[i])); dist_km <- abs(north[j] - PK$n[i]) / 1000
  h <- terra::extract(dem, cbind(PK$e[i], north[j]), method = "bilinear")[1, 1]
  c(dist_km, h)
}))
PK$line_km <- seen[, 1]; PK$line_z <- seen[, 2]; PK$short <- PK$z - PK$line_z
print(PK[, c("name", "z", "line_km", "line_z", "short")])
message(sprintf("Nearest profile reaches %.0f%% of a named summit's height on average (median shortfall %.0f m)", mean(100 * PK$line_z / PK$z), median(PK$short)))

# Is the highest ground recoverable? The 12 highest 5 km blocks of the DEM versus the 12 highest points on the profiles
blk <- aggregate(dem, fact = 25, fun = "max"); bv <- values(blk)[, 1]; bxy <- xyFromCell(blk, seq_len(ncell(blk)))
top_true <- order(bv, decreasing = TRUE)[1:12]
pm <- which(prof == max(prof), arr.ind = TRUE)
message(sprintf("Highest point on any profile: %.0f m; highest cell in the DEM: %.0f m", max(prof), global(dem, "max")[[1]]))

# ==============================================================================
# 06. CARTOGRAPHIC DATA PREPARATION
# One ggplot in inch coordinates: x is easting at 7.4 in per 680 km, y is northing at the same scale plus elevation x VE.
# ==============================================================================
W_IN <- 7.4; S_IN <- W_IN / (diff(E_RANGE) / 1000)                       # inches per km
base_in <- (north - N_RANGE[1]) / 1000 * S_IN                              # baseline of each profile
z_in <- function(z) pmax(z, 0) / 1000 * VE * S_IN                           # elevation as a vertical displacement
x_in <- (xs - E_RANGE[1]) / 1000 * S_IN
rows <- do.call(rbind, lapply(rev(seq_len(N_PROF)), function(i) data.frame(i = i, order = N_PROF - i + 1, x = x_in, base = base_in[i], y = base_in[i] + z_in(prof[, i]))))   # north (back) first
H_POSTER <- max(rows$y) + 0.55
message(sprintf("Poster: %.2f x %.2f in; peak relief %.2f in; row spacing %.3f in", W_IN, H_POSTER, z_in(max(prof)), diff(base_in[1:2])))

# labelled summits sit on the nearest profile
LAB <- c("Mont Blanc", "Monte Rosa", "Finsteraarhorn", "Piz Bernina", "Ortler", "Grossglockner")
pl <- PK[PK$name %in% LAB, ]
pl$x <- (pl$e - E_RANGE[1]) / 1000 * S_IN
pl$j <- sapply(pl$n, function(v) which.min(abs(north - v)))
pl$y <- base_in[pl$j] + z_in(pl$line_z)
pl$lab <- sprintf("%s  %s m", pl$name, format(round(pl$z, -1), big.mark = ","))
# one landform read from the lines: the Po plain
feat_xy <- sf_project("EPSG:4326", UTM, rbind(c(10.1, 45.12)))
feat <- data.frame(lab = "Po plain", x = (feat_xy[, 1] - E_RANGE[1]) / 1000 * S_IN, n = feat_xy[, 2])
feat$j <- sapply(feat$n, function(v) which.min(abs(north - v)))
feat$y <- base_in[feat$j] + z_in(sapply(seq_len(nrow(feat)), function(k) terra::extract(dem, cbind(feat_xy[k, 1], north[feat$j[k]]), method = "bilinear")[1, 1]))

sb_x <- 0.05; sb_y <- -0.22
p_poster <- ggplot() +
  geom_ribbon(data = rows, aes(x = x, ymin = base, ymax = y, group = order), fill = NIGHT, colour = NA) +
  geom_path(data = rows, aes(x, y, group = order), colour = LINE, linewidth = 0.17, lineend = "round") +
  ggrepel::geom_text_repel(data = pl, aes(x, y, label = lab), nudge_y = 0.32, size = 2.1, family = FONT, fontface = "bold", colour = WHITE, segment.colour = "#c9d6e2", segment.size = 0.2, min.segment.length = 0,
                           box.padding = 0.12, point.padding = 0.02, seed = 4, bg.color = NIGHT, bg.r = 0.12, max.overlaps = Inf, direction = "both") +
  geom_point(data = pl, aes(x, y), shape = 21, size = 1.5, fill = GLOW, colour = NIGHT, stroke = 0.3) +
  ggrepel::geom_text_repel(data = feat, aes(x, y, label = lab), nudge_y = -0.14, size = 2.0, family = FONT, fontface = "italic", colour = alpha(WHITE, 0.92), segment.colour = alpha(WHITE, 0.6), segment.size = 0.2,
                           min.segment.length = 0, seed = 2, bg.color = NIGHT, bg.r = 0.12) +
  annotate("segment", x = sb_x, xend = sb_x + 100 * S_IN, y = sb_y, yend = sb_y, colour = WHITE, linewidth = 0.4) +
  annotate("text", x = sb_x, y = sb_y - 0.02, label = "100 km (west-east and north-south)", hjust = 0, vjust = 1, size = 1.9, family = FONT, colour = WHITE) +
  annotate("segment", x = sb_x + 2.6, xend = sb_x + 2.6, y = sb_y, yend = sb_y + VE * S_IN, colour = WHITE, linewidth = 0.4) +
  annotate("text", x = sb_x + 2.66, y = sb_y + 0.5 * VE * S_IN, label = sprintf("1,000 m of elevation, drawn x%d", VE), hjust = 0, vjust = 0.5, size = 1.9, family = FONT, colour = WHITE) +
  coord_fixed(xlim = c(0, W_IN), ylim = c(-0.36, H_POSTER), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(0, 0, 0, 0))

# Chart A: what 70 lines throw away
REC$hi <- REC$lines == N_PROF
p_A <- ggplot(REC, aes(lines, rmse)) +
  geom_line(colour = alpha(WHITE, 0.45), linewidth = 0.4) +
  geom_point(aes(colour = hi, size = hi)) +
  geom_text(aes(label = sprintf("%.0f m", rmse), colour = hi), vjust = -0.9, size = 2.0, family = FONT) +
  scale_colour_manual(values = c(`TRUE` = AMBER, `FALSE` = WHITE), guide = "none") + scale_size_manual(values = c(`TRUE` = 2.6, `FALSE` = 1.6), guide = "none") +
  scale_x_log10(breaks = REC$lines, labels = sprintf("%d\n%.1f km", REC$lines, REC$spacing_km), expand = expansion(mult = c(0.06, 0.1))) +
  scale_y_continuous(limits = c(0, 520), breaks = c(0, 200, 400)) +
  labs(title = "What the lines throw away", subtitle = "RMS error of the surface rebuilt from n lines, against the DEM", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = WHITE), panel.grid = element_blank(), panel.grid.major.y = element_line(colour = alpha(WHITE, 0.1), linewidth = 0.25), axis.text = element_text(colour = WHITE, size = 5.8),
        plot.title = element_text(size = 7.8, face = "bold", colour = WHITE), plot.subtitle = element_text(size = 6.0, colour = MUTED, margin = margin(b = 4)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 8, 2, 4))

# Chart B: how well the nearest line sees each named summit
PKo <- PK[order(PK$z), ]; PKo$name <- factor(PKo$name, levels = PKo$name)
p_B <- ggplot(PKo) +
  geom_segment(aes(x = line_z, xend = z, y = name, yend = name), colour = alpha(WHITE, 0.4), linewidth = 0.4) +
  geom_point(aes(line_z, name), shape = 21, fill = NIGHT, colour = WHITE, size = 1.6, stroke = 0.4) +
  geom_point(aes(z, name), colour = TEAL, size = 1.6) +
  geom_text(aes(x = 520, y = name, label = sprintf("%.1f km", line_km)), hjust = 0, size = 1.8, family = FONT, colour = MUTED) +
  scale_x_continuous(limits = c(500, 4900), breaks = c(1000, 2000, 3000, 4000), labels = function(x) format(x, big.mark = ","), expand = expansion(mult = c(0, 0.02))) +
  labs(title = "How high the nearest line sees each summit", subtitle = "filled: summit (DEM); open: nearest profile; grey: its distance", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = WHITE), panel.grid = element_blank(), panel.grid.major.x = element_line(colour = alpha(WHITE, 0.1), linewidth = 0.25), axis.text = element_text(colour = WHITE, size = 5.8),
        plot.title = element_text(size = 7.8, face = "bold", colour = WHITE), plot.subtitle = element_text(size = 6.0, colour = MUTED, margin = margin(b = 4)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 2))

# ==============================================================================
# 07. COMPOSE AND EXPORT
# ==============================================================================
subtitle <- sprintf(paste0("No coastline, no border, no coordinates: %d west-east elevation profiles, %.2f km apart, from the French Alps to the Julian Alps, each drawn over the ones behind it. ",
                           "The Po plain and the great massifs are all still there. Rebuilding the whole surface from the lines alone is off by %.0f m RMS (R-squared %.2f) and puts %.0f%% of the ground within 100 m, ",
                           "but the nearest line sees a named summit at only %.0f%% of its height on average, because summits are narrower than the line spacing."),
                    N_PROF, diff(N_RANGE) / (N_PROF - 1) / 1000, r70$rmse, r70$r2, r70$within100, mean(100 * PK$line_z / PK$z))
combined <- (p_poster / (p_A | p_B)) + plot_layout(heights = c(H_POSTER, 1.85)) +
  plot_annotation(
    title    = "Seventy Lines Make the Alps",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: Copernicus DEM GLO-30 (ESA, Airbus; AWS Open Data), 36 one-degree tiles, 5-14 E, 44-48 N, averaged to 100 m and then 200 m in UTM 32N (EPSG:32632). ",
                                           "Profiles: bilinear samples every 200 m along ", N_PROF, " lines of constant northing from ", format(N_RANGE[1], big.mark = ","), " to ", format(N_RANGE[2], big.mark = ","), " m; elevation is drawn as a vertical displacement x", VE, " at the same scale as the ground distance, with the northernmost line at the back. ",
                                           "Rebuild test: linear interpolation between n evenly spaced lines for every 200 m cell between the first and last line, compared with the DEM. ",
                                           "Summit positions are approximate coordinates I supplied; heights are the DEM maximum within 3 km. The DEM is a surface model that includes glacier ice, and averaging its 30 m cells to 100 m and 200 m lowers narrow summits (they read tens to about 200 m below their surveyed heights). ",
                                           "Lines of constant UTM northing, not of latitude, so they tilt by up to about 1 degree from true east-west across the window."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = NIGHT, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = WHITE, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(WHITE, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(WHITE, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "is_this_a_map", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_poster, DAY, THEME, bg = NIGHT, fg = "#f2f2ee")

write_metadata(
  day = DAY, theme = THEME, title = "Seventy Lines Make the Alps",
  area = "Western and central Alps, about 5-14 E and 44-48 N (UTM 32N window 200-880 km E, 4,880-5,290 km N)",
  question = "Can the geography of an entire mountain range be read from elevation profiles alone, and how much does a set of 70 lines throw away?",
  main_data = "Copernicus DEM GLO-30 (ESA / Airbus), AWS Open Data bucket copernicus-dem-30m, 36 tiles streamed with GDAL",
  secondary = "none",
  period = "DEM acquired 2011-2015 (TanDEM-X era), as published",
  crs = "EPSG:32632 (WGS 84 / UTM zone 32N)",
  resolution = "30 m source cells averaged to 100 m, then 200 m for profiles; 70 profiles sampled every 200 m",
  packages = "terra, sf, ggplot2, ggrepel, patchwork, ragg; GDAL command line",
  limitations = paste(sprintf("The DEM is a surface model (it includes glacier ice, forest canopy and buildings) and averaging 30 m cells to 100 m and 200 m lowers narrow summits: named summits read tens to about 200 m below their surveyed heights, and the nearest profile reaches only %.0f%% of a summit's height on average.", mean(100 * PK$line_z / PK$z)),
                      "Summit coordinates are approximate positions I supplied from general knowledge; the heights are the DEM maximum within 3 km, not published elevations.",
                      "Profiles follow UTM northing lines (they tilt by up to about 1 degree from true east-west) and the window straddles UTM zones 32 and 33, so scale distortion at the far east edge is about 0.1%.",
                      "Vertical exaggeration x6 is an artistic choice; row spacing is true to scale. The reconstruction test uses linear interpolation between lines, which is only one way to rebuild a surface, and is judged against the same 200 m DEM (so it ignores detail below 200 m).",
                      "'Is this a map?' is a design question, answered here only with the reconstruction and summit-visibility measures; the poster itself carries no coordinates, which is the point."))
