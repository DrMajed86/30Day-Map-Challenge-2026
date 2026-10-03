# ==============================================================================
# Day 05: Sight
# What the rim can't see: a cumulative viewshed of the Grand Canyon.
# Scientific question: what fraction of the Grand Canyon's interior is visible from
# the rim viewpoints, and which parts are never seen?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_05_sight.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("jsonlite", "httr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 5
THEME <- "Sight"

AOI_LL <- c(xmin = -112.40, xmax = -111.70, ymin = 35.93, ymax = 36.40)    # central Grand Canyon, both rims
CRS_UTM <- "EPSG:32612"            # WGS84 / UTM zone 12N (Grand Canyon lies at 112W)
RES     <- 20                      # analysis resolution (m); the source DEM is ~10 m
OBS_H   <- 1.7                     # observer eye height above the ground (m)
SNAP_M  <- 40                      # an OSM point may sit slightly below the rim edge: stand on the highest ground within this radius
RIM_R   <- 5000                    # canyon interior = at least CANYON_DEPTH below the highest ground within RIM_R (m)
CANYON_DEPTH <- 300
MERGE_M <- 250                     # viewpoints closer than this are one place (OSM often has duplicates)
MAX_DIST <- 20000                  # visual reach (m): sight lines are counted up to this distance (about the width of the canyon);
                                   # canyon cells farther than this from every viewpoint are 'out of reach', not 'hidden'

# Overpass mirrors (the default overpass-api.de endpoint refuses automated requests from this machine)
OVERPASS <- c("https://overpass.openstreetmap.fr/api/interpreter", "https://maps.mail.ru/osm/tools/overpass/api/interpreter")

PC_STAC <- "https://planetarycomputer.microsoft.com/api/stac/v1"
PC_SAS  <- "https://planetarycomputer.microsoft.com/api/sas/v1/token"
BBOX_STAC <- as.list(unname(AOI_LL[c("xmin", "ymin", "xmax", "ymax")]))     # STAC wants xmin, ymin, xmax, ymax

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
f_dem  <- raw_path("north_america", "grand_canyon_3dep_10m.tif")
f_vp   <- raw_path("north_america", "grand_canyon_osm_viewpoints.json")
f_riv  <- raw_path("north_america", "grand_canyon_osm_colorado_river.json")
f_cnt  <- proc_path(DAY, sprintf("visible_count_%dm_reach%dkm.tif", RES, MAX_DIST / 1000))
dir.create(proc_path(DAY), recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# ==============================================================================
# --- USGS 3DEP seamless 1/3 arc-second DEM (~10 m) from the Microsoft Planetary Computer ---
if (!file.exists(f_dem)) {
  r <- httr::POST(file.path(PC_STAC, "search"), httr::content_type_json(), httr::timeout(120),
                  body = jsonlite::toJSON(list(collections = list("3dep-seamless"), bbox = BBOX_STAC, limit = 50), auto_unbox = TRUE))
  httr::stop_for_status(r)
  feats <- jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)$features
  feats <- Filter(function(f) identical(as.numeric(f$properties$gsd), 10), feats)       # the 1/3 arc-second tiles
  message(length(feats), " 3DEP 10 m tiles cover the window")
  tok <- httr::content(httr::GET(file.path(PC_SAS, "3dep-seamless")), as = "parsed")$token
  e   <- ext(AOI_LL["xmin"] - 0.01, AOI_LL["xmax"] + 0.01, AOI_LL["ymin"] - 0.01, AOI_LL["ymax"] + 0.01)
  parts <- lapply(feats, function(f) {
    x <- rast(paste0("/vsicurl/", f$assets$data$href, "?", tok))
    crop(x, terra::intersect(e, ext(x)))
  })
  dem <- do.call(mosaic, unname(parts))
  names(dem) <- "elev_m"
  writeRaster(dem, f_dem, overwrite = TRUE)
  log_data(f_dem, "USGS 3DEP seamless 1/3 arc-second DEM via Microsoft Planetary Computer (collection 3dep-seamless)", DAY,
           sprintf("window %s", paste(AOI_LL, collapse = ",")))
}

# --- OSM viewpoints and the Colorado River, through an Overpass mirror ---
overpass <- function(query, dest) {
  if (file.exists(dest)) return(invisible(dest))
  for (u in OVERPASS) {
    r <- tryCatch(httr::POST(u, body = list(data = query), encode = "form", httr::timeout(90)), error = function(e) NULL)
    if (!is.null(r) && httr::status_code(r) == 200) {
      txt <- httr::content(r, as = "text", encoding = "UTF-8")
      if (grepl('"elements"', txt)) { writeLines(txt, dest); log_data(dest, paste("Overpass API:", u), DAY, "OpenStreetMap (ODbL)"); return(invisible(dest)) }
    }
  }
  stop("no Overpass mirror answered")
}
bb_ov <- sprintf("(%f,%f,%f,%f)", AOI_LL["ymin"], AOI_LL["xmin"], AOI_LL["ymax"], AOI_LL["xmax"])    # south, west, north, east
overpass(sprintf('[out:json][timeout:60];node["tourism"="viewpoint"]%s;out;', bb_ov), f_vp)
overpass(sprintf('[out:json][timeout:60];way["waterway"="river"]["name"="Colorado River"]%s;out geom;', bb_ov), f_riv)

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
vp_raw <- jsonlite::fromJSON(f_vp, simplifyVector = FALSE)$elements
vp <- data.frame(name = vapply(vp_raw, function(e) if (is.null(e$tags$name)) NA_character_ else e$tags$name, ""),
                 lon = vapply(vp_raw, function(e) e$lon, 0), lat = vapply(vp_raw, function(e) e$lat, 0))
vp_sf <- st_as_sf(vp, coords = c("lon", "lat"), crs = 4326, remove = FALSE) |> st_transform(CRS_UTM)
n_osm <- nrow(vp_sf)

# Not rim overlooks: trailheads, amphitheatres, wildlife-watching spots
vp_sf <- vp_sf[!grepl("Trailhead|Amphitheatre|Bison|Terrace", vp_sf$name, ignore.case = TRUE) | is.na(vp_sf$name), ]

# ==============================================================================
# 06. SPATIAL PROCESSING
# ==============================================================================
dem_ll <- rast(f_dem)
dem    <- project(dem_ll, CRS_UTM, res = RES, method = "bilinear")
win    <- lonlat_box(AOI_LL["xmin"], AOI_LL["xmax"], AOI_LL["ymin"], AOI_LL["ymax"], n = 60) |> st_transform(CRS_UTM)
dem    <- crop(dem, vect(win))
message(sprintf("DEM: %d x %d cells at %d m, %.0f to %.0f m", ncol(dem), nrow(dem), RES, global(dem, "min", na.rm = TRUE)[1, 1], global(dem, "max", na.rm = TRUE)[1, 1]))

# Canyon interior: cells at least CANYON_DEPTH below the highest ground within RIM_R (square window, 100 m cells).
# The same definition is used to drop non-rim viewpoints and to define the area the statistics describe.
dem100  <- aggregate(dem, 5, fun = "mean", na.rm = TRUE)
hi5km   <- focal(dem100, w = 2 * round(RIM_R / 100) + 1, fun = "max", na.rm = TRUE)
canyon  <- resample((hi5km - dem100) >= CANYON_DEPTH, dem, method = "near")
canyon  <- ifel(is.na(canyon), 0, canyon) == 1
relief  <- resample(hi5km, dem, method = "near") - dem                       # depth below the local rim (m)

# Keep points inside the DEM, then drop those that stand in the canyon interior (a viewpoint on a trail
# far below the rim, such as Plateau Point, is not a rim viewpoint)
xy      <- st_coordinates(vp_sf)
vp_sf   <- vp_sf[!is.na(terra::extract(dem, xy)[, 1]), ]
xy      <- st_coordinates(vp_sf)
inner   <- terra::extract(canyon, xy)[, 1] == 1
message("Removed as inner-canyon points: ", paste(vp_sf$name[inner], collapse = ", "))
vp_sf   <- vp_sf[!inner, ]
n_inner <- sum(inner)

# Merge viewpoints that are within MERGE_M of each other (keep the first, named ones first)
vp_sf   <- vp_sf[order(is.na(vp_sf$name)), ]
keep    <- rep(TRUE, nrow(vp_sf)); d <- as.matrix(st_distance(vp_sf)); class(d) <- NULL
for (i in seq_len(nrow(vp_sf))) if (keep[i]) keep[which(d[i, ] < MERGE_M & seq_len(nrow(vp_sf)) > i)] <- FALSE
vp_sf   <- vp_sf[keep, ]
xy      <- st_coordinates(vp_sf)
message(sprintf("Viewpoints: %d in OSM, %d inner-canyon removed, %d after merging duplicates and non-overlooks", n_osm, n_inner, nrow(vp_sf)))

# Observer height: eye height plus the amount by which the highest ground within SNAP_M exceeds the point's own cell
dem_here <- terra::extract(dem, xy)[, 1]
dem_max  <- terra::extract(focal(dem, w = 2 * round(SNAP_M / RES) + 1, fun = "max", na.rm = TRUE), xy)[, 1]
obs_h    <- OBS_H + pmax(0, dem_max - dem_here)

# ==============================================================================
# 07. ANALYSIS: cumulative viewshed
# For every viewpoint, terra::viewshed() marks the cells in line of sight (with Earth curvature and
# standard refraction); cells beyond MAX_DIST are not counted. Summing over viewpoints gives, for each
# cell, how many viewpoints can see it. Target height is 0: the cell's ground itself must be visible.
# ==============================================================================
if (!file.exists(f_cnt)) {
  count <- dem * 0
  t0 <- Sys.time()
  for (i in seq_len(nrow(xy))) {
    v <- viewshed(dem, loc = xy[i, 1:2], observer = obs_h[i], target = 0)
    dist <- distance(dem, vect(matrix(xy[i, 1:2], 1), crs = CRS_UTM))
    v <- ifel(dist <= MAX_DIST, v, 0)
    count <- count + ifel(is.na(v), 0, v)
    message(sprintf("  viewpoint %d/%d  %s  (%.0f s elapsed)", i, nrow(xy), vp_sf$name[i], as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  }
  names(count) <- "n_viewpoints"
  writeRaster(count, f_cnt, overwrite = TRUE)
}
count <- rast(f_cnt)

# Reach: canyon cells within MAX_DIST of at least one viewpoint. Farther canyon cells (Marble Canyon,
# the Little Colorado gorge, the far west) are 'out of reach', which is different from 'hidden'.
dist_r <- distance(dem, vect(xy[, 1:2], crs = CRS_UTM))       # distance to the nearest viewpoint (m)
reach  <- dist_r <= MAX_DIST

cnt_v <- values(count)[, 1]; can_v <- values(canyon)[, 1]; rea_v <- values(reach)[, 1]; rel_v <- values(relief)[, 1]; dist_v <- values(dist_r)[, 1]
in_c  <- can_v & rea_v & !is.na(cnt_v)                       # canyon interior within reach: the statistic's domain
out_c <- can_v & !rea_v & !is.na(cnt_v)
n_can <- sum(in_c)
area_km2 <- n_can * RES^2 / 1e6
area_out <- sum(out_c) * RES^2 / 1e6
seen1  <- 100 * mean(cnt_v[in_c] >= 1)
seen5  <- 100 * mean(cnt_v[in_c] >= 5)
seen10 <- 100 * mean(cnt_v[in_c] >= 10)
never  <- 100 - seen1
depth_hidden <- mean(rel_v[in_c & cnt_v == 0], na.rm = TRUE)
depth_seen   <- mean(rel_v[in_c & cnt_v >= 1], na.rm = TRUE)
# What explains visibility? Seen share near and far from the nearest viewpoint
seen_near <- 100 * mean(cnt_v[in_c & dist_v <= 2000] >= 1)
seen_far  <- 100 * mean(cnt_v[in_c & dist_v > 10000] >= 1)
classes <- cut(cnt_v[in_c], c(-Inf, 0, 1, 4, 9, 19, Inf), labels = c("Hidden", "1", "2-4", "5-9", "10-19", "20+"))
share <- as.numeric(table(classes)) / n_can * 100
names(share) <- levels(classes)
message(sprintf("Canyon interior within %d km of a viewpoint: %.0f km2 (+%.0f km2 out of reach). Seen by >=1: %.1f%%; >=5: %.1f%%; >=10: %.1f%%; max %d viewpoints",
                MAX_DIST / 1000, area_km2, area_out, seen1, seen5, seen10, max(cnt_v[in_c])))
message(sprintf("Mean depth below the rim: hidden cells %.0f m, seen cells %.0f m (no clear difference)", depth_hidden, depth_seen))
message(sprintf("Seen share: %.0f%% within 2 km of a viewpoint, %.0f%% beyond 10 km", seen_near, seen_far))
print(round(share, 1))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2b2a33"; PAPER <- "#f6f2ea"
slp <- terrain(dem, "slope", unit = "radians"); asp <- terrain(dem, "aspect", unit = "radians")
shd <- shade(slp, asp, angle = 38, direction = 300)

df <- as.data.frame(c(shd, count, canyon, reach), xy = TRUE, na.rm = FALSE)
names(df) <- c("x", "y", "shade", "n", "canyon", "reach")
df$cls <- as.character(cut(df$n, c(-Inf, 0, 1, 4, 9, 19, Inf), labels = c("Hidden", "1", "2-4", "5-9", "10-19", "20+")))
df$cls[df$canyon & !df$reach] <- "Out of reach"
df$shade[is.na(df$shade)] <- 0.5

# Colours: neutral relief everywhere; inside the canyon, seen cells in a warm ramp, unseen cells in deep slate
RAMP <- c("Out of reach" = "#b9bdd6", "Hidden" = "#3b3f6b", "1" = "#f7e2a8", "2-4" = "#f2bb55", "5-9" = "#e5862e", "10-19" = "#c4542a", "20+" = "#7f2418")
relief_grey <- grDevices::rgb(0.80 + 0.16 * df$shade, 0.78 + 0.16 * df$shade, 0.74 + 0.16 * df$shade)
base  <- ifelse(df$canyon, as.character(RAMP[df$cls]), relief_grey)
# Multiply the hillshade into everything so the terrain stays readable
mult  <- 0.62 + 0.55 * df$shade
rgbm  <- t(col2rgb(base)) / 255 * pmin(mult, 1.15)
df$col <- rgb(pmin(rgbm[, 1], 1), pmin(rgbm[, 2], 1), pmin(rgbm[, 3], 1))

riv <- jsonlite::fromJSON(f_riv, simplifyVector = FALSE)$elements
riv_sf <- st_sfc(lapply(riv, function(w) st_linestring(cbind(vapply(w$geometry, function(g) g$lon, 0), vapply(w$geometry, function(g) g$lat, 0)))), crs = 4326) |>
  st_transform(CRS_UTM)

vp_lab <- c("Hermits Rest Viewpoint" = "Hermits Rest", "Hopi Point" = "Hopi Point", "Mather Point" = "Mather Point",
            "Yaki Point" = "Yaki Point", "Grandview Point" = "Grandview Point", "Lipan Point" = "Lipan Point",
            "Navajo Point" = "Desert View", "Bright Angel Point" = "Bright Angel Point", "Cape Royal" = "Cape Royal",
            "Point Imperial" = "Point Imperial", "Point Sublime" = "Point Sublime", "Fire Point" = "Fire Point")
labs <- vp_sf |> mutate(label = unname(vp_lab[name])) |> filter(!is.na(label)); labs <- cbind(labs, st_coordinates(labs))
vp_xy <- as.data.frame(st_coordinates(vp_sf))

bb <- st_bbox(c(xmin = xmin(dem), xmax = xmax(dem), ymin = ymin(dem), ymax = ymax(dem)), crs = st_crs(CRS_UTM))

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_raster(data = df, aes(x, y), fill = df$col) +
  geom_sf(data = riv_sf, colour = "#8fc3df", linewidth = 0.5) +
  geom_point(data = vp_xy, aes(X, Y), shape = 23, size = 1.9, fill = "white", colour = INK, stroke = 0.4) +
  ggrepel::geom_label_repel(data = labs, aes(X, Y, label = label), size = 2.5, family = FONT, fontface = "bold", colour = INK,
             fill = alpha(PAPER, 0.88), linewidth = 0, label.padding = unit(0.12, "lines"), box.padding = 0.5,
             min.segment.length = 0, segment.size = 0.25, segment.colour = INK, max.overlaps = Inf, seed = 11) +
  coord_sf(xlim = c(bb["xmin"], bb["xmax"]), ylim = c(bb["ymin"], bb["ymax"]), expand = FALSE, crs = CRS_UTM) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(plot.margin = margin(0, 0, 0, 0))
if (interactive()) print(p_map)

key_all <- c("Out of reach" = sprintf("Out of reach (> %d km)", MAX_DIST / 1000), "Hidden" = "Hidden from all", "1" = "1 viewpoint",
             "2-4" = "2-4", "5-9" = "5-9", "10-19" = "10-19", "20+" = "20 or more")
show_out <- area_out / area_km2 >= 0.01                         # leave 'out of reach' out of the key when it is negligible
key_all  <- if (show_out) key_all else key_all[-1]
key_df <- data.frame(cls = factor(names(key_all), levels = names(RAMP)), x = seq_along(key_all), lab = unname(key_all))
p_key <- ggplot(key_df) +
  geom_tile(aes(x, 0.5, fill = cls), width = 0.86, height = 0.55, colour = alpha(INK, 0.4), linewidth = 0.2) +
  geom_text(aes(x, -0.12, label = lab), size = 2.9, family = FONT, colour = INK) +
  scale_fill_manual(values = RAMP, guide = "none") + coord_cartesian(ylim = c(-0.4, 0.95), clip = "off") +
  labs(title = "Number of rim viewpoints with a line of sight (canyon interior only)") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 4))

bar_df <- data.frame(cls = factor(names(share), levels = names(RAMP)), pct = as.numeric(share))
bar_df$mid <- cumsum(bar_df$pct) - bar_df$pct / 2          # label positions: centre of each stacked segment
p_bar <- ggplot(bar_df, aes(pct, 1, fill = cls)) +
  geom_col(orientation = "y", width = 0.7, colour = alpha(INK, 0.4), linewidth = 0.2, position = position_stack(reverse = TRUE)) +
  geom_text(aes(x = mid, label = ifelse(pct >= 5, sprintf("%.0f%%", pct), ""), colour = cls %in% c("1", "2-4", "Out of reach")),
            size = 3.1, family = FONT, fontface = "bold") +
  scale_fill_manual(values = RAMP, guide = "none") + scale_colour_manual(values = c("TRUE" = INK, "FALSE" = "white"), guide = "none") +
  scale_x_continuous(expand = c(0, 0)) +
  labs(title = sprintf("Share of the canyon interior within %d km of a viewpoint (%s km\u00b2), by number of viewpoints that can see it",
                       MAX_DIST / 1000, format(round(area_km2, -1), big.mark = ","))) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 4))

subtitle <- sprintf(paste0("Line of sight from %d mapped rim viewpoints on a 20 m elevation grid, counted up to %d km. Of the canyon interior within that reach, ",
                           "%.0f%% can be seen from at least one viewpoint and %.0f%% from five or more; %.0f%% is hidden from all of them. ",
                           "Visibility falls with distance: %.0f%% of the canyon within 2 km of a viewpoint is seen, only %.0f%% beyond 10 km."),
                    nrow(xy), MAX_DIST / 1000, seen1, seen5, never, seen_near, seen_far)

cap_note <- paste(strwrap(paste0("Canyon interior = cells at least ", CANYON_DEPTH, " m below the highest ground within 5 km. Eye height ", OBS_H,
                                 " m, Earth curvature and refraction included; vegetation and buildings ignored; sight lines counted up to ", MAX_DIST / 1000,
                                 " km (canyon farther than that from every viewpoint, ", sprintf("%.0f", area_out), " km\u00b2, is excluded). White diamonds: the viewpoints used."), 150), collapse = "\n")

combined <- (p_map / p_key / p_bar) + plot_layout(heights = c(8, 0.9, 0.9)) +
  plot_annotation(
    title    = "What the Rim Can't See",
    subtitle = paste(strwrap(subtitle, 92), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: USGS 3DEP 1/3 arc-second DEM via the Microsoft Planetary Computer; OpenStreetMap contributors (ODbL): viewpoints and Colorado River.",
                      "\n", cap_note,
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: UTM zone 12N (EPSG:32612)"),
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
save_map(combined, DAY, "sight", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(8, 0.9)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "What the Rim Can't See",
  area = "Central Grand Canyon, Arizona, both rims (112.40-111.70W, 35.93-36.40N)",
  question = "What fraction of the Grand Canyon's interior is visible from the rim viewpoints, and which parts are never seen?",
  main_data = "USGS 3DEP seamless 1/3 arc-second DEM (Microsoft Planetary Computer)",
  secondary = "OpenStreetMap viewpoints (tourism=viewpoint) and Colorado River (ODbL)",
  period = "3DEP compilation (tiles dated 2019); OSM extract of the day of download",
  crs = "UTM zone 12N (EPSG:32612)",
  resolution = "10 m source resampled to 20 m",
  packages = "terra, sf, dplyr, ggplot2, patchwork, httr, jsonlite, ragg",
  limitations = "Bare-earth DEM: vegetation, buildings and atmospheric haze ignored; OSM viewpoints are incomplete and some positions are approximate (observers are placed on the highest ground within 40 m); canyon interior is a relief-based definition (300 m below the highest ground within 5 km); visibility is binary line of sight, not perceived quality of view; sight lines capped at 20 km (an assumed visual reach); resampling to 20 m can close or open narrow slots."
)
