# ==============================================================================
# Day 17: Light & dark
# Africa: where many people live in the dark. WorldPop 2025 population against annual night-time light.
# Scientific question: where do large populations coincide with little detectable night-time light,
# and where is light strong relative to the people beneath it?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_17_light_and_dark.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 17
THEME <- "Light & dark"

YEAR     <- 2025
CRS_AF   <- "+proj=laea +lat_0=3 +lon_0=20 +datum=WGS84 +units=m +no_defs"     # Lambert azimuthal equal area centred on Africa
AF_BOX   <- c(west = -26, south = -36, east = 60, north = 38)                     # includes Cabo Verde, Madagascar, Socotra off the east
CELL_KM  <- 5
L_DARK   <- 0.1                                                                   # mean radiance (nW/cm2/sr) below which a cell counts as dark; sensitivity reported
L_LIT    <- 2                                                                     # at or above this a cell is clearly lit
D_MID    <- 10; D_HIGH <- 100                                                     # residents per km2: sparse < 10 <= medium < 100 <= dense

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
af_dir  <- raw_path("europe_africa", "africa_light_pop"); dir.create(af_dir, recursive = TRUE, showWarnings = FALSE)
ne_dir  <- raw_path("europe_africa", "natural_earth")
f_ntl   <- file.path(af_dir, sprintf("%d_Version2.zip", YEAR))
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# Night-time light: Chen et al. annual global 'NPP-VIIRS-like' product, Version 2 (Harvard Dataverse, CC0).
# The World Bank 'Light Every Night' bucket holds single orbits, not composites, and the Earth Observation
# Group annual composites need a login, so this open harmonised product is used and is described as such.
# Population: WorldPop R2025A, 1 km, constrained, one file per country.
# ==============================================================================
options(timeout = 1800)
ensure_file(f_ntl, "https://dataverse.harvard.edu/api/access/datafile/14085060", DAY,
            sprintf("Chen et al., global NPP-VIIRS-like nighttime light, annual %d (Version 2), Harvard Dataverse doi:10.7910/DVN/YGIVCD, CC0", YEAR))
ensure_file(file.path(ne_dir, "ne_10m_admin_0_countries.zip"), "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_admin_0_countries.zip", DAY, "Natural Earth 1:10m countries")
ensure_file(file.path(ne_dir, "ne_10m_populated_places.zip"), "https://naciscdn.org/naturalearth/10m/cultural/ne_10m_populated_places.zip", DAY, "Natural Earth 1:10m populated places")
ensure_file(file.path(ne_dir, "ne_10m_land.zip"), "https://naciscdn.org/naturalearth/10m/physical/ne_10m_land.zip", DAY, "Natural Earth 1:10m land")

countries <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_admin_0_countries.zip")), quiet = TRUE) |> st_make_valid()
africa <- countries[countries$CONTINENT == "Africa", ]
iso <- sort(unique(ifelse(africa$ISO_A3 == "-99", africa$ADM0_A3, africa$ISO_A3)))
message(length(iso), " African country codes: ", paste(iso, collapse = " "))

pop_url  <- function(i) sprintf("https://data.worldpop.org/GIS/Population/Global_2015_2030/R2025A/%d/%s/v1/1km_ua/constrained/%s_pop_%d_CN_1km_R2025A_UA_v1.tif", YEAR, i, tolower(i), YEAR)
pop_file <- function(i) file.path(af_dir, sprintf("%s_pop_%d_CN_1km_R2025A_UA_v1.tif", tolower(i), YEAR))
got <- vapply(iso, function(i) {
  f <- pop_file(i)
  if (file.exists(f) && file.size(f) > 1000) return(TRUE)
  ok <- tryCatch({ download.file(pop_url(i), f, mode = "wb", quiet = TRUE); file.size(f) > 1000 }, error = function(e) FALSE, warning = function(w) FALSE)
  if (ok) log_data(f, paste("WorldPop R2025A 1 km constrained population", YEAR, i), DAY, "population") else unlink(f)
  ok
}, TRUE)
message(sum(got), " of ", length(iso), " country population rasters available; missing: ", paste(iso[!got], collapse = " "))

# Africa window of the global light raster (cut once from the 12 GB file inside the zip)
f_win <- file.path(af_dir, sprintf("africa_ntl_%d_window.tif", YEAR))
if (!file.exists(f_win)) {
  st <- system2("gdal_translate", c("-q", "-projwin", AF_BOX["west"], AF_BOX["north"], AF_BOX["east"], AF_BOX["south"], "-co", "COMPRESS=DEFLATE", "-co", "TILED=YES", "-co", "PREDICTOR=3",
                                    shQuote(paste0("/vsizip/", f_ntl, "/nppviirs_like_V2_", YEAR, ".tif")), shQuote(f_win)))
  stopifnot(st == 0)
  log_data(f_win, sprintf("Africa window cut from the Chen et al. %d NPP-VIIRS-like raster with gdal_translate", YEAR), DAY, "light, ~500 m")
}

# ==============================================================================
# 05. CLEAN DATA
# One 5 km equal-area grid: residents per cell (sum of the 1 km WorldPop pixels) and mean radiance per cell.
# ==============================================================================
f_pop_vrt <- file.path(af_dir, "pop_mosaic.vrt")
pop_files <- sapply(iso[got], pop_file)
stopifnot(system2("gdalbuildvrt", c("-q", shQuote(f_pop_vrt), shQuote(pop_files))) == 0)

# grid extent in the Lambert projection from the lon/lat window
box_laea <- st_transform(lonlat_box(AF_BOX["west"], AF_BOX["east"], AF_BOX["south"], AF_BOX["north"]), CRS_AF)
gb <- st_bbox(box_laea); cell <- CELL_KM * 1000
ext_te <- c(floor(gb["xmin"] / cell) * cell, floor(gb["ymin"] / cell) * cell, ceiling(gb["xmax"] / cell) * cell, ceiling(gb["ymax"] / cell) * cell)
f_pop5 <- file.path(proc_dir, sprintf("pop_%dkm.tif", CELL_KM)); f_ntl5 <- file.path(proc_dir, sprintf("ntl_mean_%dkm.tif", CELL_KM))
warp <- function(src, dst, method, extra = NULL) {
  if (file.exists(dst)) return(invisible(dst))
  st <- system2("gdalwarp", c("-q", "-t_srs", shQuote(CRS_AF), "-te", ext_te, "-tr", cell, cell, "-r", method, "-ot", "Float32", "-co", "COMPRESS=DEFLATE", extra, shQuote(src), shQuote(dst)))
  stopifnot(st == 0); invisible(dst)
}
warp(f_pop_vrt, f_pop5, "sum", c("-srcnodata", "-99999", "-dstnodata", "-99999"))
warp(f_win, f_ntl5, "average", c("-srcnodata", "-3.4028235e+38", "-dstnodata", "-99999"))
pop5 <- rast(f_pop5); ntl5 <- rast(f_ntl5)
pop5[pop5 < -1000] <- NA; pop5[pop5 < 0] <- 0; ntl5[ntl5 < -1000] <- NA
nat_sum <- sum(sapply(pop_files, function(f) global(rast(f), "sum", na.rm = TRUE)[1, 1]))
message(sprintf("Population: native 1 km sum %.1f million; 5 km grid sum %.1f million (%.2f%% retained)", nat_sum / 1e6, global(pop5, "sum", na.rm = TRUE)[1, 1] / 1e6, global(pop5, "sum", na.rm = TRUE)[1, 1] / nat_sum * 100))

# Country raster on the same grid (for national tallies)
africa_laea <- st_transform(africa, CRS_AF)
africa_laea$iso <- ifelse(africa_laea$ISO_A3 == "-99", africa_laea$ADM0_A3, africa_laea$ISO_A3)
africa_laea$iso[africa_laea$iso == "SOL"] <- "SOM"                          # Somaliland: WorldPop covers it inside Somalia
africa_laea$idx <- seq_len(nrow(africa_laea))
cty <- rasterize(vect(africa_laea), pop5, field = "idx")

cells <- data.frame(pop = values(pop5)[, 1], L = values(ntl5)[, 1], iso = africa_laea$iso[values(cty)[, 1]])
cells$id <- seq_len(nrow(cells))
ok <- !is.na(cells$pop) & !is.na(cells$L)
message(sprintf("Cells with data: %d; inhabited (>=1 person): %d", sum(ok), sum(ok & cells$pop >= 1)))

# ==============================================================================
# 06-07. ANALYSIS
# ==============================================================================
cells$dens <- cells$pop / CELL_KM^2
cells$lcls <- cut(cells$L, c(-Inf, L_DARK, L_LIT, Inf), labels = c("dark", "dim", "lit"), right = FALSE)
cells$pcls <- cut(cells$dens, c(-Inf, D_MID, D_HIGH, Inf), labels = c("sparse", "medium", "dense"), right = FALSE)
cc <- cells[ok & cells$pop >= 1, ]
tot <- sum(cells$pop[ok])
cross <- cc |> group_by(pcls, lcls) |> summarise(people_m = sum(pop) / 1e6, cells = n(), .groups = "drop") |> mutate(pct = people_m * 1e6 / tot * 100)
print(as.data.frame(cross))
by_l <- cc |> group_by(lcls) |> summarise(people_m = sum(pop) / 1e6, .groups = "drop") |> mutate(pct = people_m * 1e6 / tot * 100)
print(as.data.frame(by_l))
sens <- sapply(c(0.05, 0.1, 0.25, 0.5, 1), function(th) sum(cc$pop[cc$L < th]) / tot * 100); names(sens) <- c(0.05, 0.1, 0.25, 0.5, 1)
message("People in cells below each radiance (nW/cm2/sr): ", paste(sprintf("%s: %.0f%%", names(sens), sens), collapse = "; "))
dd <- cc[cc$pcls == "dense" & cc$lcls == "dark", ]
message(sprintf("Dense (>=%d/km2) and dark: %.0f million people in %d cells", D_HIGH, sum(dd$pop) / 1e6, nrow(dd)))

# Light with nobody under it: radiance sum in cells with under 1 resident per km2 (flares, mines, ships' lights on the coast)
rad_tot <- sum(cells$L[ok] * 1, na.rm = TRUE)
empty <- cells[ok & cells$L >= L_LIT & cells$dens < 1, ]
message(sprintf("Cells with radiance >= %g and < 1 resident/km2: %d, carrying %.1f%% of all summed radiance", L_LIT, nrow(empty), sum(empty$L) / rad_tot * 100))
xyc <- xyFromCell(pop5, empty$id)
ll <- st_coordinates(st_transform(st_as_sf(data.frame(x = xyc[, 1], y = xyc[, 2]), coords = c("x", "y"), crs = CRS_AF), 4326))
empty$lon <- ll[, 1]; empty$lat <- ll[, 2]
print(head(empty[order(-empty$L), c("iso", "L", "pop", "lon", "lat")], 14))

# National tallies
ctab <- cc |> filter(!is.na(iso)) |> group_by(iso) |> summarise(pop_m = sum(pop) / 1e6, dark_pct = sum(pop[L < L_DARK]) / sum(pop) * 100, lit_pct = sum(pop[L >= L_LIT]) / sum(pop) * 100, .groups = "drop")
ctab$name <- africa_laea$NAME[match(ctab$iso, africa_laea$iso)]
print(as.data.frame(ctab[order(-ctab$pop_m), ][1:30, ]))
message("Smallest dark shares among countries >= 10 M: ", paste(head(sprintf("%s %.0f%%", ctab$name[ctab$pop_m >= 10][order(ctab$dark_pct[ctab$pop_m >= 10])], sort(ctab$dark_pct[ctab$pop_m >= 10])), 4), collapse = ", "))
message("Largest: ", paste(head(sprintf("%s %.0f%%", ctab$name[ctab$pop_m >= 10][order(-ctab$dark_pct[ctab$pop_m >= 10])], sort(ctab$dark_pct[ctab$pop_m >= 10], decreasing = TRUE)), 5), collapse = ", "))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
NIGHT <- "#05070c"; INKL <- "#ece8dc"; LANDC <- "#0b0f17"
# 3 x 3 bivariate key. Rows: density (sparse, medium, dense). Columns: light (dark, dim, lit).
# Dark column = blue by number of people ("populated but dark"); lit column = gold to white.
BV <- matrix(c("#10151f", "#1c4a9e", "#2e8bff",
               "#4e4120", "#8a7d70", "#b4b2d6",
               "#c28f2c", "#f0c75e", "#fff4d0"), nrow = 3, dimnames = list(c("sparse", "medium", "dense"), c("dark", "dim", "lit")))
cc$col <- BV[cbind(as.character(cc$pcls), as.character(cc$lcls))]
xy <- xyFromCell(pop5, cc$id); cc$x <- round(xy[, 1]); cc$y <- round(xy[, 2])
cc <- cc[order(cc$pop), ]

lim <- st_bbox(st_union(africa_laea[!africa_laea$iso %in% c("CPV", "COM", "STP", "MUS", "SYC"), ])) + c(-150000, -150000, 150000, 150000)

# Large cities to label
pp <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE)
want <- c("Cairo", "Lagos", "Kinshasa", "Johannesburg", "Nairobi", "Addis Ababa", "Luanda", "Dar es Salaam", "Kano", "Abidjan", "Algiers", "Khartoum", "Casablanca", "Accra")
pp <- pp[pp$NAME %in% want, ]; pp <- cbind(pp, st_coordinates(st_transform(pp, CRS_AF)))

oil_xy <- st_coordinates(st_transform(st_sfc(st_point(c(13, 23.6)), crs = 4326), CRS_AF))[1, 1:2]

# Country bars: countries of 15 million or more, by share of residents in dark cells
cb <- ctab[ctab$pop_m >= 15, ]; cb <- cb[order(cb$dark_pct), ]; cb$name <- factor(cb$name, levels = cb$name)
cb$name <- factor(sub("Dem. Rep. Congo", "DR Congo", sub("Tanzania", "Tanzania", as.character(cb$name))), levels = sub("Dem. Rep. Congo", "DR Congo", as.character(cb$name)))

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_sf(data = africa_laea, fill = LANDC, colour = NA) +
  geom_raster(data = cc, aes(x, y, fill = col)) + scale_fill_identity() +
  geom_sf(data = africa_laea, fill = NA, colour = alpha(INKL, 0.16), linewidth = 0.12) +
  geom_point(data = pp, aes(X, Y), shape = 21, size = 0.9, stroke = 0.3, colour = INKL, fill = NA) +
  geom_text_repel(data = pp, aes(X, Y, label = NAME), size = 2.1, family = FONT, colour = INKL, fontface = "bold", min.segment.length = 0.2, segment.colour = alpha(INKL, 0.5), segment.size = 0.2,
                  box.padding = 0.35, bg.colour = alpha(NIGHT, 0.8), bg.r = 0.12, seed = 17) +
  annotate("text", x = oil_xy[1], y = oil_xy[2], label = "bright, almost empty:\nlikely oil and gas fields", size = 1.9, family = FONT, fontface = "italic", colour = "#f0c75e", lineheight = 1.05) +
  coord_sf(xlim = c(lim["xmin"], lim["xmax"]), ylim = c(lim["ymin"], lim["ymax"]), expand = FALSE, crs = CRS_AF, datum = NA) +
  theme_map(bg = NIGHT, fg = INKL, base = 10) + theme(plot.margin = margin(0, 0, 0, 0))

# Bivariate legend with the share of Africans in each class
leg <- expand.grid(l = 1:3, p = 1:3); leg$col <- BV[cbind(leg$p, leg$l)]
leg$pct <- cross$pct[match(paste(rownames(BV)[leg$p], colnames(BV)[leg$l]), paste(cross$pcls, cross$lcls))]; leg$pct[is.na(leg$pct)] <- 0
leg$lab <- ifelse(leg$pct >= 0.95, sprintf("%.0f%%", leg$pct), ifelse(leg$pct >= 0.05, sprintf("%.1f%%", leg$pct), "<0.1%"))
leg$txt <- ifelse(leg$col %in% c("#fff4d0", "#f0c75e", "#b4b2d6", "#8a7d70", "#2e8bff"), NIGHT, INKL)
p_leg <- ggplot(leg, aes(l, p)) +
  geom_tile(aes(fill = col), colour = NIGHT, linewidth = 0.8, width = 0.96, height = 0.96) + scale_fill_identity() +
  geom_text(aes(label = lab, colour = txt), size = 2.6, family = FONT, fontface = "bold") + scale_colour_identity() +
  annotate("text", x = 1:3, y = 0.3, label = c(sprintf("<%g", L_DARK), sprintf("%g\u2013%g", L_DARK, L_LIT), sprintf("\u2265%g", L_LIT)), size = 2.3, family = FONT, colour = INKL, vjust = 1) +
  annotate("text", x = 2, y = -0.2, label = "night light (nW/cm\u00b2/sr)", size = 2.3, family = FONT, colour = alpha(INKL, 0.75), vjust = 1) +
  annotate("text", x = 0.32, y = 1:3, label = c(sprintf("<%d", D_MID), sprintf("%d\u2013%d", D_MID, D_HIGH), sprintf("\u2265%d", D_HIGH)), size = 2.3, family = FONT, colour = INKL, hjust = 1) +
  annotate("text", x = -0.35, y = 3.75, label = "people per km\u00b2", size = 2.3, family = FONT, colour = alpha(INKL, 0.75), hjust = 0) +
  labs(title = "Share of Africa's people") +
  coord_fixed(xlim = c(-0.95, 3.5), ylim = c(-0.6, 4), expand = FALSE) +
  theme_void(base_family = FONT) + theme(plot.title = element_text(size = 7.6, colour = INKL, margin = margin(b = 2)), plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(0, 2, 2, 2))

p_cty <- ggplot(cb, aes(dark_pct, name)) +
  geom_col(fill = "#2e8bff", width = 0.7) +
  geom_text(aes(label = sprintf("%.0f%%", dark_pct)), hjust = -0.15, size = 2.1, family = FONT, colour = INKL) +
  scale_x_continuous(limits = c(0, 118), expand = c(0, 0)) +
  labs(title = "Residents in dark cells (%), countries of 15 M+", x = NULL, y = NULL) +
  theme_void(base_family = FONT, base_size = 8) +
  theme(axis.text.y = element_text(size = 5.6, colour = INKL, hjust = 1, margin = margin(r = 3)), plot.title = element_text(size = 7.6, colour = INKL, margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 2, 2, 2))

# Bottom: people by density class split by light, and the threshold sensitivity
stk <- cross; stk$pcls <- factor(stk$pcls, levels = c("dense", "medium", "sparse")); stk$col <- BV[cbind(as.character(stk$pcls), as.character(stk$lcls))]
stk$col[stk$col == "#10151f"] <- "#243044"
p_stk <- ggplot(stk, aes(people_m, pcls, fill = col)) +
  geom_col(width = 0.62, colour = NIGHT, linewidth = 0.3) + scale_fill_identity() +
  geom_text(data = stk[stk$people_m > 40, ], aes(label = sprintf("%s: %.0f M", lcls, people_m)), position = position_stack(vjust = 0.5), size = 2.1, family = FONT, colour = NIGHT, fontface = "bold") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.03))) +
  labs(title = "People by density class and light (millions)", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(), panel.grid.major.x = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 6.3), plot.title = element_text(size = 7.8, colour = INKL, margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 2))
sdf <- data.frame(th = as.numeric(names(sens)), pct = as.numeric(sens))
p_sens <- ggplot(sdf, aes(th, pct)) +
  geom_line(colour = "#2e8bff", linewidth = 0.7) + geom_point(colour = "#2e8bff", size = 1.8) +
  geom_text(aes(label = sprintf("%.0f%%", pct)), vjust = -1, size = 2.3, family = FONT, colour = INKL) +
  scale_x_log10(breaks = sdf$th, labels = sdf$th) + scale_y_continuous(limits = c(35, 72)) +
  labs(title = "How the 'dark' share moves with the threshold", x = "mean radiance below (nW/cm\u00b2/sr)", y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INKL), panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = alpha(INKL, 0.1), linewidth = 0.25),
        axis.text = element_text(colour = INKL, size = 6.3), axis.title.x = element_text(size = 6.3, colour = alpha(INKL, 0.8)), plot.title = element_text(size = 7.8, colour = INKL, margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 8, 2, 2))

dk <- by_l$pct[by_l$lcls == "dark"]
subtitle <- sprintf(paste0("Of %.2f billion people (WorldPop 2025), %.0f%% live in 5 km cells where the satellite night-light product shows almost nothing (below %g nW/cm\u00b2/sr); the share is %.0f\u2013%.0f%% across plausible thresholds. ",
                           "%.0f million of them live at 100 or more people per km\u00b2. Only %.0f%% live in clearly lit cells. Light is a proxy for outdoor lighting, not for electricity access: homes can be wired and streets dark. ",
                           "The reverse also shows: the brightest cells with almost no residents are in the Algerian and Libyan Sahara (likely oil and gas fields)."),
                    tot / 1e9, dk, L_DARK, min(sens), max(sens), sum(dd$pop) / 1e6, by_l$pct[by_l$lcls == "lit"])

right <- p_leg / p_cty + plot_layout(heights = c(1.55, 3.4))
bottom <- (p_stk | p_sens) + plot_layout(widths = c(1.35, 1))
combined <- ((p_map | right) + plot_layout(widths = c(2.25, 1))) / bottom + plot_layout(heights = c(5.3, 1.35)) +
  plot_annotation(
    title    = "Dark From Orbit",
    subtitle = paste(strwrap(subtitle, 104), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: annual NPP-VIIRS-like night-time light ", YEAR, ", Version 2 (Chen et al., Harvard Dataverse, CC0; a cross-sensor harmonised product, not raw VIIRS radiance); WorldPop R2025A 1 km constrained population ",
                                           YEAR, " (modelled); Natural Earth 1:10m. Cells are 5 km equal-area squares (mean radiance; summed residents). 'Dark' is a threshold on a smoothed product: faint village lighting may fall below it. ",
                                           "Light is not electricity access, and no access statistics are compared here. Bright empty cells are likely flares or mines. Somaliland is counted in Somalia."), 150), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert azimuthal equal area centred on 3\u00b0N, 20\u00b0E"),
    theme = theme(
      plot.background = element_rect(fill = NIGHT, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 24, colour = INKL, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INKL, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INKL, 0.65), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "light_and_dark", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map | (p_leg / plot_spacer() + plot_layout(heights = c(1.55, 3.4)))) + plot_layout(widths = c(2.25, 1)), DAY, THEME, bg = NIGHT, fg = "#f2f2ee", work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Dark From Orbit",
  area = "Africa (continental, plus Madagascar)",
  question = "Where do large populations coincide with little detectable night-time light, and where is light strong with few people beneath it?",
  main_data = sprintf("Annual NPP-VIIRS-like night-time light %d, Version 2 (Chen et al., Harvard Dataverse doi:10.7910/DVN/YGIVCD, CC0), ~500 m", YEAR),
  secondary = sprintf("WorldPop R2025A 1 km constrained population %d (53 country files); Natural Earth 1:10m countries and populated places", YEAR),
  period = sprintf("Calendar year %d (light and population)", YEAR),
  crs = "Lambert azimuthal equal area, centre 3N 20E",
  resolution = "5 km equal-area cells (population summed from 1 km; radiance averaged from ~500 m)",
  packages = "sf, terra, dplyr, ggplot2, patchwork, ggrepel, ragg, GDAL command line (gdalwarp, gdal_translate, gdalbuildvrt)",
  limitations = "The World Bank 'Light Every Night' bucket holds single orbits, not composites, and the Earth Observation Group composites need a login, so the open Chen et al. harmonised 'NPP-VIIRS-like' product is used: it is a cross-sensor calibrated and deep-learning reconstructed product, not raw VIIRS radiance, and its handling of very faint light is not examined here, so 'dark' may include faint village lighting. The dark threshold (0.1 nW/cm2/sr) and density classes (10 and 100 per km2) were fixed before looking at the map and the share is shown for thresholds 0.05-1. Light is a proxy for outdoor lighting, not electricity access (wired homes with unlit streets, solar home systems, and kerosene are not distinguished) and no access statistics were compared. WorldPop R2025A is modelled and constrained to building footprints; national totals are fixed to official estimates, which may be inaccurate or old. Bright, nearly empty cells (flares, mines, oil fields) are labelled 'likely', not checked. Somaliland is counted inside Somalia; WorldPop files for BRT and SOL do not exist. 5 km cell means hide sub-cell structure. Cities are labelled from Natural Earth only for orientation."
)
