# ==============================================================================
# Day 18: NULL
# Where the air is unmeasured: populated places with PM2.5 above the WHO guideline and no open monitor within 50 km.
# Scientific question: which regions combine high modelled PM2.5, many residents and no ground monitor
# in the OpenAQ archive within 50 km?  (Absence of data is the subject.)
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_18_unmonitored_air.R
# Needs first: python3 scripts/day_18_openaq_crawl.py  (station list) and the ACAG PM2.5 file (see section 04).
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 18
THEME <- "NULL"

YEAR      <- 2023
GUIDE     <- 5          # WHO 2021 annual PM2.5 guideline, ug/m3
IT1       <- 35         # WHO 2021 interim target 1, ug/m3
BUF_KM    <- 50         # a cell is monitored if a PM2.5 monitor lies within this distance
MON_DAYS  <- 1          # a monitor counts if the OpenAQ archive holds at least this many daily files for it in the year (1 = any report; the generous choice)
MIN_DENS  <- 10         # residents per km2: below this a cell is treated as unpopulated
CRS_EQ    <- "+proj=eqearth +lon_0=0 +datum=WGS84 +units=m +no_defs"   # Equal Earth
MAP_RES   <- 12000      # m, projected display grid
HATCH_P   <- 7; HATCH_W <- 3                                           # diagonal stripe period and width (cells)

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
f_pm   <- raw_path("global", "acag_pm25", sprintf("V6GL02.04.CNNPM25.0p10.GL.%d01-%d12.nc", YEAR, YEAR))
f_pop  <- raw_path("global", "worldpop", sprintf("global_pop_%d_CN_1km_R2025A_UA_v1.tif", YEAR))
f_oaq  <- raw_path("global", "openaq", sprintf("openaq_locations_%d_all.csv", YEAR))
ne_dir <- raw_path("europe_africa", "natural_earth")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# PM2.5: ACAG V6.GL.02.04 annual 2023 (0.1 degree), only on Box, so it was fetched through the in-app browser
# with the user's permission. Stations: OpenAQ public S3 archive via scripts/day_18_openaq_crawl.py.
# Population: WorldPop R2025A 1 km constrained, global mosaic.
# ==============================================================================
options(timeout = 1800)
if (!file.exists(f_pm))  stop("Missing ", f_pm, " (ACAG V6.GL.02.04 annual PM2.5; Box download, see data_log.csv)")
if (!file.exists(f_oaq)) stop("Missing ", f_oaq, ": run python3 scripts/day_18_openaq_crawl.py first")
ensure_file(f_pop, sprintf("https://data.worldpop.org/GIS/Population/Global_2015_2030/R2025A/%d/0_Mosaicked/v1/1km_ua/constrained/global_pop_%d_CN_1km_R2025A_UA_v1.tif", YEAR, YEAR), DAY,
            sprintf("WorldPop R2025A global 1 km constrained population %d", YEAR))
ensure_file(file.path(ne_dir, "ne_50m_admin_0_countries.zip"), "https://naciscdn.org/naturalearth/50m/cultural/ne_50m_admin_0_countries.zip", DAY, "Natural Earth 1:50m countries")
ensure_file(file.path(ne_dir, "ne_50m_land.zip"), "https://naciscdn.org/naturalearth/50m/physical/ne_50m_land.zip", DAY, "Natural Earth 1:50m land")

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
pm <- rast(f_pm); pm[pm < 0 | pm > 1000] <- NA; names(pm) <- "pm25"
message(sprintf("PM2.5 grid: %d x %d; mean of valid cells %.1f ug/m3", nrow(pm), ncol(pm), global(pm, "mean", na.rm = TRUE)[1, 1]))

# Population summed to the PM2.5 grid (0.1 degree = 12 x 1 km pixels)
pop1 <- rast(f_pop); pop1 <- crop(pop1, ext(pm))
pop1[pop1 < 0] <- NA
pop <- aggregate(pop1, fact = round(res(pm)[1] / res(pop1)[1]), fun = "sum", na.rm = TRUE)
stopifnot(nrow(pop) == nrow(pm), ncol(pop) == ncol(pm), max(abs(as.vector(ext(pop)) - as.vector(ext(pm)))) < 1e-4)
ext(pop) <- ext(pm)                      # the NetCDF origin carries a 3e-6 degree float offset
names(pop) <- "pop"
area_km2 <- cellSize(pm, unit = "km")
dens <- pop / area_km2
message(sprintf("Population in the grid (60S-70N): %.2f billion", global(pop, "sum", na.rm = TRUE)[1, 1] / 1e9))

# OpenAQ: locations active in the year (>= 180 daily files), those that measure PM2.5
oaq <- read.csv(f_oaq)
oaq <- oaq[!is.na(oaq$lat) & !is.na(oaq$lon) & abs(oaq$lat) <= 90 & abs(oaq$lon) <= 180, ]
oaq_pm <- oaq[oaq$pm25 == 1, ]
st_pm <- oaq_pm[oaq_pm$days >= MON_DAYS, ]
message(sprintf("OpenAQ: %d locations with data in %d; %d measure PM2.5; %d used (>= %d daily files)", nrow(oaq), YEAR, nrow(oaq_pm), nrow(st_pm), MON_DAYS))

# Countries on the same grid
ctry <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_50m_admin_0_countries.zip")), quiet = TRUE) |> st_make_valid()
ctry$iso <- ifelse(ctry$ISO_A3 == "-99", ctry$ADM0_A3, ctry$ISO_A3); ctry$idx <- seq_len(nrow(ctry))
cr <- rasterize(vect(ctry), pm, field = "idx")

# ==============================================================================
# 06-07. ANALYSIS
# Distance (geodesic, metres) from every grid cell to the nearest cell holding a PM2.5 monitor.
# ==============================================================================
f_dist <- file.path(proc_dir, sprintf("dist_to_pm25_monitor_%d.tif", YEAR))
if (!file.exists(f_dist)) {
  stc <- rasterize(vect(st_pm, geom = c("lon", "lat"), crs = "EPSG:4326"), pm, field = 1)
  writeRaster(distance(stc), f_dist, overwrite = TRUE)
}
dkm <- rast(f_dist) / 1000

cells <- data.frame(pm = values(pm)[, 1], pop = values(pop)[, 1], dens = values(dens)[, 1], dkm = values(dkm)[, 1], ci = values(cr)[, 1])
cells$iso <- ctry$iso[cells$ci]; cells$name <- ctry$NAME[cells$ci]
ok <- !is.na(cells$pm) & !is.na(cells$pop)
cc <- cells[ok & cells$pop > 0, ]
P <- sum(cc$pop)
pct <- function(x) sum(x) / P * 100
share <- function(th, buf) sum(cc$pop[cc$pm > th & cc$dkm > buf]) / P * 100
message(sprintf("Residents above %g ug/m3: %.1f%%; above %g: %.1f%%", GUIDE, pct(cc$pop[cc$pm > GUIDE]), IT1, pct(cc$pop[cc$pm > IT1])))
message(sprintf("Residents more than %d km from a PM2.5 monitor: %.1f%%", BUF_KM, pct(cc$pop[cc$dkm > BUF_KM])))
message(sprintf("Residents above %g and unmonitored (> %d km): %.0f million (%.1f%%); above %g: %.0f million (%.1f%%)", GUIDE, BUF_KM, sum(cc$pop[cc$pm > GUIDE & cc$dkm > BUF_KM]) / 1e6, share(GUIDE, BUF_KM),
                IT1, sum(cc$pop[cc$pm > IT1 & cc$dkm > BUF_KM]) / 1e6, share(IT1, BUF_KM)))

bufs <- c(10, 25, 50, 100, 200)
sens <- rbind(data.frame(th = paste0("> ", GUIDE, " ug/m3 (WHO guideline)"), buf = bufs, pct = sapply(bufs, function(b) share(GUIDE, b))),
              data.frame(th = paste0("> ", IT1, " ug/m3 (WHO interim target 1)"), buf = bufs, pct = sapply(bufs, function(b) share(IT1, b))))
print(sens)

# How many archive stations lie near cities that run national networks (a check on what "unmonitored" means here)
near_n <- function(lat, lon, km = 60) sum(sqrt(((st_pm$lat - lat) * 111)^2 + ((st_pm$lon - lon) * 111 * cos(lat * pi / 180))^2) <= km)
chk <- c(Seoul = near_n(37.55, 127.0), Shanghai = near_n(31.2, 121.5), Delhi = near_n(28.6, 77.2), Beijing = near_n(39.9, 116.4), Tokyo = near_n(35.7, 139.7), `Los Angeles` = near_n(34.0, -118.2))
message("PM2.5 archive stations within 60 km: ", paste(names(chk), chk, sep = " ", collapse = "; "))

# Sensitivity to how "active monitor" is defined: minimum number of daily files in the year
dist_for <- function(d) {
  m <- oaq_pm[oaq_pm$days >= d, ]
  values(distance(rasterize(vect(m, geom = c("lon", "lat"), crs = "EPSG:4326"), pm, field = 1)))[, 1] / 1000
}
act_tab <- do.call(rbind, lapply(c(1, 30, 90, 180), function(d) {
  dd <- dist_for(d)[ok & cells$pop > 0]
  data.frame(min_days = d, monitors = sum(oaq_pm$days >= d), pct_guide = sum(cc$pop[cc$pm > GUIDE & dd > BUF_KM]) / P * 100, pct_it1 = sum(cc$pop[cc$pm > IT1 & dd > BUF_KM]) / P * 100)
}))
print(act_tab)

# By country: residents above the guideline and beyond the buffer from any monitor
ctab <- cc |> filter(!is.na(iso)) |> group_by(iso, name) |>
  summarise(pop_m = sum(pop) / 1e6, pol_unmon_m = sum(pop[pm > GUIDE & dkm > BUF_KM]) / 1e6, pol_m = sum(pop[pm > GUIDE]) / 1e6, pm_w = weighted.mean(pm, pop), .groups = "drop") |>
  mutate(pol_unmon_pct = pol_unmon_m / pop_m * 100)
print(as.data.frame(ctab[order(-ctab$pol_unmon_m), ][1:20, ]))

# Monitors per million residents, by country (monitors are located by their coordinates)
stp <- vect(st_pm, geom = c("lon", "lat"), crs = "EPSG:4326")
st_pm$ci <- extract(cr, stp)[, 2]; st_pm$iso <- ctry$iso[st_pm$ci]
mon <- st_pm |> filter(!is.na(iso)) |> count(iso, name = "monitors")
ctab <- left_join(ctab, mon, by = "iso"); ctab$monitors[is.na(ctab$monitors)] <- 0
ctab$per_m <- ctab$monitors / ctab$pop_m
top_mon <- ctab[order(-ctab$monitors), ][1:6, c("name", "monitors", "pop_m")]
print(as.data.frame(top_mon))
message(sprintf("Top 5 countries by monitor count hold %.0f%% of the PM2.5 monitors and %.0f%% of residents",
                sum(ctab$monitors[order(-ctab$monitors)][1:5]) / sum(ctab$monitors) * 100, sum(ctab$pop_m[order(-ctab$monitors)][1:5]) / sum(ctab$pop_m) * 100))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# Classes on the 0.1 degree grid: 1 unpopulated, 2 populated and at or under the guideline, 3 populated, above the guideline, monitor within 50 km,
# 4 populated, 5-35 ug/m3, no monitor within 50 km, 5 populated, above 35 ug/m3, no monitor within 50 km.
# ==============================================================================
PAPER <- "#f6f3ec"; SEAC <- "#e3e9ec"; INK <- PAL$ink
cls <- rep(NA_integer_, nrow(cells)); popd <- ok & cells$dens >= MIN_DENS
cls[ok & cells$dens < MIN_DENS] <- 1L
cls[popd & cells$pm <= GUIDE] <- 2L
cls[popd & cells$pm > GUIDE & cells$dkm <= BUF_KM] <- 3L
cls[popd & cells$pm > GUIDE & cells$pm <= IT1 & cells$dkm > BUF_KM] <- 4L
cls[popd & cells$pm > IT1 & cells$dkm > BUF_KM] <- 5L
clsr <- pm; values(clsr) <- cls
clsE <- project(clsr, CRS_EQ, method = "near", res = MAP_RES)
mdf <- as.data.frame(clsE, xy = TRUE, na.rm = TRUE); names(mdf)[3] <- "cls"
mdf <- mdf[mdf$cls >= 2, ]
ex <- as.vector(ext(clsE))
mdf$i <- round((mdf$x - ex[1]) / MAP_RES); mdf$j <- round((ex[4] - mdf$y) / MAP_RES)
mdf$stripe <- ((mdf$i + mdf$j) %% HATCH_P) < HATCH_W
COLS <- c(`2` = "#dedbd2", `3` = "#aaa79f")
HATCH <- list(`4` = c("#e8743b", "#f6d9c8"), `5` = c("#8e1236", "#ecc3cd"))
mdf$col <- ifelse(mdf$cls %in% 2:3, COLS[as.character(mdf$cls)],
                  ifelse(mdf$cls == 4, ifelse(mdf$stripe, HATCH$`4`[1], HATCH$`4`[2]), ifelse(mdf$stripe, HATCH$`5`[1], HATCH$`5`[2])))

box_ll <- lonlat_box(-180, 180, -60, 70, n = 200)
sea <- st_transform(box_ll, CRS_EQ)
land <- st_intersection(ctry, box_ll) |> st_transform(CRS_EQ)
stE <- st_transform(st_as_sf(st_pm, coords = c("lon", "lat"), crs = 4326), CRS_EQ); stxy <- st_coordinates(stE)

lab_iso <- ctab$iso[order(-ctab$pol_unmon_m)][1:8]
lab_pts <- land[land$iso %in% lab_iso, ] |> group_by(iso) |> summarise(geometry = st_union(geometry), .groups = "drop")
lab_pts <- st_point_on_surface(lab_pts); lab_xy <- st_coordinates(lab_pts)
lab_df <- data.frame(iso = lab_pts$iso, x = lab_xy[, 1], y = lab_xy[, 2])
lab_df$label <- sprintf("%s\n%s M", ctab$name[match(lab_df$iso, ctab$iso)], format(round(ctab$pol_unmon_m[match(lab_df$iso, ctab$iso)]), big.mark = ","))
lab_df$label <- sub("Dem. Rep. Congo", "DR Congo", lab_df$label)

# ==============================================================================
# 09. MAP
# ==============================================================================
bb <- st_bbox(sea)
p_map <- ggplot() +
  geom_sf(data = sea, fill = SEAC, colour = NA) +
  geom_sf(data = land, fill = PAPER, colour = NA) +
  geom_raster(data = mdf, aes(x, y, fill = col)) + scale_fill_identity() +
  geom_sf(data = land, fill = NA, colour = alpha("white", 0.7), linewidth = 0.12) +
  geom_point(aes(stxy[, 1], stxy[, 2]), size = 0.1, colour = INK, alpha = 0.55, stroke = 0) +
  geom_text_repel(data = lab_df, aes(x, y, label = label), size = 2.1, family = FONT, fontface = "bold", colour = INK, lineheight = 0.95, min.segment.length = 0.1, segment.colour = alpha(INK, 0.5),
                  segment.size = 0.2, box.padding = 0.4, bg.colour = alpha(PAPER, 0.85), bg.r = 0.12, seed = 18) +
  coord_sf(xlim = c(bb["xmin"], bb["xmax"]), ylim = c(bb["ymin"], bb["ymax"]), expand = FALSE, crs = CRS_EQ, datum = NA) +
  theme_map(bg = PAPER, fg = INK, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Key, with small hatched swatches (two rows)
sw <- function(x0, y0, fill_a, fill_b = NULL) {
  r <- annotate("rect", xmin = x0, xmax = x0 + 0.9, ymin = y0 - 0.17, ymax = y0 + 0.17, fill = if (is.null(fill_b)) fill_a else fill_b)
  if (is.null(fill_b)) return(list(r))
  list(r, annotate("segment", x = x0 + c(0.1, 0.4, 0.7), xend = x0 + c(0.4, 0.7, 1.0) - 0.1, y = y0 - 0.17, yend = y0 + 0.17, colour = fill_a, linewidth = 1.4))
}
p_key <- ggplot() +
  sw(0, 0.74, "#e8743b", "#f6d9c8") + sw(9.2, 0.74, "#8e1236", "#ecc3cd") + sw(0, 0.26, "#aaa79f") + annotate("point", x = 9.65, y = 0.26, size = 0.7, colour = INK) +
  annotate("text", x = c(1.1, 10.3, 1.1, 10.3), y = c(0.74, 0.74, 0.26, 0.26), hjust = 0, size = 2.35, family = FONT, colour = INK,
           label = c(sprintf("5\u2013%d \u00b5g/m\u00b3 and no monitor within %d km", IT1, BUF_KM), sprintf("above %d \u00b5g/m\u00b3 and no monitor within %d km", IT1, BUF_KM),
                     sprintf("above %d \u00b5g/m\u00b3, monitor within %d km", GUIDE, BUF_KM), sprintf("PM2.5 monitor in the OpenAQ archive, %d", YEAR))) +
  scale_x_continuous(limits = c(-0.1, 19.5), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 2, 0, 2))

# Countries with the most people in air above the guideline and out of reach of a monitor
cb <- ctab[order(-ctab$pol_unmon_m), ][1:12, ]; cb$name <- sub("Dem. Rep. Congo", "DR Congo", cb$name); cb$name <- factor(cb$name, levels = rev(cb$name))
p_cty <- ggplot(cb, aes(pol_unmon_m, name)) +
  geom_col(fill = "#e8743b", width = 0.68) +
  geom_text(aes(label = sprintf("%s M  (%.0f%% of residents)", format(round(pol_unmon_m), big.mark = ","), pol_unmon_pct)), hjust = -0.04, size = 2.1, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(0, max(cb$pol_unmon_m) * 1.75), expand = c(0, 0)) +
  labs(title = sprintf("Residents above %d µg/m³ with no monitor within %d km", GUIDE, BUF_KM), x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 8) +
  theme(axis.text.y = element_text(size = 6.6, colour = INK, hjust = 1, margin = margin(r = 4)), plot.title = element_text(size = 7.8, colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Sensitivity of the headline to the distance rule
sens$th <- factor(sens$th, levels = unique(sens$th))
p_sens <- ggplot(sens, aes(buf, pct, colour = th)) +
  geom_line(linewidth = 0.7) + geom_point(size = 1.6) +
  geom_text(aes(label = sprintf("%.0f%%", pct)), vjust = -1, size = 2.1, family = FONT, show.legend = FALSE) +
  scale_colour_manual(values = c("#e8743b", "#8e1236"), name = NULL) +
  scale_x_log10(breaks = bufs, labels = paste0(bufs, " km")) + scale_y_continuous(limits = c(0, 100), breaks = c(0, 50, 100)) +
  labs(title = "Share of residents with no monitor within a distance", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INK, size = 6.3), plot.title = element_text(size = 7.8, colour = INK, margin = margin(b = 3)),
        legend.position = c(0.5, 0.18), legend.text = element_text(size = 6.3, colour = INK), legend.key.height = unit(0.7, "lines"), legend.background = element_blank(),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 2))

top5 <- ctab[order(-ctab$monitors), ][1:5, ]
subtitle <- sprintf(paste0("Counting any station in the OpenAQ archive that reported PM2.5 on at least one day of %d, %.0f%% of the %.2f billion people between 60°S and 70°N live more than %d km from a monitor ",
                           "(%.0f–%.0f%% with stricter rules for what counts as active). %.1f billion of them breathe modelled air above the WHO interim target of %d µg/m³ (%.0f–%.0f%%); ",
                           "%.1f%% live above the 5 µg/m³ guideline, so almost everyone is in the hatched tiers or the grey. Five countries hold %.0f%% of the monitors and %.0f%% of the people. ",
                           "India and China alone hold %.1f of the %.1f billion residents who are above the guideline and out of range."),
                    YEAR, pct(cc$pop[cc$dkm > BUF_KM]), P / 1e9, BUF_KM, min(act_tab$pct_guide), max(act_tab$pct_guide),
                    sum(cc$pop[cc$pm > IT1 & cc$dkm > BUF_KM]) / 1e9, IT1, min(act_tab$pct_it1), max(act_tab$pct_it1),
                    pct(cc$pop[cc$pm > GUIDE]), sum(top5$monitors) / sum(ctab$monitors) * 100, sum(top5$pop_m) / sum(ctab$pop_m) * 100,
                    sum(ctab$pol_unmon_m[ctab$iso %in% c("IND", "CHN")]) / 1000, sum(cc$pop[cc$pm > GUIDE & cc$dkm > BUF_KM]) / 1e9)

bottom <- (p_cty | p_sens) + plot_layout(widths = c(1.25, 1))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(3.1, 0.42, 2.9)) +
  plot_annotation(
    title    = "The Air Nobody Measures",
    subtitle = paste(strwrap(subtitle, 106), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: ACAG V6.GL.02.04 annual mean surface PM2.5 ", YEAR, " (0.1°, satellite and model, calibrated to ground monitors); WorldPop R2025A 1 km population ", YEAR,
                                           "; OpenAQ public archive (stations with PM2.5 data in ", YEAR, "; reference and low-cost sensors are not separated); Natural Earth 1:50m. 'Populated' means at least ", MIN_DENS,
                                           " residents per km² in a 0.1° cell. Absence from OpenAQ is not absence of instruments: within 60 km the archive lists ", chk["Seoul"], " stations near Seoul, ", chk["Shanghai"], " near Shanghai and ", chk["Delhi"], " near Delhi, cities I expect to have far more, so those regions look emptier here than their networks are. ",
                                           "The map shows open ground data, not all ground data. Distances are from 0.1° cells (about 11 km)."), 150), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Equal Earth"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 24, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "unmonitored_air", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(3.1, 0.42)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "The Air Nobody Measures",
  area = "Global, 60S-70N",
  question = "Which regions combine PM2.5 above the WHO guideline, many residents and no PM2.5 monitor in the OpenAQ archive within 50 km?",
  main_data = sprintf("OpenAQ public S3 archive (openaq-data-archive): %d locations measuring PM2.5 with at least one daily file in %d (list built by scripts/day_18_openaq_crawl.py)", nrow(st_pm), YEAR),
  secondary = sprintf("ACAG V6.GL.02.04 annual surface PM2.5 %d (0.1 degree; downloaded via the in-app browser from Box with the user's permission); WorldPop R2025A 1 km constrained population %d; Natural Earth 1:50m countries and land", YEAR, YEAR),
  period = sprintf("Calendar year %d", YEAR),
  crs = "Equal Earth (+proj=eqearth) for display; analysis on the 0.1 degree lon/lat grid",
  resolution = "0.1 degree (about 11 km) analysis cells; 12 km display grid with a diagonal hatch",
  packages = "terra, sf, dplyr, ggplot2, patchwork, ggrepel, ragg; Python 3 standard library for the S3 crawl",
  limitations = paste("Absence from OpenAQ is not absence of instruments: national networks not shared with OpenAQ look unmonitored (the archive lists only 5 stations within 60 km of Seoul, 3 of Shanghai, 9 of Delhi), so this maps open data coverage, not all monitoring.",
                      "The OpenAQ archive is partial for many networks (a location counts here if it has at least one daily PM2.5 file in the year; with 30, 90 and 180 minimum days the unmonitored share of residents above 5 ug/m3 is 75, 77 and 80% instead of 68%). Reference-grade and low-cost sensors are not separated, and the US count (16,927 locations) is probably inflated by low-cost sensors. The station file for each location is one mid-year daily file, so a PM2.5 sensor that is absent that day is missed.",
                      "ACAG PM2.5 is modelled (satellite AOD, chemical transport model, CNN calibrated to ground monitors, some of which are the same stations), is smooth at 0.1 degree and less certain where there are no monitors. WorldPop is modelled and constrained to national totals. 99.8% of residents are above the 5 ug/m3 guideline, so the guideline tier barely discriminates; the 35 ug/m3 tier does. Distances are between 0.1 degree cells (about 11 km resolution), geodesic. Coverage stops at 60S and 70N."))
