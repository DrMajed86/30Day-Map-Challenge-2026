# ==============================================================================
# Day 12: Power
# Where Iceland draws its power: geothermal and hydro plants against the volcanoes and glaciers.
# Scientific question: do Iceland's geothermal and hydropower stations sit where the rift (volcanoes)
# and the glaciers supply the energy, and how far does the high-voltage grid reach?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_12_power.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)
need("jsonlite", "elevatr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 12
THEME <- "Power"

CRS_IS <- "EPSG:8088"                              # ISN2016 / Lambert 2016, Iceland's national projection
BBOX_LL <- c(west = -25.0, south = 63.0, east = -12.5, north = 67.0)   # OSM query and DEM window
VIEW_LL <- c(xmin = -24.9, xmax = -12.9, ymin = 63.1, ymax = 66.75)    # map window
DEM_Z <- 8
HAZE_SIGMA_KM <- 20                                # smoothing width of the volcano-density haze
GRID_NEAR_KM <- 10                                 # "served" distance from a high-voltage line
MIN_KV <- 66                                       # transmission lines counted (66 kV and above)

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
ice_dir  <- raw_path("europe_africa", "iceland"); dir.create(ice_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir   <- raw_path("europe_africa", "natural_earth")
f_plants <- file.path(ice_dir, "osm_power_plants_generators.json")
f_lines  <- file.path(ice_dir, "osm_power_lines.json")
f_volc   <- file.path(ice_dir, "gvp_holocene_volcanoes_iceland.geojson")
f_dem    <- file.path(ice_dir, sprintf("iceland_dem_aws_z%d.tif", DEM_Z))
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# OpenStreetMap power features through an Overpass mirror (maps.mail.ru; overpass-api.de and
# openstreetmap.fr refuse this machine), Smithsonian Global Volcanism Program Holocene volcanoes
# (WFS), Natural Earth land and glaciers, AWS terrain tiles for the relief.
# ==============================================================================
OVERPASS <- "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
bbox_ovp <- sprintf("(%g,%g,%g,%g)", BBOX_LL["south"], BBOX_LL["west"], BBOX_LL["north"], BBOX_LL["east"])
overpass_get <- function(query, dest, note) {
  if (file.exists(dest) && file.size(dest) > 1000) return(invisible(dest))
  for (i in 1:3) {
    r <- tryCatch(httr::POST(OVERPASS, body = list(data = query), encode = "form", httr::timeout(240), httr::user_agent("Mozilla/5.0")), error = function(e) NULL)
    if (!is.null(r) && httr::status_code(r) == 200) { writeBin(httr::content(r, "raw"), dest); log_data(dest, paste("Overpass API (maps.mail.ru mirror), OpenStreetMap contributors (ODbL):", note), DAY, note); return(invisible(dest)) }
    Sys.sleep(5)
  }
  stop("Overpass request failed: ", note)
}
need("httr")
overpass_get(sprintf('[out:json][timeout:180];(nwr["power"="plant"]%s;nwr["power"="generator"]%s;);out center tags;', bbox_ovp, bbox_ovp), f_plants, "power=plant and power=generator, Iceland")
overpass_get(sprintf('[out:json][timeout:180];way["power"="line"]%s;out geom tags;', bbox_ovp), f_lines, "power=line, Iceland")
ensure_file(f_volc, "https://webservices.volcano.si.edu/geoserver/GVP-VOTW/wfs?service=WFS&version=1.0.0&request=GetFeature&typeName=GVP-VOTW:E3WebApp_HoloceneVolcanoes&outputFormat=application/json&cql_filter=Country%3D%27Iceland%27",
            DAY, "Smithsonian Global Volcanism Program, Holocene volcanoes, Iceland (WFS)")
ensure_file(file.path(ne_dir, "ne_10m_land.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_land.zip", DAY, "Natural Earth 1:10m land")
ensure_file(file.path(ne_dir, "ne_10m_glaciated_areas.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_glaciated_areas.zip", DAY, "Natural Earth 1:10m glaciated areas")
if (!file.exists(f_dem)) {
  loc <- data.frame(x = c(BBOX_LL["west"], BBOX_LL["east"]), y = c(BBOX_LL["south"], BBOX_LL["north"]))
  r <- elevatr::get_elev_raster(loc, prj = "EPSG:4326", z = DEM_Z, src = "aws", verbose = FALSE)
  writeRaster(rast(r), f_dem, overwrite = TRUE)
  log_data(f_dem, sprintf("AWS Terrain Tiles (Mapzen) via elevatr, zoom %d", DEM_Z), DAY, "hillshade of Iceland")
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
# --- OSM plants: keep power=plant, point = centre of its outline; capacity from plant:output:electricity ---
parse_mw <- function(x) {
  if (is.null(x) || is.na(x)) return(NA_real_)
  s <- tolower(trimws(x)); s <- gsub(",", ".", s)
  v <- suppressWarnings(as.numeric(sub("^([0-9.]+).*", "\\1", s)))
  if (is.na(v)) return(NA_real_)
  if (grepl("gw", s)) v * 1000 else if (grepl("kw", s)) v / 1000 else if (grepl("mw", s)) v else NA_real_
}
pj <- jsonlite::fromJSON(f_plants, simplifyVector = FALSE)$elements
tag <- function(e, k) { v <- e$tags[[k]]; if (is.null(v)) NA_character_ else v }
plants <- do.call(rbind, lapply(pj, function(e) {
  if (is.null(tag(e, "power"))) return(NULL)
  lon <- if (!is.null(e$lon)) e$lon else e$center$lon; lat <- if (!is.null(e$lat)) e$lat else e$center$lat
  data.frame(osm_id = e$id, power = tag(e, "power"), name = tag(e, "name"), source = tag(e, "plant:source"),
             gsource = tag(e, "generator:source"), output = tag(e, "plant:output:electricity"), lon = lon, lat = lat)
}))
plants <- plants[plants$power == "plant", ]
plants$mw <- vapply(plants$output, parse_mw, 0)
plants$src <- ifelse(plants$source %in% c("hydro", "geothermal", "wind"), plants$source, "other / unspecified")
plants <- st_as_sf(plants, coords = c("lon", "lat"), crs = 4326, remove = FALSE) |> st_transform(CRS_IS)
message(sprintf("%d OSM power plants: %s; %d have a parsable capacity", nrow(plants), paste(names(table(plants$src)), table(plants$src), sep = " ", collapse = ", "), sum(!is.na(plants$mw))))

# --- transmission lines: voltage tag in volts, 66 kV and above ---
lj <- jsonlite::fromJSON(f_lines, simplifyVector = FALSE)$elements
lines_sf <- do.call(rbind, lapply(lj, function(e) {
  v <- suppressWarnings(as.numeric(strsplit(tag(e, "voltage"), ";")[[1]][1]))
  if (is.na(v) || length(e$geometry) < 2) return(NULL)
  xy <- do.call(rbind, lapply(e$geometry, function(p) c(p$lon, p$lat)))
  st_sf(kv = v / 1000, geometry = st_sfc(st_linestring(xy), crs = 4326))
})) |> st_transform(CRS_IS)
lines_sf <- lines_sf[lines_sf$kv >= MIN_KV, ]
message(sprintf("%d lines of %d kV or more, %.0f km", nrow(lines_sf), MIN_KV, sum(as.numeric(st_length(lines_sf))) / 1000))

volc <- st_read(f_volc, quiet = TRUE) |> st_transform(CRS_IS)
volc_land <- volc[!grepl("Kolbeinsey|Tjornes", volc$VolcanoName), ]       # offshore ridge and fracture zone kept for the haze, not named on land

land <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_land.zip")), quiet = TRUE) |> st_make_valid()
view_ll <- lonlat_box(VIEW_LL["xmin"], VIEW_LL["xmax"], VIEW_LL["ymin"], VIEW_LL["ymax"], n = 80)
land <- st_intersection(land, st_as_sfc(st_bbox(c(xmin = BBOX_LL[["west"]], xmax = BBOX_LL[["east"]], ymin = BBOX_LL[["south"]], ymax = BBOX_LL[["north"]]), crs = 4326))) |> st_transform(CRS_IS)
glac <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_glaciated_areas.zip")), quiet = TRUE) |> st_make_valid()
glac <- st_intersection(glac, st_as_sfc(st_bbox(c(xmin = BBOX_LL[["west"]], xmax = BBOX_LL[["east"]], ymin = BBOX_LL[["south"]], ymax = BBOX_LL[["north"]]), crs = 4326))) |> st_transform(CRS_IS)
glac <- glac[as.numeric(st_area(glac)) > 1e6, ]
ice_land <- st_union(land[as.numeric(st_area(land)) > 1e9, ])               # the island (and large neighbours inside the window)
message(sprintf("Land %.0f km2; glaciers %.0f km2 (%.1f%% of land)", as.numeric(st_area(ice_land)) / 1e6, sum(as.numeric(st_area(glac))) / 1e6, sum(as.numeric(st_area(glac))) / as.numeric(st_area(ice_land)) * 100))

# ==============================================================================
# 06-07. ANALYSIS
# ==============================================================================
set.seed(12)
rnd <- st_sample(ice_land, 5000)
dmin <- function(x, y) apply(st_distance(x, y), 1, function(v) min(as.numeric(v))) / 1000        # km to nearest feature
glac_u <- st_union(glac); volc_u <- st_union(volc_land); volc_all <- st_union(volc)
dist_tab <- rbind(
  data.frame(group = "Geothermal plants", metric = "Holocene volcano", km = dmin(plants[plants$src == "geothermal", ], volc_u)),
  data.frame(group = "Hydro plants",      metric = "Holocene volcano", km = dmin(plants[plants$src == "hydro", ], volc_u)),
  data.frame(group = "Hydro 100+ MW",     metric = "Holocene volcano", km = dmin(plants[plants$src == "hydro" & !is.na(plants$mw) & plants$mw >= 100, ], volc_u)),
  data.frame(group = "All land",          metric = "Holocene volcano", km = dmin(st_sf(geometry = rnd), volc_u)),
  data.frame(group = "Geothermal plants", metric = "glacier", km = dmin(plants[plants$src == "geothermal", ], glac_u)),
  data.frame(group = "Hydro plants",      metric = "glacier", km = dmin(plants[plants$src == "hydro", ], glac_u)),
  data.frame(group = "Hydro 100+ MW",     metric = "glacier", km = dmin(plants[plants$src == "hydro" & !is.na(plants$mw) & plants$mw >= 100, ], glac_u)),
  data.frame(group = "All land",          metric = "glacier", km = dmin(st_sf(geometry = rnd), glac_u)))
dsum <- dist_tab |> group_by(metric, group) |> summarise(n = n(), q25 = quantile(km, 0.25), med = median(km), q75 = quantile(km, 0.75), .groups = "drop")
print(as.data.frame(dsum))

cap <- plants |> st_drop_geometry() |> group_by(src) |> summarise(n = n(), n_cap = sum(!is.na(mw)), mw = sum(mw, na.rm = TRUE), .groups = "drop") |> arrange(desc(mw))
print(as.data.frame(cap))
mw_all <- sum(cap$mw)
share <- function(s) cap$mw[cap$src == s] / mw_all * 100

# How much of the island is within GRID_NEAR_KM of a high-voltage line? (1 km grid)
bbl <- st_bbox(ice_land)
g1 <- rast(xmin = floor(bbl["xmin"] / 1000) * 1000, xmax = ceiling(bbl["xmax"] / 1000) * 1000, ymin = floor(bbl["ymin"] / 1000) * 1000, ymax = ceiling(bbl["ymax"] / 1000) * 1000, resolution = 1000, crs = CRS_IS)
lmask <- rasterize(vect(ice_land), g1, field = 1)
dl <- distance(rasterize(vect(lines_sf), g1, field = 1))
served <- sum(values(lmask & dl <= GRID_NEAR_KM * 1000), na.rm = TRUE) / sum(values(lmask), na.rm = TRUE) * 100
message(sprintf("%.0f%% of the island lies within %d km of a %d kV+ line", served, GRID_NEAR_KM, MIN_KV))
gla_fr <- sum(as.numeric(st_area(glac))) / as.numeric(st_area(ice_land)) * 100
message(sprintf("Capacity (tagged): %s", paste(sprintf("%s %.0f MW (%.0f%%)", cap$src, cap$mw, cap$mw / mw_all * 100), collapse = "; ")))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
NIGHT <- "#070b12"; INKL <- "#e9e6dd"
COL <- c(geothermal = "#ff8a2b", hydro = "#5ec8ff", wind = "#b6f27a", `other / unspecified` = "#9aa3b2")
vb <- st_bbox(ice_land) + c(-15000, -15000, 15000, 15000)     # map window: the island plus 15 km
gmap <- rast(ext(vb["xmin"], vb["xmax"], vb["ymin"], vb["ymax"]), resolution = 250, crs = CRS_IS)

# Relief: hillshade, land only
dem  <- project(rast(f_dem), gmap, method = "bilinear")
dem[dem < 0] <- 0
hs <- shade(terrain(dem, "slope", unit = "radians"), terrain(dem, "aspect", unit = "radians"), angle = 38, direction = 315)
landr <- rasterize(vect(ice_land), gmap, field = 1)
hs <- mask(hs, landr)
hdf <- as.data.frame(hs, xy = TRUE, na.rm = TRUE); names(hdf)[3] <- "hs"
hdf$hs <- scales::rescale(hdf$hs, to = c(0, 1), from = quantile(hdf$hs, c(0.01, 0.99)), )
hdf$hs <- pmin(pmax(hdf$hs, 0), 1)
hdf$col <- colorRampPalette(c("#0c1119", "#7c8794"))(256)[1 + round(hdf$hs * 255)]

# Volcano-density haze: Gaussian-weighted count of Holocene volcanoes, land only
cxy <- xyFromCell(gmap, 1:ncell(gmap)); vxy <- st_coordinates(volc)
sig <- HAZE_SIGMA_KM * 1000
dens <- rep(0, nrow(cxy))
for (i in seq_len(nrow(vxy))) dens <- dens + exp(-((cxy[, 1] - vxy[i, 1])^2 + (cxy[, 2] - vxy[i, 2])^2) / (2 * sig^2))
hz <- gmap; values(hz) <- dens; hz <- mask(hz, landr)
zdf <- as.data.frame(hz, xy = TRUE, na.rm = TRUE); names(zdf)[3] <- "d"; zdf$a <- pmin(zdf$d / max(zdf$d), 1)^0.8 * 0.55; zdf <- zdf[zdf$a > 0.02, ]

pl <- cbind(plants, st_coordinates(plants))
pl$size <- ifelse(is.na(pl$mw), 0.4, pmax(sqrt(pl$mw), 0.5))
pl <- pl[order(-pl$size), ]
lab <- pl[!is.na(pl$mw) & pl$mw >= 100, ]
lab$label <- paste0(lab$name, " ", round(lab$mw), " MW")
lab$label <- sub("Fljótsdalsstöð", "Fljótsdalur (Kárahnjúkar)", lab$label)
volc_xy <- cbind(volc_land, st_coordinates(volc_land))
volc_lab <- volc_xy[volc_xy$VolcanoName %in% c("Hekla", "Katla", "Askja", "Krafla", "Bardarbunga", "Grimsvotn", "Hengill", "Eyjafjallajokull"), ]

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_rect(aes(xmin = vb["xmin"], xmax = vb["xmax"], ymin = vb["ymin"], ymax = vb["ymax"]), fill = NIGHT) +
  geom_raster(data = hdf, aes(x, y, fill = col)) + scale_fill_identity() +
  geom_raster(data = zdf, aes(x, y, alpha = a), fill = "#ff5a1f", show.legend = FALSE) + scale_alpha_identity() +
  geom_sf(data = glac, fill = alpha("#cfeaff", 0.55), colour = alpha("#e8f6ff", 0.8), linewidth = 0.15) +
  geom_sf(data = lines_sf[lines_sf$kv < 200, ], colour = alpha("#f4e6c8", 0.35), linewidth = 0.2) +
  geom_sf(data = lines_sf[lines_sf$kv >= 200, ], colour = alpha("#f4e6c8", 0.65), linewidth = 0.4) +
  geom_point(data = volc_xy, aes(X, Y), shape = 17, size = 1.4, colour = "#ffd9a8", alpha = 0.9) +
  geom_point(data = pl, aes(X, Y, size = sqrt(ifelse(is.na(mw), 1, pmax(mw, 1))), colour = src), alpha = 0.10, stroke = 0, shape = 16, show.legend = FALSE) +
  geom_point(data = pl, aes(X, Y, size = sqrt(ifelse(is.na(mw), 1, pmax(mw, 1))) * 0.62, colour = src), alpha = 0.28, stroke = 0, shape = 16, show.legend = FALSE) +
  geom_point(data = pl, aes(X, Y, size = sqrt(ifelse(is.na(mw), 1, pmax(mw, 1))) * 0.30, colour = src), alpha = 0.98, stroke = 0, shape = 16, show.legend = FALSE) +
  scale_colour_manual(values = COL) +
  scale_size_area(max_size = 12, guide = "none") +
  geom_text_repel(data = lab, aes(X, Y, label = label, colour = src), size = 2.5, family = FONT, fontface = "bold", min.segment.length = 0, segment.colour = alpha("white", 0.4),
                  segment.size = 0.2, box.padding = 0.7, point.padding = 0.4, seed = 12, show.legend = FALSE, bg.colour = alpha(NIGHT, 0.7), bg.r = 0.1) +
  geom_text_repel(data = volc_lab, aes(X, Y, label = VolcanoName), size = 2.1, family = FONT, fontface = "italic", colour = "#ffd9a8", min.segment.length = 0.5, segment.colour = alpha("#ffd9a8", 0.4),
                  segment.size = 0.15, box.padding = 0.3, seed = 3, bg.colour = alpha(NIGHT, 0.7), bg.r = 0.1) +
  coord_sf(xlim = c(vb["xmin"], vb["xmax"]), ylim = c(vb["ymin"], vb["ymax"]), expand = FALSE, crs = CRS_IS, datum = NA) +
  theme_map(bg = NIGHT, fg = INKL, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Key: two rows of four, drawn by hand so the symbols match the map
kx <- rep(c(0.2, 2.95, 5.7, 8.45), 2); ky <- rep(c(0.72, 0.28), each = 4)
ktxt <- c("Geothermal plant", "Hydropower plant", "Wind plant", "Holocene volcano (GVP)", "Glacier (Natural Earth)", "Volcano density (20 km)", "220 kV line", "66\u2013132 kV line")
p_key <- ggplot() +
  geom_point(aes(kx[1:3], ky[1:3]), colour = COL[c("geothermal", "hydro", "wind")], size = 2.6) +
  geom_point(aes(kx[4], ky[4]), shape = 17, colour = "#ffd9a8", size = 2) +
  geom_point(aes(kx[5], ky[5]), shape = 15, colour = "#cfeaff", size = 2.6) +
  annotate("rect", xmin = kx[6] - 0.09, xmax = kx[6] + 0.09, ymin = ky[6] - 0.12, ymax = ky[6] + 0.12, fill = "#ff5a1f", alpha = 0.55) +
  annotate("segment", x = kx[7:8] - 0.12, xend = kx[7:8] + 0.12, y = ky[7:8], yend = ky[7:8], colour = "#f4e6c8", linewidth = c(0.8, 0.4)) +
  annotate("text", x = kx + 0.25, y = ky, label = ktxt, hjust = 0, size = 2.35, family = FONT, colour = INKL) +
  scale_x_continuous(limits = c(0, 11), expand = c(0, 0)) + scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 2, 2, 6))

# Capacity by source
capp <- cap[cap$mw > 0, ]; capp$src <- factor(capp$src, levels = rev(capp$src))
p_cap <- ggplot(capp, aes(mw, src, fill = src)) +
  geom_col(width = 0.62, show.legend = FALSE) +
  geom_text(aes(label = sprintf("%s MW, %d plants", format(round(mw), big.mark = ","), n)), hjust = -0.05, size = 2.45, family = FONT, colour = INKL) +
  scale_fill_manual(values = COL) + scale_x_continuous(limits = c(0, max(capp$mw) * 2.5), expand = c(0, 0)) +
  labs(title = "Tagged capacity by source", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.y = element_text(size = 7.5, colour = INKL, hjust = 1, margin = margin(r = 4)), plot.title = element_text(size = 8.6, colour = INKL, margin = margin(b = 4)),
        plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 4, 2, 2))

# Distance comparison
dsum$group <- factor(dsum$group, levels = c("All land", "Hydro 100+ MW", "Hydro plants", "Geothermal plants"))
dsum$metric <- factor(dsum$metric, levels = c("Holocene volcano", "glacier"), labels = c("To nearest Holocene volcano (km)", "To nearest glacier (km)"))
p_dist <- ggplot(dsum, aes(med, group, colour = group)) +
  geom_linerange(aes(xmin = q25, xmax = q75), linewidth = 1.6, alpha = 0.7) +
  geom_point(size = 2.4) +
  geom_text(aes(label = sprintf("%.0f", med)), vjust = -1.1, size = 2.5, family = FONT, colour = INKL) +
  facet_wrap(~metric, nrow = 1, scales = "free_x") +
  scale_colour_manual(values = c("All land" = "#9aa3b2", "Hydro 100+ MW" = "#2f7fb5", "Hydro plants" = "#5ec8ff", "Geothermal plants" = "#ff8a2b"), guide = "none") +
  scale_x_continuous(limits = c(0, NA), expand = expansion(mult = c(0.02, 0.15))) +
  labs(title = "Distance, plants vs all land (median, middle half)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8.5) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(), panel.grid.major.x = element_line(colour = alpha(INKL, 0.12), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 7.3), strip.text = element_text(colour = INKL, size = 7.4, hjust = 0), plot.title = element_text(size = 8.6, colour = INKL, margin = margin(b = 2)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 2))

gm <- function(g, m) dsum$med[dsum$group == g & grepl(m, dsum$metric)]
subtitle <- sprintf(paste0("Of the %s MW of plant capacity tagged in OpenStreetMap, %.0f%% is hydro and %.0f%% geothermal. Geothermal stations sit a median %.0f km from the nearest Holocene volcano, ",
                           "against %.0f km for a random point of land: they follow the rift. Hydro plants do not cluster at the ice: %.0f km from a glacier, against %.0f km for all land ",
                           "(the 100+ MW stations, %.0f km). The %d kV+ grid reaches %.0f%% of the island to within %d km; the glacier-covered highlands (%.0f%% of the land) stay dark."),
                    format(round(mw_all), big.mark = ","), share("hydro"), share("geothermal"), gm("Geothermal plants", "volcano"), gm("All land", "volcano"),
                    gm("Hydro plants", "glacier"), gm("All land", "glacier"), gm("Hydro 100+ MW", "glacier"), MIN_KV, served, GRID_NEAR_KM, gla_fr)

bottom <- (p_cap | p_dist) + plot_layout(widths = c(1, 1.5))
combined <- (p_map / p_key / bottom) + plot_layout(heights = c(4.8, 0.5, 1.5)) +
  plot_annotation(
    title    = "Where Iceland Draws Its Power",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: OpenStreetMap contributors (ODbL; power plants and lines, tagged capacities only); Smithsonian Global Volcanism Program Holocene volcanoes (WFS);",
                      "\nNatural Earth 1:10m land and glaciers; AWS Terrain Tiles. Symbol area = tagged capacity (tiny = none tagged); the glow only aids the eye.",
                      "\nOSM is incomplete: sums differ from official totals. Plant locations are the centre of their mapped outline. Glaciers are generalised (1:10m).",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: ISN2016 / Lambert 2016 (EPSG:8088)"),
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
save_map(combined, DAY, "power", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(4.8, 0.5)), DAY, THEME, bg = NIGHT, fg = "#f2f2ee", work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Where Iceland Draws Its Power",
  area = "Iceland (25-12.5W, 63-67N)",
  question = "Do Iceland's geothermal and hydropower stations sit where the rift and the glaciers supply the energy, and how much of the island does the high-voltage grid reach?",
  main_data = "OpenStreetMap power=plant (source, capacity tags) and power=line (66 kV and above), via an Overpass mirror",
  secondary = "Smithsonian GVP Holocene volcanoes (WFS); Natural Earth 1:10m land and glaciated areas; AWS Terrain Tiles z8 (hillshade)",
  period = sprintf("OpenStreetMap snapshot of %s; GVP current catalogue", format(Sys.Date())),
  crs = "ISN2016 / Lambert 2016 (EPSG:8088)",
  resolution = "Vector data; 250 m hillshade; 1 km grid for line coverage",
  packages = "sf, terra, dplyr, ggplot2, patchwork, ggrepel, jsonlite, httr, ragg",
  limitations = "OSM completeness varies: capacities exist for most large plants but not all, so shares are of tagged capacity, not official installed capacity; plants without capacity are drawn tiny and excluded from sums; generators are not added (they would double count plants). Volcanoes are the GVP Holocene point list, not a mapped neovolcanic-zone polygon, so 'distance to the rift' is distance to the nearest volcano and the haze is a smoothed point density (sigma 20 km). Natural Earth glaciers are generalised and do not show recent retreat. Random-land baseline uses 5,000 points. Line coverage counts 66 kV and above tagged in OSM; the lower-voltage distribution network is not mapped. No causal claim: plants also follow demand, rivers and roads."
)
