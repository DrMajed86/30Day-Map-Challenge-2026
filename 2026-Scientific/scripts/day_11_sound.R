# ==============================================================================
# Day 11: Sound
# Who lives under the sound of Chicago's airports? Modelled 24-hour aircraft noise around
# O'Hare and Midway, and the people inside each noise band.
# Scientific question: how many people in the Chicago area live inside modelled aircraft-noise
# contours of 55, 65 dBA and above?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_11_sound.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 11
THEME <- "Sound"

WIN_LL <- c(xmin = -88.60, xmax = -87.50, ymin = 41.50, ymax = 42.20)   # analysis window (inner)
MARGIN_M <- 5000                                  # margin read beyond the window so edge blocks are counted whole
CRS_MAP <- "EPSG:26971"                           # NAD83 / Illinois State Plane East (metres)
BREAKS <- c(45, 50, 55, 60, 65, 70, Inf)
LABELS <- c("45–50", "50–55", "55–60", "60–65", "65–70", "70+")

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
ntnm_dir <- raw_path("north_america", "ntnm")
f_zip    <- file.path(ntnm_dir, "CONUS_aviation_noise_2022.zip")
f_gdb    <- file.path(ntnm_dir, "CONUS_aviation_noise_2022", "CONUS_aviation_noise.gdb")
f_blocks <- raw_path("north_america", "census", "tl_2020_17_tabblock20.zip")
f_air    <- raw_path("europe_africa", "natural_earth", "ne_10m_airports.zip")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
f_noise  <- file.path(proc_dir, "il_aviation_noise_30m_window.tif")

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# BTS National Transportation Noise Map, 2022 aviation noise (LAeq, 24 h; modelled, 30 m; values
# under 45 dBA are not provided). The BTS site refuses scripts (HTTP 403), so the zip was read
# through a browser and saved to f_zip (see docs/data_log.csv). Census blocks: TIGER/Line 2020
# TABBLOCK20 (POP20 = 2020 Census block population), downloaded with curl.
# ==============================================================================
stopifnot("BTS zip missing: download CONUS_aviation_noise_2022.zip from https://www.bts.gov/geospatial/national-transportation-noise-map into data/raw/north_america/ntnm/" = file.exists(f_zip))
if (!dir.exists(f_gdb)) utils::unzip(f_zip, exdir = ntnm_dir)
ensure_file(f_blocks, "https://www2.census.gov/geo/tiger/TIGER2020/TABBLOCK20/tl_2020_17_tabblock20.zip", DAY, "Census TIGER/Line 2020 blocks, Illinois, with POP20")
ensure_file(f_air, "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_airports.zip", DAY, "Natural Earth 1:10m airports")

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
rr <- rast(sprintf('OpenFileGDB:"%s":IL_aviation_noise', f_gdb))
crs_alb <- crs(rr)
win_alb <- st_transform(lonlat_box(WIN_LL["xmin"], WIN_LL["xmax"], WIN_LL["ymin"], WIN_LL["ymax"], n = 60), crs_alb)
bb_in  <- st_bbox(win_alb)
bb_ext <- bb_in + c(-MARGIN_M, -MARGIN_M, MARGIN_M, MARGIN_M)
if (!file.exists(f_noise)) {
  nz <- crop(rr, ext(bb_ext["xmin"], bb_ext["xmax"], bb_ext["ymin"], bb_ext["ymax"]))
  names(nz) <- "laeq"
  writeRaster(nz, f_noise, overwrite = TRUE)
}
nz <- rast(f_noise)
message(sprintf("Noise window: %d x %d cells at %.0f m; LAeq %.1f to %.1f dBA", ncol(nz), nrow(nz), res(nz)[1], global(nz, "min", na.rm = TRUE)[[1]], global(nz, "max", na.rm = TRUE)[[1]]))

wkt <- st_as_text(st_transform(st_as_sfc(st_bbox(c(xmin = unname(WIN_LL["xmin"]) - 0.1, xmax = unname(WIN_LL["xmax"]) + 0.1, ymin = unname(WIN_LL["ymin"]) - 0.1, ymax = unname(WIN_LL["ymax"]) + 0.1), crs = 4326)), 4269))
blocks <- st_read(paste0("/vsizip/", f_blocks), wkt_filter = wkt, quiet = TRUE) |>
  st_transform(crs_alb) |> select(GEOID20, POP20, ALAND20, AWATER20)
blocks$id <- seq_len(nrow(blocks))
message(sprintf("%s census blocks, %s people (2020), around the window", format(nrow(blocks), big.mark = ","), format(sum(blocks$POP20), big.mark = ",")))

# ==============================================================================
# 06. SPATIAL PROCESSING: spread each block's population evenly over its 30 m cells
# ==============================================================================
bid  <- rasterize(vect(blocks), nz, field = "id")
land <- rasterize(vect(blocks[blocks$ALAND20 > 0, ]), nz, field = 1, background = 0)
ids  <- values(bid)[, 1]
npix <- tabulate(ids, nbins = nrow(blocks))
pp   <- blocks$POP20 / pmax(npix, 1)
pop_pix <- pp[ids]; pop_pix[is.na(pop_pix)] <- 0
popr <- nz; values(popr) <- pop_pix

# Inner window mask (the margin only keeps edge blocks whole)
inner <- rasterize(vect(win_alb), nz, field = 1, background = 0)
inn <- values(inner)[, 1] == 1

# ==============================================================================
# 07. ANALYSIS
# ==============================================================================
db  <- values(nz)[, 1]
cls <- cut(db, BREAKS, labels = LABELS, right = FALSE)
tab <- data.frame(band = factor(LABELS, levels = LABELS),
                  people = tapply(pop_pix[inn], cls[inn], sum))
tab$people[is.na(tab$people)] <- 0
tot_win <- sum(pop_pix[inn])
tab$area_km2 <- as.numeric(table(cls[inn])[LABELS]) * res(nz)[1]^2 / 1e6
tab$people_cum <- rev(cumsum(rev(tab$people)))                       # people at or above the band's lower limit
print(tab)
ge <- function(th) sum(pop_pix[inn & !is.na(db) & db >= th])
n45 <- ge(45); n55 <- ge(55); n65 <- ge(65); n70 <- ge(70)
message(sprintf("Window population %s; at or above 45 dBA %s (%.1f%%), 55: %s, 65: %s, 70: %s",
                format(round(tot_win), big.mark = ","), format(round(n45), big.mark = ","), n45 / tot_win * 100,
                format(round(n55), big.mark = ","), format(round(n65), big.mark = ","), format(round(n70), big.mark = ",")))

# Share of each cumulative group by nearest airport (O'Hare or Midway), from Natural Earth airport points
air <- st_read(paste0("/vsizip/", f_air), quiet = TRUE) |> filter(iata_code %in% c("ORD", "MDW")) |> st_transform(crs_alb)
xyc <- xyFromCell(nz, 1:ncell(nz))
d_ord <- sqrt((xyc[, 1] - st_coordinates(air[air$iata_code == "ORD", ])[1])^2 + (xyc[, 2] - st_coordinates(air[air$iata_code == "ORD", ])[2])^2)
d_mdw <- sqrt((xyc[, 1] - st_coordinates(air[air$iata_code == "MDW", ])[1])^2 + (xyc[, 2] - st_coordinates(air[air$iata_code == "MDW", ])[2])^2)
near_ord <- d_ord < d_mdw
by_air <- sapply(c(55, 65), function(th) c(ORD = sum(pop_pix[inn & !is.na(db) & db >= th & near_ord]), MDW = sum(pop_pix[inn & !is.na(db) & db >= th & !near_ord])))
colnames(by_air) <- c("55+", "65+"); print(round(by_air))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
NIGHT <- "#090d15"; LANDC <- "#151b28"; INKL <- "#e9e6dd"
COLS <- c("#23366b", "#3d4a99", "#7b45a6", "#c53f8a", "#f0644f", "#ffd36e"); names(COLS) <- LABELS

# Display raster: 90 m (mean of 3 x 3), projected to Illinois East
nz90 <- aggregate(nz, fact = 3, fun = "mean", na.rm = TRUE)
view_ll <- lonlat_box(-88.30, -87.55, 41.60, 42.12, n = 80)
view <- st_transform(view_ll, CRS_MAP); vb <- st_bbox(view)
grid_map <- rast(ext(vb["xmin"], vb["xmax"], vb["ymin"], vb["ymax"]), resolution = 90, crs = CRS_MAP)
nzp   <- project(nz90, grid_map, method = "bilinear")
landp <- project(aggregate(land, fact = 3, fun = "mean"), grid_map, method = "bilinear")
ndf <- as.data.frame(nzp, xy = TRUE, na.rm = TRUE); names(ndf)[3] <- "laeq"
ndf$band <- cut(ndf$laeq, BREAKS, labels = LABELS, right = FALSE); ndf <- ndf[!is.na(ndf$band), ]
ldf <- as.data.frame(landp, xy = TRUE, na.rm = TRUE); names(ldf)[3] <- "land"; ldf <- ldf[ldf$land > 0.5, ]

# Isophones: thin lines every 5 dB, the 55 and 65 dBA contours emphasised
fill_lo <- nzp; fill_lo[is.na(fill_lo)] <- 40
iso <- as.contour(focal(fill_lo, w = 3, fun = "mean", na.rm = TRUE), levels = c(50, 55, 60, 65, 70)) |> st_as_sf()
iso$lev <- as.numeric(iso$level)
airp <- st_transform(air, CRS_MAP); airp <- cbind(airp, st_coordinates(airp))
airp$label <- ifelse(airp$iata_code == "ORD", "O'Hare", "Midway")

# ==============================================================================
# 09. MAP
# ==============================================================================
sb_x <- vb["xmin"] + 6000; sb_y <- vb["ymin"] + 7000
p_map <- ggplot() +
  geom_raster(data = ldf, aes(x, y), fill = LANDC) +
  geom_raster(data = ndf, aes(x, y, fill = band)) +
  scale_fill_manual(values = COLS, guide = "none") +
  geom_sf(data = iso[!iso$lev %in% c(55, 65), ], colour = alpha("white", 0.18), linewidth = 0.12) +
  geom_sf(data = iso[iso$lev == 55, ], colour = alpha("white", 0.55), linewidth = 0.25, linetype = "22") +
  geom_sf(data = iso[iso$lev == 65, ], colour = "white", linewidth = 0.45) +
  geom_point(data = airp, aes(X, Y), shape = 21, size = 1.6, fill = "white", colour = NIGHT, stroke = 0.4) +
  geom_text(data = airp, aes(X, Y, label = label), nudge_x = -3500, size = 3, family = FONT, fontface = "bold", colour = INKL, hjust = 1) +
  annotate("text", x = vb["xmax"] - 6000, y = vb["ymax"] - 9000, label = "Lake Michigan", hjust = 1, size = 2.7, family = FONT, fontface = "italic", colour = alpha(INKL, 0.45)) +
  annotate("segment", x = sb_x, xend = sb_x + 10000, y = sb_y, yend = sb_y, colour = INKL, linewidth = 0.5) +
  annotate("text", x = sb_x + 5000, y = sb_y + 1500, label = "10 km", size = 2.5, family = FONT, colour = INKL) +
  annotate("text", x = vb["xmin"] + 4000, y = vb["ymax"] - 4000, label = "Solid white: 65 dBA   Dashed: 55 dBA", hjust = 0, vjust = 1, size = 2.4, family = FONT, colour = alpha(INKL, 0.85)) +
  coord_sf(xlim = c(vb["xmin"], vb["xmax"]), ylim = c(vb["ymin"], vb["ymax"]), expand = FALSE, crs = CRS_MAP, datum = NA) +
  theme_map(bg = NIGHT, fg = INKL, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Exposure bars: people per 5 dB band
fmt <- function(v) format(round(v, -2), big.mark = ",", trim = TRUE)
tab$lab <- ifelse(tab$people >= 500, fmt(tab$people), format(round(tab$people, -1), big.mark = ",", trim = TRUE))
p_bar <- ggplot(tab, aes(people, band, fill = band)) +
  geom_col(width = 0.68, show.legend = FALSE) +
  geom_text(aes(label = lab), hjust = -0.12, size = 2.8, family = FONT, colour = INKL) +
  scale_fill_manual(values = COLS) +
  scale_y_discrete(limits = rev(LABELS)) +
  scale_x_continuous(limits = c(0, max(tab$people) * 1.25), expand = c(0, 0)) +
  labs(title = "People in each band (dBA, LAeq 24 h)", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(text = element_text(colour = INKL), axis.text.y = element_text(size = 8, colour = INKL, hjust = 1, margin = margin(r = 5)),
        plot.title = element_text(size = 8.6, colour = INKL, margin = margin(b = 4)),
        plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Cumulative exposure text panel
mk <- function(th, n) sprintf("%s people at %s dBA or more", format(round(n, -2), big.mark = ",", trim = TRUE), th)
p_txt <- ggplot() +
  annotate("text", x = 0, y = 0.95, hjust = 0, vjust = 1, size = 3.3, family = FONT, fontface = "bold", colour = "#ffd36e",
           label = mk(65, n65)) +
  annotate("text", x = 0, y = 0.78, hjust = 0, vjust = 1, size = 3.0, family = FONT, fontface = "bold", colour = "#f0644f",
           label = mk(55, n55)) +
  annotate("text", x = 0, y = 0.61, hjust = 0, vjust = 1, size = 3.0, family = FONT, colour = INKL,
           label = sprintf("%s people at 45 dBA or more\n(%.0f%% of the %s in the window)", format(round(n45, -2), big.mark = ",", trim = TRUE), n45 / tot_win * 100, format(round(tot_win, -3), big.mark = ",", trim = TRUE))) +
  annotate("text", x = 0, y = 0.30, hjust = 0, vjust = 1, size = 2.6, family = FONT, colour = alpha(INKL, 0.85), lineheight = 1.1,
           label = sprintf("Nearest airport, 55 dBA or more:\nO'Hare %s, Midway %s.\nAt 65 dBA or more: O'Hare %s, Midway %s.",
                           fmt(by_air["ORD", "55+"]), fmt(by_air["MDW", "55+"]), fmt(by_air["ORD", "65+"]), fmt(by_air["MDW", "65+"]))) +
  scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(4, 2, 2, 8))

subtitle <- sprintf(paste0("Modelled 24-hour average aircraft noise (LAeq, 2022) around O'Hare and Midway, from the Bureau of Transportation Statistics, with people counted from ",
                           "2020 Census blocks: %s live where it reaches 55 dBA or more and %s at 65 dBA or more (%.2f%% of the %.1f million people in the window). ",
                           "LAeq has no night-time penalty, so 65 dBA here is not the FAA's DNL 65 threshold."),
                    format(round(n55, -2), big.mark = ",", trim = TRUE), format(round(n65, -2), big.mark = ",", trim = TRUE), n65 / tot_win * 100, tot_win / 1e6)

bottom <- (p_bar | p_txt) + plot_layout(widths = c(1.25, 1))
combined <- (p_map / bottom) + plot_layout(heights = c(6.2, 1.7)) +
  plot_annotation(
    title    = "Ripples Under the Flight Paths",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: BTS National Transportation Noise Map 2022, aviation (modelled LAeq 24 h, 30 m; below 45 dBA not provided); US Census 2020 TIGER/Line blocks (POP20); Natural Earth airports.",
                      "\nPeople are spread evenly over each census block (a block that is part water or park is spread over its whole area); census year 2020 meets noise year 2022.",
                      "\nAircraft only: road and rail noise are not included. The smaller noise blobs are other airports in the BTS model.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: NAD83 / Illinois State Plane East (EPSG:26971); areas counted in the source's Albers equal-area grid"),
    theme = theme(
      plot.background = element_rect(fill = NIGHT, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INKL, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INKL, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INKL, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "sound", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map, DAY, THEME, bg = NIGHT, fg = "#f2f2ee")

write_metadata(
  day = DAY, theme = THEME, title = "Ripples Under the Flight Paths",
  area = "Chicago area around O'Hare and Midway (88.60-87.50W, 41.50-42.20N)",
  question = "How many people in the Chicago area live inside modelled aircraft-noise contours of 55, 65 dBA and above?",
  main_data = "BTS National Transportation Noise Map 2022, aviation noise, LAeq 24 h, 30 m raster, Illinois layer (values under 45 dBA not provided)",
  secondary = "US Census 2020 TIGER/Line tabulation blocks with POP20 (Illinois); Natural Earth 1:10m airports",
  period = "Noise model year 2022; population April 2020",
  crs = "Analysis in the source's USA Contiguous Albers Equal Area (30 m); map in NAD83 / Illinois East (EPSG:26971)",
  resolution = "30 m noise grid; census blocks; 90 m display",
  packages = "terra, sf, dplyr, ggplot2, patchwork, ragg",
  limitations = "Modelled, not measured, noise (annual-average aircraft operations, FAA INM-type modelling as described by BTS; I did not check the model documentation line by line). LAeq(24 h) carries no night-time penalty, so it is not the FAA DNL 65 dB significance threshold and cannot be read as a regulatory contour. Aircraft only: road and rail are separate BTS files, not used. Population is spread evenly over each census block, so a block that includes water, a park or an airfield spreads its people over the whole block; census year (2020) differs from the noise year (2022); bands near 45 dBA are bounded by the source's 45 dBA floor and by the analysis window. Nearest-airport split uses Natural Earth airport points, not flight tracks, so it is only a rough attribution."
)
