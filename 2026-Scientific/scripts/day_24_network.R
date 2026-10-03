# ==============================================================================
# Day 24: Network
# The Amazon river network as a directed graph: Strahler order, accumulated headwater paths and discharge along the main stem.
# Scientific question: how is discharge concentrated in the Amazon's drainage hierarchy, and how many tributary
# paths converge on the main stem?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_24_network.R
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("data.table", "ragg", "ggrepel")
library(data.table)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 24
THEME <- "Network"
CRS_AEA <- "+proj=aea +lat_0=-12 +lon_0=-60 +lat_1=-5 +lat_2=-20 +datum=WGS84 +units=m +no_defs"   # South America Albers equal area, centred on the basin
NIGHT <- PAL$night; GLOW <- "#7ff5ee"; WHITE <- "#ffffff"

# ==============================================================================
# 03. DATA: HydroRIVERS v1.0 South America (Lehner and Grill 2013) and Natural Earth river names
# ==============================================================================
hr_dir <- raw_path("south_america", "hydrorivers"); dir.create(hr_dir, recursive = TRUE, showWarnings = FALSE)
ensure_curl <- function(dest, url, note) {
  if (!file.exists(dest)) {
    message("Downloading: ", url)
    st <- system2("curl", c("-L", "-f", "-s", "-S", "-o", shQuote(dest), shQuote(url)))
    if (st != 0 || !file.exists(dest)) stop("download failed: ", url)
    log_data(dest, url, DAY, note)
  }
  invisible(dest)
}
hr_zip <- file.path(hr_dir, "HydroRIVERS_v10_sa_shp.zip")
ensure_curl(hr_zip, "https://data.hydrosheds.org/file/hydrorivers/HydroRIVERS_v10_sa_shp.zip", "HydroRIVERS v1.0 South America (HydroSHEDS, Lehner and Grill 2013)")
hr_shp <- file.path(hr_dir, "HydroRIVERS_v10_sa_shp", "HydroRIVERS_v10_sa.shp")
if (!file.exists(hr_shp)) unzip(hr_zip, exdir = hr_dir)
ne_dir <- raw_path("global", "natural_earth"); dir.create(ne_dir, recursive = TRUE, showWarnings = FALSE)
ne_riv_zip <- file.path(ne_dir, "ne_10m_rivers_lake_centerlines.zip")
ensure_curl(ne_riv_zip, "https://naciscdn.org/naturalearth/10m/physical/ne_10m_rivers_lake_centerlines.zip", "Natural Earth 1:10m rivers and lake centerlines (public domain), used only for river names")
if (!file.exists(file.path(ne_dir, "ne_10m_rivers_lake_centerlines.shp"))) unzip(ne_riv_zip, exdir = ne_dir)

rv <- st_read(hr_shp, quiet = TRUE)
d <- as.data.table(st_drop_geometry(rv))
message("HydroRIVERS South America reaches: ", format(nrow(d), big.mark = ","))

# ==============================================================================
# 04. THE GRAPH: every reach points to the reach it flows into (NEXT_DOWN = 0 at a river mouth)
# ==============================================================================
n <- nrow(d)
nxt <- match(d$NEXT_DOWN, d$HYRIV_ID)                     # NA at mouths
hop <- ifelse(is.na(nxt), seq_len(n), nxt)
repeat { h2 <- hop[hop]; if (identical(h2, hop)) break; hop <- h2 }   # pointer jumping: each reach -> the mouth it drains to
mouths <- which(is.na(nxt))
outlet <- mouths[which.max(d$DIS_AV_CMS[mouths])]
message(sprintf("Largest mouth: reach %d, %.0f m3/s, %.2f M km2 upstream, Strahler %d", d$HYRIV_ID[outlet], d$DIS_AV_CMS[outlet], d$UPLAND_SKM[outlet] / 1e6, d$ORD_STRA[outlet]))
inb <- which(hop == outlet)                                # reaches that drain to the Amazon mouth
message("Reaches draining to the Amazon mouth: ", format(length(inb), big.mark = ","), " of ", format(n, big.mark = ","))
b <- d[inb]; bn <- nrow(b)
bnxt <- match(b$NEXT_DOWN, b$HYRIV_ID)

# upstream-before-downstream order: smaller upstream area first; ties by larger distance to the mouth
ord <- order(b$UPLAND_SKM, -b$DIST_DN_KM)
rank_of <- integer(bn); rank_of[ord] <- seq_len(bn)
stopifnot(all(rank_of[!is.na(bnxt)] < rank_of[bnxt[!is.na(bnxt)]]))
nin <- tabulate(bnxt[!is.na(bnxt)], bn)                    # number of reaches flowing into each reach

strahler <- integer(bn); maxo <- integer(bn); cnt <- integer(bn)
src <- numeric(bn); len_up <- numeric(bn); ntrib <- numeric(bn)
for (i in ord) {
  o <- if (maxo[i] == 0L) 1L else if (cnt[i] >= 2L) maxo[i] + 1L else maxo[i]
  strahler[i] <- o
  if (nin[i] == 0L) src[i] <- 1                            # a headwater reach is one source path
  len_up[i] <- len_up[i] + b$LENGTH_KM[i]
  j <- bnxt[i]
  if (!is.na(j)) {
    if (o > maxo[j]) { maxo[j] <- o; cnt[j] <- 1L } else if (o == maxo[j]) cnt[j] <- cnt[j] + 1L
    src[j] <- src[j] + src[i]; len_up[j] <- len_up[j] + len_up[i]; ntrib[j] <- ntrib[j] + ntrib[i] + 1
  }
}
b$strahler <- strahler; b$sources <- src; b$len_up <- len_up
agree <- mean(strahler == b$ORD_STRA)
message(sprintf("Recomputed Strahler order matches HydroRIVERS ORD_STRA on %.2f%% of reaches; mouth order %d", 100 * agree, strahler[which(is.na(bnxt))]))
mouth_i <- which(is.na(bnxt))
message(sprintf("Headwater source paths converging on the mouth: %s; network length upstream: %s km", format(src[mouth_i], big.mark = ","), format(round(len_up[mouth_i]), big.mark = ",")))

# ==============================================================================
# 05. ANALYSIS
# ==============================================================================
# (a) hierarchy: network length, reach count and discharge by Strahler order
H <- b[, .(reaches = .N, length_km = sum(LENGTH_KM), q_med = median(DIS_AV_CMS), q_max = max(DIS_AV_CMS)), by = strahler][order(strahler)]
H[, len_share := 100 * length_km / sum(length_km)]
print(H)
# (b) discharge classes
brk <- c(0, 1, 10, 100, 1000, 10000, 100000, Inf)
b$qclass <- cut(b$DIS_AV_CMS, brk, right = FALSE)
Q <- b[, .(reaches = .N, length_km = sum(LENGTH_KM)), by = qclass][order(qclass)]
Q[, len_share := 100 * length_km / sum(length_km)]
print(Q)
# (c) main stem and its tributary junctions
# main stem: from the mouth, follow the input with the larger upstream area at every confluence
par_tab <- data.table(child = bnxt[!is.na(bnxt)], parent = which(!is.na(bnxt)), up = b$UPLAND_SKM[!is.na(bnxt)])
main_up <- par_tab[order(child, -up), .(parent = parent[1]), by = child]
main_parent <- integer(bn); main_parent[main_up$child] <- main_up$parent
ms <- mouth_i; cur_i <- mouth_i
while (main_parent[cur_i] != 0L) { cur_i <- main_parent[cur_i]; ms <- c(ms, cur_i) }
ms <- rev(ms)                                              # headwater end first
is_ms <- logical(bn); is_ms[ms] <- TRUE
message(sprintf("Main stem by the largest-input rule: %d reaches, %.0f km; HydroRIVERS ORD_CLAS = 1 marks %d of them (%d reaches in all)", length(ms), sum(b$LENGTH_KM[ms]), sum(b$ORD_CLAS[ms] == 1), sum(b$ORD_CLAS == 1)))
message(sprintf("Discharge on the main stem: %.1f m3/s at its source end, %.0f m3/s at the mouth", b$DIS_AV_CMS[ms[1]], b$DIS_AV_CMS[ms[length(ms)]]))
join <- which(!is_ms & !is.na(bnxt) & is_ms[bnxt])         # tributary mouth reaches that enter a main-stem reach
J <- data.table(trib = join, into = bnxt[join], q = b$DIS_AV_CMS[join], dist_dn = b$DIST_DN_KM[bnxt[join]], upland = b$UPLAND_SKM[join], sources = b$sources[join], strahler = b$strahler[join])
J[, share := 100 * q / b$DIS_AV_CMS[mouth_i]]
J <- J[order(-q)]
message("Tributary junctions on the main stem: ", nrow(J), "; the ten largest carry ", sprintf("%.0f%%", sum(head(J$share, 10))), " of the mouth discharge in total")
print(head(J, 15))
# betweenness of a main-stem reach for headwater-to-mouth paths = number of headwater paths passing through it (a tree has one route)
b$through <- b$sources
ms_df <- data.table(dist_dn = b$DIST_DN_KM[ms], q = b$DIS_AV_CMS[ms], through = b$through[ms], strahler = b$strahler[ms])
print(ms_df[round(seq(1, .N, length.out = 12))])
# (d) where the water moves: flow x length (m3/s x km) by Strahler order, against the share of network length
H[, ql := b[, .(ql = sum(DIS_AV_CMS * LENGTH_KM)), by = strahler][order(strahler)]$ql]
H[, ql_share := 100 * ql / sum(ql)]
print(H[, .(strahler, len_share, ql_share)])
# (e) discharge per headwater path along the main stem
mq <- b$DIS_AV_CMS[ms] / b$sources[ms]
message(sprintf("Discharge per headwater path on the main stem: %.2f m3/s at the mouth; median %.2f over the lower 4,000 km; Spearman rho (log discharge, log paths) over all reaches %.3f",
                mq[length(mq)], median(mq[cumsum(b$LENGTH_KM[ms]) > 1100]), cor(log(b$DIS_AV_CMS[b$DIS_AV_CMS > 0]), log(b$sources[b$DIS_AV_CMS > 0]), method = "spearman")))

# (f) names for the largest tributaries, from Natural Earth river lines near a point 100-150 km up each tributary (Natural Earth is only used for names)
rv_b <- rv[inb, ]; stopifnot(all(rv_b$HYRIV_ID == b$HYRIV_ID))
rv_aea <- st_transform(rv_b, CRS_AEA)
nriv <- st_transform(st_read(file.path(ne_dir, "ne_10m_rivers_lake_centerlines.shp"), quiet = TRUE), CRS_AEA)
nriv_name <- if ("name_en" %in% names(nriv)) ifelse(is.na(nriv$name_en), nriv$name, nriv$name_en) else nriv$name
TOPN <- 10
Jt <- head(J, TOPN)
up_point <- function(i, km = 120) {
  cum <- 0; cur <- i
  repeat { cum <- cum + b$LENGTH_KM[cur]; if (cum >= km || main_parent[cur] == 0L) break; cur <- main_parent[cur] }
  st_coordinates(st_centroid(st_geometry(rv_aea)[cur]))[1, ]
}
upp <- t(sapply(Jt$trib, up_point))
pts <- st_as_sf(data.frame(x = upp[, 1], y = upp[, 2]), coords = c("x", "y"), crs = CRS_AEA)
nn <- st_nearest_feature(pts, nriv)
Jt$ne_name <- nriv_name[nn]; Jt$ne_km <- as.numeric(st_distance(pts, nriv[nn, ], by_element = TRUE)) / 1000
conf <- t(sapply(Jt$trib, function(i) { m <- st_coordinates(st_geometry(rv_aea)[i]); m[nrow(m), 1:2] }))
Jt$cx <- conf[, 1]; Jt$cy <- conf[, 2]
Jt$dist_src <- sum(b$LENGTH_KM[ms]) - Jt$dist_dn
print(Jt[, .(q, share, dist_dn, sources, ne_name, ne_km)])

# ==============================================================================
# 06. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
QMAX <- max(b$DIS_AV_CMS)
NB <- 14
q_pos <- pmax(b$DIS_AV_CMS, 0.02)
bin <- pmin(NB, pmax(1, ceiling((log10(q_pos) - log10(0.02)) / (log10(QMAX) - log10(0.02)) * NB)))
bin_t <- (seq_len(NB) - 0.5) / NB                              # position of each bin on the log-discharge scale, 0 to 1
bin_q <- 10^(log10(0.02) + bin_t * (log10(QMAX) - log10(0.02)))
bin_lw <- 0.03 + 1.9 * (bin_q / QMAX)^0.42                     # line width (mm) grows with discharge
ramp <- colorRampPalette(c("#0c4a5a", "#168a9a", "#43d6d8", "#a9f6f1", WHITE))(100)
bin_col <- ramp[pmax(1, round(bin_t^0.8 * 100))]
bin_alpha <- seq(0.55, 1, length.out = NB)
bb <- st_bbox(rv_aea)
pad <- 1.5e5
xl <- c(bb["xmin"] - pad, bb["xmax"] + 4.5e5); yl <- c(bb["ymin"] - pad, bb["ymax"] + pad)
MAP_H <- 7.4 * diff(yl) / diff(xl)
message(sprintf("Map extent: %.0f x %.0f km; strip needs %.2f in at 7.4 in wide", diff(xl) / 1e3, diff(yl) / 1e3, MAP_H))
mouth_xy <- st_coordinates(st_geometry(rv_aea)[mouth_i]); mouth_xy <- mouth_xy[nrow(mouth_xy), 1:2]

layers <- lapply(seq_len(NB), function(k) { i <- which(bin == k); if (!length(i)) NULL else geom_sf(data = rv_aea[i, ], colour = bin_col[k], linewidth = bin_lw[k], alpha = bin_alpha[k], lineend = "round") })
layers <- Filter(Negate(is.null), layers)
sb_x <- xl[1] + 3e5; sb_y <- yl[1] + 2.2e5
p_map <- ggplot() + layers +
  geom_point(data = Jt, aes(cx, cy), shape = 21, size = 1.0, fill = NA, colour = alpha(WHITE, 0.9), stroke = 0.3) +
  ggrepel::geom_text_repel(data = Jt, aes(cx, cy, label = sprintf("%s  %s%%", ne_name, round(share))), colour = WHITE, size = 2.0, family = FONT, fontface = "bold", segment.colour = alpha(WHITE, 0.6), segment.size = 0.2,
                           min.segment.length = 0, box.padding = 0.5, point.padding = 0.2, max.overlaps = Inf, seed = 11, xlim = c(NA, mouth_xy[1] + 2e4), bg.color = alpha(NIGHT, 0.7), bg.r = 0.12) +
  annotate("point", x = mouth_xy[1], y = mouth_xy[2], shape = 21, size = 1.6, fill = NIGHT, colour = WHITE, stroke = 0.5) +
  annotate("text", x = mouth_xy[1] + 0.9e5, y = mouth_xy[2] - 0.1e5, label = sprintf("mouth\n%s m\u00b3/s", format(round(QMAX, -2), big.mark = ",")), hjust = 0, vjust = 0.5, size = 2.1, family = FONT, fontface = "bold", colour = WHITE, lineheight = 0.95) +
  annotate("segment", x = sb_x, xend = sb_x + 5e5, y = sb_y, yend = sb_y, colour = WHITE, linewidth = 0.4) +
  annotate("text", x = sb_x, y = sb_y + 3e4, label = "500 km", hjust = 0, vjust = 0, size = 2.0, family = FONT, colour = WHITE) +
  coord_sf(crs = CRS_AEA, xlim = xl, ylim = yl, expand = FALSE, datum = NA) +
  theme_void() + theme(plot.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(0, 0, 0, 0))

# Chart A: where the river is, and where the water moves
HA <- rbind(data.frame(order = H$strahler, v = -H$len_share, kind = "length"), data.frame(order = H$strahler, v = H$ql_share, kind = "water"))
HA$order <- factor(HA$order, levels = 1:10)
HA$lab <- ifelse(abs(HA$v) < 0.1, sprintf("%.2f%%", abs(HA$v)), ifelse(abs(HA$v) < 10, sprintf("%.1f%%", abs(HA$v)), sprintf("%.0f%%", abs(HA$v))))
p_A <- ggplot(HA, aes(v, order, fill = kind)) +
  geom_col(width = 0.72) +
  geom_text(aes(label = lab, hjust = ifelse(v < 0, 1.1, -0.1)), size = 1.9, family = FONT, colour = WHITE) +
  geom_vline(xintercept = 0, colour = alpha(WHITE, 0.5), linewidth = 0.25) +
  scale_fill_manual(values = c(length = "#5a7185", water = "#4fe6e0"), guide = "none") +
  scale_x_continuous(limits = c(-72, 52), expand = expansion(0)) + scale_y_discrete(limits = factor(10:1)) +
  annotate("text", x = -3, y = 10.9, label = "share of river length", hjust = 1, vjust = 0, size = 2.0, family = FONT, colour = "#8fa6ba") +
  annotate("text", x = 3, y = 10.9, label = "share of flow x length", hjust = 0, vjust = 0, size = 2.0, family = FONT, colour = "#4fe6e0") +
  labs(title = "Where the river is, and where the water moves", subtitle = "by Strahler order (1 = headwater, 10 = Amazon trunk)", x = NULL, y = NULL) +
  coord_cartesian(clip = "off") +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = WHITE), panel.grid = element_blank(), axis.text.x = element_blank(), axis.text.y = element_text(colour = WHITE, size = 6.2),
        plot.title = element_text(size = 7.8, face = "bold", colour = WHITE), plot.subtitle = element_text(size = 6.0, colour = "#8fa6ba", margin = margin(b = 9)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 6, 2, 6))

# Chart B: along the main stem, discharge and the headwater paths that have joined, both as a share of their mouth values
msd <- data.frame(km = cumsum(b$LENGTH_KM[ms]), q = 100 * b$DIS_AV_CMS[ms] / QMAX, paths = 100 * b$sources[ms] / b$sources[mouth_i])
msl <- rbind(data.frame(km = msd$km, v = msd$q, kind = "discharge"), data.frame(km = msd$km, v = msd$paths, kind = "paths"))
Jt$lab_km <- Jt$dist_src
Jt$nm <- Jt$ne_name
p_B <- ggplot(msl, aes(km, v, colour = kind)) +
  geom_vline(data = Jt, aes(xintercept = lab_km), colour = alpha(WHITE, 0.18), linewidth = 0.25, inherit.aes = FALSE) +
  geom_line(linewidth = 0.55) +
  ggrepel::geom_text_repel(data = Jt, aes(lab_km, 108, label = nm), inherit.aes = FALSE, angle = 90, hjust = 0, direction = "x", size = 1.85, family = FONT, colour = "#c9d6e2", segment.colour = NA, box.padding = 0.05, seed = 3) +
  scale_colour_manual(values = c(discharge = "#4fe6e0", paths = "#f5c542"), guide = "none") +
  scale_x_continuous(breaks = seq(0, 5000, 1000), labels = function(x) format(x, big.mark = ","), expand = expansion(mult = c(0.01, 0.03))) +
  scale_y_continuous(breaks = c(0, 50, 100), labels = function(x) paste0(x, "%"), limits = c(0, 150), expand = expansion(0)) +
  annotate("text", x = 80, y = 76, label = "headwater paths that have joined", hjust = 0, size = 1.9, family = FONT, colour = "#f5c542") +
  annotate("text", x = 80, y = 64, label = "discharge", hjust = 0, size = 1.9, family = FONT, colour = "#4fe6e0") +
  labs(title = "Down the main stem, discharge tracks the paths that join", subtitle = "share of the mouth value; km from the headwater end; vertical lines: ten largest tributaries", x = NULL, y = NULL) +
  coord_cartesian(ylim = c(0, 150), clip = "on") +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = WHITE), panel.grid = element_blank(), panel.grid.major.y = element_line(colour = alpha(WHITE, 0.08), linewidth = 0.25),
        axis.text = element_text(colour = WHITE, size = 6.0), plot.title = element_text(size = 7.8, face = "bold", colour = WHITE), plot.subtitle = element_text(size = 6.0, colour = "#8fa6ba", margin = margin(b = 3)),
        plot.background = element_rect(fill = NIGHT, colour = NA), panel.background = element_rect(fill = NIGHT, colour = NA), plot.margin = margin(2, 8, 2, 4))

# ==============================================================================
# 07. COMPOSE AND EXPORT
# ==============================================================================
top3 <- sum(H$ql_share[H$strahler >= 8]); top3len <- sum(H$len_share[H$strahler >= 8]); low3 <- sum(H$ql_share[H$strahler <= 3]); low3len <- sum(H$len_share[H$strahler <= 3])
subtitle <- sprintf(paste0("HydroRIVERS maps %s river reaches flowing to the Amazon's single mouth: %s headwater streams funnel through one trunk that carries %s m³/s. ",
                           "Strahler orders 8 to 10 are %.1f%% of the river length but account for %.0f%% of the flow-times-length, while orders 1 to 3 are %.0f%% of the length and %.1f%%. ",
                           "Along the main stem, discharge grows almost in step with the number of headwater paths that have joined (about %.1f m³/s per path at the mouth), and ten tributary mouths deliver %.0f%% of the mouth discharge."),
                    format(bn, big.mark = ","), format(src[mouth_i], big.mark = ","), format(round(QMAX, -2), big.mark = ","), top3len, top3, low3len, low3, mq[length(mq)], sum(head(J$share, 10)))
combined <- (p_map / (p_A | p_B)) + plot_layout(heights = c(MAP_H, 1.9)) +
  plot_annotation(
    title    = "A River Is a Tree of 380,000 Streams",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: HydroRIVERS v1.0 South America (HydroSHEDS; Lehner and Grill 2013): river reaches from the 15 arc-second HydroSHEDS grid, started where upstream area exceeds 10 km2 or flow 0.1 m3/s, with modelled long-term (1971-2000) mean discharge from WaterGAP; river names from Natural Earth 1:10m (public domain), matched by position. ",
                                           "Graph: each reach points to the reach it flows into; the Amazon network is every reach that drains to the mouth with the largest discharge. Strahler order recomputed from the graph (", sprintf("%.0f%%", 100 * agree), " agreement with the order supplied). ",
                                           "Line width and brightness grow with discharge. Main stem: at each confluence follow the input with the larger drainage area (", format(round(sum(b$LENGTH_KM[ms])), big.mark = ","), " km; HydroRIVERS' longest upstream path to the mouth is ", format(round(b$DIST_UP_KM[mouth_i]), big.mark = ","), " km, a different choice). ",
                                           "Flow x length = sum of discharge times reach length. Headwater paths passing a reach are its betweenness for headwater-to-mouth paths, since a river tree has a single route. Shares of mouth discharge are not additive along the stem. ",
                                           "Discharge is modelled, not gauged (HydroRIVERS reports 13% error for rivers of 100 m3/s or more, 35% overall); reaches under 10 km2 are not mapped, so source counts depend on that threshold and the 15 arc-second grid. South America Albers equal-area projection."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = NIGHT, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = WHITE, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(WHITE, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(WHITE, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "network", width = 8, height = 10, bg = NIGHT)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
save_insta(p_map, DAY, THEME, bg = NIGHT, fg = "#f2f2ee")

write_metadata(
  day = DAY, theme = THEME, title = "A River Is a Tree of 380,000 Streams",
  area = "Amazon basin (all HydroRIVERS reaches that drain to the Amazon mouth)",
  question = "How is discharge concentrated in the Amazon's drainage hierarchy, and how many tributary paths converge on the main stem?",
  main_data = "HydroRIVERS v1.0 South America (HydroSHEDS; Lehner and Grill 2013), data.hydrosheds.org",
  secondary = "Natural Earth 1:10m rivers and lake centerlines, used only to name the ten largest tributaries",
  period = "long-term mean discharge 1971-2000 (WaterGAP 2.2, downscaled)",
  crs = paste("Analysis on the topology (no projection); map in", CRS_AEA),
  resolution = "15 arc-second HydroSHEDS grid (about 450 m); reaches start at 10 km2 upstream area or 0.1 m3/s",
  packages = "sf, data.table, ggplot2, ggrepel, patchwork, ragg",
  limitations = paste("Discharge is modelled long-term mean flow (WaterGAP downscaled), not gauged data; HydroRIVERS' own validation reports a symmetric mean absolute percentage error of 35% overall and 13% for rivers of 100 m3/s or more.",
                      "Headwater source counts depend on the mapping threshold (10 km2 upstream area or 0.1 m3/s) and the 15 arc-second grid, so '379,915 streams' is a count of mapped headwater reaches, not of real streams.",
                      "The main stem is defined by me (largest drainage area at each confluence, 5,159 km); HydroRIVERS' longest path to the mouth is 5,992 km and its own ORD_CLAS = 1 backbone differs, so tributary shares depend on that rule. Shares of mouth discharge are not additive along the stem.",
                      "Flow x length is a descriptive measure I chose, not a standard hydrological quantity; the near-proportionality of discharge to headwater paths mixes rainfall gradients, glacier and floodplain effects. Tributary names are matched to Natural Earth 1:10m lines by position (all within 9 km), not read from HydroRIVERS, which carries no names. Natural discharge only: dams, withdrawals and floodplain exchange are not represented."))
