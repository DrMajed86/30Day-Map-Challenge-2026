# ==============================================================================
# Day 04: Clusters
# Where the heat gathers: statistically significant surface-temperature hot and cold
# spots (Getis-Ord Gi*) across Toronto and Hamilton.
# Scientific question: where do statistically significant land-surface-temperature
# hot spots occur across Toronto-Hamilton, and what land cover do they sit on?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_04_clusters.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(rnaturalearth)
need("jsonlite", "httr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 4
THEME <- "Clusters"

AOI_LL  <- c(xmin = -80.15, xmax = -79.10, ymin = 43.15, ymax = 43.95)   # lon/lat window
SUMMERS <- 2021:2024                      # June-August of each year, Landsat 8 and 9
MAX_SCENE_CLOUD <- 30                     # scene-level cloud cover (%), pixels are masked individually
MIN_OBS <- 4                              # a 150 m cell needs at least this many clear summer observations

CRS_UTM <- "EPSG:32617"                   # WGS84 / UTM zone 17N: Toronto and Hamilton both lie inside it
CELL    <- 150                            # analysis cell (m): 5 x 5 Landsat pixels
RADIUS  <- 450                            # Gi* neighbourhood radius (m) = 3 cells (about 1 km across)

# STAC wants bbox as [xmin, ymin, xmax, ymax]
BBOX_STAC <- as.list(unname(AOI_LL[c("xmin", "ymin", "xmax", "ymax")]))
PC_STAC <- "https://planetarycomputer.microsoft.com/api/stac/v1"
PC_SAS  <- "https://planetarycomputer.microsoft.com/api/sas/v1/token"

# ESA WorldCover classes used for attribution
WC <- c("10" = "Tree cover", "20" = "Shrubland", "30" = "Grassland", "40" = "Cropland",
        "50" = "Built-up", "60" = "Bare / sparse", "80" = "Open water")

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
raw_dir  <- raw_path("north_america", "landsat_toronto_hamilton")
proc_dir <- proc_path(DAY)
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
f_lst  <- file.path(proc_dir, "lst_summer_median_150m.tif")
f_wc   <- file.path(proc_dir, "worldcover_dominant_150m.tif")

# AOI in the analysis CRS
aoi_ll  <- lonlat_box(AOI_LL["xmin"], AOI_LL["xmax"], AOI_LL["ymin"], AOI_LL["ymax"], n = 50)
aoi_utm <- st_transform(aoi_ll, CRS_UTM)
bb      <- st_bbox(aoi_utm)
# Snap the grid to whole cells
grid150 <- rast(xmin = floor(bb["xmin"] / CELL) * CELL, xmax = ceiling(bb["xmax"] / CELL) * CELL,
                ymin = floor(bb["ymin"] / CELL) * CELL, ymax = ceiling(bb["ymax"] / CELL) * CELL,
                resolution = CELL, crs = CRS_UTM)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# Landsat 8/9 Collection 2 Level-2 surface temperature (band lwir11, with QA_PIXEL) and
# ESA WorldCover 2021, both read as cloud-optimised GeoTIFF windows from the Microsoft
# Planetary Computer. The STAC API and the read tokens need no registration.
# ==============================================================================
pc_token <- function(collection) {
  r <- httr::GET(file.path(PC_SAS, collection)); httr::stop_for_status(r)
  httr::content(r, as = "parsed")$token
}
stac_search <- function(body) {
  r <- httr::POST(file.path(PC_STAC, "search"), body = jsonlite::toJSON(body, auto_unbox = TRUE),
                  httr::content_type_json(), httr::timeout(120))
  httr::stop_for_status(r)
  jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)$features   # STAC replies are application/geo+json
}

if (!file.exists(f_lst)) {
  # --- find scenes: June-August of each year, Landsat 8 and 9, in WRS-2 path 18 / row 30, the only
  #     frame whose footprint contains the whole window (so every cell sees the same overpasses) ---
  feats <- do.call(c, lapply(SUMMERS, function(y) stac_search(list(
    collections = list("landsat-c2-l2"), bbox = BBOX_STAC,
    datetime = sprintf("%d-06-01/%d-08-31", y, y), limit = 100,
    query = list("eo:cloud_cover" = list(lt = MAX_SCENE_CLOUD), platform = list(`in` = list("landsat-8", "landsat-9")),
                 "landsat:wrs_path" = list(eq = "018"), "landsat:wrs_row" = list(eq = "030"))))))
  message(sprintf("%d summer scenes (path 18, row 30, cloud < %d%%)", length(feats), MAX_SCENE_CLOUD))

  # --- read the surface-temperature and QA windows of each scene, clean and aggregate to 150 m ---
  tok <- pc_token("landsat-c2-l2")
  per_scene <- list()
  for (f in feats) {
    id <- f$id
    out_lst <- file.path(raw_dir, paste0(id, "_lst_utm17_30m.tif"))
    if (!file.exists(out_lst)) {
      message("  reading ", id)
      get_win <- function(asset) {
        r <- rast(paste0("/vsicurl/", f$assets[[asset]]$href, "?", tok))
        e <- ext(project(vect(aoi_ll), crs(r)))
        crop(r, e + 600)
      }
      lst <- tryCatch(get_win("lwir11"), error = function(e) NULL)
      qa  <- tryCatch(get_win("qa_pixel"), error = function(e) NULL)
      if (is.null(lst) || is.null(qa)) { warning("skipped ", id); next }
      # Surface temperature: DN x 0.00341802 + 149.0 = kelvin; DN 0 = fill
      k <- ifel(lst > 0, lst * 0.00341802 + 149.0, NA) - 273.15
      # QA_PIXEL bits 0-5 = fill, dilated cloud, cirrus, cloud, cloud shadow, snow: keep clear pixels only
      bad <- app(qa, function(v) bitwAnd(as.integer(v), 63L) != 0)
      k <- mask(k, bad, maskvalues = TRUE)
      k <- project(k, rast(ext(bb["xmin"] - 600, bb["xmax"] + 600, bb["ymin"] - 600, bb["ymax"] + 600),
                           resolution = 30, crs = CRS_UTM), method = "near")
      writeRaster(k, out_lst, overwrite = TRUE)
    }
    per_scene[[id]] <- out_lst
  }
  log_data(raw_dir, "Microsoft Planetary Computer STAC, collection landsat-c2-l2 (USGS Landsat 8/9 Collection 2 Level-2)", DAY,
           sprintf("%d summer scenes %d-%d, band lwir11 cropped to the window", length(per_scene), min(SUMMERS), max(SUMMERS)))

  # --- 150 m cell means per scene, then the median across scenes ---
  to150 <- function(p) {
    k <- rast(p)
    m <- aggregate(k, fact = CELL / 30, fun = "mean", na.rm = TRUE)
    n <- aggregate(!is.na(k), fact = CELL / 30, fun = "sum")
    m <- ifel(n >= 13, m, NA)                         # at least 13 of 25 clear pixels in the cell
    resample(m, grid150, method = "near")
  }
  stk <- rast(lapply(unlist(per_scene), to150))
  nobs <- sum(!is.na(stk))
  med  <- app(stk, median, na.rm = TRUE)
  med  <- ifel(nobs >= MIN_OBS, med, NA)
  names(med) <- "lst_c"; names(nobs) <- "n_obs"
  dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
  writeRaster(c(med, nobs), f_lst, overwrite = TRUE)
}

if (!file.exists(f_wc)) {
  fw <- stac_search(list(collections = list("esa-worldcover"), bbox = BBOX_STAC, limit = 10))
  fw <- Filter(function(f) grepl("2021_v200", f$id), fw)        # the 2021 (v200) edition; items carry start/end dates, not "datetime"
  stopifnot(length(fw) >= 1)
  tokw <- pc_token("esa-worldcover")
  parts <- lapply(fw, function(f) {
    r <- rast(paste0("/vsicurl/", f$assets$map$href, "?", tokw))
    crop(r, ext(AOI_LL["xmin"] - 0.01, AOI_LL["xmax"] + 0.01, AOI_LL["ymin"] - 0.01, AOI_LL["ymax"] + 0.01))
  })
  wc <- if (length(parts) > 1) do.call(mosaic, parts) else parts[[1]]
  wc150 <- project(wc, grid150, method = "mode")       # dominant 10 m class in each 150 m cell
  names(wc150) <- "wc"
  writeRaster(wc150, f_wc, overwrite = TRUE, datatype = "INT1U")
  log_data(f_wc, "Microsoft Planetary Computer STAC, collection esa-worldcover (ESA WorldCover 2021 v200, CC-BY 4.0)", DAY,
           "dominant class per 150 m cell")
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
lst_stack <- rast(f_lst)
lst  <- lst_stack[["lst_c"]]
nobs <- lst_stack[["n_obs"]]
wc   <- rast(f_wc)[["wc"]]

# Open water is not part of the question (a lake is not a heat island): drop it from the analysis
lst <- mask(lst, wc == 80, maskvalues = TRUE)
# ...and cells with no land-cover value (edge cells of the WorldCover resampling, mostly lake): their
# temperature cannot be attributed to a land surface
lst <- mask(lst, is.na(wc), maskvalues = TRUE)
message(sprintf("%d analysis cells; median clear observations per cell: %d; LST range %.1f to %.1f C",
                sum(!is.na(values(lst))), median(values(nobs), na.rm = TRUE), min(values(lst), na.rm = TRUE), max(values(lst), na.rm = TRUE)))

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
# Circular neighbourhood of RADIUS (cells within 3 cells of the centre, including the centre itself:
# the "star" in Gi*)
nb <- RADIUS / CELL
ker <- outer(-nb:nb, -nb:nb, function(a, b) as.numeric(sqrt(a^2 + b^2) <= nb))

# ==============================================================================
# 07. ANALYSIS: Getis-Ord Gi*
# z_i = (sum_j w_ij x_j - xbar * sum_j w_ij) / (S * sqrt((n * sum_j w_ij^2 - (sum_j w_ij)^2) / (n - 1)))
# with binary weights (w = 1 inside the neighbourhood, including i), computed with focal sums so
# that open-water or cloud-masked neighbours simply drop out of both sums. xbar and S are the mean
# and standard deviation over all analysed cells, so "hot" means hot relative to this region.
# ==============================================================================
x     <- lst
valid <- !is.na(x)
n     <- sum(values(valid))
xbar  <- mean(values(x), na.rm = TRUE)
S     <- sqrt(mean(values(x)^2, na.rm = TRUE) - xbar^2)

sum_x <- focal(x, w = ker, fun = "sum", na.rm = TRUE, expand = FALSE)
sum_w <- focal(valid * 1, w = ker, fun = "sum", na.rm = TRUE, expand = FALSE)       # = sum w = sum w^2 (binary)
z <- (sum_x - xbar * sum_w) / (S * sqrt((n * sum_w - sum_w^2) / (n - 1)))
z <- mask(z, valid)

# Two-sided p-values, Benjamini-Hochberg false-discovery-rate adjusted across all cells
zv <- values(z)[, 1]
ok <- !is.na(zv)
q  <- rep(NA_real_, length(zv))
q[ok] <- p.adjust(2 * pnorm(-abs(zv[ok])), method = "BH")

# Classes: hot/cold at three FDR confidence levels, plus not significant
cl <- rep(NA_character_, length(zv))
cl[ok] <- "Not significant"
for (lv in list(c(0.10, "90"), c(0.05, "95"), c(0.01, "99"))) {
  sel <- ok & q < as.numeric(lv[1])
  cl[sel & zv > 0] <- paste0("Hot spot ", lv[2], "%")
  cl[sel & zv < 0] <- paste0("Cold spot ", lv[2], "%")
}
LEVELS <- c("Hot spot 99%", "Hot spot 95%", "Hot spot 90%", "Not significant",
            "Cold spot 90%", "Cold spot 95%", "Cold spot 99%")
cl <- factor(cl, levels = LEVELS)
gi <- z; values(gi) <- as.integer(cl)

# Land-cover attribution: dominant WorldCover class of each analysed cell
wcv  <- values(wc)[, 1]
land <- data.frame(cls = cl, wc = factor(WC[as.character(wcv)], levels = WC))[ok, ]
land$grp <- case_when(grepl("^Hot", land$cls) ~ "Hot spots (any level)", grepl("^Cold", land$cls) ~ "Cold spots (any level)",
                      TRUE ~ "Not significant")
wc_share <- function(df) { t <- table(df$wc); as.numeric(t) / sum(t) * 100 }
comp <- rbind(
  data.frame(group = "All analysed land", wc = factor(WC, levels = WC), pct = wc_share(land)),
  data.frame(group = "Hot spots", wc = factor(WC, levels = WC), pct = wc_share(land[land$grp == "Hot spots (any level)", ])),
  data.frame(group = "Cold spots", wc = factor(WC, levels = WC), pct = wc_share(land[land$grp == "Cold spots (any level)", ])))
comp$group <- factor(comp$group, levels = c("All analysed land", "Hot spots", "Cold spots"))
print(table(cl)); print(comp |> tidyr::pivot_wider(names_from = group, values_from = pct))

med_obs <- median(values(nobs), na.rm = TRUE)
n_hot  <- sum(grepl("^Hot", cl), na.rm = TRUE); n_cold <- sum(grepl("^Cold", cl), na.rm = TRUE)
a_cell <- CELL^2 / 1e6
bu_hot <- comp$pct[comp$group == "Hot spots" & comp$wc == "Built-up"]
bu_all <- comp$pct[comp$group == "All analysed land" & comp$wc == "Built-up"]
bu_cold <- comp$pct[comp$group == "Cold spots" & comp$wc == "Built-up"]
# Mean surface temperature of hot-spot and cold-spot cells
lv <- values(x)[, 1]
mean_hot  <- mean(lv[grepl("^Hot", cl)],  na.rm = TRUE)
mean_cold <- mean(lv[grepl("^Cold", cl)], na.rm = TRUE)
message(sprintf("Mean LST: hot spots %.1f C, cold spots %.1f C, difference %.1f C", mean_hot, mean_cold, mean_hot - mean_cold))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"; LAKE <- "#cfdbe2"
CLASS_COL <- c("Hot spot 99%" = "#9e1b32", "Hot spot 95%" = "#d9482f", "Hot spot 90%" = "#f2a65a",
               "Not significant" = "#e8e3d8",
               "Cold spot 90%" = "#a9cbe0", "Cold spot 95%" = "#5d98c4", "Cold spot 99%" = "#2b5f9e")

gi_df <- as.data.frame(gi, xy = TRUE, na.rm = TRUE); names(gi_df)[3] <- "code"
gi_df$class <- factor(LEVELS[gi_df$code], levels = LEVELS)

# Open water polygons for the lake: cells whose dominant class is water, vectorised
water <- as.polygons(wc == 80, dissolve = TRUE) |> st_as_sf() |> filter(.data[[names(wc == 80)]] == 1)

places <- data.frame(name = c("Downtown Toronto", "Pearson Airport", "Hamilton", "Mississauga", "Burlington", "Oakville", "Scarborough", "St. Catharines"),
                     lon = c(-79.385, -79.625, -79.87, -79.66, -79.80, -79.68, -79.23, -79.245),
                     lat = c(43.652, 43.677, 43.255, 43.59, 43.34, 43.45, 43.77, 43.17)) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326, remove = FALSE) |> st_transform(CRS_UTM)
places <- cbind(places, st_coordinates(places))

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_raster(data = gi_df, aes(x, y, fill = class)) +
  geom_sf(data = water, fill = LAKE, colour = NA) +
  geom_point(data = places, aes(X, Y), size = 1.1, colour = INK) +
  geom_label(data = places, aes(X, Y, label = name), size = 2.5, family = FONT, fontface = "bold", colour = INK,
             fill = alpha(PAPER, 0.82), linewidth = 0, label.padding = unit(0.13, "lines"), nudge_y = 1500) +
  scale_fill_manual(values = CLASS_COL, guide = "none") +
  coord_sf(xlim = c(bb["xmin"], bb["xmax"]), ylim = c(bb["ymin"], bb["ymax"]), expand = FALSE, crs = CRS_UTM) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(plot.margin = margin(0, 4, 0, 0))

# Right column, part 1: key to the Gi* classes
key_df <- data.frame(class = factor(LEVELS, levels = LEVELS), y = rev(seq_along(LEVELS)))
key_lab <- c("Hot spot 99%", "Hot spot 95%", "Hot spot 90%", "Not significant",
             "Cold spot 90%", "Cold spot 95%", "Cold spot 99%")
p_key <- ggplot(key_df) +
  geom_tile(aes(0.5, y, fill = class), width = 0.8, height = 0.8, colour = alpha(INK, 0.4), linewidth = 0.2) +
  geom_text(aes(1.05, y, label = key_lab), hjust = 0, size = 3.1, family = FONT, colour = INK) +
  scale_fill_manual(values = CLASS_COL, guide = "none") +
  scale_x_continuous(limits = c(0, 4.8), expand = c(0, 0)) + scale_y_continuous(expand = c(0.03, 0)) +
  labs(title = "Gi* class and FDR confidence") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 2, 2, 2))

# Part 2: dominant land cover of all analysed cells, hot spots and cold spots (100% columns)
grp_cols <- c("Built-up" = "#8a8a92", "Cropland" = "#d8c27a", "Grassland" = "#b9d08a", "Shrubland" = "#8fb08a",
              "Tree cover" = "#3f7f55", "Bare / sparse" = "#c9b99a", "Open water" = LAKE)
comp_plot <- comp |> filter(wc %in% c("Built-up", "Cropland", "Grassland", "Tree cover", "Bare / sparse", "Open water")) |>
  mutate(wc = droplevels(wc), group = factor(group, labels = c("All\nland", "Hot\nspots", "Cold\nspots")))
p_bar <- ggplot(comp_plot, aes(group, pct, fill = wc)) +
  geom_col(width = 0.72, colour = alpha(INK, 0.35), linewidth = 0.2, position = position_stack(reverse = TRUE)) +
  geom_text(aes(label = ifelse(pct >= 7, sprintf("%.0f%%", pct), ""), colour = wc %in% c("Built-up", "Tree cover")),
            position = position_stack(vjust = 0.5, reverse = TRUE), size = 3, family = FONT, fontface = "bold") +
  scale_fill_manual(values = grp_cols, name = NULL, guide = guide_legend(ncol = 2, keywidth = 0.8, keyheight = 0.8,
                                                                         label.theme = element_text(size = 7.4, family = FONT))) +
  scale_colour_manual(values = c("TRUE" = "white", "FALSE" = INK), guide = "none") +
  scale_y_continuous(expand = c(0, 0)) +
  labs(title = "Land cover (WorldCover 2021)", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.x = element_text(size = 8.4, face = "bold", colour = INK, margin = margin(t = 4), lineheight = 0.9),
        legend.position = "bottom", legend.margin = margin(t = 6),
        plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 4)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 2))

bu_cold_txt <- if (bu_cold < 1) "under 1%" else sprintf("%.0f%%", bu_cold)
subtitle <- sprintf(paste0("Median daytime land-surface temperature from at least %d clear summer Landsat observations per cell ",
                           "(median %d; 2021-2024), tested for clustering with Getis-Ord Gi* on 150 m cells. ",
                           "Hot-spot cells average %.1f \u00b0C against %.1f \u00b0C for cold spots, and %.0f%% of them are built-up land ",
                           "(%.0f%% of all analysed cells; %s of cold spots)."),
                    MIN_OBS, med_obs, mean_hot, mean_cold, bu_hot, bu_all, bu_cold_txt)

right_col <- p_key / p_bar + plot_layout(heights = c(1, 1.9))
combined <- (p_map | right_col) + plot_layout(widths = c(2.8, 1)) +
  plot_annotation(
    title    = "Where the Heat Gathers",
    subtitle = paste(strwrap(subtitle, 88), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: Landsat 8/9 Collection 2 Level-2 surface temperature (USGS) and ESA WorldCover 2021 (CC-BY 4.0), via the Microsoft Planetary Computer.",
                      "\nSurface temperature is not air temperature. Gi* compares each 1 km neighbourhood with the regional mean (FDR-adjusted, q < 0.10 / 0.05 / 0.01); open water excluded.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: UTM zone 17N (EPSG:32617)"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 21, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 9.5, colour = alpha(INK, 0.82), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.2, colour = alpha(INK, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(18, 14, 12, 14)))
combined
# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "clusters", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map | (p_key / plot_spacer() + plot_layout(heights = c(1, 1.9)))) + plot_layout(widths = c(2.8, 1)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Where the Heat Gathers",
  area = "Toronto-Hamilton, Lake Ontario shoreline (80.15-79.10W, 43.15-43.95N)",
  question = "Where do statistically significant land-surface-temperature hot spots occur across Toronto-Hamilton, and what land cover do they sit on?",
  main_data = "Landsat 8/9 Collection 2 Level-2 surface temperature (lwir11, QA_PIXEL), Microsoft Planetary Computer",
  secondary = "ESA WorldCover 2021 (10 m); Natural Earth",
  period = "June-August 2021-2024, daytime overpasses (~11:50 local)",
  crs = "UTM zone 17N (EPSG:32617)",
  resolution = "30 m Landsat pixels (thermal ~100 m resampled), aggregated to 150 m analysis cells",
  packages = "terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg",
  limitations = "Land-surface (skin) temperature, not air temperature; daytime clear-sky overpasses only; median of a few dozen observations over four summers; Gi* is relative to the regional mean and neighbourhood radius (450 m) chosen by the author; spatial autocorrelation makes most cells significant, so the FDR levels order strength rather than prove cause; WorldCover class is the dominant 10 m class per cell."
)
