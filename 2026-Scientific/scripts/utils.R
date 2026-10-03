# ==============================================================================
# 30DayMapChallenge 2026 - Scientific Cartography edition
# Shared helpers. Every day_XX script starts with:  source("scripts/utils.R")
# Run scripts from the 2026-Scientific/ folder (the project root of this edition).
# ==============================================================================

suppressPackageStartupMessages({
  library(sf)
  library(terra)
  library(dplyr)
  library(ggplot2)
  library(patchwork)
  library(scales)
})

# The compiled s2 library is unavailable on this machine (missing abseil dylib),
# so spherical geometry is switched off. Anything metric is done in a projected CRS.
sf_use_s2(FALSE)

# Rscript can start in the "C" locale, which mangles non-ASCII text
invisible(suppressWarnings(Sys.setlocale("LC_CTYPE", "en_US.UTF-8")))

# ==============================================================================
# PATHS
# ==============================================================================

# data/raw/<region>/...   regions: saudi, climate, population, global, north_america,
#                         europe_africa, asia, south_america, polar_ocean
raw_path  <- function(...) file.path("data", "raw", ...)
proc_path <- function(day, ...) file.path("data", "processed", sprintf("day_%02d", day), ...)
saudi_path <- function(...) raw_path("saudi", ...)

# Download only if the file is not already there; every download is logged to
# docs/data_log.csv (source, date, filename) so provenance is never lost.
ensure_file <- function(dest, url, day = NA, note = "", mode = "wb") {
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  if (!file.exists(dest)) {
    message("Downloading: ", url)
    utils::download.file(url, dest, mode = mode, quiet = FALSE)
    log_data(dest, url, day, note)
  }
  invisible(dest)
}

log_data <- function(file, source, day = NA, note = "") {
  log_file <- file.path("docs", "data_log.csv")
  row <- data.frame(date = format(Sys.time(), "%Y-%m-%d %H:%M"), day = day,
                    file = file, source = source, note = note)
  utils::write.table(row, log_file, sep = ",", row.names = FALSE, qmethod = "double",
                     col.names = !file.exists(log_file), append = file.exists(log_file))
}

# Stop early with a clear message if a package this day needs is not installed
need <- function(...) {
  pk <- c(...)
  miss <- pk[!vapply(pk, requireNamespace, logical(1), quietly = TRUE)]
  if (length(miss)) stop("Install first: install.packages(c(",
                         paste0('"', miss, '"', collapse = ", "), "))", call. = FALSE)
  invisible(TRUE)
}

# ==============================================================================
# COORDINATE REFERENCE SYSTEMS  (never EPSG:4326 for final cartography)
# ==============================================================================

CRS_EQUAL_EARTH <- "+proj=eqearth +datum=WGS84 +units=m +no_defs"
CRS_MOLLWEIDE   <- "+proj=moll +datum=WGS84 +units=m +no_defs"
CRS_ROBINSON    <- "+proj=robin +datum=WGS84 +units=m +no_defs"
CRS_POLAR_N     <- "EPSG:3413"   # NSIDC Sea Ice Polar Stereographic North
CRS_POLAR_S     <- "EPSG:3031"   # Antarctic Polar Stereographic
KSA_CRS         <- "+proj=lcc +lat_1=17 +lat_2=31 +lat_0=24 +lon_0=45 +datum=WGS84 +units=m +no_defs"

# WGS84 UTM zone EPSG code for a lon/lat (local metric maps)
utm_epsg <- function(lon, lat) {
  zone <- floor((lon + 180) / 6) + 1
  (if (lat >= 0) 32600 else 32700) + zone
}

# Lambert Azimuthal Equal Area centred on a point (continental/regional equal-area)
laea_at <- function(lon, lat) sprintf("+proj=laea +lat_0=%f +lon_0=%f +datum=WGS84 +units=m +no_defs", lat, lon)

# Albers Equal Area for a region (two standard parallels)
aea_for <- function(lon0, lat0, lat1, lat2)
  sprintf("+proj=aea +lat_0=%f +lon_0=%f +lat_1=%f +lat_2=%f +datum=WGS84 +units=m +no_defs", lat0, lon0, lat1, lat2)

# A lon/lat rectangle with many vertices along each edge, so it curves correctly when
# projected (st_segmentize needs lwgeom, which is not installed). Returns an sfc in EPSG:4326.
lonlat_box <- function(xmin, xmax, ymin, ymax, n = 80) {
  x <- c(seq(xmin, xmax, length.out = n), rep(xmax, n), seq(xmax, xmin, length.out = n), rep(xmin, n))
  y <- c(rep(ymin, n), seq(ymin, ymax, length.out = n), rep(ymax, n), seq(ymax, ymin, length.out = n))
  st_sfc(st_polygon(list(cbind(c(x, x[1]), c(y, y[1])))), crs = 4326)
}

# ==============================================================================
# TYPOGRAPHY AND PALETTES
# ==============================================================================

FONT       <- "Avenir Next"     # macOS system font; used by ragg
FONT_SERIF <- "Georgia"         # for vintage / pen-and-paper days
FONT_MONO  <- "Menlo"

# Neutral collection palette (paper/ink). Every day then adds its own
# variable-appropriate scale - see SCALES below.
PAL <- list(
  paper = "#f7f4ee", ink = "#1b2430", mute = "#6b7480",
  night = "#0b0f17",
  warm  = "#c0392b", cool = "#2c6e9b", leaf = "#2f7d4f", sand = "#d9c7a0", gold = "#c9a227"
)

# Variable-appropriate scales. scico / MetBrewer / viridis are used when installed;
# otherwise the base-R fallbacks keep every script runnable.
scale_pal <- function(kind, n = 256) {
  pick <- function(pkg, fun, ...) if (requireNamespace(pkg, quietly = TRUE)) getExportedValue(pkg, fun)(...) else NULL
  switch(kind,
    temperature = grDevices::colorRampPalette(c("#2c4e8a", "#79a6cf", "#f1efe7", "#e9a55f", "#b2182b"))(n),
    anomaly     = grDevices::colorRampPalette(c("#2166ac", "#92c5de", "#f7f7f7", "#f4a582", "#b2182b"))(n),
    vegetation  = grDevices::colorRampPalette(c("#f5f0d6", "#c7de8b", "#6bb35f", "#1f7a45", "#0b3d24"))(n),
    bathymetry  = grDevices::colorRampPalette(c("#d6ecf3", "#7fb8d4", "#2f7ba6", "#154a78", "#08203d"))(n),
    elevation   = grDevices::colorRampPalette(c("#2f6b4f", "#a7b77d", "#e3d9a8", "#b78e5c", "#7a5a43", "#f4f0ea"))(n),
    precipitation = grDevices::colorRampPalette(c("#f6efe0", "#bcd9ea", "#5b9bc9", "#1f5a96", "#12306b"))(n),
    heat        = grDevices::colorRampPalette(c("#fff5d6", "#fdc66f", "#f1793b", "#c4332b", "#5a0f23"))(n),
    sequential  = grDevices::colorRampPalette(c("#f3f0e9", "#a3b8c6", "#3d6a8c", "#14304d"))(n),
    stop("unknown palette kind: ", kind))
}

# ==============================================================================
# THEME AND LABELS
# ==============================================================================

theme_map <- function(bg = PAL$paper, fg = PAL$ink, base = 11, family = FONT) {
  theme_void(base_size = base, base_family = family) +
    theme(
      plot.background  = element_rect(fill = bg, colour = NA),
      panel.background = element_rect(fill = bg, colour = NA),
      text             = element_text(colour = fg),
      plot.title       = element_text(face = "bold", size = base * 2.1, hjust = 0,
                                      margin = margin(t = 4, b = 3)),
      plot.subtitle    = element_text(size = base * 1.0, colour = alpha(fg, 0.78),
                                      hjust = 0, margin = margin(b = 10), lineheight = 1.15),
      plot.caption     = element_text(size = base * 0.62, colour = alpha(fg, 0.62),
                                      hjust = 0, margin = margin(t = 12), lineheight = 1.25),
      plot.margin      = margin(18, 18, 12, 18),
      legend.title     = element_text(size = base * 0.82),
      legend.text      = element_text(size = base * 0.78),
      strip.text       = element_text(face = "bold", size = base * 1.05, colour = fg)
    )
}

AUTHOR <- "Majed Turkistani"

# Collection-wide footer:
#   #30DayMapChallenge 2026 | Day XX: Theme
#   Data: ...
#   Map and analysis: Majed Turkistani
day_labs <- function(day, theme, title, subtitle = NULL, source = NULL, wrap = 80) {
  if (!is.null(subtitle)) subtitle <- paste(strwrap(subtitle, width = wrap), collapse = "\n")
  if (!is.null(source))   source   <- paste(strwrap(source, width = wrap + 14), collapse = "\n")
  labs(
    title    = title,
    subtitle = subtitle,
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", day, ": ", theme,
                      if (!is.null(source)) paste0("\nData: ", source),
                      "\nMap and analysis: ", AUTHOR)
  )
}

# ==============================================================================
# OUTPUT  (300 dpi PNG via ragg; default 8 x 10 in = 2400 x 3000 px)
# ==============================================================================

save_map <- function(plot, day, slug, width = 8, height = 10, dpi = 300, bg = PAL$paper) {
  if (nzchar(Sys.getenv("INSTA_ONLY"))) return(invisible(NULL))     # INSTA_ONLY=1 re-runs a script for the Instagram square only
  dir.create("outputs", showWarnings = FALSE)
  path <- file.path("outputs", sprintf("day_%02d_%s.png", day, slug))
  ggsave(path, plot, width = width, height = height, dpi = dpi, device = ragg::agg_png, bg = bg)
  message("Saved: ", path)
  invisible(path)
}

# Short metadata block -> docs/metadata/day_XX.md (see master prompt section 19)
write_metadata <- function(day, theme, title, area, question, main_data, secondary = "-",
                           period = "-", crs = "-", resolution = "-", packages = "-",
                           size = "8 x 10 in @ 300 dpi", limitations = "-") {
  if (nzchar(Sys.getenv("INSTA_ONLY"))) return(invisible(NULL))
  dir.create(file.path("docs", "metadata"), recursive = TRUE, showWarnings = FALSE)
  txt <- c(
    sprintf("# Day %02d: %s", day, theme), "",
    sprintf("- **Map title:** %s", title),
    sprintf("- **Study area:** %s", area),
    sprintf("- **Scientific question:** %s", question),
    sprintf("- **Main dataset:** %s", main_data),
    sprintf("- **Secondary datasets:** %s", secondary),
    sprintf("- **Analysis date:** %s", format(Sys.Date())),
    sprintf("- **Observation period:** %s", period),
    sprintf("- **CRS:** %s", crs),
    sprintf("- **Spatial resolution:** %s", resolution),
    sprintf("- **Software:** %s", R.version.string),
    sprintf("- **Main packages:** %s", packages),
    sprintf("- **Output dimensions:** %s", size),
    sprintf("- **Limitations:** %s", limitations)
  )
  writeLines(txt, file.path("docs", "metadata", sprintf("day_%02d.md", day)))
}

# ==============================================================================
# INSTAGRAM SQUARE: 1080 x 1080 px (1:1), the map and a title, nothing else
# The sources, numbers and story go in outputs/Instagram_captions.docx instead.
# Saved as outputs/Insta-Day01-Points.png. Re-run only this part of a script with:  INSTA_ONLY=1 Rscript scripts/day_XX_name.R
# ==============================================================================
insta_title <- function(day, theme) sprintf("Day %02d - %s", day, theme)
insta_name  <- function(day, theme) sprintf("Insta-Day%02d-%s", day, gsub("^_+|_+$", "", gsub("[^A-Za-z0-9]+", "_", gsub("&", "and", theme))))
save_insta <- function(plot, day, theme, bg = PAL$paper, fg = PAL$ink, trim = TRUE, title_size = 25, title_font = FONT, margin = 36, px = 1080, dpi = 150, work = 5.6, wdpi = 360) {
  dir.create("outputs", showWarnings = FALSE)
  # 1. draw the map on a work x work inch canvas (5.6 in at 360 dpi, so type ends up about 1.25 times its 8 x 10 size), without any title
  pl  <- if (inherits(plot, "patchwork")) (plot & ggplot2::theme(plot.background = ggplot2::element_rect(fill = bg, colour = NA))) + patchwork::plot_annotation(theme = ggplot2::theme(plot.background = ggplot2::element_rect(fill = bg, colour = NA))) else plot + ggplot2::labs(title = NULL, subtitle = NULL, caption = NULL)
  tmp <- tempfile(fileext = ".png")
  ggplot2::ggsave(tmp, pl, width = work, height = work, dpi = wdpi, device = ragg::agg_png, bg = bg)
  img <- png::readPNG(tmp)[, , 1:3, drop = FALSE]
  ref <- img[1, 1, ]
  # 2. cut away the empty margin around the map (pixels that differ from the corner colour)
  if (trim) {
    d <- (abs(img[, , 1] - ref[1]) + abs(img[, , 2] - ref[2]) + abs(img[, , 3] - ref[3])) > 0.06
    rr <- which(rowSums(d) > 2); cc <- which(colSums(d) > 2); pad <- 10
    r0 <- max(1, min(rr) - pad); r1 <- min(nrow(d), max(rr) + pad); c0 <- max(1, min(cc) - pad); c1 <- min(ncol(d), max(cc) + pad)
    img <- img[r0:r1, c0:c1, , drop = FALSE]
  }
  ih <- dim(img)[1]; iw <- dim(img)[2]
  # 3. a square canvas: title at the top left, the map fitted and centred beneath it
  top <- margin + title_size * dpi / 72 + 18                      # first pixel row below the title
  aw <- px - 2 * margin; ah <- px - margin - top
  sc <- min(aw / iw, ah / ih); w <- iw * sc; h <- ih * sc
  cx <- margin + aw / 2; cy <- top + ah / 2
  path <- file.path("outputs", paste0(insta_name(day, theme), ".png"))
  ragg::agg_png(path, width = px, height = px, res = dpi, background = grDevices::rgb(ref[1], ref[2], ref[3]))
  grid::grid.newpage()
  grid::grid.rect(gp = grid::gpar(fill = grDevices::rgb(ref[1], ref[2], ref[3]), col = NA))
  grid::grid.text(insta_title(day, theme), x = grid::unit(margin / px, "npc"), y = grid::unit(1 - margin / px, "npc"), just = c("left", "top"),
                  gp = grid::gpar(fontfamily = title_font, fontface = "bold", fontsize = title_size, col = fg))
  grid::grid.raster(img, x = grid::unit(cx / px, "npc"), y = grid::unit(1 - cy / px, "npc"), width = grid::unit(w / px, "npc"), height = grid::unit(h / px, "npc"), interpolate = TRUE)
  invisible(grDevices::dev.off())
  message("Saved: ", path)
  invisible(path)
}

# ==============================================================================
# SAUDI REFERENCE DATA (copied from the earlier Saudi edition into data/raw/saudi)
# ==============================================================================

read_ksa_country <- function(simplify_m = 1500) {
  x <- st_read(saudi_path("boundaries", "ksa_gadm_level0.geojson"), quiet = TRUE) |>
    st_make_valid() |> st_transform(KSA_CRS)
  if (simplify_m > 0) x <- st_simplify(x, dTolerance = simplify_m)
  x
}

read_ksa_regions <- function(simplify_m = 1500) {
  x <- st_read(saudi_path("boundaries", "ksa_gadm_level1.geojson"), quiet = TRUE) |>
    st_make_valid() |> st_transform(KSA_CRS)
  if (simplify_m > 0) x <- st_simplify(x, dTolerance = simplify_m)
  x
}

read_ksa_dem <- function() rast(saudi_path("extra", "ksa_elevation_30s.tif"))
read_ksa_population <- function() rast(raw_path("population", "sau_pop_2025_CN_100m_R2025A_v1.tif"))
read_ksa_climate <- function(var = c("tavg", "prec")) {
  var <- match.arg(var)
  rast(raw_path("climate", sprintf("ksa_worldclim_%s.tif", var)))
}

# ==============================================================================
# SOURCE STRINGS (consistent wording in every footer)
# ==============================================================================

SRC_OSM       <- "OpenStreetMap contributors (ODbL)"
SRC_NE        <- "Natural Earth"
SRC_GADM      <- "GADM 4.1"
SRC_WORLDCLIM <- "WorldClim 2.1 (1970-2000 normals)"
SRC_WORLDPOP  <- "WorldPop"
SRC_USGS_EQ   <- "USGS ComCat earthquake catalog"
SRC_GEBCO     <- "GEBCO 2024 Grid"
SRC_GHSL      <- "GHSL, European Commission JRC"
SRC_COPDEM    <- "Copernicus DEM GLO-30 (ESA)"
