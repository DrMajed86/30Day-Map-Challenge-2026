# ==============================================================================
# Day 10: Prompting only
# A warming Mediterranean, with the AI-assisted process written onto the map.
# Scientific question: how fast has the Mediterranean's summer (July-September) sea surface
# warmed since 1982, and where is it warming fastest?
# AI role: proposed the encoding and wrote the code; it generated NO data. Every number comes
# from NOAA OISST v2.1. The prompt trail printed on the map records who decided what.
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_10_prompting_only.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(parallel)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 10
THEME <- "Prompting only"

YEARS <- 1982:2025                          # 44 complete summers; 2026 is left out (near-real-time data, still preliminary)
WIN   <- c(west = -6, east = 37, south = 30, north = 46)
MIN_DAYS <- 80                              # of 92 days (1 July - 30 September) a cell needs per summer
Q_FDR <- 0.05                               # Benjamini-Hochberg false discovery rate for the trend test
CRS_MED <- "+proj=lcc +lat_1=33 +lat_2=43 +lat_0=38 +lon_0=15 +datum=WGS84 +units=m +no_defs"   # fitted to the sea

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
raw_dir  <- raw_path("polar_ocean", "oisst"); dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
proc_dir <- proc_path(DAY);                    dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir   <- raw_path("europe_africa", "natural_earth")

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# NOAA Optimum Interpolation SST v2.1 (daily, 0.25 degree), served by NOAA Physical Sciences Laboratory.
# One THREDDS NetCDF-subset request per year: July-September, Mediterranean window.
# ==============================================================================
oisst_url <- function(y) sprintf(paste0("https://psl.noaa.gov/thredds/ncss/grid/Datasets/noaa.oisst.v2.highres/sst.day.mean.%d.nc",
  "?var=sst&north=%g&south=%g&west=%g&east=%g&horizStride=1&time_start=%d-07-01T00:00:00Z&time_end=%d-09-30T00:00:00Z&accept=netcdf"),
  y, WIN["north"], WIN["south"], WIN["west"], WIN["east"], y, y)
f_year <- function(y) file.path(raw_dir, sprintf("oisst_v21_sst_JAS_%d_med.nc", y))

todo <- YEARS[!file.exists(f_year(YEARS)) | (file.exists(f_year(YEARS)) & file.size(f_year(YEARS)) < 1e5)]
if (length(todo)) {
  message(sprintf("Downloading %d summers (4 at a time, about a minute each)", length(todo)))
  options(timeout = 600)
  # Separate R worker processes (a fork crashes on macOS once graphics libraries are loaded)
  cl <- makeCluster(4)
  clusterExport(cl, c("oisst_url", "f_year", "WIN", "raw_dir"), envir = environment())
  ok <- unlist(parLapply(cl, todo, function(y) {
    options(timeout = 600)
    for (try in 1:3) {
      r <- tryCatch(utils::download.file(oisst_url(y), f_year(y), mode = "wb", quiet = TRUE), error = function(e) 1L)
      if (identical(r, 0L) && file.size(f_year(y)) > 1e5) return(TRUE)
    }
    FALSE
  }))
  stopCluster(cl)
  if (length(ok) != length(todo) || !all(ok)) stop("download failed for some summers; re-run to retry")
  log_data(raw_dir, "https://psl.noaa.gov/thredds/ncss/grid/Datasets/noaa.oisst.v2.highres/ (NOAA OISST v2.1 daily SST, via NOAA PSL THREDDS)", DAY,
           sprintf("July-September %d-%d subset to %s", min(todo), max(todo), paste(WIN, collapse = ",")))
}

# Natural Earth marine polygons are not needed: land comes from the countries layer already cached for Day 7
ne_cty <- file.path(ne_dir, "ne_10m_admin_0_countries.zip")
stopifnot(file.exists(ne_cty))

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
# Older GDAL builds (the one bundled with terra under the R 4.5 framework install, GDAL 3.8) misread these NetCDF files: they take the
# grid extent from the lon/lat "actual_range" attribute (the whole globe) instead of the subset's own axes. Nothing fails; the 173 x 65
# cells are simply stretched over 0-360 E and 91 S-91 N, so only a few cells land on the map. Read the axis variables and set the extent.
oisst_extent <- function(f) {
  ax <- function(v) suppressWarnings(values(rast(sprintf("NETCDF:\"%s\":%s", normalizePath(f), v)), mat = FALSE))
  lon <- ax("lon"); lat <- ax("lat"); lon <- ifelse(lon > 180, lon - 360, lon)
  dx <- median(diff(lon)); dy <- median(abs(diff(lat)))
  c(min(lon) - dx / 2, max(lon) + dx / 2, min(lat) - dy / 2, max(lat) + dy / 2)
}
summer_mean <- function(y) {
  r <- rast(f_year(y)); ext(r) <- oisst_extent(f_year(y)); crs(r) <- "EPSG:4326"
  n <- sum(!is.na(r)); m <- mean(r, na.rm = TRUE)
  ifel(n >= MIN_DAYS, m, NA)
}
stk <- rast(lapply(YEARS, summer_mean)); names(stk) <- YEARS
stopifnot("grid extent does not match the requested window" = all(abs(as.vector(ext(stk)) - c(WIN["west"], WIN["east"], WIN["south"], WIN["north"])) < 0.5))

# Keep the Mediterranean proper. OISST's window also holds the Black Sea (east of ~27.4E, north of 41N)
# the Atlantic west of Gibraltar (west of ~5.4W) and the Bay of Biscay (north of 43N, west of 3E);
# all are removed with this approximate rule.
xy <- xyFromCell(stk, 1:ncell(stk))
med_ok <- !((xy[, 1] > 27.4 & xy[, 2] >= 41.0) | xy[, 1] < -5.4 | (xy[, 1] < 3.0 & xy[, 2] > 43.0))
Y <- values(stk)
Y[!med_ok, ] <- NA
full <- rowSums(is.na(Y)) == 0                         # cells observed in every summer
message(sprintf("%d Mediterranean cells in the window; %d observed in all %d summers", sum(rowSums(!is.na(Y)) > 0), sum(full), length(YEARS)))

# ==============================================================================
# 06-07. ANALYSIS: Theil-Sen slope and Mann-Kendall test, cell by cell
# ==============================================================================
n <- length(YEARS)
pairs <- which(upper.tri(matrix(0, n, n)), arr.ind = TRUE)               # (i, j) with i < j
dt <- YEARS[pairs[, 2]] - YEARS[pairs[, 1]]
Yf <- Y[full, , drop = FALSE]
D  <- Yf[, pairs[, 2]] - Yf[, pairs[, 1]]                                # all pairwise differences
slope <- apply(D / rep(dt, each = nrow(D)), 1, median)                   # Theil-Sen, degC per year
S  <- rowSums(sign(D))
varS <- n * (n - 1) * (2 * n + 5) / 18                                   # no ties assumed (annual means of 92 daily values)
Z  <- (S - sign(S)) / sqrt(varS)
p  <- 2 * pnorm(-abs(Z))
q  <- p.adjust(p, method = "BH")

res <- rep(NA_real_, ncell(stk)); resq <- res
res[full] <- slope * 10; resq[full] <- q                                  # degC per decade
trend <- rast(stk[[1]]); values(trend) <- res; names(trend) <- "trend_dec"
qr <- rast(stk[[1]]); values(qr) <- resq
sig <- qr < Q_FDR

# Basin-mean summer SST (area-weighted by cos latitude, over the cells observed in every summer)
w <- cos(xy[full, 2] * pi / 180)
basin <- apply(Yf, 2, function(v) weighted.mean(v, w))
ts_df <- data.frame(year = YEARS, sst = basin)
bd <- outer(basin, basin, "-")[cbind(pairs[, 2], pairs[, 1])] / dt        # all pairwise slopes of the basin series
b_ts <- median(bd)                                                        # degC per year
b_S <- sum(sign(basin[pairs[, 2]] - basin[pairs[, 1]])); b_p <- 2 * pnorm(-abs((b_S - sign(b_S)) / sqrt(varS)))
b_int <- median(basin - b_ts * (YEARS - mean(YEARS))) # intercept at the mid-year
fit_line <- data.frame(year = range(YEARS), sst = b_int + b_ts * (range(YEARS) - mean(YEARS)))
d1 <- mean(basin[YEARS %in% 1982:1991]); d2 <- mean(basin[YEARS %in% 2016:2025])

cellv <- res[full]
q_lo <- quantile(cellv, c(0.05, 0.5, 0.95))
share_sig <- mean(resq[full] < Q_FDR) * 100
n_cells <- sum(full); n_cool <- sum(cellv <= 0); n_nonsig <- sum(resq[full] >= Q_FDR)
cool_xy <- xy[full, ][cellv <= 0 | resq[full] >= Q_FDR, , drop = FALSE]
message(sprintf("%d cells with a zero or negative trend, %d not significant at FDR %.2f; min trend %.2f C/decade", n_cool, n_nonsig, Q_FDR, min(cellv)))
if (nrow(cool_xy)) print(round(cool_xy, 2))
share_pos <- mean(cellv > 0) * 100
# Where is warming fastest? Name it from the cell coordinates
top <- which(cellv >= quantile(cellv, 0.95))
cen_top <- colMeans(xy[full, ][top, , drop = FALSE])
message(sprintf("Basin mean summer SST: %.2f C (1982-91) -> %.2f C (2016-25); Theil-Sen %.2f C/decade (MK p = %.2g)", d1, d2, b_ts * 10, b_p))
message(sprintf("Cell trends (C/decade): 5/50/95%% = %.2f / %.2f / %.2f; %.0f%% of cells warm; %.0f%% significant at FDR %.2f", q_lo[1], q_lo[2], q_lo[3], share_pos, share_sig, Q_FDR))
message(sprintf("Fastest 5%% of cells centre near %.1fE, %.1fN; max %.2f C/decade", cen_top[1], cen_top[2], max(cellv)))
# Sub-basin summary by simple longitude/latitude boxes (approximate, for the text)
reg <- function(nm, lon, lat) { k <- xy[full, 1] >= lon[1] & xy[full, 1] <= lon[2] & xy[full, 2] >= lat[1] & xy[full, 2] <= lat[2]
  data.frame(region = nm, n = sum(k), trend = mean(cellv[k])) }
regs <- rbind(reg("Gulf of Lion & Ligurian (3–10°E, 41.5–44.5°N)", c(3, 10), c(41.5, 44.5)),
              reg("Adriatic (12–20°E, 40.5°N+)", c(12, 20), c(40.5, 46)),
              reg("South-east of Crete (24–30°E, 32–35°N)", c(24, 30), c(32, 35)),
              reg("Levant coast (32–37°E)", c(32, 37), c(30, 37)),
              reg("Aegean (23–27°E, 36–41°N)", c(23, 27), c(36, 41)),
              reg("Off Tunisia & Libya (9–16°E, 31–36°N)", c(9, 16), c(31, 36)),
              reg("Alboran (west of 1°W)", c(-5.4, -1), c(35, 37.5)))
print(regs)

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"; SEA <- "#e6ecee"; LAND <- "#d9d3c4"
HEAT <- scale_pal("heat")
# Colour scale spans the 1st to 99.5th percentile of cell trends (it does not start at zero: nearly every cell is warming);
# the few cells outside take the end colours
tr_lim <- c(floor(as.numeric(quantile(cellv, 0.01)) * 10) / 10, ceiling(as.numeric(quantile(cellv, 0.995)) * 10) / 10)

cells_sf <- as.polygons(trend, aggregate = FALSE) |> st_as_sf() |> st_transform(CRS_MED)
cells_sf$sig <- as.logical(values(sig)[!is.na(values(trend)), 1])
cells_sf$trend <- cells_sf$trend_dec

land <- st_read(paste0("/vsizip/", ne_cty), quiet = TRUE) |> st_make_valid()
land <- st_transform(st_crop(land, st_bbox(c(xmin = -12, xmax = 42, ymin = 25, ymax = 50), crs = 4326)), CRS_MED)
vb <- st_bbox(st_transform(lonlat_box(-6.4, 36.9, 30.0, 45.9, n = 120), CRS_MED))

# ==============================================================================
# 09. MAP, SERIES AND PROMPT TRAIL
# ==============================================================================
p_map <- ggplot() +
  geom_rect(aes(xmin = vb["xmin"], xmax = vb["xmax"], ymin = vb["ymin"], ymax = vb["ymax"]), fill = SEA) +
  geom_sf(data = cells_sf, aes(fill = trend, alpha = sig), colour = NA) +
  scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0.38), guide = "none") +
  scale_fill_gradientn(colours = HEAT, limits = tr_lim, oob = scales::squish, name = "Summer sea-surface warming, °C per decade (1982–2025)",
                       breaks = seq(tr_lim[1], tr_lim[2], by = 0.1), labels = function(v) sprintf("%.1f", v),
                       guide = guide_colourbar(direction = "horizontal", barwidth = unit(2.4, "in"), barheight = unit(0.11, "in"),
                                               ticks.colour = INK, frame.colour = NA, title.position = "top")) +
  geom_sf(data = land, fill = LAND, colour = "white", linewidth = 0.25) +
  coord_sf(xlim = c(vb["xmin"], vb["xmax"]), ylim = c(vb["ymin"], vb["ymax"]), expand = FALSE, crs = CRS_MED, datum = NA) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(legend.position = "inside", legend.position.inside = c(0.2, 0.13), legend.text = element_text(size = 7, family = FONT), legend.title = element_text(size = 7.6, face = "bold", family = FONT, margin = margin(b = 3)),
        legend.background = element_blank(), plot.margin = margin(0, 0, 0, 0))

p_ts <- ggplot(ts_df, aes(year, sst)) +
  geom_line(colour = alpha(INK, 0.45), linewidth = 0.3) + geom_point(colour = "#a8330f", size = 1.1) +
  geom_line(data = fit_line, colour = "#a8330f", linewidth = 0.7) +
  annotate("text", x = 1983, y = max(ts_df$sst), hjust = 0, vjust = 1, size = 2.6, family = FONT, colour = INK, fontface = "bold",
           label = sprintf("+%.2f °C per decade\n(Theil–Sen, p < 0.001)", b_ts * 10)) +
  scale_x_continuous(breaks = c(1985, 2000, 2015), expand = expansion(mult = c(0.02, 0.02))) +
  scale_y_continuous(labels = function(v) paste0(v, "°")) +
  labs(title = "Mediterranean mean, July–September", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 8.6, colour = INK), axis.text = element_text(colour = INK, size = 7.5),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 2))

# Regional trend bars
reg_plot <- regs |> mutate(region = factor(region, levels = rev(region)))
p_reg <- ggplot(reg_plot, aes(trend, region)) +
  geom_col(fill = "#e08a3c", width = 0.62) +
  geom_text(aes(label = sprintf("%.2f", trend)), hjust = -0.2, size = 2.6, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(0, max(reg_plot$trend) * 1.2), expand = c(0, 0)) +
  labs(title = "Mean cell trend by area (°C/decade)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid = element_blank(), axis.text.x = element_blank(), axis.text.y = element_text(size = 6.6, colour = INK),
        plot.title = element_text(size = 8.6, colour = INK), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# --- Prompt trail: a typeset log of who decided what ---
TRAIL <- data.frame(
  who  = c("HUMAN", "HUMAN", "AI PROPOSED", "HUMAN", "AI PROPOSED", "AI CHECKED", "AI CRITIQUE", "HUMAN"),
  text = c(
    "Brief (master prompt, Day 10): use generative AI in the process, keep the science transparent, and “do not fabricate geographic data with AI”.",
    "Approved the 30-day plan and its rules: one day at a time, never invent datasets or URLs, state every limitation. Then: “continue to Day 10”.",
    "Three concepts for this theme, scored. Recommended this one although another scored higher (27 v 26): it shows new science rather than only the prompting.",
    "Approved that plan, so the concept and the NOAA OISST data source stand as proposed.",
    "Encoding: a warming ramp for the per-cell Theil–Sen trend; cells failing a Mann–Kendall test (FDR 5%) faded; basin series beside the map; conic projection fitted to the sea.",
    "Tested the NOAA subset on one summer first (2024: 65 × 173 cells, 92 days) before fetching 44. Cut the Black Sea and the Atlantic with an approximate rule (and the Bay of Biscay later).",
    "@CRITIQUE@",
    "Review of this map: no human changes yet. Open for your edits."),
  stringsAsFactors = FALSE)
TRAIL$text[TRAIL$text == "@CRITIQUE@"] <- sprintf(paste0("First render: only %d of %s cells failed the test, so the fading above shows almost nothing; a ramp starting at 0 hid the differences, ",
                                                       "so it now spans the 1st–99.5th percentile of the trends; a stray patch of the Bay of Biscay was inside the window and was cut."),
                                                n_nonsig, format(n_cells, big.mark = ","))
TRAIL$nl <- vapply(TRAIL$text, function(s) length(strwrap(s, 108)), 1L)
TRAIL$h  <- TRAIL$nl + 0.8                                   # row height in lines
TRAIL$y  <- sum(TRAIL$h) - (cumsum(TRAIL$h) - TRAIL$h / 2)   # row centres, first row at the top
who_col <- c("HUMAN" = "#2c6e9b", "AI PROPOSED" = "#a8330f", "AI CHECKED" = "#6b7480", "AI CRITIQUE" = "#a8330f")
TRAIL$wrapped <- vapply(TRAIL$text, function(s) paste(strwrap(s, 108), collapse = "\n"), "")
p_trail <- ggplot(TRAIL) +
  geom_label(aes(0, y, label = who, fill = who), hjust = 0, size = 2.1, family = FONT, fontface = "bold", colour = "white", linewidth = 0,
             label.padding = unit(0.18, "lines"), show.legend = FALSE) +
  geom_text(aes(2.75, y, label = wrapped), hjust = 0, size = 2.35, family = FONT, colour = INK, lineheight = 1.0) +
  scale_fill_manual(values = who_col) +
  scale_x_continuous(limits = c(0, 20), expand = c(0, 0)) + scale_y_continuous(limits = c(0, sum(TRAIL$h)), expand = c(0, 0)) +
  labs(title = "Prompt trail: what the AI generated, and what stayed human") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.8, face = "bold", colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(4, 2, 2, 2))

# Data-provenance strip under the trail
p_prov <- ggplot() +
  annotate("text", x = 0, y = 0.5, hjust = 0, vjust = 0.5, size = 2.45, family = FONT, colour = INK, lineheight = 1.05,
           label = paste0("Stays scientific: every temperature, trend and p-value comes from NOAA OISST v2.1 (Huang et al. 2021, doi:10.1175/JCLI-D-20-0166.1).\n",
                          "AI wrote the code, proposed the encoding and checked the results; it generated no data and no coastline.")) +
  scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 2, 0, 2))

near_gib <- cool_xy[, 1] < -4.9 & cool_xy[, 1] > -6 & cool_xy[, 2] > 36 & cool_xy[, 2] < 36.6
near_dar <- cool_xy[, 1] > 25.8 & cool_xy[, 1] < 26.2 & cool_xy[, 2] > 39.7 & cool_xy[, 2] < 40.1
where <- if (nrow(cool_xy) && all(near_gib | near_dar)) " (at the Strait of Gibraltar and the Dardanelles)" else ""
sig_txt <- if (n_nonsig == 0) { sprintf("All %s cells warm significantly (FDR 5%%)", format(n_cells, big.mark = ","))
           } else sprintf("%s of %s cells warm significantly (FDR 5%%); the other %d%s do not", format(n_cells - n_nonsig, big.mark = ","), format(n_cells, big.mark = ","), n_nonsig, where)
subtitle <- sprintf(paste0("Mean July–September sea-surface temperature of the whole Mediterranean rose from %.1f °C (1982–91) to %.1f °C (2016–25), ",
                           "%+.2f °C per decade. %s; the typical cell warms %.2f °C per decade, the middle 90%% between %.2f and %.2f. ",
                           "Fastest of the boxed areas: %s (%.2f); slowest: %s (%.2f)."),
                    d1, d2, b_ts * 10, sig_txt, q_lo[2], q_lo[1], q_lo[3],
                    sub("\\s*\\(.*", "", regs$region[which.max(regs$trend)]), max(regs$trend), sub("\\s*\\(.*", "", regs$region[which.min(regs$trend)]), min(regs$trend))

mid <- (p_ts | p_reg) + plot_layout(widths = c(1.2, 1))
combined <- (p_map / mid / p_trail / p_prov) + plot_layout(heights = c(3.4, 1.55, 2.35, 0.4)) +
  plot_annotation(
    title    = "A Warming Mediterranean, Documented",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: NOAA Optimum Interpolation SST v2.1 daily, 0.25° (NOAA Physical Sciences Laboratory); land: Natural Earth.",
                      "\nTrend = Theil–Sen slope of each cell's July–September mean (the few cells failing the Mann–Kendall test at FDR 5% are faded). Colour scale spans the 1st–99.5th percentile of cell trends;\ncells outside take the end colours. Annual means are serially correlated, so the tests are optimistic.\nBlack Sea, Atlantic and Bay of Biscay cells removed, and the area boxes drawn, by approximate longitude/latitude rules.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert conformal conic fitted to the Mediterranean"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "prompting_only", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map + theme(legend.position.inside = c(0.3, 0.13)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7)

write_metadata(
  day = DAY, theme = THEME, title = "A Warming Mediterranean, Documented",
  area = "Mediterranean Sea (6W-37E, 30-46N; Black Sea, Atlantic and Bay of Biscay cells removed by an approximate rule)",
  question = "How fast has the Mediterranean's summer (July-September) sea surface warmed since 1982, and where is it warming fastest?",
  main_data = "NOAA Optimum Interpolation SST v2.1, daily 0.25 degree (NOAA PSL THREDDS); Huang et al. 2021, doi:10.1175/JCLI-D-20-0166.1",
  secondary = "Natural Earth 1:10m countries (land)",
  period = sprintf("July-September, %d-%d (44 summers)", min(YEARS), max(YEARS)),
  crs = "Lambert conformal conic, standard parallels 33N and 43N, centred 38N 15E",
  resolution = "0.25 degree (about 25 km)",
  packages = "terra, sf, dplyr, ggplot2, patchwork, ragg, parallel",
  limitations = "OISST blends satellite and in-situ data with interpolation, 0.25 degrees, so coasts, straits and the smallest basins are coarse. Summer mean of daily values (cells need at least 80 of 92 days). The 44-point annual series is serially correlated and the Mann-Kendall test assumes no autocorrelation, so significance is optimistic; Theil-Sen slopes are robust but not corrected for changes in OISST's input sensors over the record. 2026 is excluded because its data are preliminary. The Black Sea, Atlantic and Bay of Biscay cells are removed with a longitude/latitude rule, not a polygon, and the regional bars use approximate boxes. The prompt trail records this session's decisions as they happened; the AI did not generate data."
)
