# ==============================================================================
# Day 09: Urban / rural
# Toronto by day: is the city's land surface hotter or cooler than the countryside, suburbs and lake around it?
# Scientific question: how do summer daytime land-surface temperature and vegetation change
# with distance from the centre of Toronto, and is there a surface urban heat island by day?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_09_urban_rural.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("jsonlite", "httr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 9
THEME <- "Urban / rural"

CITY      <- "Toronto"
PLACE_F   <- raw_path("north_america", "toronto_osm", "place_toronto.json")   # OSM place node for Toronto (fetched below)
OVERPASS  <- "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
dir.create(dirname(PLACE_F), recursive = TRUE, showWarnings = FALSE)
if (!file.exists(PLACE_F) || file.size(PLACE_F) < 300) {
  for (i in 1:5) {
    st <- system2("curl", c("-s", "-m", "60", "-A", shQuote("Mozilla/5.0"), "--data-urlencode",
                            shQuote('data=[out:json][timeout:25];node["place"="city"]["name"="Toronto"](43.5,-79.5,43.8,-79.2);out;'),
                            shQuote(OVERPASS), "-o", shQuote(PLACE_F), "-w", shQuote("%{http_code}")), stdout = TRUE)
    if (identical(st, "200")) break
    Sys.sleep(8)
  }
  if (!identical(st, "200")) stop("Overpass failed for the Toronto place node")
  log_data(PLACE_F, "Overpass API (maps.mail.ru mirror), OpenStreetMap contributors (ODbL): place=city node named Toronto", DAY, "centre point for the Day 9 distance rings")
}
pl <- jsonlite::fromJSON(PLACE_F, simplifyVector = FALSE)$elements[[1]]
CENTRE_LL <- c(lon = pl$lon, lat = pl$lat)       # Toronto place node (OSM): downtown, near City Hall
RADIUS_KM <- 60
CRS_UTM   <- "EPSG:32617"                       # WGS84 / UTM 17N: Toronto (79.4 W) lies in this zone
CELL      <- 120                                # analysis cell (m): 4 x 4 Landsat pixels
SUMMERS   <- 2021:2024                          # June-August of each year, Landsat 8 and 9
MAX_SCENE_CLOUD <- 40                           # Toronto is cloudier than Riyadh; cloud is also masked pixel by pixel (QA_PIXEL)
MIN_OBS   <- 8                                  # clear summer observations needed per cell
BIN_KM    <- 1                                  # distance bin
SECTOR_DEG <- 5                                 # 72 transects

PC_STAC <- "https://planetarycomputer.microsoft.com/api/stac/v1"
PC_SAS  <- "https://planetarycomputer.microsoft.com/api/sas/v1/token"

WC <- c("10" = "Tree cover", "20" = "Shrubland", "30" = "Grassland", "40" = "Cropland",
        "50" = "Built-up", "60" = "Bare / sparse", "80" = "Open water")

# ==============================================================================
# 03. DATA DIRECTORIES AND ANALYSIS GRID
# ==============================================================================
raw_dir  <- raw_path("north_america", "landsat_toronto"); dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
proc_dir <- proc_path(DAY);                     dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
f_med <- file.path(proc_dir, "toronto_summer_median_120m.tif")
f_wc  <- file.path(proc_dir, "toronto_worldcover_dominant_120m.tif")

centre <- st_sfc(st_point(CENTRE_LL), crs = 4326) |> st_transform(CRS_UTM)
cxy <- st_coordinates(centre)[1, ]
half <- (RADIUS_KM + 2) * 1000
grid <- rast(xmin = floor((cxy[1] - half) / CELL) * CELL, xmax = ceiling((cxy[1] + half) / CELL) * CELL,
             ymin = floor((cxy[2] - half) / CELL) * CELL, ymax = ceiling((cxy[2] + half) / CELL) * CELL,
             resolution = CELL, crs = CRS_UTM)
aoi_ll <- st_transform(st_as_sfc(st_bbox(grid)), 4326) |> st_bbox()     # window in lon/lat for the STAC search
BBOX_STAC <- as.list(unname(aoi_ll[c("xmin", "ymin", "xmax", "ymax")]))

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# Landsat 8/9 Collection 2 Level-2 (surface temperature lwir11; surface reflectance red and nir08;
# QA_PIXEL) and ESA WorldCover 2021, read as cloud-optimised GeoTIFF windows from the Microsoft
# Planetary Computer (no registration needed).
# ==============================================================================
pc_token <- function(collection) {
  r <- httr::GET(file.path(PC_SAS, collection)); httr::stop_for_status(r)
  httr::content(r, as = "parsed")$token
}
stac_search <- function(body) {
  r <- httr::POST(file.path(PC_STAC, "search"), body = jsonlite::toJSON(body, auto_unbox = TRUE),
                  httr::content_type_json(), httr::timeout(120))
  httr::stop_for_status(r)
  jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)$features
}

if (!file.exists(f_med)) {
  feats <- do.call(c, lapply(SUMMERS, function(y) stac_search(list(
    collections = list("landsat-c2-l2"), bbox = BBOX_STAC, datetime = sprintf("%d-06-01/%d-08-31", y, y), limit = 200,
    query = list("eo:cloud_cover" = list(lt = MAX_SCENE_CLOUD), platform = list(`in` = list("landsat-8", "landsat-9")))))))
  ids <- vapply(feats, `[[`, "", "id"); feats <- feats[!duplicated(ids)]
  message(sprintf("%d summer scenes (cloud < %d%%), frames: %s", length(feats), MAX_SCENE_CLOUD,
                  paste(names(table(vapply(feats, function(f) paste(f$properties$`landsat:wrs_path`, f$properties$`landsat:wrs_row`), ""))),
                        table(vapply(feats, function(f) paste(f$properties$`landsat:wrs_path`, f$properties$`landsat:wrs_row`), "")), sep = ":", collapse = " ")))
  # acquisition time of the scenes (UTC), kept so the map can state the local overpass time
  tmin <- vapply(feats, function(f) { t <- as.POSIXct(f$properties$datetime, format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"); as.numeric(format(t, "%H")) * 60 + as.numeric(format(t, "%M")) }, 0)
  writeLines(sprintf("%.0f", median(tmin)), file.path(proc_dir, "overpass_median_utc_min.txt"))
  tok <- pc_token("landsat-c2-l2")
  files <- character()
  for (f in feats) {
    id  <- f$id
    out <- file.path(raw_dir, paste0(id, "_lst_ndvi_ov120m.tif"))
    if (!file.exists(out)) {
      message("  reading ", id)
      # gdalwarp straight onto the 120 m grid: GDAL reads the COG overview level nearest to 120 m, so only a few MB
      # per band cross the network (reading full-resolution windows took about a minute per band)
      bb <- as.vector(ext(grid))
      warp <- function(asset, method, nodata = TRUE) {
        tmp <- tempfile(fileext = ".tif")
        opts <- c("-t_srs", CRS_UTM, "-te", bb[1], bb[3], bb[2], bb[4], "-tr", CELL, CELL, "-r", method, "-of", "GTiff", "-overwrite",
                  if (nodata) c("-srcnodata", "0", "-dstnodata", "0"), "-ot", "Float32")
        sf::gdal_utils("warp", source = paste0("/vsicurl/", f$assets[[asset]]$href, "?", tok), destination = tmp, options = opts, quiet = TRUE)
        rast(tmp)
      }
      res <- tryCatch({
        lw <- warp("lwir11", "average"); rd <- warp("red", "average"); ni <- warp("nir08", "average")
        qa <- warp("qa_pixel", "near", nodata = FALSE)
        k <- ifel(lw > 0, lw * 0.00341802 + 149.0 - 273.15, NA)                     # surface temperature, deg C
        # Surface reflectance: DN * 0.0000275 - 0.2; NDVI = (NIR - red) / (NIR + red)
        rho_r <- ifel(rd > 0, rd * 0.0000275 - 0.2, NA); rho_n <- ifel(ni > 0, ni * 0.0000275 - 0.2, NA)
        nd <- (rho_n - rho_r) / (rho_n + rho_r)
        bad <- app(qa, function(v) bitwAnd(as.integer(v), 63L) != 0)                # fill, dilated cloud, cirrus, cloud, shadow, snow
        k <- mask(k, bad, maskvalues = TRUE); nd <- mask(nd, bad, maskvalues = TRUE)
        s <- c(k, nd); names(s) <- c("lst_c", "ndvi")
        s
      }, error = function(e) { message("    ", conditionMessage(e)); NULL })
      if (is.null(res) || all(is.na(values(res[[1]])))) { message("    skipped (no overlap or error)"); next }
      writeRaster(res, out, overwrite = TRUE)
    }
    files <- c(files, out)
  }
  log_data(raw_dir, "Microsoft Planetary Computer STAC, collection landsat-c2-l2 (USGS Landsat 8/9 Collection 2 Level-2)", DAY,
           sprintf("%d summer scenes %d-%d, lwir11/red/nir08/qa_pixel warped to a %d m grid from the COG overviews", length(files), min(SUMMERS), max(SUMMERS), CELL))

  stk  <- rast(lapply(files, function(p) rast(p)[["lst_c"]]))
  stkn <- rast(lapply(files, function(p) rast(p)[["ndvi"]]))
  nobs <- sum(!is.na(stk))
  med  <- ifel(nobs >= MIN_OBS, app(stk, median, na.rm = TRUE), NA)
  medn <- ifel(nobs >= MIN_OBS, app(stkn, median, na.rm = TRUE), NA)
  out <- c(med, medn, nobs); names(out) <- c("lst_c", "ndvi", "n_obs")
  writeRaster(out, f_med, overwrite = TRUE)
}

if (!file.exists(f_wc)) {
  fw <- stac_search(list(collections = list("esa-worldcover"), bbox = BBOX_STAC, limit = 10))
  fw <- Filter(function(f) grepl("2021_v200", f$id), fw)
  stopifnot(length(fw) >= 1)
  tokw <- pc_token("esa-worldcover")
  parts <- lapply(fw, function(f) {
    r <- rast(paste0("/vsicurl/", f$assets$map$href, "?", tokw))
    crop(r, ext(aoi_ll["xmin"] - 0.02, aoi_ll["xmax"] + 0.02, aoi_ll["ymin"] - 0.02, aoi_ll["ymax"] + 0.02))
  })
  wc <- if (length(parts) > 1) do.call(mosaic, parts) else parts[[1]]
  wc120 <- project(wc, grid, method = "mode"); names(wc120) <- "wc"
  writeRaster(wc120, f_wc, overwrite = TRUE, datatype = "INT1U")
  log_data(f_wc, "Microsoft Planetary Computer STAC, collection esa-worldcover (ESA WorldCover 2021 v200, CC-BY 4.0)", DAY, "dominant class per 120 m cell")
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
s    <- rast(f_med)
wc_r <- rast(f_wc)[["wc"]]
wdf <- as.data.frame(wc_r, xy = TRUE)                          # open water (Lake Ontario) is drawn on the map but not analysed
wdf$d_km <- sqrt((wdf$x - cxy[1])^2 + (wdf$y - cxy[2])^2) / 1000
water <- wdf[wdf$d_km <= RADIUS_KM & !is.na(wdf$wc) & wdf$wc == 80, c("x", "y")]
disc  <- wdf[wdf$d_km <= RADIUS_KM, c("x", "y")]               # every cell of the disc; the grey no-data layer is drawn first
cells <- as.data.frame(c(s, wc_r), xy = TRUE, na.rm = FALSE)
cells$dx <- cells$x - cxy[1]; cells$dy <- cells$y - cxy[2]
cells$d_km <- sqrt(cells$dx^2 + cells$dy^2) / 1000
cells$az   <- (atan2(cells$dx, cells$dy) * 180 / pi) %% 360       # degrees clockwise from north
inD <- cells$d_km <= RADIUS_KM & !is.na(cells$wc) & cells$wc != 80; qd <- floor(cells$az / 90)
message("Land cells without an LST value, by quadrant (NE, SE, SW, NW): ", paste(sprintf("%.0f%%", sapply(0:3, function(k) 100 * mean(is.na(cells$lst_c[inD & qd == k])))), collapse = "  "))
cells <- cells[cells$d_km <= RADIUS_KM & !is.na(cells$lst_c) & !is.na(cells$wc), ]
cells$wc_name <- factor(WC[as.character(cells$wc)], levels = WC)
message(sprintf("%d analysed 120 m cells within %d km; median clear observations per cell: %d; LST %.1f to %.1f C",
                nrow(cells), RADIUS_KM, median(cells$n_obs), min(cells$lst_c), max(cells$lst_c)))
message(sprintf("Open-water cells in the disc: %d (%.0f%% of the %d-km disc, Lake Ontario)", nrow(water), 100 * nrow(water) / (pi * (RADIUS_KM * 1000 / CELL)^2), RADIUS_KM))
# Land cells with no surface-temperature value in any scene (the USGS ST band is 0 there while reflectance is present)
land_n <- sum(wdf$d_km <= RADIUS_KM & !is.na(wdf$wc) & wdf$wc != 80)
nodata_pct <- 100 * (1 - sum(cells$wc != 80) / land_n)
ne <- cells$az >= 0 & cells$az < 90
message(sprintf("Land cells in the disc: %d; with no LST value: %.1f%%", land_n, nodata_pct))
# Open water (Lake Ontario, reservoirs) is not part of the question
cells <- cells[cells$wc != 80, ]

# ==============================================================================
# 06-07. ANALYSIS
# ==============================================================================
cells$bin    <- floor(cells$d_km / BIN_KM) * BIN_KM + BIN_KM / 2
cells$sector <- floor(cells$az / SECTOR_DEG) + 1                   # 1..72

# Mean per (sector, distance bin), then across the 72 transects
sb <- cells |> group_by(sector, bin) |> summarise(lst = mean(lst_c), ndvi = mean(ndvi, na.rm = TRUE), n = n(), .groups = "drop") |> filter(n >= 3)
prof <- sb |> group_by(bin) |>
  summarise(lst_mean = mean(lst), lst_lo = quantile(lst, 0.10), lst_hi = quantile(lst, 0.90),
            ndvi_mean = mean(ndvi), ndvi_lo = quantile(ndvi, 0.10), ndvi_hi = quantile(ndvi, 0.90), n_sec = n(), .groups = "drop")

core  <- cells$d_km < 10
outer <- cells$d_km >= 40
m_core <- mean(cells$lst_c[core]); m_outer <- mean(cells$lst_c[outer])
nd_core <- mean(cells$ndvi[core], na.rm = TRUE); nd_outer <- mean(cells$ndvi[outer], na.rm = TRUE)
veg_core <- mean(cells$ndvi[core] >= 0.2, na.rm = TRUE) * 100; veg_outer <- mean(cells$ndvi[outer] >= 0.2, na.rm = TRUE) * 100
# Per transect: is the core cooler than the outer desert?
sec <- cells |> group_by(sector) |>
  summarise(c = mean(lst_c[d_km < 10]), o = mean(lst_c[d_km >= 40]), nc = sum(d_km < 10), no = sum(d_km >= 40), .groups = "drop") |>
  filter(nc >= 20, no >= 20)
frac_cooler <- mean(sec$c < sec$o) * 100
# Like with like, by land cover: built-up ground in the core against built-up ground in the outer ring, and against the vegetated land of the outer ring
lc <- function(code, sel) mean(cells$lst_c[cells$wc == code & sel])
bu_all <- mean(cells$lst_c[cells$wc == 50]); bu_core <- lc(50, core); bu_out <- lc(50, outer)
crop_out <- lc(40, outer); tree_out <- lc(10, outer); grass_out <- lc(30, outer)
frac_warmer <- mean(sec$c > sec$o) * 100
cls <- cells |> group_by(wc_name) |> summarise(n = n(), mean = mean(lst_c), lo = quantile(lst_c, 0.1), hi = quantile(lst_c, 0.9), ndvi = mean(ndvi, na.rm = TRUE), .groups = "drop")
print(as.data.frame(cls)); print(as.data.frame(prof[prof$bin %in% c(0.5, 5.5, 10.5, 20.5, 30.5, 40.5, 50.5, 59.5), ]))
message(sprintf("Core (<10 km) %.1f C vs outer (40-60 km) %.1f C: %+.1f C; NDVI %.3f vs %.3f; vegetated (NDVI>=0.2) %.1f%% vs %.1f%%",
                m_core, m_outer, m_core - m_outer, nd_core, nd_outer, veg_core, veg_outer))
message(sprintf("%d of %d transects have a cooler core than outer desert (%.0f%%)", sum(sec$c < sec$o), nrow(sec), frac_cooler))
message(sprintf("Built-up cells: %.1f C (all), %.1f C (core), %.1f C (40-60 km); outer ring: cropland %.1f, grassland %.1f, tree cover %.1f C", bu_all, bu_core, bu_out, crop_out, grass_out, tree_out))
message(sprintf("Built-up core minus cropland (40-60 km): %+.1f C; minus tree cover: %+.1f C; %d of %d transects warmer in the core (%.0f%%)", bu_core - crop_out, bu_core - tree_out, sum(sec$c > sec$o), nrow(sec), frac_warmer))
cnt <- function(code, sel) sum(cells$wc == code & sel)
message(sprintf("Cell counts: built-up core %d, built-up outer %d, cropland outer %d, grassland outer %d, tree cover outer %d", cnt(50, core), cnt(50, outer), cnt(40, outer), cnt(30, outer), cnt(10, outer)))
message(sprintf("Median Landsat overpass %s UTC = %s EDT", format(as.POSIXct(as.numeric(readLines(file.path(proc_dir, "overpass_median_utc_min.txt"))) * 60, origin = "1970-01-01", tz = "UTC"), "%H:%M"), format(as.POSIXct(as.numeric(readLines(file.path(proc_dir, "overpass_median_utc_min.txt"))) * 60 - 4 * 3600, origin = "1970-01-01", tz = "UTC"), "%H:%M")))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
files_used <- list.files(raw_dir, "ov120m.tif$")
ovp_utc <- as.numeric(readLines(file.path(proc_dir, "overpass_median_utc_min.txt")))
ovp_edt <- format(as.POSIXct(ovp_utc * 60 - 4 * 3600, origin = "1970-01-01", tz = "UTC"), "%H:%M")   # summer = EDT (UTC-4)
WATER <- "#cfe0ea"; BLUE <- "#3b6f93"; NODATA <- "#b9b6ae"
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"; GREEN <- "#2f7d4f"
HEAT <- scale_pal("heat")
lim <- as.numeric(quantile(cells$lst_c, c(0.01, 0.995)))
ring_df <- function(r_km, n = 361) data.frame(x = cxy[1] + r_km * 1000 * sin(seq(0, 2 * pi, length.out = n)),
                                              y = cxy[2] + r_km * 1000 * cos(seq(0, 2 * pi, length.out = n)), r = r_km)
rings <- do.call(rbind, lapply(c(10, 20, 40, 60), ring_df))
ring_lab <- data.frame(r = c(10, 20, 40, 60), x = cxy[1] + c(10, 20, 40, 60) * 1000 * sin(pi / 4), y = cxy[2] + c(10, 20, 40, 60) * 1000 * cos(pi / 4),
                       lab = paste0(c(10, 20, 40, 60), " km"))

# ==============================================================================
# 09. MAP
# ==============================================================================
R <- RADIUS_KM * 1000
p_map <- ggplot() +
  geom_raster(data = disc, aes(x, y), fill = NODATA) +
  geom_raster(data = water, aes(x, y), fill = WATER) +
  geom_raster(data = cells, aes(x, y, fill = lst_c)) +
  scale_fill_gradientn(colours = HEAT, limits = lim, oob = scales::squish, guide = "none") +
  geom_path(data = rings, aes(x, y, group = r), colour = alpha("white", 0.75), linewidth = 0.25, linetype = "22") +
  geom_path(data = ring_df(RADIUS_KM), aes(x, y), colour = alpha(INK, 0.7), linewidth = 0.4) +
  geom_label(data = ring_lab, aes(x, y, label = lab), size = 2.3, family = FONT, colour = INK, fill = alpha(PAPER, 0.8), linewidth = 0, label.padding = unit(0.1, "lines")) +
  geom_point(aes(cxy[1], cxy[2]), shape = 21, size = 2.2, fill = "white", colour = INK, stroke = 0.6) +
  annotate("text", x = cxy[1] + 2500, y = cxy[2] - 2500, label = "Toronto centre", hjust = 0, vjust = 1, size = 2.5, family = FONT, fontface = "bold", colour = INK) +
  annotate("text", x = cxy[1] + 9000, y = cxy[2] - 30000, label = "Lake Ontario (water: not analysed)", size = 2.7, family = FONT, fontface = "italic", colour = BLUE) +
  annotate("text", x = cxy[1], y = cxy[2] + R + 3500, label = "N", size = 3, family = FONT, fontface = "bold", colour = INK) +
  coord_fixed(xlim = cxy[1] + c(-1, 1) * (R + 6000), ylim = cxy[2] + c(-1, 1) * (R + 7000), expand = FALSE) +
  theme_map(bg = PAPER, fg = INK, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Profile panels
p_prof <- ggplot(prof, aes(bin)) +
  geom_ribbon(aes(ymin = lst_lo, ymax = lst_hi), fill = "#e08a3c", alpha = 0.28) +
  geom_line(aes(y = lst_mean), colour = "#a8330f", linewidth = 0.8) +
  scale_x_continuous(breaks = c(0, 20, 40, 60), expand = c(0, 0)) + scale_y_continuous(labels = function(v) paste0(v, "°")) +
  labs(title = "Surface temperature (°C)", x = "Distance from centre (km)", y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 8.6, colour = INK), axis.title.x = element_text(size = 7.5, colour = alpha(INK, 0.8)),
        axis.text = element_text(colour = INK, size = 7.5), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))
p_ndvi <- ggplot(prof, aes(bin)) +
  geom_ribbon(aes(ymin = ndvi_lo, ymax = ndvi_hi), fill = GREEN, alpha = 0.25) +
  geom_line(aes(y = ndvi_mean), colour = GREEN, linewidth = 0.8) +
  scale_x_continuous(breaks = c(0, 20, 40, 60), expand = c(0, 0)) +
  labs(title = "Vegetation index (NDVI)", x = "Distance from centre (km)", y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 8.6, colour = INK), axis.title.x = element_text(size = 7.5, colour = alpha(INK, 0.8)),
        axis.text = element_text(colour = INK, size = 7.5), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 6))
grp <- data.frame(g = c("Built-up\n<10 km", "Built-up\n40\u201360 km", "Crop-\nland", "Grass-\nland", "Tree\ncover"),
                  sel = I(list(cells$wc == 50 & core, cells$wc == 50 & outer, cells$wc == 40 & outer, cells$wc == 30 & outer, cells$wc == 10 & outer)))
cls_plot <- do.call(rbind, lapply(seq_len(nrow(grp)), function(i) { v <- cells$lst_c[grp$sel[[i]]]
  data.frame(g = grp$g[i], n = length(v), mean = mean(v), lo = quantile(v, 0.1), hi = quantile(v, 0.9)) }))
cls_plot$g <- factor(cls_plot$g, levels = grp$g)
print(cls_plot)
cls_cols <- setNames(c("#6f6f78", "#9a9aa3", "#d8c27a", "#a8c27a", "#3f7f55"), grp$g)
p_cls <- ggplot(cls_plot, aes(g, mean, fill = g)) +
  geom_col(width = 0.65, show.legend = FALSE, colour = alpha(INK, 0.3), linewidth = 0.2) +
  geom_errorbar(aes(ymin = lo, ymax = hi), width = 0.22, linewidth = 0.3, colour = INK) +
  geom_text(aes(y = lo - 0.6, label = sprintf("%.1f", mean)), size = 2.4, family = FONT, colour = INK, vjust = 1) +
  scale_fill_manual(values = cls_cols) + coord_cartesian(ylim = c(min(cls_plot$lo) - 3, max(cls_plot$hi) + 1)) +
  scale_y_continuous(labels = function(v) paste0(v, "\u00b0"), oob = scales::oob_keep) +
  labs(title = "By land cover (40\u201360 km unless stated)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(), panel.grid.major.y = element_line(colour = alpha(INK, 0.1), linewidth = 0.25),
        plot.title = element_text(size = 8.6, colour = INK), axis.text.x = element_text(size = 6.6, colour = INK, angle = 0, lineheight = 0.9),
        axis.text.y = element_text(colour = INK, size = 7.5), plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 6))

# Key (colour bar + vegetation swatch)
bar <- data.frame(v = seq(lim[1], lim[2], length.out = 100))
p_key <- ggplot() +
  geom_raster(data = bar, aes(v, 0.5, fill = v)) + scale_fill_gradientn(colours = HEAT, limits = lim, guide = "none") +
  annotate("text", x = lim[1], y = 1.1, label = sprintf("%.0f°C", lim[1]), hjust = 0, vjust = 0, size = 2.7, family = FONT, colour = INK) +
  annotate("text", x = lim[2], y = 1.1, label = sprintf("%.0f°C", lim[2]), hjust = 1, vjust = 0, size = 2.7, family = FONT, colour = INK) +
  annotate("tile", x = lim[1] + 0.05 * diff(lim), y = -0.55, width = 0.09 * diff(lim), height = 0.5, fill = NODATA, colour = alpha(INK, 0.3), linewidth = 0.2) +
  annotate("text", x = lim[1] + 0.12 * diff(lim), y = -0.55, label = "No surface-temperature value in the USGS product", hjust = 0, size = 2.5, family = FONT, colour = INK) +
  annotate("tile", x = lim[1] + 0.60 * diff(lim), y = -0.55, width = 0.09 * diff(lim), height = 0.5, fill = WATER, colour = alpha(INK, 0.3), linewidth = 0.2) +
  annotate("text", x = lim[1] + 0.67 * diff(lim), y = -0.55, label = "Open water (not analysed)", hjust = 0, size = 2.5, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(lim[1], lim[2]), expand = expansion(mult = c(0, 0))) + scale_y_continuous(limits = c(-1, 1.6), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 40, 0, 40))

subtitle <- sprintf(paste0("Median summer land-surface temperature at Landsat's midday pass (median %s EDT), 2021\u20132024. Land within 10 km of the centre averages %.1f \u00b0C against ",
                           "%.1f \u00b0C at 40\u201360 km, and the core is warmer along %.0f%% of the %d transects that reach land at both ends. The heat follows the ground, not the distance: ",
                           "built-up land reads %.1f \u00b0C in the core and %.1f \u00b0C 40\u201360 km out, against %.1f \u00b0C on cropland and %.1f \u00b0C under trees. ",
                           "By day, Toronto is a surface heat island here, and the heat sits on its built-up ground."),
                    ovp_edt, m_core, m_outer, frac_warmer, nrow(sec), bu_core, bu_out, crop_out, tree_out)

bottom <- (p_prof | p_ndvi | p_cls) + plot_layout(widths = c(1, 1, 1.15))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(6.0, 0.45, 1.5)) +
  plot_annotation(
    title    = "Toronto by Day: A Heat Island",
    subtitle = paste(strwrap(subtitle, 100), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: Landsat 8/9 Collection 2 Level-2 surface temperature and reflectance (USGS) and ESA WorldCover 2021 (CC-BY 4.0), via the Microsoft Planetary Computer.",
                      "\nCentre: OpenStreetMap place node for Toronto (downtown). Skin temperature at one midday hour in summer: not air temperature, and not night.",
                      "\nGrey: no temperature value in any scene (", sprintf("%.0f", nodata_pct), "% of the land; the band is empty there while reflectance exists, cause not investigated). Lake Ontario (", sprintf("%.0f", 100 * nrow(water) / (pi * (RADIUS_KM * 1000 / CELL)^2)), "% of the disc) is not analysed.",
                      "\nThe 40\u201360 km ring is not all rural: it holds towns such as Oshawa (about ", format(round(cnt(50, outer) * CELL^2 / 1e6, -1)), " km\u00b2 of built-up ground), hence the land-cover bars. Bands show the 10\u201390% range across transects.",
                      "\n", length(files_used), " scenes (scene cloud < ", MAX_SCENE_CLOUD, "%), cloud also masked per pixel.   Map and analysis: ", AUTHOR, "   |   Projection: UTM zone 17N (EPSG:32617)"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.8, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
      plot.title.position = "plot", plot.caption.position = "plot",
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "urban_rural", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(6, 0.45)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Toronto by Day: A Heat Island",
  area = sprintf("Toronto and a %d km radius, including the western end of Lake Ontario (centre %.4fE, %.4fN)", RADIUS_KM, CENTRE_LL["lon"], CENTRE_LL["lat"]),
  question = "How do summer daytime land-surface temperature and vegetation change with distance from the centre of Toronto, and is there a surface urban heat island by day?",
  main_data = "Landsat 8/9 Collection 2 Level-2: lwir11 surface temperature, red and nir08 surface reflectance (NDVI), QA_PIXEL (Microsoft Planetary Computer)",
  secondary = "ESA WorldCover 2021 v200 (10 m, dominant class per 120 m cell); Toronto centre from the OpenStreetMap place node (Overpass mirror)",
  period = sprintf("June-August 2021-2024, daytime overpasses (median %s UTC = %s EDT)", format(as.POSIXct(ovp_utc * 60, origin = "1970-01-01", tz = "UTC"), "%H:%M"), ovp_edt),
  crs = "UTM zone 17N (EPSG:32617)",
  resolution = "30 m Landsat pixels (thermal ~100 m resampled) aggregated to 120 m analysis cells; 1 km distance bins; 5 degree sectors (72 transects, 55 reach land at both ends)",
  packages = "terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg",
  limitations = paste0("Land-surface (skin) temperature, not air temperature; one midday overpass in summer, so the result describes that hour and says nothing about night-time heat islands, which are usually stronger and may differ in size; median of the clear observations of four summers (cells need at least 8); ", length(files_used), " of the 100 scenes found (scene cloud below 40%) were read, two returned no data (a looser limit than a drier climate needs; cloud, shadow and snow are also masked pixel by pixel), from five Landsat frames (paths 17-19, rows 29-30) merged cell by cell, so different cells use different dates; bands are read from the COG overview level nearest 120 m and QA flags are sampled by nearest neighbour; Lake Ontario (about ", sprintf("%.0f", 100 * nrow(water) / (pi * (RADIUS_KM * 1000 / CELL)^2)), "% of the 60 km disc) is drawn but excluded from every statistic, and cells at the shoreline mix land and water, which cools the distance bins nearest the lake; the USGS surface-temperature band is empty (value 0) in every scene for about ", sprintf("%.0f", nodata_pct), "% of the land (24% of the land of the north-east quadrant, 4% of the north-west, none elsewhere; reflectance exists there; cause not investigated), drawn grey, so the north-east is under-sampled in every distance bin and statistic; the 40-60 km 'rural' ring is not purely rural (it includes towns such as Oshawa and about ", format(round(cnt(50, outer) * CELL^2 / 1e6, -1)), " km2 of built-up ground), so land-cover groups are shown beside distance; WorldCover class is the dominant 10 m class per 120 m cell; distance is straight-line from one OSM centre point (downtown); only the ", nrow(sec), " of 72 transects that have at least 20 land cells both within 10 km and beyond 40 km enter the transect count, because the southern ones cross the lake; transects are not independent; the contrast mixes land cover and distance, so it shows that the city is warmer, not why beyond what the land-cover bars suggest.")
)
