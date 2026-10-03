# ==============================================================================
# Day 13: Interactions
# Land and lake: cropland in the Maumee watershed and the late-summer chlorophyll signal in
# western Lake Erie, where the river enters.
# Scientific question: where does intensively cropped land in the Maumee watershed coincide with
# the footprint of the summer algal-bloom signal in the lake, and how does that signal fall away
# with distance from the river mouth?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_13_interactions.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)
need("jsonlite", "httr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 13
THEME <- "Interactions"

CRS_ALB <- "EPSG:5070"                               # NAD83 / Conus Albers: the native CRS of the Cropland Data Layer
CDL_YEAR <- 2021                                     # latest year in the Planetary Computer collection
MAUMEE_HUC8 <- sprintf("0410000%d", 3:9)             # St. Joseph ... Lower Maumee: the Maumee watershed
LAKE_LL <- c(xmin = -83.70, ymin = 41.30, xmax = -82.40, ymax = 41.95)   # western Lake Erie window
BLOOM_YEARS <- 2021:2024                             # August-September of each year
MAX_SCENE_CLOUD <- 50
CELL_LAKE <- 100                                     # m, Sentinel-2 bloom grid
CELL_LAND <- 90                                      # m, cropland fraction grid (3 x 3 CDL pixels)
NDCI_BLOOM <- 0.10                                   # NDCI at or above this counts as a high-chlorophyll observation (see limitations)
MIN_OBS <- 8                                         # clear observations a lake cell needs

PC_STAC <- "https://planetarycomputer.microsoft.com/api/stac/v1"
PC_SAS  <- "https://planetarycomputer.microsoft.com/api/sas/v1/token"

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
mau_dir  <- raw_path("north_america", "maumee"); dir.create(mau_dir, recursive = TRUE, showWarnings = FALSE)
s2_dir   <- file.path(mau_dir, "s2_ndci_100m"); dir.create(s2_dir, showWarnings = FALSE)
ne_dir   <- raw_path("europe_africa", "natural_earth")
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
f_huc    <- file.path(mau_dir, "wbd_huc10_041000.geojson")
f_riv    <- file.path(mau_dir, "osm_rivers_maumee_window.json")
f_crop   <- file.path(proc_dir, sprintf("crop_fraction_%dm_cdl%d.tif", CELL_LAND, CDL_YEAR))

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# USGS WBD 10-digit watersheds (REST), OSM rivers (Overpass mirror), USDA Cropland Data Layer 2021 and
# Sentinel-2 L2A (Planetary Computer, read from COG overviews), Natural Earth lakes.
# ==============================================================================
stopifnot(file.exists(f_huc), file.exists(f_riv))
ensure_file(file.path(ne_dir, "ne_10m_lakes.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_lakes.zip", DAY, "Natural Earth 1:10m lakes")

pc_token <- function(collection) { r <- httr::GET(file.path(PC_SAS, collection)); httr::stop_for_status(r); httr::content(r, as = "parsed")$token }
stac_search <- function(body) {
  r <- httr::POST(file.path(PC_STAC, "search"), body = jsonlite::toJSON(body, auto_unbox = TRUE), httr::content_type_json(), httr::timeout(120))
  httr::stop_for_status(r)
  jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)$features
}

# --- watershed (HUC10 units of the seven Maumee HUC8s) ---
huc <- st_read(f_huc, quiet = TRUE) |> st_transform(CRS_ALB) |> st_make_valid()
huc$huc8 <- substr(huc$huc10, 1, 8)
huc <- huc[huc$huc8 %in% MAUMEE_HUC8, ]
HUC8_NAMES <- c("04100003" = "St. Joseph", "04100004" = "St. Marys", "04100005" = "Upper Maumee", "04100006" = "Tiffin",
                "04100007" = "Auglaize", "04100008" = "Blanchard", "04100009" = "Lower Maumee")
huc$huc8_name <- HUC8_NAMES[huc$huc8]
wshed <- st_union(huc) |> st_sf()
wshed_km2 <- as.numeric(st_area(wshed)) / 1e6
message(sprintf("%d HUC10 units, Maumee watershed %.0f km2", nrow(huc), wshed_km2))

# --- cropland fraction at 90 m from the CDL ---
wb <- st_bbox(wshed) + c(-5000, -5000, 5000, 5000)
land_grid <- rast(xmin = floor(wb["xmin"] / CELL_LAND) * CELL_LAND, xmax = ceiling(wb["xmax"] / CELL_LAND) * CELL_LAND,
                  ymin = floor(wb["ymin"] / CELL_LAND) * CELL_LAND, ymax = ceiling(wb["ymax"] / CELL_LAND) * CELL_LAND, resolution = CELL_LAND, crs = CRS_ALB)
if (!file.exists(f_crop)) {
  bb_ll <- st_bbox(st_transform(st_as_sfc(st_bbox(land_grid)), 4326))
  feats <- stac_search(list(collections = list("usda-cdl"), bbox = as.list(unname(bb_ll[c("xmin", "ymin", "xmax", "ymax")])),
                            datetime = sprintf("%d-01-01/%d-12-31", CDL_YEAR, CDL_YEAR), limit = 50))
  feats <- Filter(function(f) startsWith(f$id, "cropland_"), feats)               # the collection also holds "cultivated" and "frequency" items
  message(length(feats), " CDL tiles for ", CDL_YEAR)
  tok <- pc_token("usda-cdl")
  tiles <- lapply(feats, function(f) {
    r <- rast(paste0("/vsicurl/", f$assets$cropland$href, "?", tok))
    a <- as.vector(ext(r)); g <- as.vector(ext(land_grid))
    xl <- max(a[1], g[1]); xh <- min(a[2], g[2]); yl <- max(a[3], g[3]); yh <- min(a[4], g[4])
    if (xl >= xh || yl >= yh) return(NULL)                        # tile does not touch the window
    crop(r, ext(xl, xh, yl, yh))
  })
  tiles <- Filter(Negate(is.null), tiles)
  cdl <- if (length(tiles) > 1) do.call(mosaic, c(tiles, fun = "first")) else tiles[[1]]
  # Cultivated crops: CDL codes 1-60 and 204-254 (pasture/hay codes 36-37 and grassland 176 are not crop here; 61 fallow is not counted)
  crop <- (cdl >= 1 & cdl <= 60 & !(cdl %in% c(37))) | (cdl >= 204 & cdl <= 254)
  cornsoy <- (cdl == 1 | cdl == 5)
  cf <- c(aggregate(crop * 1, fact = CELL_LAND / 30, fun = "mean"), aggregate(cornsoy * 1, fact = CELL_LAND / 30, fun = "mean"))
  names(cf) <- c("crop", "cornsoy")
  cf <- resample(cf, land_grid, method = "near")
  writeRaster(cf, f_crop, overwrite = TRUE)
  log_data(f_crop, sprintf("Microsoft Planetary Computer STAC, collection usda-cdl (USDA NASS Cropland Data Layer %d), %d tiles", CDL_YEAR, length(tiles)), DAY, "cropland and corn+soy fraction at 90 m")
}
cf <- rast(f_crop)

# --- Lake Erie outline and the Sentinel-2 grid over the western basin ---
lakes <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_lakes.zip")), quiet = TRUE) |> st_make_valid()
erie <- lakes[grepl("Erie", lakes$name), ] |> st_transform(CRS_ALB)
lk_ex <- ext(project(vect(st_as_sfc(st_bbox(c(xmin = LAKE_LL[["xmin"]], ymin = LAKE_LL[["ymin"]], xmax = LAKE_LL[["xmax"]], ymax = LAKE_LL[["ymax"]]), crs = 4326))), CRS_ALB))
lake_grid <- rast(ext(floor(lk_ex[1] / CELL_LAKE) * CELL_LAKE, ceiling(lk_ex[2] / CELL_LAKE) * CELL_LAKE, floor(lk_ex[3] / CELL_LAKE) * CELL_LAKE, ceiling(lk_ex[4] / CELL_LAKE) * CELL_LAKE),
                  resolution = CELL_LAKE, crs = CRS_ALB)
lake_mask <- rasterize(vect(erie), lake_grid, field = 1)

# --- Sentinel-2: NDCI = (B05 - B04) / (B05 + B04) per scene, clouds/shadow/cirrus removed with the scene classification ---
bbs <- as.vector(ext(lake_grid))
BBOX_LL <- as.list(unname(c(LAKE_LL["xmin"], LAKE_LL["ymin"], LAKE_LL["xmax"], LAKE_LL["ymax"])))
s2_files <- character()
for (y in BLOOM_YEARS) {
  feats <- stac_search(list(collections = list("sentinel-2-l2a"), bbox = BBOX_LL, datetime = sprintf("%d-08-01/%d-09-30", y, y), limit = 200,
                            query = list("eo:cloud_cover" = list(lt = MAX_SCENE_CLOUD))))
  ids <- vapply(feats, `[[`, "", "id"); feats <- feats[!duplicated(ids)]
  todo <- Filter(function(f) !file.exists(file.path(s2_dir, paste0(f$id, "_ndci.tif"))), feats)
  message(sprintf("%d: %d scenes (%d to read)", y, length(feats), length(todo)))
  s2_files <- c(s2_files, file.path(s2_dir, paste0(vapply(feats, `[[`, "", "id"), "_ndci.tif")))
  if (!length(todo)) next
  tok <- pc_token("sentinel-2-l2a")
  for (f in todo) {
    out <- file.path(s2_dir, paste0(f$id, "_ndci.tif"))
    warp <- function(asset, method, nodata = TRUE) {
      tmp <- tempfile(fileext = ".tif")
      opts <- c("-t_srs", CRS_ALB, "-te", bbs[1], bbs[3], bbs[2], bbs[4], "-tr", CELL_LAKE, CELL_LAKE, "-r", method, "-of", "GTiff", "-overwrite", "-ot", "Float32",
                if (nodata) c("-srcnodata", "0", "-dstnodata", "0"))
      sf::gdal_utils("warp", source = paste0("/vsicurl/", f$assets[[asset]]$href, "?", tok), destination = tmp, options = opts, quiet = TRUE)
      rast(tmp)
    }
    res <- tryCatch({
      rd <- warp("B04", "average"); re <- warp("B05", "average"); sc <- warp("SCL", "near", nodata = FALSE)
      # Surface reflectance = (DN - offset) / 10000; the offset is 1000 from processing baseline 04.00, 0 before (a ratio such as NDCI needs the offset applied)
      pb <- suppressWarnings(as.numeric(f$properties$`s2:processing_baseline`))
      off <- if (!is.na(pb) && pb >= 4) 1000 else 0
      r4 <- (rd - off) / 10000; r5 <- (re - off) / 10000
      nd <- (r5 - r4) / (r5 + r4)
      bad <- sc %in% c(0, 1, 3, 8, 9, 10, 11)                  # no data, saturated, cloud shadow, cloud, cirrus, snow
      nd <- ifel(bad | (rd == 0) | (re == 0), NA, nd)
      nd <- ifel(nd < -1 | nd > 1, NA, nd)
      nd
    }, error = function(e) { message("   ", f$id, ": ", conditionMessage(e)); NULL })
    if (is.null(res) || all(is.na(values(res)))) { file.create(out); next }
    writeRaster(round(res * 1000), out, overwrite = TRUE, datatype = "INT2S", NAflag = -32768)
  }
  log_data(s2_dir, "Microsoft Planetary Computer STAC, collection sentinel-2-l2a (ESA Copernicus Sentinel-2 L2A); B04, B05, SCL read from COG overviews at 100 m", DAY, sprintf("%d Aug-Sep scenes, NDCI x 1000 (INT16)", y))
}
s2_files <- unique(s2_files[file.exists(s2_files) & file.size(s2_files) > 0])
message(length(s2_files), " Sentinel-2 NDCI scenes available")

# ==============================================================================
# 05-07. ANALYSIS
# ==============================================================================
# --- Cropland per sub-watershed ---
huc$id <- seq_len(nrow(huc))
hid <- rasterize(vect(huc), land_grid, field = "id")
zc <- zonal(cf, hid, fun = "sum", na.rm = TRUE)                                     # sums of cropland / corn+soy fractions per HUC10
zn <- zonal(hid * 0 + 1, hid, fun = "sum", na.rm = TRUE)                            # number of 90 m cells per HUC10
zt <- data.frame(id = zc[[1]], crop_cells = zc$crop, cornsoy_cells = zc$cornsoy, cells = zn[[2]])
huc <- merge(huc, zt, by = "id", all.x = TRUE)
huc$crop_pct <- huc$crop_cells / huc$cells * 100
huc$cornsoy_pct <- huc$cornsoy_cells / huc$cells * 100
huc8 <- huc |> st_drop_geometry() |> group_by(huc8, huc8_name) |>
  summarise(km2 = sum(areasqkm), crop_km2 = sum(crop_cells) * CELL_LAND^2 / 1e6, cornsoy_km2 = sum(cornsoy_cells) * CELL_LAND^2 / 1e6, cells = sum(cells), .groups = "drop") |>
  mutate(crop_pct = crop_km2 / (cells * CELL_LAND^2 / 1e6) * 100, cornsoy_pct = cornsoy_km2 / (cells * CELL_LAND^2 / 1e6) * 100) |> arrange(desc(crop_pct))
print(as.data.frame(huc8))
crop_tot <- sum(huc8$crop_km2); area_tot <- sum(huc8$cells) * CELL_LAND^2 / 1e6
cs_tot <- sum(huc8$cornsoy_km2)
message(sprintf("Maumee watershed: cropland %.0f km2 = %.0f%% of %.0f km2; corn + soybeans %.0f km2 (%.0f%% of crop)", crop_tot, crop_tot / area_tot * 100, area_tot, cs_tot, cs_tot / crop_tot * 100))

# --- Bloom signal in the lake ---
lm <- values(lake_mask)[, 1] == 1; lm[is.na(lm)] <- FALSE
THR <- c(0.05, NDCI_BLOOM, 0.15)
n_obs <- rep(0L, ncell(lake_grid)); n_hi <- n_obs; s_nd <- rep(0, ncell(lake_grid)); n_thr <- lapply(THR, function(x) n_obs)
for (fpath in s2_files) {
  v <- values(rast(fpath))[, 1] / 1000
  ok <- !is.na(v) & lm
  n_obs <- n_obs + ok; hi <- ok & v >= NDCI_BLOOM; n_hi <- n_hi + hi; s_nd <- s_nd + ifelse(ok, v, 0)
  for (j in seq_along(THR)) n_thr[[j]] <- n_thr[[j]] + (ok & v >= THR[j])
}
freq <- ifelse(lm & n_obs >= MIN_OBS, n_hi / n_obs, NA_real_)
mean_nd <- ifelse(lm & n_obs >= MIN_OBS, s_nd / n_obs, NA_real_)
fr <- lake_grid; values(fr) <- freq; names(fr) <- "freq"
mr <- lake_grid; values(mr) <- mean_nd
nr <- lake_grid; values(nr) <- ifelse(lm, n_obs, NA)
message(sprintf("Lake cells with >= %d clear observations: %d of %d; median observations %d; bloom-signal frequency 5/50/95%%: %s",
                MIN_OBS, sum(!is.na(freq)), sum(lm), median(n_obs[lm]), paste(round(quantile(freq, c(0.05, 0.5, 0.95), na.rm = TRUE), 2), collapse = "/")))

# Distance from the Maumee mouth (the Maumee River's downstream end, from the OSM river ways)
rj <- jsonlite::fromJSON(f_riv, simplifyVector = FALSE)$elements
rv <- do.call(rbind, lapply(rj, function(e) {
  if (length(e$geometry) < 2) return(NULL)
  xy <- do.call(rbind, lapply(e$geometry, function(p) c(p$lon, p$lat)))
  data.frame(name = if (is.null(e$tags$name)) NA_character_ else e$tags$name, st_sf(geometry = st_sfc(st_linestring(xy), crs = 4326)))
}))
rv <- st_sf(rv) |> st_transform(CRS_ALB)
maumee_main <- rv[!is.na(rv$name) & rv$name == "Maumee River", ]
# the river's mouth: the Maumee vertex closest to a lake cell
mv <- st_coordinates(st_cast(st_union(maumee_main), "POINT"))
cell_xy <- xyFromCell(lake_grid, which(!is.na(freq)))
mouth_xy <- mv[which.min(apply(mv, 1, function(p) min((cell_xy[, 1] - p[1])^2 + (cell_xy[, 2] - p[2])^2))), ]
d_km <- sqrt((xyFromCell(lake_grid, 1:ncell(lake_grid))[, 1] - mouth_xy[1])^2 + (xyFromCell(lake_grid, 1:ncell(lake_grid))[, 2] - mouth_xy[2])^2) / 1000
freq_thr <- lapply(n_thr, function(h) ifelse(lm & n_obs >= MIN_OBS, h / n_obs, NA_real_))
prof_thr <- do.call(rbind, lapply(seq_along(THR), function(j) {
  data.frame(thr = THR[j], d = d_km, f = freq_thr[[j]]) |> filter(!is.na(f)) |> mutate(bin = floor(d / 5) * 5 + 2.5) |> group_by(thr, bin) |> summarise(f = mean(f), n = n(), .groups = "drop") |> filter(n >= 50) }))
# Where are the cells that carry a second signal 45-65 km from the mouth?
sec <- which(!is.na(freq) & d_km >= 45 & d_km <= 65 & freq >= 0.3)
if (length(sec)) { sxy <- xyFromCell(lake_grid, sec); sll <- st_coordinates(st_transform(st_as_sf(data.frame(x = sxy[, 1], y = sxy[, 2]), coords = c("x", "y"), crs = CRS_ALB), 4326))
  message(sprintf("%d cells with frequency >= 0.3 at 45-65 km; mean position %.2fW %.2fN; longitude range %.2f to %.2f, latitude %.2f to %.2f", length(sec), -mean(sll[, 1]), mean(sll[, 2]), min(sll[, 1]), max(sll[, 1]), min(sll[, 2]), max(sll[, 2]))) }
prof <- data.frame(d = d_km, f = freq, nd = mean_nd) |> filter(!is.na(f)) |> mutate(bin = floor(d / 5) * 5 + 2.5) |> group_by(bin) |> summarise(f = mean(f), nd = mean(nd), n = n(), .groups = "drop") |> filter(n >= 50)
print(as.data.frame(prof))
cor_fd <- cor(d_km[!is.na(freq)], freq[!is.na(freq)], method = "spearman")
near <- mean(freq[!is.na(freq) & d_km <= 20]); far <- mean(freq[!is.na(freq) & d_km >= 50])
message(sprintf("Maumee mouth at (%.0f, %.0f); bloom-signal frequency within 20 km %.2f, beyond 50 km %.2f; Spearman rho with distance %.2f", mouth_xy[1], mouth_xy[2], near, far, cor_fd))
saveRDS(list(huc8 = huc8), file.path(proc_dir, "summary.rds"))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"; WATER <- "#dbe6ec"
OCHRE <- c("#f4ecd6", "#ead189", "#d7a23a", "#b07a20", "#7d4f12")
GREENS <- c("#e1f1d3", "#a5d57e", "#4aa545", "#127a36", "#074d27")
RIVER <- "#2b6a9e"

# Map window: watershed plus the western basin
vbx <- c(min(st_bbox(wshed)["xmin"], lk_ex[1]), max(st_bbox(wshed)["xmax"], lk_ex[2]), min(st_bbox(wshed)["ymin"], lk_ex[3]), max(st_bbox(wshed)["ymax"], lk_ex[4]))
vbx <- vbx + c(-8000, 8000, -8000, 8000)

# Cropland fraction inside the watershed, 180 m for plotting
cf180 <- aggregate(cf[["crop"]], fact = 2, fun = "mean")
wsr <- rasterize(vect(wshed), cf180, field = 1)
cdf <- as.data.frame(mask(cf180, wsr), xy = TRUE, na.rm = TRUE); names(cdf)[3] <- "crop"
cdf$col <- colorRampPalette(OCHRE)(101)[1 + round(pmin(pmax((cdf$crop - 0.1) / 0.8, 0), 1) * 100)]

# Bloom-signal frequency in the lake
bdf <- as.data.frame(fr, xy = TRUE, na.rm = TRUE); names(bdf)[3] <- "freq"
bdf$a <- pmin(0.15 + bdf$freq / 0.6 * 0.85, 1)
bdf$col <- colorRampPalette(GREENS)(101)[1 + round(pmin(bdf$freq / 0.7, 1) * 100)]

# Water bodies and rivers
erie_v <- st_crop(erie, st_bbox(c(xmin = vbx[1], xmax = vbx[2], ymin = vbx[3], ymax = vbx[4]), crs = st_crs(CRS_ALB)))
rv_ws <- st_intersection(rv, wshed)
rv_ws$w <- ifelse(!is.na(rv_ws$name) & rv_ws$name == "Maumee River", 1.1, ifelse(!is.na(rv_ws$name) & grepl("Auglaize|Joseph|Marys|Tiffin|Blanchard", rv_ws$name), 0.55, 0.25))
huc8_sf <- huc |> group_by(huc8) |> summarise(.groups = "drop") |> st_make_valid()

pp <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE) |>
  filter(NAME %in% c("Toledo", "Fort Wayne", "Lima", "Findlay", "Defiance", "Bowling Green"), ADM0_A3 == "USA") |> st_transform(CRS_ALB)
pp <- cbind(pp, st_coordinates(pp))

# ==============================================================================
# 09. MAP, PROFILE AND BARS
# ==============================================================================
p_map <- ggplot() +
  geom_sf(data = erie_v, fill = WATER, colour = NA) +
  geom_raster(data = cdf, aes(x, y, fill = col)) +
  geom_raster(data = bdf, aes(x, y, fill = col, alpha = a)) + scale_alpha_identity() +
  scale_fill_identity() +
  geom_sf(data = huc8_sf, fill = NA, colour = alpha("white", 0.75), linewidth = 0.25) +
  geom_sf(data = wshed, fill = NA, colour = alpha(INK, 0.75), linewidth = 0.35) +
  geom_sf(data = rv_ws, aes(linewidth = w), colour = RIVER, alpha = 0.95, lineend = "round") + scale_linewidth_identity() +
  geom_point(aes(mouth_xy[1], mouth_xy[2]), shape = 21, size = 2.4, fill = "white", colour = INK, stroke = 0.7) +
  geom_point(data = pp, aes(X, Y), size = 0.9, colour = INK) +
  geom_label(data = pp, aes(X, Y, label = NAME), nudge_x = 3000, hjust = 0, size = 2.6, family = FONT, fontface = "italic", colour = INK, fill = alpha(PAPER, 0.8), linewidth = 0, label.padding = unit(0.12, "lines")) +
  annotate("label", x = mouth_xy[1] + 5000, y = mouth_xy[2] + 2000, label = "Maumee mouth", hjust = 0, vjust = 0.5, size = 2.6, family = FONT, fontface = "bold", colour = INK, fill = alpha(PAPER, 0.8), linewidth = 0, label.padding = unit(0.12, "lines")) +
  annotate("text", x = vbx[2] - 8000, y = vbx[3] + 12000, label = "Lake Erie, western basin", hjust = 1, size = 2.5, family = FONT, fontface = "italic", colour = alpha(INK, 0.55)) +
  coord_sf(xlim = vbx[1:2], ylim = vbx[3:4], expand = FALSE, crs = CRS_ALB, datum = NA) +
  theme_map(bg = PAPER, fg = INK, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Key
kbar_c <- data.frame(v = seq(0, 1, length.out = 60)); kbar_g <- data.frame(v = seq(0, 0.7, length.out = 60))
p_key <- ggplot() +
  geom_raster(data = kbar_c, aes(v * 3, 0.5, fill = colorRampPalette(OCHRE)(60))) +
  geom_raster(data = kbar_g, aes(5.2 + v / 0.7 * 3, 0.5, fill = colorRampPalette(GREENS)(60))) + scale_fill_identity() +
  annotate("text", x = c(0, 3, 5.2, 8.2), y = 1.35, label = c("0%", "100% cropland", "0", "0.7 of clear views"), hjust = c(0, 1, 0, 1), size = 2.5, family = FONT, colour = INK) +
  annotate("text", x = c(1.5, 6.7), y = 2.1, label = c("Cropland share (CDL 2021)", sprintf("Share of clear Aug\u2013Sep views with NDCI \u2265 %.1f", NDCI_BLOOM)), size = 2.6, family = FONT, fontface = "bold", colour = INK) +
  annotate("segment", x = 9.2, xend = 9.8, y = 0.5, yend = 0.5, colour = RIVER, linewidth = 0.9) +
  annotate("text", x = 9.95, y = 0.5, label = "Rivers (OSM)", hjust = 0, size = 2.5, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(-0.2, 11.6), expand = c(0, 0)) + scale_y_continuous(limits = c(-0.2, 2.5), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 6))

# Bars: cropland share by sub-basin
hb <- huc8 |> mutate(huc8_name = factor(huc8_name, levels = rev(huc8_name)))
p_bar <- ggplot(hb, aes(crop_pct, huc8_name)) +
  geom_col(fill = "#d7a640", width = 0.65) +
  geom_col(aes(cornsoy_pct), fill = "#8a5a14", width = 0.65) +
  geom_text(aes(label = sprintf("%.0f%%", crop_pct)), hjust = -0.15, size = 2.6, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(0, 100), expand = c(0, 0)) +
  labs(title = "Cropland share by sub-basin", subtitle = "dark: corn and soybeans", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.y = element_text(size = 7.5, colour = INK, hjust = 1, margin = margin(r = 4)), plot.title = element_text(size = 8.6, colour = INK),
        plot.subtitle = element_text(size = 7, colour = alpha(INK, 0.7), margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Profile: bloom-signal frequency against distance from the Maumee mouth, three thresholds
prof_thr$thr <- factor(sprintf("NDCI \u2265 %.2f", prof_thr$thr))
sb_x <- prof$bin[which.max(prof$f[prof$bin >= 45 & prof$bin <= 60])+ which(prof$bin >= 45)[1] - 1]
p_prof <- ggplot(prof_thr, aes(bin, f, colour = thr, linewidth = thr)) +
  geom_line() + scale_linewidth_manual(values = c(0.5, 1.0, 0.5), guide = "none") +
  scale_colour_manual(values = c("#7bbf6a", "#127a36", "#074d27"), name = NULL) +
  scale_x_continuous(breaks = c(0, 25, 50, 75, 100), expand = c(0, 0)) + scale_y_continuous(labels = function(v) sprintf("%.0f%%", v * 100), limits = c(0, NA)) +
  annotate("text", x = sb_x, y = max(prof_thr$f[prof_thr$bin == sb_x]) + 0.07, label = "Sandusky Bay\n(own river)", size = 2.3, family = FONT, colour = INK, lineheight = 0.9) +
  labs(title = "Bloom signal with distance from the Maumee mouth", x = "Distance (km)", y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INK, 0.1), linewidth = 0.25), plot.title = element_text(size = 8.6, colour = INK),
        legend.position = c(0.78, 0.8), legend.text = element_text(size = 6.8), legend.key.height = unit(0.8, "lines"), legend.background = element_blank(),
        axis.title.x = element_text(size = 7.5, colour = alpha(INK, 0.8)), axis.text = element_text(size = 7.3, colour = INK),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

f5 <- prof$f[prof$bin == 2.5]; f50 <- far
subtitle <- sprintf(paste0("Cropland covers %.0f%% of the Maumee watershed (%s km\u00b2, %.0f%% of it corn and soybeans), and the Maumee drains it into Lake Erie at Toledo. ",
                           "In Sentinel-2 views of August\u2013September 2021\u20132024 the chlorophyll-sensitive index NDCI reaches %.1f on %.0f%% of clear observations within 5 km of the river mouth, ",
                           "%.0f%% at 20 km and %.0f%% beyond 50 km (Spearman \u03c1 = %.2f). It is an association: the index also responds to suspended sediment, and Sandusky Bay lights up too."),
                    crop_tot / area_tot * 100, format(round(crop_tot, -2), big.mark = ","), cs_tot / crop_tot * 100, NDCI_BLOOM, f5 * 100,
                    mean(freq[!is.na(freq) & d_km >= 17.5 & d_km < 22.5]) * 100, f50 * 100, cor_fd)

bottom <- (p_bar | p_prof) + plot_layout(widths = c(1, 1.3))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(5.0, 0.55, 1.45)) +
  plot_annotation(
    title    = "From Field to Bloom: The Maumee and Lake Erie",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: USDA NASS Cropland Data Layer 2021 and ESA Sentinel-2 L2A (2021\u20132024), via the Microsoft Planetary Computer; USGS Watershed Boundary Dataset; OpenStreetMap contributors (ODbL).",
                      "\nNDCI = (B05 \u2212 B04) / (B05 + B04), 100 m, clouds masked; the threshold and years are my choices; cropland is 2021, the latest in the collection.",
                      "\nBloom views are an index of chlorophyll-like colour, not cyanobacteria detections (shoals and bays can mimic it); no fertiliser, flow or load data are used: co-location, not delivery.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: NAD83 / Conus Albers (EPSG:5070)"),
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
save_map(combined, DAY, "interactions", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(5, 0.55)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "From Field to Bloom: The Maumee and Lake Erie",
  area = "Maumee River watershed (HUC8 04100003-04100009) and western Lake Erie",
  question = "Where does intensively cropped land in the Maumee watershed coincide with the footprint of the late-summer algal-bloom signal in western Lake Erie, and how does that signal fall away with distance from the river mouth?",
  main_data = sprintf("USDA NASS Cropland Data Layer %d (30 m, Planetary Computer); Sentinel-2 L2A bands B04, B05, SCL (Planetary Computer), August-September %d-%d", CDL_YEAR, min(BLOOM_YEARS), max(BLOOM_YEARS)),
  secondary = "USGS WBD 10-digit watersheds (REST); OpenStreetMap rivers (Overpass mirror); Natural Earth lakes and populated places",
  period = sprintf("Cropland %d; bloom views Aug-Sep %d-%d", CDL_YEAR, min(BLOOM_YEARS), max(BLOOM_YEARS)),
  crs = "NAD83 / Conus Albers (EPSG:5070)",
  resolution = "CDL 30 m aggregated to 90 m; Sentinel-2 read from COG overviews at 100 m",
  packages = "terra, sf, dplyr, ggplot2, patchwork, ggrepel, httr, jsonlite, ragg",
  limitations = "The bloom layer is an index, not a bloom map: NDCI responds to chlorophyll-a but also to suspended sediment, which the Maumee plume carries too, and the 0.10 threshold is mine (profiles for 0.05 and 0.15 are shown) and uncalibrated against in-situ chlorophyll or cyanobacteria data; shallow bays and island shoals can raise the index through bottom reflectance or aquatic plants; dense surface scums can be mis-classified by the scene classification, so the lake is masked from a fixed outline and only cloud, shadow and cirrus are removed; clear views depend on cloud cover and revisit, so frequency is the share of clear observations in four summers, not days of bloom. Cropland is from 2021 (latest in the collection) and crop class is not nutrient load: no fertiliser, flow or load data were used, so the map shows co-location, not delivery. Other rivers (Sandusky, Raisin, Detroit) enter the same basin and are not separated. Distance is straight-line from the Maumee mouth, found as the OSM river vertex nearest the lake."
)
