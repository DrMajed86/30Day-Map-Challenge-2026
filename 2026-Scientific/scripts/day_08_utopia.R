# ==============================================================================
# Day 08: Utopia
# Five Squares for the Kingdom: a modelled scenario in which all of Saudi Arabia's
# 2024 electricity demand is met, on paper, by solar PV on the best flat, unbuilt land.
# Scientific question: how small a footprint of the highest-yield, flat, unbuilt Saudi
# land could supply the Kingdom's annual electricity demand if it were covered with PV?
# NOT a plan or a forecast: it ignores storage, night-time supply, the grid, land
# tenure, protected areas and cost (see the map footer and docs/metadata/day_08.md).
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_08_utopia.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
library(ggrepel)
need("elevatr")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 8
THEME <- "Utopia"

CRS_LAEA <- laea_at(45, 24)       # equal-area, centred on the Kingdom: every area below is true area
CELL     <- 1000                  # analysis cell (m); matches the 30 arc-second (~0.9 km) Global Solar Atlas grid
DEM_Z    <- 9                     # AWS terrain-tile zoom (~300 m cells at this latitude)
SLOPE_MAX <- 5                    # degrees: flatter than this counts as buildable
FLAT_FRAC <- 0.90                 # a 1 km cell needs this share of flat 300 m pixels
POP_MIN <- as.numeric(Sys.getenv("POP_MIN", "10"))   # a ~1.1 km block with more than this many WorldPop people counts as settled
POP_BUFFER_CELLS <- 1             # ...and so does the ring of 1 km cells around it

# --- Demand: Ember Yearly Electricity Data (full release), Saudi Arabia, 2024, variable "Demand" ---
DEMAND_YEAR <- 2024

# --- Land per MW: Bolinger & Bolinger (2022), IEEE J. Photovoltaics, doi:10.1109/JPHOTOV.2021.3136805.
#     Median power density of US utility-scale PV built in 2019, in acres per MWdc. The Global Solar
#     Atlas PVOUT layer describes a fixed, optimum-tilt array, so fixed-tilt (2.8) is the base case. ---
ACRE_HA <- 0.404686
LAND <- data.frame(
  case  = c("Fixed tilt (base case)", "Single-axis tracking", "Fixed tilt, double the land"),
  acres = c(2.8, 4.2, 5.6))
LAND$ha_mwp <- LAND$acres * ACRE_HA
BASE <- 1

N_SITES  <- 5                     # equal squares at the best separate sites
SITE_SEP <- 200                   # km: minimum distance between two sites

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
gsa_dir  <- saudi_path("gsa")
f_zip    <- file.path(gsa_dir, "gsa_saudi_LTAym_AvgDailyTotals_GEOTIFF.zip")
f_pvout  <- file.path(gsa_dir, "Saudi-Arabia_GISdata_LTAy_AvgDailyTotals_GlobalSolarAtlas-v2_GEOTIFF", "PVOUT.tif")
f_ember  <- raw_path("global", "ember_yearly_full_release_long_format.csv")
f_dem    <- saudi_path("extra", sprintf("ksa_dem_aws_z%d.tif", DEM_Z))
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
f_grid   <- file.path(proc_dir, sprintf("suitability_1km_pop%g.tif", POP_MIN))

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# ==============================================================================
# Global Solar Atlas, country GIS data for Saudi Arabia (World Bank / Solargis, CC BY 4.0). The zip
# holds GHI, DNI, DIF, GTI, OPTA, TEMP and PVOUT; only PVOUT (kWh/kWp per day, long-term average
# 1999-2018) is used. The server answers GET, not HEAD.
ensure_file(f_zip, "https://api.globalsolaratlas.info/download/Saudi%20Arabia/Saudi-Arabia_GISdata_LTAym_AvgDailyTotals_GlobalSolarAtlas-v2_GEOTIFF.zip",
            DAY, "Global Solar Atlas v2 country GIS data, Saudi Arabia (Solargis for the World Bank, CC BY 4.0)")
if (!file.exists(f_pvout)) utils::unzip(f_zip, exdir = gsa_dir)

# Ember Yearly Electricity Data (CC BY 4.0): national electricity demand
ensure_file(f_ember, "https://files.ember-energy.org/public-downloads/yearly_full_release_long_format.csv",
            DAY, "Ember Yearly Electricity Data, full release, long format (CC BY 4.0)")

# Terrain for the slope mask: AWS Terrain Tiles via elevatr
if (!file.exists(f_dem)) {
  loc <- data.frame(x = c(34.2, 56.0), y = c(15.8, 32.8))
  r <- elevatr::get_elev_raster(loc, prj = "EPSG:4326", z = DEM_Z, src = "aws", verbose = FALSE)
  writeRaster(rast(r), f_dem, overwrite = TRUE)
  log_data(f_dem, sprintf("AWS Terrain Tiles (Mapzen) via elevatr, zoom %d", DEM_Z), DAY, "slope mask for solar siting")
}

# ==============================================================================
# 05. CLEAN DATA
# ==============================================================================
ksa <- st_read(saudi_path("boundaries", "ksa_gadm_level0.geojson"), quiet = TRUE) |>
  st_make_valid() |> st_transform(CRS_LAEA) |> st_union() |> st_sf()
ksa_km2 <- as.numeric(st_area(ksa)) / 1e6

ember <- read.csv(f_ember, check.names = FALSE)
demand_twh <- ember$Value[ember$`ISO 3 code` == "SAU" & ember$Year == DEMAND_YEAR & ember$Category == "Electricity demand" &
                          ember$Variable == "Demand" & ember$Unit == "TWh"]
solar_twh  <- ember$Value[ember$`ISO 3 code` == "SAU" & ember$Year == DEMAND_YEAR & ember$Category == "Electricity generation" &
                          ember$Variable == "Solar" & ember$Unit == "TWh"]
stopifnot(length(demand_twh) == 1, length(solar_twh) == 1)
DEMAND_GWH <- demand_twh * 1000
message(sprintf("Ember %d: demand %.2f TWh; solar generation %.2f TWh (%.1f%% of demand)", DEMAND_YEAR, demand_twh, solar_twh, solar_twh / demand_twh * 100))

# ==============================================================================
# 06. SPATIAL PROCESSING: suitability on a common 1 km equal-area grid
# ==============================================================================
bb <- st_bbox(ksa)
grid <- rast(xmin = floor(bb["xmin"] / CELL) * CELL, xmax = ceiling(bb["xmax"] / CELL) * CELL,
             ymin = floor(bb["ymin"] / CELL) * CELL, ymax = ceiling(bb["ymax"] / CELL) * CELL,
             resolution = CELL, crs = CRS_LAEA)

if (!file.exists(f_grid)) {
  inside <- rasterize(vect(ksa), grid, field = 1, background = NA)

  # PV yield, kWh per kWp per day -> the 1 km grid
  pv <- project(rast(f_pvout), grid, method = "bilinear")
  pv <- mask(pv, inside)

  # Flat share: fraction of ~300 m pixels under SLOPE_MAX degrees inside each 1 km cell
  dem   <- rast(f_dem)
  slope <- terrain(dem, v = "slope", unit = "degrees")
  flat  <- project(slope < SLOPE_MAX, grid, method = "average")

  # Settled cells: WorldPop 2025 100 m people summed over ~1.1 km blocks; blocks above POP_MIN, then a
  # ring of POP_BUFFER_CELLS cells around them (WorldPop spreads a few people over almost all desert,
  # so "any person" would exclude most of the interior)
  pop   <- read_ksa_population()
  popsm <- aggregate(pop, fact = 12, fun = "sum", na.rm = TRUE)
  popg  <- project(popsm > POP_MIN, grid, method = "max")
  popg  <- ifel(is.na(popg), 0, popg)
  w <- matrix(1, 2 * POP_BUFFER_CELLS + 1, 2 * POP_BUFFER_CELLS + 1)
  near_pop <- focal(popg, w = w, fun = "max", na.rm = TRUE, expand = FALSE)

  out <- c(pv, flat, near_pop)
  names(out) <- c("pvout", "flat", "near_pop")
  writeRaster(out, f_grid, overwrite = TRUE)
}
s <- rast(f_grid)
pv_r <- s[["pvout"]]; flat_r <- s[["flat"]]; pop_r <- s[["near_pop"]]

eligible <- !is.na(pv_r) & flat_r >= FLAT_FRAC & pop_r == 0
eligible[is.na(eligible)] <- FALSE
n_inside   <- sum(!is.na(values(pv_r)))
n_eligible <- sum(values(eligible))
elig_km2   <- n_eligible * CELL^2 / 1e6
inside_km2 <- n_inside * CELL^2 / 1e6
message(sprintf("Kingdom %.0f km2 (polygon) / %.0f km2 (grid); eligible flat unbuilt land %.0f km2 = %.1f%% of grid land",
                ksa_km2, inside_km2, elig_km2, elig_km2 / inside_km2 * 100))

# ==============================================================================
# 07. ANALYSIS
# Energy a fully covered cell would yield (GWh per year) = flat share x MWp per km2 x PVOUT x 365 / 1000.
# Squares are equal and aligned with the grid; panels count only on eligible cells inside a square.
# ==============================================================================
PV <- as.matrix(pv_r, wide = TRUE)                 # rows = north to south
EL <- as.matrix(eligible, wide = TRUE) * 1
FL <- as.matrix(flat_r, wide = TRUE); FL[is.na(FL)] <- 0
PV0 <- PV; PV0[is.na(PV0)] <- 0

mwp_km2 <- function(ha_mwp) 100 / ha_mwp           # MWp per km2 of covered land
cell_gwh <- function(ha_mwp) EL * 1 * mwp_km2(ha_mwp) * (PV0 * 365) / 1000   # GWh/yr per eligible cell (cell = 1 km2)

# Anchored box sums through an integral image
box_sum <- function(m, s) {
  nr <- nrow(m); nc <- ncol(m)
  I <- rbind(0, cbind(0, t(apply(apply(m, 2, cumsum), 1, cumsum))))
  I[(s + 1):(nr + 1), (s + 1):(nc + 1)] - I[1:(nr - s + 1), (s + 1):(nc + 1)] -
    I[(s + 1):(nr + 1), 1:(nc - s + 1)] + I[1:(nr - s + 1), 1:(nc - s + 1)]
}

# Greedy choice of n separate windows of side s cells, best first; windows must be at least 90% eligible
pick_sites <- function(E, ELm, s, n, sep_km) {
  W   <- box_sum(E, s)
  CNT <- box_sum(ELm, s)
  W[CNT < 0.9 * s * s] <- -Inf
  res <- list()
  for (k in seq_len(n)) {
    ix <- which.max(W)
    if (!is.finite(W[ix])) break
    i <- (ix - 1) %% nrow(W) + 1; j <- (ix - 1) %/% nrow(W) + 1
    res[[k]] <- c(i = i, j = j, gwh = W[i, j])
    ii <- row(W); jj <- col(W)
    W[(ii - i)^2 + (jj - j)^2 < (sep_km * 1000 / CELL)^2] <- -Inf
  }
  do.call(rbind, res)
}

E_base <- cell_gwh(LAND$ha_mwp[BASE])
side <- NA
for (s_try in 10:120) {
  st <- pick_sites(E_base, EL, s_try, N_SITES, SITE_SEP)
  if (nrow(st) == N_SITES && sum(st[, "gwh"]) >= DEMAND_GWH) { side <- s_try; sites <- st; break }
}
stopifnot(!is.na(side))
sq_km2 <- side^2
tot_sq_km2 <- N_SITES * sq_km2
supply_gwh <- sum(sites[, "gwh"])
message(sprintf("Base case: %d squares of %d x %d km (%.0f km2 each, %.0f km2 together) supply %.1f TWh = %.0f%% of demand",
                N_SITES, side, side, sq_km2, tot_sq_km2, supply_gwh / 1000, supply_gwh / DEMAND_GWH * 100))

# Equivalent single square
one_side <- NA
for (s_try in 10:200) {
  st1 <- pick_sites(E_base, EL, s_try, 1, SITE_SEP)
  if (nrow(st1) == 1 && st1[1, "gwh"] >= DEMAND_GWH) { one_side <- s_try; one_site <- st1; break }
}
message(sprintf("Single best square: %d km a side (%.0f km2)", one_side, one_side^2))

# Square outlines (grid is aligned to CELL; row 1 is the northernmost row)
ex <- ext(pv_r)
sq <- do.call(rbind, lapply(seq_len(nrow(sites)), function(k) {
  i <- sites[k, "i"]; j <- sites[k, "j"]
  x0 <- ex$xmin + (j - 1) * CELL; x1 <- x0 + side * CELL
  y1 <- ex$ymax - (i - 1) * CELL; y0 <- y1 - side * CELL
  cx <- (x0 + x1) / 2; cy <- (y0 + y1) / 2
  # Site yield: energy-weighted mean PVOUT of the eligible cells in the square
  rr <- i:(i + side - 1); cc <- j:(j + side - 1)
  w <- EL[rr, cc]; mpv <- sum(PV0[rr, cc] * w) / sum(w)
  data.frame(id = LETTERS[k], x0 = x0, x1 = x1, y0 = y0, y1 = y1, cx = cx, cy = cy,
             gwh = sites[k, "gwh"], pvout = mpv, gwp = sum(w) * mwp_km2(LAND$ha_mwp[BASE]) / 1000)
}))
sq_lonlat <- st_as_sf(sq, coords = c("cx", "cy"), crs = CRS_LAEA, remove = FALSE) |> st_transform(4326)
sq$lon <- st_coordinates(sq_lonlat)[, 1]; sq$lat <- st_coordinates(sq_lonlat)[, 2]
print(sq[, c("id", "lon", "lat", "pvout", "gwh", "gwp")])

# Yield context: how much does PVOUT vary across the eligible land, and across the chosen sites?
pv_el <- values(pv_r)[values(eligible)[, 1] == 1, 1]
pv_all <- values(pv_r)[, 1]; pv_all <- pv_all[!is.na(pv_all)]
q_el <- quantile(pv_el, c(0.05, 0.5, 0.95))
site_pv <- weighted.mean(sq$pvout, sq$gwh)
# Area that would be needed at the median eligible yield instead of the best sites' yield
area_at <- function(pvv, ha) DEMAND_GWH * 1e6 / (pvv * 365) * ha / 1000 / 100    # km2: kWh / (kWh/kWp) = kWp; x ha/MWp / 1000 / 100 -> km2
a_best <- area_at(site_pv, LAND$ha_mwp[BASE]); a_med <- area_at(q_el[2], LAND$ha_mwp[BASE])
message(sprintf("PVOUT (kWh/kWp/day): all land median %.2f; eligible 5/50/95%% = %.2f/%.2f/%.2f; chosen sites %.2f", median(pv_all), q_el[1], q_el[2], q_el[3], site_pv))
message(sprintf("Footprint at best-site yield %.0f km2, at median eligible yield %.0f km2 (+%.1f%%)", a_best, a_med, (a_med / a_best - 1) * 100))
cap_gwp <- DEMAND_GWH * 1e6 / (site_pv * 365) / 1e6          # GWp
message(sprintf("Capacity needed %.0f GWp", cap_gwp))

# Sensitivity of the footprint to the land-per-MW assumption (at the chosen sites' yield)
sens <- LAND
sens$km2  <- area_at(site_pv, sens$ha_mwp)
sens$pct  <- sens$km2 / inside_km2 * 100
sens$side <- sqrt(sens$km2)
print(sens)

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
INK <- "#2a2a2e"; PAPER <- "#f6f3ec"; SEA <- "#d9e3e4"; NEIGH <- "#ebe6da"; TEAL <- "#0b7a75"
MUTED <- "#cfc9bb"
GOLD <- c("#f6ecd0", "#efd48f", "#e5ae3f", "#cf7f19", "#9a3f0c")

lim <- as.numeric(quantile(pv_all, c(0.01, 0.99)))
df <- as.data.frame(c(pv_r, eligible), xy = TRUE, na.rm = TRUE)
names(df)[3:4] <- c("pvout", "eligible")
df_el <- df[df$eligible == 1, ]; df_no <- df[df$eligible == 0, ]

# Context: neighbouring land and the Red Sea / Gulf as the background; Natural Earth 10m countries
ne_dir <- raw_path("europe_africa", "natural_earth")
ne_cty <- file.path(ne_dir, "ne_10m_admin_0_countries.zip")
neigh <- st_read(paste0("/vsizip/", ne_cty), quiet = TRUE) |> st_make_valid()
VIEW <- lonlat_box(33.0, 57.5, 15.0, 33.8)
view <- st_transform(VIEW, CRS_LAEA); vb <- st_bbox(view)
neigh <- st_transform(st_crop(neigh, st_bbox(c(xmin = 30, xmax = 60, ymin = 12, ymax = 38), crs = 4326)), CRS_LAEA)

# Cities: Natural Earth populated places inside Saudi Arabia, the larger ones
pp <- st_read(paste0("/vsizip/", file.path(ne_dir, "ne_10m_populated_places.zip")), quiet = TRUE) |>
  filter(ADM0_A3 == "SAU", NAME %in% c("Riyadh", "Jeddah", "Dammam", "Medina", "Mecca", "Tabuk", "Abha", "Buraydah", "Hail", "Najran", "Jizan", "Al Jubayl")) |>
  st_transform(CRS_LAEA)
pp <- cbind(pp, st_coordinates(pp)); pp$label <- ifelse(pp$NAME == "Medina", "Madinah", ifelse(pp$NAME == "Mecca", "Makkah", pp$NAME))

# Squares drawn at true size plus a ring that marks the site (rings are NOT to scale)
RING_KM <- 70
ring <- do.call(rbind, lapply(seq_len(nrow(sq)), function(k) {
  a <- seq(0, 2 * pi, length.out = 90)
  data.frame(id = sq$id[k], x = sq$cx[k] + RING_KM * 1000 * cos(a), y = sq$cy[k] + RING_KM * 1000 * sin(a))
}))
# Label anchors: nudge each site label away from the sea / other labels (manual, per site)
sq$lab <- sprintf("%s  %.2f", sq$id, sq$pvout)

# ==============================================================================
# 09. MAP
# ==============================================================================
p_map <- ggplot() +
  geom_rect(aes(xmin = vb["xmin"], xmax = vb["xmax"], ymin = vb["ymin"], ymax = vb["ymax"]), fill = SEA) +
  geom_sf(data = neigh, fill = NEIGH, colour = "white", linewidth = 0.25) +
  geom_raster(data = df_no, aes(x, y), fill = MUTED) +
  geom_raster(data = df_el, aes(x, y, fill = pvout)) +
  scale_fill_gradientn(colours = GOLD, limits = lim, oob = scales::squish, guide = "none") +
  geom_sf(data = ksa, fill = NA, colour = alpha(INK, 0.75), linewidth = 0.3) +
  geom_point(data = pp, aes(X, Y), size = 0.9, colour = INK) +
  geom_text_repel(data = pp, aes(X, Y, label = label), size = 2.5, family = FONT, colour = INK, fontface = "italic",
                  min.segment.length = Inf, box.padding = 0.25, seed = 8, bg.colour = alpha(PAPER, 0.7), bg.r = 0.12) +
  geom_path(data = ring, aes(x, y, group = id), colour = TEAL, linewidth = 0.45) +
  geom_rect(data = sq, aes(xmin = x0, xmax = x1, ymin = y0, ymax = y1), fill = TEAL, colour = "white", linewidth = 0.5) +
  geom_label_repel(data = sq, aes(cx, cy, label = id), size = 3.2, family = FONT, fontface = "bold", colour = "white", fill = TEAL,
                   label.size = 0, label.padding = unit(0.16, "lines"), box.padding = 1.1, point.padding = 0.2,
                   min.segment.length = 0, segment.colour = TEAL, segment.size = 0.35, seed = 8) +
  annotate("text", x = vb["xmin"] + 40000, y = vb["ymax"] - 45000, label = "SCENARIO, NOT A PLAN", hjust = 0, vjust = 1,
           size = 3.1, family = FONT, fontface = "bold", colour = TEAL) +
  annotate("text", x = vb["xmax"] - 30000, y = vb["ymin"] + 35000, label = "Teal squares true to scale;\nsite rings (70 km radius) are not",
           hjust = 1, vjust = 0, size = 2.3, family = FONT, colour = alpha(INK, 0.75), lineheight = 1.05) +
  coord_sf(xlim = c(vb["xmin"], vb["xmax"]), ylim = c(vb["ymin"], vb["ymax"]), expand = FALSE, crs = CRS_LAEA) +
  theme_map(bg = PAPER, fg = INK, base = 10) +
  theme(plot.margin = margin(0, 0, 0, 0))

# Panel 1: key
bar <- data.frame(v = seq(lim[1], lim[2], length.out = 100))
p_key <- ggplot() +
  geom_raster(data = bar, aes(v, 0.5, fill = v)) +
  scale_fill_gradientn(colours = GOLD, limits = lim, guide = "none") +
  annotate("text", x = lim[1], y = 1.05, label = sprintf("%.1f", lim[1]), hjust = 0, vjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("text", x = lim[2], y = 1.05, label = sprintf("%.1f", lim[2]), hjust = 1, vjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("text", x = mean(lim), y = 1.05, label = "kWh per kWp per day", hjust = 0.5, vjust = 0, size = 2.9, family = FONT, colour = INK) +
  annotate("tile", x = lim[1] + 0.07 * diff(lim), y = -0.55, width = 0.12 * diff(lim), height = 0.5, fill = MUTED) +
  annotate("text", x = lim[1] + 0.16 * diff(lim), y = -0.55, label = "Steep (over 5°) or\nsettled: not counted", hjust = 0, size = 2.6, family = FONT, colour = INK, lineheight = 1) +
  annotate("tile", x = lim[1] + 0.07 * diff(lim), y = -1.5, width = 0.12 * diff(lim), height = 0.5, fill = TEAL) +
  annotate("text", x = lim[1] + 0.16 * diff(lim), y = -1.5, label = "Modelled PV site (scenario)", hjust = 0, size = 2.6, family = FONT, colour = INK) +
  scale_x_continuous(limits = c(lim[1], lim[2]), expand = expansion(mult = c(0, 0))) +
  scale_y_continuous(limits = c(-2.1, 1.9), expand = c(0, 0)) +
  labs(title = "Solar yield, PVOUT (1999–2018)") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 2))

# Panel 2: land budget on a linear scale (the square is the point: it barely registers)
pct_elig <- elig_km2 / inside_km2 * 100; pct_sq <- tot_sq_km2 / inside_km2 * 100
bud <- data.frame(y = c(2, 1, 0), v = c(inside_km2, elig_km2, tot_sq_km2) / 1e6,
                  fill = c("#cdc7ba", "#e5ae3f", TEAL),
                  lab = c(sprintf("%.2f million km²", inside_km2 / 1e6),
                          sprintf("%.2f million km² (%.0f%%)", elig_km2 / 1e6, pct_elig),
                          sprintf("five squares: %s km² = %.2f%%", format(round(tot_sq_km2, -1), big.mark = ","), pct_sq)))
xmax_b <- max(bud$v)
p_bud <- ggplot(bud) +
  geom_rect(aes(xmin = 0, xmax = v, ymin = y - 0.27, ymax = y + 0.27, fill = fill)) +
  scale_fill_identity() +
  geom_text(aes(x = c(xmax_b * 0.02, xmax_b * 0.02, xmax_b * 0.04), y = y, label = lab), hjust = 0, vjust = 0.5, size = 2.7, family = FONT,
            colour = c(INK, INK, TEAL), fontface = c("plain", "plain", "bold")) +
  scale_y_continuous(breaks = c(0, 1, 2), labels = c("Solar\nfootprint", "Flat, unsettled\nland counted", "Kingdom\n(GADM)"), limits = c(-0.4, 2.5), expand = c(0, 0)) +
  scale_x_continuous(limits = c(0, xmax_b * 1.02), expand = c(0, 0)) +
  labs(title = "Land budget (to scale)") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(axis.text.y = element_text(size = 7.2, colour = INK, hjust = 1, lineheight = 0.9, margin = margin(r = 4)),
        plot.title = element_text(size = 8.6, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 6, 2, 2))

# Panel 3: how the answer depends on the packing assumption
short <- c("Fixed tilt (base)", "Single-axis tracking", "Fixed tilt, 2× land")
tb <- data.frame(case = c("Case", short), a = c("acres/MWdc", sprintf("%.1f", sens$acres)),
                 b = c("km²", format(round(sens$km2, -1), big.mark = ",")), c = c("% KSA", sprintf("%.2f%%", sens$pct)),
                 d = c("Square", sprintf("%.0f × %.0f km", sens$side, sens$side)), y = 4:1)
face <- ifelse(tb$y == 4, "bold", "plain")
p_tab <- ggplot(tb) +
  geom_text(aes(0, y, label = case), hjust = 0, size = 2.5, family = FONT, colour = INK, fontface = face) +
  geom_text(aes(3.55, y, label = a), hjust = 1, size = 2.5, family = FONT, colour = INK, fontface = face) +
  geom_text(aes(4.5, y, label = b), hjust = 1, size = 2.5, family = FONT, colour = INK, fontface = face) +
  geom_text(aes(5.55, y, label = c), hjust = 1, size = 2.5, family = FONT, colour = INK, fontface = face) +
  geom_text(aes(7.1, y, label = d), hjust = 1, size = 2.5, family = FONT, colour = INK, fontface = face) +
  geom_hline(yintercept = 3.5, colour = alpha(INK, 0.4), linewidth = 0.25) +
  scale_x_continuous(limits = c(0, 7.2), expand = c(0, 0)) + scale_y_continuous(limits = c(0.4, 4.6), expand = c(0, 0)) +
  labs(title = "Sensitivity to land per MW") +
  theme_void(base_family = FONT, base_size = 9) +
  theme(plot.title = element_text(size = 7.6, colour = INK, margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 2, 2, 8))

spread_pct <- (a_med / a_best - 1) * 100
subtitle <- sprintf(paste0("A thought experiment. Saudi Arabia used %.0f TWh of electricity in %d (Ember). Covering the best flat, unbuilt ground with solar PV, ",
                           "the same energy needs about %.0f GWp of panels, some %s km²: five squares of %d × %d km, %.2f%% of the Kingdom ",
                           "(or one square of %d × %d km). Sunshine barely decides it: PVOUT is within %.1f–%.1f kWh/kWp/day on 90%% of the eligible land, ",
                           "so the median site needs only %.0f%% more land than the best."),
                    demand_twh, DEMAND_YEAR, cap_gwp, format(round(a_best, -2), big.mark = ","), side, side, pct_sq, one_side, one_side,
                    q_el[1], q_el[3], spread_pct)

bottom <- (p_key | p_bud | p_tab) + plot_layout(widths = c(0.95, 1.2, 1.45))
combined <- (p_map / bottom) + plot_layout(heights = c(6.1, 1.35)) +
  plot_annotation(
    title    = "Five Squares for the Kingdom",
    subtitle = paste(strwrap(subtitle, 100), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME,
                      "\nData: Global Solar Atlas v2 PVOUT (World Bank / Solargis, CC BY 4.0); Ember Yearly Electricity Data (CC BY 4.0); AWS Terrain Tiles; WorldPop 2025; GADM 4.1; Natural Earth.",
                      "\nAssumptions: slope under 5°; not settled (WorldPop above 10 people per 1.1 km² block, plus a 1 km ring); land per MWdc = US 2019 median, Bolinger & Bolinger (2022).",
                      "\nIgnores storage, night-time supply, grid, protected areas, land tenure and cost. Harrat lava fields (north-west) are rougher than a 300 m slope mask shows.",
                      "\nMap and analysis: ", AUTHOR, "   |   Projection: Lambert azimuthal equal-area centred on 45°E, 24°N"),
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
save_map(combined, DAY, "utopia", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta((p_map / p_key) + plot_layout(heights = c(6.1, 0.9)), DAY, THEME, bg = PAPER, fg = PAL$ink, work = 7.6)

write_metadata(
  day = DAY, theme = THEME, title = "Five Squares for the Kingdom",
  area = "Saudi Arabia (national)",
  question = "How small a footprint of the highest-yield, flat, unbuilt Saudi land could supply the Kingdom's annual electricity demand if it were covered with solar PV?",
  main_data = "Global Solar Atlas v2 PVOUT, long-term average daily total, kWh/kWp (Solargis for the World Bank, CC BY 4.0; 1999-2018)",
  secondary = sprintf("Ember Yearly Electricity Data (Saudi demand %d = %.2f TWh); AWS Terrain Tiles z%d (slope); WorldPop 2025 100 m (population mask); GADM 4.1; Natural Earth 10m; land per MWdc from Bolinger & Bolinger 2022 (doi:10.1109/JPHOTOV.2021.3136805)", DEMAND_YEAR, demand_twh, DEM_Z),
  period = "PVOUT 1999-2018 average; demand 2024",
  crs = "Lambert azimuthal equal-area, centred 45E 24N (analysis and map)",
  resolution = "1 km analysis grid (PVOUT 30 arc-second; slope from ~300 m terrain)",
  packages = "terra, sf, dplyr, ggplot2, patchwork, ggrepel, elevatr, ragg",
  limitations = "A modelled energy-equivalence scenario, not a plan. Annual energy only: no storage, night-time supply, curtailment, transmission or grid stability. PVOUT is Solargis' modelled output for a fixed optimum-tilt array, 1 km grid. Eligible land = slope under 5 degrees (from ~300 m terrain tiles), not settled (WorldPop above 10 people per 1.1 km² block plus a 1 km ring); protected areas, military zones, land tenure, sand dunes, flood channels, mining and existing infrastructure are NOT excluded because no verified dataset was used. Land per MW is a US median (2019 projects) applied to Saudi desert. Harrat lava fields in the north-west, where the best sites fall, are rough ground that a 300 m slope mask cannot see. The settled threshold is the author's choice (see sensitivity in the notes). Squares are placed greedily (best site first, at least 200 km apart, at least 90% eligible ground)."
)
