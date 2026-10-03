# ==============================================================================
# Day 21: OpenStreetMap
# A compass of street orientation for 12 city centres: length-weighted bearing histograms and orientation entropy.
# Scientific question: how strongly is each city centre's street network aligned to a few bearings,
# measured as the Shannon entropy of its street bearings?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_21_openstreetmap.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("httr", "jsonlite")

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 21
THEME <- "OpenStreetMap"

RADIUS_M <- 3000                  # each city is the street network within 3 km of a chosen centre point
BIN_DEG  <- 10                    # bearing bins, centred on 0, 10, 20 ... degrees
NBIN     <- 360 / BIN_DEG
CITIES <- data.frame(
  city = c("Manhattan", "Chicago", "Toronto", "Hamilton", "Riyadh", "Jeddah", "Cairo", "Rome", "Barcelona", "Brasilia", "Tokyo", "Venice"),
  country = c("USA", "USA", "Canada", "Canada", "Saudi Arabia", "Saudi Arabia", "Egypt", "Italy", "Spain", "Brazil", "Japan", "Italy"),
  lon = c(-73.9857, -87.6298, -79.3832, -79.8711, 46.6900, 39.1850, 31.2357, 12.4964, 2.1734, -47.8825, 139.7671, 12.3326),
  lat = c(40.7484, 41.8781, 43.6532, 43.2557, 24.6900, 21.5000, 30.0444, 41.9028, 41.3851, -15.7942, 35.6812, 45.4371),
  note = c("Midtown", "the Loop", "downtown", "downtown", "Olaya and Malaz", "Al-Balad and north", "downtown", "historic centre", "Eixample", "Plano Piloto", "Marunouchi", "historic centre"),
  stringsAsFactors = FALSE)
# Streets people use: the drivable network plus pedestrian streets and footways that are not sidewalks or crossings
HW_DRIVE <- "motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|motorway_link|trunk_link|primary_link|secondary_link|tertiary_link"
HW_WALK  <- "pedestrian|footway"

# ==============================================================================
# 03. DATA DIRECTORIES
# ==============================================================================
osm_dir <- raw_path("global", "osm_streets"); dir.create(osm_dir, recursive = TRUE, showWarnings = FALSE)
proc_dir <- proc_path(DAY); dir.create(proc_dir, recursive = TRUE, showWarnings = FALSE)
f_city <- function(c) file.path(osm_dir, sprintf("osm_streets_%s_r%d.json", tolower(gsub("[^A-Za-z]", "", c)), RADIUS_M))

# ==============================================================================
# 04. DOWNLOAD / IMPORT DATA
# OpenStreetMap ways through an Overpass mirror (maps.mail.ru; the main servers refuse this machine). Each city is
# fetched as four tiles of its bounding box, because the mirror's gateway times out near 50 s.
# ==============================================================================
OVERPASS <- "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
fetch_city <- function(i) {
  f <- f_city(CITIES$city[i]); if (file.exists(f) && file.size(f) > 500) return(invisible(f))
  lat0 <- CITIES$lat[i]; lon0 <- CITIES$lon[i]; dlat <- (RADIUS_M + 100) / 110540; dlon <- (RADIUS_M + 100) / (111320 * cos(lat0 * pi / 180))
  xs <- seq(lon0 - dlon, lon0 + dlon, length.out = 3); ys <- seq(lat0 - dlat, lat0 + dlat, length.out = 3); els <- list()
  for (a in 1:2) for (b in 1:2) {
    bb <- sprintf("(%f,%f,%f,%f)", ys[b], xs[a], ys[b + 1], xs[a + 1])
    q <- sprintf('[out:json][timeout:55];(way["highway"~"^(%s)$"]%s;way["highway"~"^(%s)$"]["footway"!~"^(sidewalk|crossing|access_aisle)$"]["indoor"!="yes"]%s;);out geom;', HW_DRIVE, bb, HW_WALK, bb)
    ok <- FALSE
    for (k in 1:10) {                                   # the mirror rate-limits: right after a success it answers 504 at once, so wait and retry
      r <- tryCatch(httr::POST(OVERPASS, body = list(data = q), encode = "form", httr::timeout(150), httr::user_agent("Mozilla/5.0")), error = function(e) NULL)
      if (!is.null(r) && httr::status_code(r) == 200) { els <- c(els, jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8"), simplifyVector = FALSE)$elements); ok <- TRUE; Sys.sleep(12); break }
      Sys.sleep(25)
    }
    if (!ok) stop("Overpass failed for ", CITIES$city[i], " tile ", a, b)
  }
  ids <- vapply(els, function(e) as.character(e$id), ""); els <- els[!duplicated(ids)]
  writeLines(jsonlite::toJSON(list(elements = els), auto_unbox = TRUE, null = "null"), f)
  log_data(f, sprintf("Overpass API (maps.mail.ru mirror, 4 tiles), OpenStreetMap contributors (ODbL): street ways within %d m of %s (%s)", RADIUS_M, CITIES$city[i], CITIES$note[i]), DAY, sprintf("%d ways", length(els)))
}
for (i in seq_len(nrow(CITIES))) { message("Fetching ", CITIES$city[i]); fetch_city(i) }

# ==============================================================================
# 05. CLEAN DATA
# Every way becomes its consecutive node-to-node segments (local metres from the city centre, true-north bearings).
# A segment belongs to the city if its midpoint is within RADIUS_M of the centre.
# ==============================================================================
segs_city <- function(i) {
  lat0 <- CITIES$lat[i]; lon0 <- CITIES$lon[i]; kx <- 111320 * cos(lat0 * pi / 180); ky <- 110540
  els <- jsonlite::fromJSON(f_city(CITIES$city[i]), simplifyVector = FALSE)$elements
  out <- lapply(els, function(e) {
    g <- e$geometry; if (length(g) < 2) return(NULL)
    lon <- vapply(g, function(p) p$lon, 0); lat <- vapply(g, function(p) p$lat, 0)
    x <- (lon - lon0) * kx; y <- (lat - lat0) * ky; n <- length(x)
    data.frame(way = e$id, hw = e$tags$highway, x0 = x[-n], y0 = y[-n], x1 = x[-1], y1 = y[-1])
  })
  d <- do.call(rbind, out)
  d$len <- sqrt((d$x1 - d$x0)^2 + (d$y1 - d$y0)^2); d <- d[d$len > 0.5, ]
  d$mx <- (d$x0 + d$x1) / 2; d$my <- (d$y0 + d$y1) / 2; d <- d[sqrt(d$mx^2 + d$my^2) <= RADIUS_M, ]
  d$bearing <- (atan2(d$x1 - d$x0, d$y1 - d$y0) * 180 / pi) %% 360
  d$drive <- grepl(paste0("^(", HW_DRIVE, ")$"), d$hw)
  d$city <- CITIES$city[i]; d
}
segs <- do.call(rbind, lapply(seq_len(nrow(CITIES)), segs_city))
message(sprintf("%d street segments in total; per city: %s", nrow(segs), paste(sprintf("%s %d", CITIES$city, as.integer(table(segs$city)[CITIES$city])), collapse = ", ")))

# ==============================================================================
# 06-07. ANALYSIS
# Bidirectional length-weighted histogram: a segment of length L at bearing b adds L/2 to the bin of b and L/2 to the bin of b+180.
# Bins are centred on 0, 10, 20 ... so a perfect north-south grid does not straddle a bin edge.
# Entropy H = -sum p ln p; orientation order phi = 1 - ((H - H_grid) / (H_max - H_grid))^2, with H_grid = ln 4, H_max = ln 36.
# ==============================================================================
bin_of <- function(b) floor(((b + BIN_DEG / 2) %% 360) / BIN_DEG) + 1
hist_bidir <- function(d) {
  w <- numeric(NBIN)
  a <- tapply(d$len / 2, bin_of(d$bearing), sum); w[as.integer(names(a))] <- w[as.integer(names(a))] + a
  b <- tapply(d$len / 2, bin_of((d$bearing + 180) %% 360), sum); w[as.integer(names(b))] <- w[as.integer(names(b))] + b
  w / sum(w)
}
H_of <- function(p) -sum(p[p > 0] * log(p[p > 0]))
H_GRID <- log(4); H_MAX <- log(NBIN)
phi_of <- function(H) 1 - ((H - H_GRID) / (H_MAX - H_GRID))^2
stats_city <- function(d) { p <- hist_bidir(d); H <- H_of(p); c(H = H, phi = phi_of(H), len_km = sum(d$len) / 1000, pmax = max(p), top4 = sum(sort(p, decreasing = TRUE)[1:4])) }
res <- do.call(rbind, lapply(CITIES$city, function(cn) { d <- segs[segs$city == cn, ]; s <- stats_city(d)
  s2 <- stats_city(d[d$drive, ]); r2 <- stats_city(d[sqrt(d$mx^2 + d$my^2) <= 2000, ])
  data.frame(city = cn, t(s), H_drive = s2["H"], H_r2km = r2["H"], drive_share = sum(d$len[d$drive]) / sum(d$len)) }))
res$dens_km_km2 <- res$len_km / (pi * (RADIUS_M / 1000)^2)
res <- res[order(res$H), ]; res$rank <- seq_len(nrow(res))
print(res, digits = 3)
message(sprintf("Rank correlation (Spearman) of entropy: all streets vs drivable only %.2f; 3 km vs 2 km radius %.2f", cor(res$H, res$H_drive, method = "spearman"), cor(res$H, res$H_r2km, method = "spearman")))

# ==============================================================================
# 08. CARTOGRAPHIC DATA PREPARATION
# One ggplot draws every panel in a shared coordinate system: panel (col, row) is centred at (col, -1.24 * row).
# Inside a panel, the street map (scaled to fit a disc of radius R_IN) sits in the middle, and 36 wedges around it give the
# share of street length in each 10-degree bearing bin, with a common radial scale for all cities. North is up.
# ==============================================================================
PAPER <- "#f6f3ec"; INK <- "#1b2430"
ord <- res$city
NC <- 4; ROWSP <- 1.24
pos <- data.frame(city = ord, cx = ((seq_along(ord) - 1) %% NC) * 1.0, cy = -((seq_along(ord) - 1) %/% NC) * ROWSP)
R_IN <- 0.30; R0 <- 0.335
P <- lapply(CITIES$city, function(cn) hist_bidir(segs[segs$city == cn, ])); names(P) <- CITIES$city
KSC <- 0.15 / max(sapply(P, max))                       # the longest bar anywhere reaches 0.15 above the baseline

wedge <- function(cx, cy, theta_deg, r0, r1, half = 4.4) {
  th <- seq(theta_deg - half, theta_deg + half, length.out = 7) * pi / 180
  data.frame(x = c(cx + r0 * sin(th), cx + r1 * sin(rev(th))), y = c(cy + r0 * cos(th), cy + r1 * cos(rev(th))))
}
wedges <- do.call(rbind, lapply(seq_len(nrow(pos)), function(i) {
  p <- P[[pos$city[i]]]
  do.call(rbind, lapply(seq_len(NBIN), function(b) { d <- wedge(pos$cx[i], pos$cy[i], (b - 1) * BIN_DEG, R0, R0 + KSC * p[b], half = BIN_DEG * 0.44); d$id <- paste(i, b); d$city <- pos$city[i]; d }))
}))
circ <- function(cx, cy, r, n = 120) { a <- seq(0, 2 * pi, length.out = n); data.frame(x = cx + r * sin(a), y = cy + r * cos(a)) }
rings <- do.call(rbind, lapply(seq_len(nrow(pos)), function(i) rbind(cbind(circ(pos$cx[i], pos$cy[i], R0), id = paste0("b", i), kind = "base"), cbind(circ(pos$cx[i], pos$cy[i], R0 + KSC / NBIN), id = paste0("u", i), kind = "uniform"))))
sg <- merge(segs[, c("city", "x0", "y0", "x1", "y1")], pos, by = "city")
sc <- R_IN / RADIUS_M
sg$X0 <- sg$cx + sg$x0 * sc; sg$Y0 <- sg$cy + sg$y0 * sc; sg$X1 <- sg$cx + sg$x1 * sc; sg$Y1 <- sg$cy + sg$y1 * sc
inside <- function(x, y, cx, cy) sqrt((x - cx)^2 + (y - cy)^2) <= R_IN * 1.02
sg <- sg[inside(sg$X0, sg$Y0, sg$cx, sg$cy) | inside(sg$X1, sg$Y1, sg$cx, sg$cy), ]

lab <- merge(pos, res, by = "city"); lab <- merge(lab, CITIES[, c("city", "country", "note")], by = "city"); lab <- lab[order(lab$rank), ]
lab$l1 <- lab$city; lab$l2 <- sprintf("H %.2f   order %.2f", lab$H, lab$phi); lab$l3 <- lab$note

# ==============================================================================
# 09. MAP
# ==============================================================================
p_grid <- ggplot() +
  geom_path(data = rings[rings$kind == "base", ], aes(x, y, group = id), colour = alpha(INK, 0.45), linewidth = 0.2) +
  geom_path(data = rings[rings$kind == "uniform", ], aes(x, y, group = id), colour = alpha(INK, 0.45), linewidth = 0.2, linetype = "22") +
  geom_polygon(data = wedges, aes(x, y, group = id), fill = INK, colour = NA, alpha = 0.92) +
  geom_segment(data = sg, aes(x = X0, y = Y0, xend = X1, yend = Y1), colour = INK, linewidth = 0.13, alpha = 0.75) +
  geom_text(data = lab, aes(cx, cy - 0.56, label = l1), size = 2.9, family = FONT, fontface = "bold", colour = INK) +
  geom_text(data = lab, aes(cx, cy - 0.64, label = l2), size = 2.0, family = FONT, colour = alpha(INK, 0.8)) +
  geom_text(data = lab, aes(cx, cy - 0.71, label = l3), size = 1.9, family = FONT, colour = alpha(INK, 0.6), fontface = "italic") +
  geom_text(data = lab, aes(cx - 0.47, cy + 0.47, label = rank), size = 2.4, family = FONT, fontface = "bold", colour = alpha(INK, 0.5)) +
  annotate("text", x = pos$cx[1], y = pos$cy[1] + R0 + 0.19, label = "N", size = 1.9, family = FONT, colour = alpha(INK, 0.6)) +
  coord_fixed(xlim = c(-0.52, NC - 0.48), ylim = c(-ROWSP * 2 - 0.77, 0.58), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 0))

# Ranking strip: entropy with all streets and with drivable streets only
rk <- res; rk$city <- factor(rk$city, levels = rk$city)
rk$H_drive[rk$drive_share < 0.2] <- NA                      # Venice: drivable streets are 3% of its network, too few for an entropy
p_rank <- ggplot(rk, aes(city)) +
  geom_hline(yintercept = c(H_GRID, H_MAX), colour = alpha(INK, 0.35), linewidth = 0.25, linetype = "22") +
  annotate("text", x = levels(rk$city)[1], y = H_GRID, label = "perfect grid (ln 4)", hjust = 0, vjust = -0.6, size = 2.0, family = FONT, colour = alpha(INK, 0.7)) +
  annotate("text", x = levels(rk$city)[1], y = H_MAX, label = "all bearings equal (ln 36)", hjust = 0, vjust = 1.6, size = 2.0, family = FONT, colour = alpha(INK, 0.7)) +
  geom_segment(aes(xend = city, y = H, yend = H_drive), colour = alpha(INK, 0.4), linewidth = 0.3) +
  geom_point(aes(y = H), size = 2.2, colour = INK) + geom_point(aes(y = H_drive), size = 2.0, shape = 21, fill = PAPER, colour = INK, stroke = 0.5) +
  geom_text(aes(y = H, label = sprintf("%.2f", H)), vjust = -1.1, size = 2.0, family = FONT, colour = INK) +
  scale_x_discrete(limits = levels(rk$city)) + scale_y_continuous(limits = c(1.0, 3.8), breaks = c(1.5, 2.5, 3.5)) +
  labs(title = "Orientation entropy by city (nats)", subtitle = "filled: all streets; open: drivable streets only (not shown for Venice); low means a few dominant bearings", x = NULL, y = NULL) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid = element_blank(), panel.grid.major.y = element_line(colour = alpha(INK, 0.08), linewidth = 0.25),
        axis.text.x = element_text(colour = INK, size = 6.2, angle = 0), axis.text.y = element_text(colour = INK, size = 6.3),
        plot.title = element_text(size = 7.8, colour = INK), plot.subtitle = element_text(size = 6.2, colour = alpha(INK, 0.7), margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(2, 8, 2, 2))

top_axis <- sapply(CITIES$city, function(cn) { p <- P[[cn]]; pf <- p[1:(NBIN / 2)] + p[(NBIN / 2 + 1):NBIN]; b <- which.max(pf); sprintf("%d deg (%.0f%%)", (b - 1) * BIN_DEG, pf[b] * 100) })
message("Strongest axis per city (bearing 0-180, share of street length): ", paste(names(top_axis), top_axis, sep = " = ", collapse = "; "))

lowest <- res[1, ]; second <- res[2, ]; third <- res[3, ]; highest <- res[nrow(res), ]
subtitle <- sprintf(paste0("Each compass counts the length of street running along each 10-degree bearing within 3 km of a city's centre; the entropy of that histogram says how many directions the network really uses. ",
                           "%s is the most ordered (H %.2f nats, %.0f%% of street length in four bearing bins), then %s (%.2f) and %s (%.2f). %s (%.2f) comes closest to the all-directions maximum of %.2f. ",
                           "Brasilia, a planned capital, sits near the disordered end (%.2f): a plan is not a grid. Rankings hold when pedestrian ways are dropped (rank correlation %.2f) and mostly when the radius shrinks to 2 km (%.2f)."),
                    lowest$city, lowest$H, lowest$top4 * 100, second$city, second$H, third$city, third$H, highest$city, highest$H, H_MAX, res$H[res$city == "Brasilia"],
                    cor(res$H, res$H_drive, method = "spearman"), cor(res$H, res$H_r2km, method = "spearman"))

combined <- (p_grid / p_rank) + plot_layout(heights = c(6.4, 1.45)) +
  plot_annotation(
    title    = "A Compass of Streets",
    subtitle = paste(strwrap(subtitle, 106), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: OpenStreetMap contributors (ODbL), street ways within ", RADIUS_M / 1000, " km of each centre point (", format(nrow(segs), big.mark = ","), " node-to-node segments): the drivable network plus pedestrian streets and footways that are not sidewalks or crossings. ",
                                           "Bar length is the share of street length in each 10-degree bearing bin (bidirectional, bins centred on 0, 10, 20...; the same scale in every panel); the dashed ring marks equal use of all bearings. ",
                                           "H = -sum p ln p; order = 1 - ((H - ln 4) / (ln 36 - ln 4))^2. True-north bearings from a local flat projection. Centres are my choice and the disc includes water and non-central districts, so these are city centres, not whole cities; ",
                                           "other centres or radii would change the numbers (2 km versus 3 km: rank correlation ", sprintf("%.2f", cor(res$H, res$H_r2km, method = "spearman")), "). OSM mapping completeness differs between cities, and Venice's drivable network is too small to compare."), 150), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR, "   |   Bearings: local equirectangular, true north"),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)

# ==============================================================================
# 10. EXPORT
# ==============================================================================
save_map(combined, DAY, "openstreetmap", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_grid, DAY, THEME, bg = PAPER, fg = PAL$ink)

write_metadata(
  day = DAY, theme = THEME, title = "A Compass of Streets",
  area = "12 city centres: Manhattan, Chicago, Toronto, Hamilton, Riyadh, Jeddah, Cairo, Rome, Barcelona, Brasilia, Tokyo, Venice",
  question = "How strongly is each city centre's street network aligned to a few bearings, measured as the Shannon entropy of its length-weighted street bearings?",
  main_data = "OpenStreetMap ways (drivable highways plus pedestrian and footway ways that are not sidewalks or crossings) within 3 km of a chosen centre point, through an Overpass mirror",
  secondary = "none",
  period = sprintf("OpenStreetMap snapshot of %s", format(Sys.Date())),
  crs = "None: local flat (equirectangular) coordinates around each centre, true-north bearings",
  resolution = "node-to-node segments; 10-degree bearing bins centred on 0, 10, 20 ...",
  packages = "dplyr, ggplot2, patchwork, httr, jsonlite, ragg",
  limitations = paste("Each city is a 3 km disc around a centre point I chose (not an administrative boundary), so the results describe those districts, include water and surrounding districts of different design, and would change with another centre or radius (2 km versus 3 km: Spearman 0.89 for the entropy ranking).",
                      "Bearings use consecutive way nodes, so curved streets contribute many short segments of changing bearing, unlike graph-edge methods that use one bearing per intersection-to-intersection edge; this raises entropy for curvy networks. The street definition includes pedestrian ways and footways that are not sidewalks or crossings, which matter in Venice (drivable streets are 3% of its network) but add noise elsewhere; dropping them leaves the ranking nearly unchanged (Spearman 0.97).",
                      "OSM completeness differs between cities, and mapped footways can differ in how finely they are traced. The orientation order index follows Boeing's definition with 36 bins, but bin placement and weighting here are my implementation. Bearings are true north from a local flat projection (an error of a fraction of a degree), not UTM grid north. Entropy summarises directions only: it ignores street density, hierarchy and connectivity."))
