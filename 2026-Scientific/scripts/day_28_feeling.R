# ==============================================================================
# Day 28: Feeling
# How an August feels around Arabia: the air temperature on the thermometer versus wet-bulb temperature, the humid-heat
# measure that sets a physiological limit.
# Scientific question: where do heat and humidity together approach limits of human heat tolerance in an Arabian August,
# and is that the same place as the hottest air?
# Data are fetched first by:  bash scripts/day_28_fetch_power.sh
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_28_feeling.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("data.table", "jsonlite", "ragg", "ggrepel", "patchwork")
library(data.table); library(patchwork)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 28
THEME <- "Feeling"
YEARS <- 2015:2024
LCC   <- "+proj=lcc +lat_0=22 +lon_0=47 +lat_1=14 +lat_2=30 +datum=WGS84 +units=m +no_defs"   # Lambert Conformal Conic for Arabia
TW_LAB   <- 30.5      # mean critical Tw in humid heat, young healthy adults (Vecellio et al. 2022)
TW_LIMIT <- 35        # theoretical upper limit (Sherwood and Huber 2010; Raymond et al. 2020)
TW_MARK  <- 28        # my own reference level for counting hours: not a published limit
PAPER <- PAL$paper; INK <- PAL$ink; MUTE <- PAL$mute
COL_TW   <- c("#f4f1e8", "#f3dcc6", "#eba98c", "#d6455a", "#9b1236", "#4a0720")        # cream to deep crimson
COL_TMAX <- c("#fff3c4", "#fdc566", "#f08a24", "#c2500b", "#6e2405")                    # yellow to burnt umber
CITIES <- data.table(
  id = c("jeddah", "jizan", "aden", "riyadh", "kuwait", "dammam", "doha", "abudhabi", "dubai", "muscat"),
  city = c("Jeddah", "Jizan", "Aden", "Riyadh", "Kuwait City", "Dammam", "Doha", "Abu Dhabi", "Dubai", "Muscat"),
  lat = c(21.54, 16.89, 12.78, 24.71, 29.38, 26.43, 25.29, 24.45, 25.20, 23.59),
  lon = c(39.17, 42.55, 45.04, 46.68, 47.99, 50.10, 51.53, 54.38, 55.27, 58.41))   # must match scripts/day_28_fetch_power.sh

# ==============================================================================
# 03. DATA: NASA POWER daily grids (MERRA-2 based) and hourly points, Augusts 2015-2024; Natural Earth 1:50m countries
# ==============================================================================
PW <- raw_path("climate", "power_arabia_aug")
if (length(list.files(file.path(PW, "daily"))) < 120) stop("run  bash scripts/day_28_fetch_power.sh  first")
rds <- proc_path(DAY, "power_daily_aug_2015_2024.rds"); dir.create(dirname(rds), recursive = TRUE, showWarnings = FALSE)
if (!file.exists(rds)) {
  rd <- function(f) {
    j <- jsonlite::fromJSON(f, simplifyVector = FALSE); p <- names(j$parameters)
    rbindlist(lapply(j$features, function(x) {
      v <- unlist(x$properties$parameter[[p]])
      data.table(lon = x$geometry$coordinates[[1]], lat = x$geometry$coordinates[[2]], z = x$geometry$coordinates[[3]], date = names(v), v = as.numeric(v))
    }))[, par := p]
  }
  x <- rbindlist(lapply(list.files(file.path(PW, "daily"), full.names = TRUE), rd))
  x[v == -999, v := NA]
  dup <- x[, .(n = .N, rng = max(v) - min(v)), by = .(lon, lat, date, par)][n > 1]
  message("Cells on shared box edges appear twice: ", nrow(dup), " duplicated values, largest disagreement ", max(dup$rng, na.rm = TRUE))
  x <- unique(x, by = c("lon", "lat", "date", "par"))
  saveRDS(dcast(x, lon + lat + z + date ~ par, value.var = "v"), rds)
}
w <- readRDS(rds)
stopifnot(!anyNA(w$T2M_MAX), !anyNA(w$T2MDEW))
w[, year := as.integer(substr(date, 1, 4))]
message(sprintf("Daily grid: %d cells x %d days = %s values per variable", uniqueN(w[, .(lon, lat)]), uniqueN(w$date), format(nrow(w), big.mark = ",")))

ne_dir <- raw_path("global", "natural_earth")
ne_zip <- file.path(ne_dir, "ne_50m_admin_0_countries.zip")
ensure_file(ne_zip, "https://naciscdn.org/naturalearth/50m/cultural/ne_50m_admin_0_countries.zip", DAY, "Natural Earth 1:50m countries (public domain), coastline and borders")
if (!file.exists(file.path(ne_dir, "ne_50m_admin_0_countries.shp"))) unzip(ne_zip, exdir = ne_dir)
if (!file.exists(proc_path(DAY, ".logged"))) {
  log_data("data/raw/climate/power_arabia_aug/daily", "https://power.larc.nasa.gov/api/temporal/daily/regional (T2M_MAX, T2MDEW; boxes 12-32 N, 34-60 E; 1-31 August 2015-2024)", DAY,
           "NASA POWER daily (MERRA-2 based, 0.5 x 0.625 degree, community SB), 120 JSON files, about 25 MB with the hourly files")
  log_data("data/raw/climate/power_arabia_aug/hourly", "https://power.larc.nasa.gov/api/temporal/hourly/point (T2M, RH2M; ten city grid cells; 1-31 August 2015-2024, LST)", DAY,
           "NASA POWER hourly point series, 100 JSON files, used to check the daily approximation and count hours")
  file.create(proc_path(DAY, ".logged"))
}
ctry <- st_read(file.path(ne_dir, "ne_50m_admin_0_countries.shp"), quiet = TRUE) |> st_make_valid()

# ==============================================================================
# 04. WET-BULB TEMPERATURE
# ==============================================================================
es <- function(T) 6.1094 * exp(17.625 * T / (T + 243.04))                       # saturation vapour pressure, hPa (Bolton 1980 form)
rh_from_td <- function(T, Td) pmin(99, pmax(5, 100 * es(Td) / es(T)))            # percent, held to the 5-99 range where Stull's fit is valid
stull <- function(T, RH) T * atan(0.151977 * sqrt(RH + 8.313659)) + atan(T + RH) - atan(RH - 1.676331) +
  0.00391838 * RH^1.5 * atan(0.023101 * RH) - 4.686035                           # Stull (2011), sea-level pressure
psy <- function(T, Td, z) {                                                      # psychrometric solve with station pressure from elevation (a check on Stull)
  p <- 1013.25 * exp(-z / 8400); e <- es(Td); lo <- Td; hi <- T
  for (i in 1:45) { m <- (lo + hi) / 2; f <- es(m) - 0.000662 * p * (T - m) - e; hi <- ifelse(f > 0, m, hi); lo <- ifelse(f > 0, lo, m) }
  (lo + hi) / 2
}
# Daily estimate: the day's hottest air (T2M_MAX) paired with the day's mean dew point. Specific humidity changes slowly through the
# day, so this approximates the afternoon wet-bulb temperature; it is checked against the hourly series below.
w[, RH  := rh_from_td(T2M_MAX, T2MDEW)]
w[, tw  := stull(T2M_MAX, RH)]
w[, twp := psy(T2M_MAX, T2MDEW, pmax(z, 0))]
message(sprintf("Stull minus psychrometric solve: mean %+.2f C, 95%% of cells-days within %.2f C", mean(w$tw - w$twp), quantile(abs(w$tw - w$twp), 0.95)))
sea <- w[z <= 5]; message(sprintf("  at near-sea-level cells (z <= 5 m, %s values): mean %+.2f C", format(nrow(sea), big.mark = ","), mean(sea$tw - sea$twp)))

# per cell: the mean over ten Augusts of each August's hottest day (Tmax) and highest daily Tw
yr <- w[, .(tmax = max(T2M_MAX), tw = max(tw)), by = .(lon, lat, year)]
cell <- yr[, .(tmax = mean(tmax), tw = mean(tw)), by = .(lon, lat)]
cell[, `:=`(clon = lon, clat = lat)]
message(sprintf("Cells %d; mean annual-max Tmax %.1f-%.1f C; Tw %.1f-%.1f C", nrow(cell), min(cell$tmax), max(cell$tmax), min(cell$tw), max(cell$tw)))
hot <- cell[which.max(tmax)]; wet <- cell[which.max(tw)]
message(sprintf("Hottest air: %.2f E %.2f N, Tmax %.1f C, Tw %.1f C | highest Tw: %.2f E %.2f N, Tw %.1f C, Tmax %.1f C", hot$lon, hot$lat, hot$tmax, hot$tw, wet$lon, wet$lat, wet$tw, wet$tmax))
q <- ceiling(0.05 * nrow(cell)); top_t <- cell[order(-tmax)][1:q, paste(lon, lat)]; top_w <- cell[order(-tw)][1:q, paste(lon, lat)]
overlap <- length(intersect(top_t, top_w))
r_sp <- cor(cell$tmax, cell$tw, method = "spearman")
message(sprintf("Top 5%% (%d cells): hottest-air and highest-Tw sets share %d cells; Spearman correlation across all cells %.2f", q, overlap, r_sp))
n_lab <- sum(cell$tw >= TW_LAB); n_lim <- sum(cell$tw >= TW_LIMIT)
message(sprintf("Cells whose 10-August mean peak Tw is >= %.1f: %d; >= %d: %d", TW_LAB, n_lab, TW_LIMIT, n_lim))
ever <- w[tw >= TW_LAB, uniqueN(paste(lon, lat))]; ever_lim <- w[tw >= TW_LIMIT, uniqueN(paste(lon, lat))]
message(sprintf("Cells with at least one August day >= %.1f in 2015-2024: %d; >= %d: %d", TW_LAB, ever, TW_LIMIT, ever_lim))
message(sprintf("Highest single daily estimate in the grid: %.1f C", max(w$tw)))

# ==============================================================================
# 05. HOURLY POINT SERIES: check of the daily approximation and hours above the reference levels
# ==============================================================================
rdh <- function(f) {
  j <- jsonlite::fromJSON(f, simplifyVector = FALSE); pp <- j$properties$parameter
  data.table(id = sub("_\\d+\\.json", "", basename(f)), t = names(pp$T2M), T = as.numeric(unlist(pp$T2M)), RH = as.numeric(unlist(pp$RH2M)))
}
h <- rbindlist(lapply(list.files(file.path(PW, "hourly"), full.names = TRUE), rdh))
stopifnot(!any(h$T == -999 | h$RH == -999))
h[, tw := stull(T, pmin(99, pmax(5, RH)))]
h[, `:=`(date = substr(t, 1, 8), year = as.integer(substr(t, 1, 4)))]
hd <- h[, .(tw_h = max(tw)), by = .(id, date, year)]
hd <- merge(hd, CITIES[, .(id, clon = round(lon / 0.625) * 0.625, clat = round(lat / 0.5) * 0.5)], by = "id")
chk <- merge(hd, w[, .(lon, lat, date, tw)], by.x = c("clon", "clat", "date"), by.y = c("lon", "lat", "date"))
stopifnot(nrow(chk) == nrow(hd))
val <- chk[, .(bias_day = mean(tw - tw_h), rmse_day = sqrt(mean((tw - tw_h)^2)), r = cor(tw, tw_h),
               annmax_h = mean(tapply(tw_h, year, max)), annmax_d = mean(tapply(tw, year, max))), by = id]
val[, bias_ann := annmax_d - annmax_h]
overall <- chk[, .(bias = mean(tw - tw_h), rmse = sqrt(mean((tw - tw_h)^2)), r = cor(tw, tw_h))]
message(sprintf("Daily estimate vs hourly daily-max Tw (10 cities x 310 days): bias %+.2f, RMSE %.2f, r %.2f; by city bias %+.2f to %+.2f, annual-max bias %+.2f to %+.2f",
                overall$bias, overall$rmse, overall$r, min(val$bias_day), max(val$bias_day), min(val$bias_ann), max(val$bias_ann)))
print(val[CITIES, on = "id"][, .(city, bias_day = round(bias_day, 2), rmse_day = round(rmse_day, 2), r = round(r, 2), annmax_h = round(annmax_h, 1), annmax_d = round(annmax_d, 1))])
hrs <- h[, .(h28 = sum(tw >= TW_MARK) / length(YEARS), h305 = sum(tw >= TW_LAB) / length(YEARS), h35 = sum(tw >= TW_LIMIT),
             twmax = max(tw), tmax_all = max(T)), by = id][CITIES, on = "id"]
print(hrs[order(-h28), .(city, h28 = round(h28), h305 = round(h305, 1), h35, twmax = round(twmax, 1), tmax_all = round(tmax_all, 1))])
message(sprintf("Hours of 744 per August at or above %d C Tw: %s", TW_MARK, paste(sprintf("%s %.0f", hrs$city, hrs$h28), collapse = "; ")))

# ==============================================================================
# 06. MAPS: native-grid cells projected to Lambert Conformal Conic
# ==============================================================================
r0 <- rast(xmin = min(cell$lon) - 0.3125, xmax = max(cell$lon) + 0.3125, ymin = min(cell$lat) - 0.25, ymax = max(cell$lat) + 0.25,
           ncols = uniqueN(cell$lon), nrows = uniqueN(cell$lat), crs = "EPSG:4326")
mk <- function(v) { r <- r0; r[cellFromXY(r0, cbind(cell$lon, cell$lat))] <- v; r }
rr <- c(mk(cell$tmax), mk(cell$tw)); names(rr) <- c("tmax", "tw")
tmpl <- project(rast(r0), LCC)
res(tmpl) <- 8000
rp <- project(rr, tmpl, method = "near")
dfm <- as.data.frame(rp, xy = TRUE, na.rm = TRUE)
ctry_p <- st_transform(st_crop(ctry, xmin = 25, xmax = 70, ymin = 0, ymax = 42), LCC)
cities_sf <- st_as_sf(CITIES, coords = c("lon", "lat"), crs = 4326) |> st_transform(LCC)
cities_sf <- cbind(cities_sf, st_coordinates(cities_sf))
bb <- st_bbox(st_transform(lonlat_box(34, 60, 12, 32), LCC))
asp <- as.numeric((bb["xmax"] - bb["xmin"]) / (bb["ymax"] - bb["ymin"]))
seas <- st_as_sf(data.frame(nm = c("Red Sea", "Persian Gulf", "Arabian Sea", "Gulf of Aden"), lon = c(38.3, 51.9, 58.0, 48.0), lat = c(20.6, 27.4, 14.8, 12.45)), coords = c("lon", "lat"), crs = 4326) |> st_transform(LCC)
seas <- cbind(seas, st_coordinates(seas))
seas$ang <- c(52, 33, 0, 0)

LABS <- c(Jeddah = "Jeddah", Jizan = "Jizan", Aden = "Aden", Riyadh = "Riyadh", "Kuwait City" = "Kuwait", Dammam = "Dammam", Doha = "Doha", "Abu Dhabi" = "Abu Dhabi", Dubai = "Dubai", Muscat = "Muscat")
base_map <- function(fillvar, cols, lims, name, brks, show_labels, blabs = brks) {
  g <- ggplot() +
    geom_raster(data = dfm, aes(x, y, fill = .data[[fillvar]])) +
    geom_sf(data = ctry_p, fill = NA, colour = alpha(INK, 0.55), linewidth = 0.18) +
    geom_text(data = seas, aes(X, Y, label = nm, angle = ang), colour = alpha(INK, 0.55), size = 2.1, fontface = "italic", family = FONT) +
    geom_point(data = cities_sf, aes(X, Y), shape = 21, fill = "white", colour = INK, size = 1.5, stroke = 0.45)
  if (show_labels) g <- g + ggrepel::geom_text_repel(data = cities_sf, aes(X, Y, label = LABS[city]), size = 2.05, family = FONT, colour = INK,
                                                     segment.size = 0.2, segment.colour = alpha(INK, 0.6), min.segment.length = 0.1, box.padding = 0.28,
                                                     point.padding = 0.15, seed = 28, max.overlaps = Inf, bg.colour = alpha("white", 0.6), bg.r = 0.08)
  g + scale_fill_gradientn(colours = cols, limits = lims, breaks = brks, labels = blabs, name = name, oob = scales::squish,
                           guide = guide_colourbar(title.position = "top", barwidth = unit(3.1, "in"), barheight = unit(0.09, "in"), ticks.colour = INK, ticks.linewidth = 0.4, frame.colour = NA)) +
    coord_sf(crs = LCC, xlim = c(bb["xmin"], bb["xmax"]), ylim = c(bb["ymin"], bb["ymax"]), expand = FALSE, datum = NA) +
    theme_map(bg = PAPER, base = 9.5) +
    theme(legend.position = "bottom", legend.title = element_text(size = 7.4, hjust = 0.5), legend.text = element_text(size = 6.8),
          plot.title = element_text(size = 9.6, face = "bold", margin = margin(b = 1)), plot.subtitle = element_text(size = 7.2, margin = margin(b = 3)),
          plot.margin = margin(0, 3, 0, 3), legend.margin = margin(t = 1, b = 0), legend.box.margin = margin(0))
}
pA <- base_map("tmax", COL_TMAX, c(20, 52), "August's hottest day, air temperature (°C)", c(20, 25, 30, 35, 40, 45, 50), FALSE) +
  labs(title = "A  What the thermometer says", subtitle = "10-year mean of each August's hottest day (air temperature)")
pB <- base_map("tw", COL_TW, c(10, TW_LIMIT), "August's highest daily wet-bulb temperature (°C)", c(10, 15, 20, 25, TW_LAB, 35), TRUE, c("10", "15", "20", "25", "30.5", "35")) +
  labs(title = "B  What the body has to cope with", subtitle = "10-year mean of each August's highest daily wet-bulb temperature")

# ==============================================================================
# 07. LOWER PANELS
# ==============================================================================
CITIES[, `:=`(clon = round(lon / 0.625) * 0.625, clat = round(lat / 0.5) * 0.5)]
cc <- merge(CITIES, cell[, .(clon, clat, tmax, tw)], by = c("clon", "clat"))
pC <- ggplot(cell, aes(tmax, tw)) +
  geom_hline(yintercept = c(TW_LAB, TW_LIMIT), colour = INK, linewidth = 0.3, linetype = c("dashed", "solid")) +
  geom_point(aes(colour = tw), size = 0.9, alpha = 0.85, stroke = 0) +
  geom_point(data = cc, shape = 21, fill = "white", colour = INK, size = 1.6, stroke = 0.4) +
  ggrepel::geom_text_repel(data = cc, aes(label = LABS[city]), size = 2.1, family = FONT, colour = INK, segment.size = 0.2, min.segment.length = 0.1,
                           box.padding = 0.25, seed = 3, max.overlaps = Inf, xlim = c(NA, NA)) +
  annotate("text", x = 20.5, y = TW_LIMIT - 0.9, label = "35: theoretical limit, reached by no cell on average", hjust = 0, size = 2.1, family = FONT, colour = INK) +
  annotate("text", x = 20.5, y = TW_LAB + 0.9, label = "30.5: lab mean limit, humid heat", hjust = 0, size = 2.1, family = FONT, colour = INK) +
  scale_colour_gradientn(colours = COL_TW, limits = c(10, TW_LIMIT), guide = "none") +
  scale_x_continuous(breaks = seq(20, 50, 5), limits = c(20, 50), expand = c(0, 0.3)) +
  scale_y_continuous(breaks = seq(10, 35, 5), limits = c(9, 36.5), expand = c(0, 0)) +
  labs(title = "C  Hottest air is not the heaviest air", subtitle = sprintf("each dot is a 0.5 x 0.625° cell; Spearman rank correlation %.2f; ten cities ringed", r_sp),
       x = "August's hottest day, air temperature (°C)", y = "highest daily wet-bulb temperature (°C)") +
  theme_minimal(base_size = 8, base_family = FONT) +
  theme(text = element_text(colour = INK), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 9.6, face = "bold", margin = margin(b = 1)), plot.subtitle = element_text(size = 7.2, margin = margin(b = 4)),
        axis.title = element_text(size = 7.4), axis.text = element_text(size = 7, colour = alpha(INK, 0.8)), plot.margin = margin(2, 6, 0, 3),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA))

hl <- melt(hrs[, .(city, h28, h305)], id.vars = "city", variable.name = "lvl", value.name = "hours")
hl[, lvl := factor(lvl, c("h28", "h305"), c("28 or more", "30.5 or more"))]
ordc <- hrs[order(h28), city]; hl[, city := factor(city, ordc)]
pD <- ggplot(hl, aes(hours, city, fill = lvl)) +
  geom_col(position = position_dodge(width = 0.75), width = 0.7) +
  geom_text(aes(label = ifelse(hours >= 1, sprintf("%.0f", hours), ifelse(hours > 0, "<1", "0"))), position = position_dodge(width = 0.75), hjust = -0.25, size = 2.1, family = FONT, colour = INK) +
  scale_fill_manual(values = c("28 or more" = "#eba98c", "30.5 or more" = "#9b1236"), name = "hourly wet-bulb (°C)") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.16))) +
  labs(title = "D  Hours per August above two levels", subtitle = "mean of ten Augusts, hourly values (744 h); 28 is my own level", x = "hours", y = NULL) +
  theme_minimal(base_size = 8, base_family = FONT) +
  theme(text = element_text(colour = INK), panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(), panel.grid.major.x = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 9.6, face = "bold", margin = margin(b = 1)), plot.subtitle = element_text(size = 7.2, margin = margin(b = 4)),
        axis.title = element_text(size = 7.4), axis.text = element_text(size = 7, colour = alpha(INK, 0.85)),
        legend.position = c(0.72, 0.2), legend.title = element_text(size = 6.8), legend.text = element_text(size = 6.8), legend.key.size = unit(0.11, "in"),
        legend.background = element_rect(fill = alpha(PAPER, 0.9), colour = NA), plot.margin = margin(2, 6, 0, 3),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA))

# ==============================================================================
# 08. COMPOSE
# ==============================================================================
MAP_W <- (8 - 0.4 - 0.1) / 2
MAP_H <- MAP_W / asp + 0.55
LOW_H <- 2.85
subtitle <- sprintf(paste0("The hottest air is inland; the heaviest air hugs the Gulf and Red Sea coasts, and the two rankings share no cell in their top 5%%. Estimated wet-bulb temperature on an average August's worst day reaches %.1f °C in the northern Gulf: ",
                           "brief daily peaks, below the 35 °C theoretical limit for sustained exposure, but above the %.1f °C mean limit that young healthy adults reached in laboratory trials."), max(cell$tw), TW_LAB)
caption_data <- paste0("Data: NASA POWER daily (T2M_MAX, T2MDEW) and hourly (T2M, RH2M) from MERRA-2, 0.5 x 0.625°, 1-31 August 2015-2024, local standard time; Natural Earth 1:50m countries. ",
  "Wet-bulb temperature: Stull (2011) from air temperature and relative humidity; for the maps, the day's hottest air with the day's mean dew point, an estimate that I checked against hourly Tw at ten city cells ",
  sprintf("(%d daily values: bias %+.1f °C, RMSE %.1f °C; it ran %+.1f to %+.1f °C on each city's 10-year mean peak, low on the Gulf coast). ", nrow(chk), overall$bias, overall$rmse, min(val$bias_ann), max(val$bias_ann)),
  "Levels: 35 °C, theoretical limit for sustained exposure (Sherwood and Huber 2010; Raymond et al. 2020); 30.5 °C, mean critical wet-bulb temperature of young healthy adults in humid 36-40 °C heat at light activity (Vecellio et al. 2022, PSU HEAT). ",
  "Neither applies to the old, ill, working or sun-exposed; 28 °C is my own counting level, not a published limit. ",
  "Cells are 50-70 km and blend land with sea; reanalysis smooths the station extremes (Raymond et al. 2020 report hourly 35 °C at Gulf stations), so peaks here are likely low. ",
  "Wet-bulb temperature is not a heat index or WBGT and ignores sun, wind and clothing. Lambert Conformal Conic projection.")
combined <- ((pA | pB) / (pC | pD)) + plot_layout(heights = c(MAP_H, LOW_H)) +
  plot_annotation(
    title = "How an August Feels Around Arabia",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n", paste(strwrap(caption_data, 168), collapse = "\n"), "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "feeling", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(pB, DAY, THEME, bg = PAPER, fg = PAL$ink)

# ==============================================================================
# 09. METADATA
# ==============================================================================
write_metadata(
  day = DAY, theme = THEME, title = "How an August Feels Around Arabia",
  area = "Arabian Peninsula and surroundings, 12-32 N, 34-60 E",
  question = "Where do heat and humidity together approach limits of human heat tolerance in an Arabian August, and is that where the air is hottest?",
  main_data = "NASA POWER daily T2M_MAX and T2MDEW, 0.5 x 0.625 degree, 1-31 August 2015-2024 (MERRA-2 based); hourly T2M and RH2M at ten city cells for the check and the hour counts",
  secondary = "Natural Earth 1:50m countries. Thresholds: Sherwood and Huber 2010, Raymond et al. 2020 (35 C); Vecellio et al. 2022 (30.5 C mean in humid heat)",
  period = "August 2015-2024", crs = "Lambert Conformal Conic (lat_0 22, lon_0 47, lat_1 14, lat_2 30)", resolution = "0.5 x 0.625 degree cells (about 50-70 km)",
  packages = "data.table, jsonlite, terra, sf, ggplot2, patchwork, ggrepel, ragg",
  limitations = paste0("Daily wet-bulb estimate pairs the day's hottest air with the day's mean dew point, checked against hourly values at ten cities (bias ", sprintf("%+.1f", overall$bias),
                       " C overall, annual-peak bias ", sprintf("%+.1f to %+.1f", min(val$bias_ann), max(val$bias_ann)), " C); reanalysis cells of 50-70 km smooth station extremes; Stull (2011) formula is within about 1 C and reads ",
                       sprintf("%+.1f", mean(sea$tw - sea$twp)), " C against a psychrometric solve at sea level; thresholds are laboratory means for young healthy adults at light activity, not guidance for vulnerable people; 28 C is my own counting level; wet-bulb is not WBGT and ignores sun and wind; ten Augusts show variability, not a trend"))
