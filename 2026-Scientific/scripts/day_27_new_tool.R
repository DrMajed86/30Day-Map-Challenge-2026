# ==============================================================================
# Day 27: New tool
# Tool: rayvertex (a software 3-D rasteriser for R: shadow maps and ambient occlusion, no OpenGL needed).
# Harrat Rahat, western Saudi Arabia: cone-like hills on a smooth lava plateau, rendered in oblique 3-D relief.
# Scientific question: how does the relief of the Harrat Rahat volcanic field preserve its young cones, and are they aligned?
# Run from the 2026-Scientific/ folder:  LC_ALL=en_US.UTF-8 Rscript scripts/day_27_new_tool.R
# (first: bash scripts/day_27_fetch_dem.sh; install.packages("rayvertex") once)
# ==============================================================================

# ==============================================================================
# 01. PACKAGES
# ==============================================================================
source("scripts/utils.R")
need("ragg", "rayvertex", "png", "ggrepel")
library(rayvertex)

# ==============================================================================
# 02. SETTINGS
# ==============================================================================
DAY   <- 27
THEME <- "New tool"
UTM37 <- "EPSG:32637"
PAPER <- "#f4efe4"; INK <- "#1f1a15"; BASALT <- "#2a211c"; SAND <- "#eadcbf"; HOT <- "#c2461e"
# cone detection (all distances in metres, on the 100 m DEM smoothed with a 3 x 3 mean)
R_MAX    <- 700                  # a cone is the highest cell within this radius
R_FLANK  <- 500; R_BASE <- 1000  # rings for flank slope and relief
MIN_REL  <- 40                   # at least 40 m above the mean of the 500 m ring
MAX_CV   <- 0.30                 # symmetric: ring variability / drop
SLOPE_RNG <- c(8, 40)            # mean flank slope (degrees)
SMOOTH_S3 <- 60; SMOOTH_S5 <- 80 # "on smooth ground": variability of the 3 km and 5 km rings (m)
NN_MAX <- 6000                   # nearest-neighbour distance for alignment (m)
# render window and camera
WIN <- c(575000, 655000, 2615000, 2695000)    # xmin xmax ymin ymax (UTM 37N)
VE <- 10                                       # vertical exaggeration of the render
CAM_AZ <- 15; CAM_EL <- 30                    # camera sits south-south-west of the window, looking north-north-east, 30 degrees above the horizon
IMG_W <- 2400; IMG_H <- 1400; ORTHO_W <- 108

# ==============================================================================
# 03. DATA: Copernicus DEM GLO-30 (AWS Open Data), streamed into a 100 m UTM 37N window by scripts/day_27_fetch_dem.sh
# ==============================================================================
f_dem <- proc_path(DAY, "dem_utm37_100m.tif")
if (!file.exists(f_dem) || !file.exists(proc_path(DAY, ".dem_done"))) stop("Run scripts/day_27_fetch_dem.sh first")
if (!any(grepl("dem_utm37_100m", readLines("docs/data_log.csv", warn = FALSE), fixed = TRUE)))
  log_data(f_dem, "https://copernicus-dem-30m.s3.amazonaws.com/ (Copernicus DEM GLO-30 tiles N23-N24, E038-E040, streamed with GDAL, averaged to 100 m, UTM 37N)", DAY, "Copernicus DEM GLO-30 (ESA / Airbus; AWS Open Data), 6 tiles, about 250 MB read, 9 MB kept")
dem <- rast(f_dem); dem[dem == -9999] <- NA
message(sprintf("DEM window %d x %d cells of 100 m; elevation %.0f to %.0f m", ncol(dem), nrow(dem), global(dem, "min", na.rm = TRUE)[[1]], global(dem, "max", na.rm = TRUE)[[1]]))

# ==============================================================================
# 04. CONE-LIKE HILLS: isolated, symmetric rises on smooth ground
# ==============================================================================
sm <- focal(dem, 3, "mean", na.rm = TRUE)
wc <- focalMat(sm, R_MAX, "circle"); wc[wc > 0] <- 1; wc[wc == 0] <- NA
mx <- focal(sm, wc, "max", na.rm = TRUE)
cand <- which(values(sm)[, 1] == values(mx)[, 1] & !is.na(values(sm)[, 1]))
xy <- xyFromCell(sm, cand); z0 <- values(sm)[cand, 1]
az16 <- seq(0, 2 * pi, length.out = 17)[-17]; az24 <- seq(0, 2 * pi, length.out = 25)[-25]
ring <- function(r, a = az16, p = xy) sapply(a, function(t) extract(sm, cbind(p[, 1] + r * cos(t), p[, 2] + r * sin(t)), method = "bilinear")[, 1])
Rf <- ring(R_FLANK); Rb <- ring(R_BASE)
drop_f <- z0 - rowMeans(Rf); drop_b <- z0 - rowMeans(Rb)
cv <- apply(Rf, 1, sd) / pmax(drop_f, 1)
slope_f <- atan(drop_f / R_FLANK) * 180 / pi
ok <- is.finite(drop_f) & drop_f >= MIN_REL & cv <= MAX_CV & slope_f >= SLOPE_RNG[1] & slope_f <= SLOPE_RNG[2] & drop_b >= drop_f
C <- data.frame(x = xy[ok, 1], y = xy[ok, 2], z = z0[ok], rel = drop_b[ok], slope = slope_f[ok])
C$s3 <- apply(ring(3000, az24, as.matrix(C[, c("x", "y")])), 1, sd, na.rm = TRUE)
C$s5 <- apply(ring(5000, az24, as.matrix(C[, c("x", "y")])), 1, sd, na.rm = TRUE)
message(sprintf("Cone-shaped rises (any surroundings): %d; on smooth ground (3 km ring sd <= %d m and 5 km ring sd <= %d m): %d", nrow(C), SMOOTH_S3, SMOOTH_S5, sum(C$s3 <= SMOOTH_S3 & C$s5 <= SMOOTH_S5, na.rm = TRUE)))
C <- C[which(C$s3 <= SMOOTH_S3 & C$s5 <= SMOOTH_S5), ]
ll <- sf_project(UTM37, "EPSG:4326", as.matrix(C[, c("x", "y")])); C$lon <- ll[, 1]; C$lat <- ll[, 2]
C$inwin <- C$x >= WIN[1] & C$x <= WIN[2] & C$y >= WIN[3] & C$y <= WIN[4]
C <- C[order(-C$rel), ]; C$id <- seq_len(nrow(C))
print(head(C[, c("id", "lon", "lat", "z", "rel", "slope")], 12))
message(sprintf("Cone-like hills on smooth ground: %d (%d in the render window); relief median %.0f m, 90th percentile %.0f m, maximum %.0f m; flank slope median %.1f degrees",
                nrow(C), sum(C$inwin), median(C$rel), quantile(C$rel, 0.9), max(C$rel), median(C$slope)))

# alignment: bearing from each cone to its nearest neighbour (undirected, 0-180 degrees), doubled-angle statistics
D <- as.matrix(dist(C[, c("x", "y")])); diag(D) <- Inf
nn <- apply(D, 1, which.min); dnn <- D[cbind(seq_len(nrow(C)), nn)]
brg <- (atan2(C$x[nn] - C$x, C$y[nn] - C$y) * 180 / pi) %% 180            # bearing clockwise from north
use <- dnn <= NN_MAX
circ <- function(b) { t <- b * 2 * pi / 180; Cm <- mean(cos(t)); Sm <- mean(sin(t)); R <- sqrt(Cm^2 + Sm^2); list(dir = (atan2(Sm, Cm) * 180 / pi / 2) %% 180, R = R, n = length(b), p = exp(-length(b) * R^2)) }
AL <- circ(brg[use]); message(sprintf("Nearest-neighbour bearings (pairs within %.0f km): n = %d; mean axis %.0f degrees from north; resultant length %.2f; Rayleigh p = %.2g", NN_MAX / 1000, AL$n, AL$dir, AL$R, AL$p))
east <- C$x > 570000
AE <- circ(brg[use & east]); message(sprintf("East of 570 km E only: n = %d; mean axis %.0f degrees; resultant length %.2f; p = %.2g", AE$n, AE$dir, AE$R, AE$p))
# bootstrap the mean axis of all pairs
set.seed(1); bs <- replicate(2000, circ(sample(brg[use], replace = TRUE))$dir); bs_ci <- quantile(((bs - AL$dir + 90) %% 180) - 90 + AL$dir, c(0.025, 0.975)); message(sprintf("Bootstrap 95%% interval of the mean axis: %.0f to %.0f degrees", bs_ci[1], bs_ci[2]))

# ==============================================================================
# 05. THE 3-D SCENE with rayvertex: a heightfield mesh, an albedo texture, one low sun with shadow map, ambient occlusion, orthographic camera
# Albedo is darker where the ground is steeper (a stand-in for dark basalt; no geology map is used), so the tint carries no geological claim.
# ==============================================================================
f_img <- proc_path(DAY, "harrat_rahat_rayvertex.png")
wr <- crop(dem, ext(WIN)); nr <- nrow(wr); nc <- ncol(wr)
Ev <- xFromCol(wr, 1:nc); Nv <- yFromRow(wr, 1:nr)
Z <- matrix(values(wr, mat = FALSE), nr, nc, byrow = TRUE); zmin <- min(Z, na.rm = TRUE); Z[is.na(Z)] <- zmin
Ec <- mean(WIN[1:2]); Nc <- mean(WIN[3:4])
to_xyz <- function(E, N, z) cbind((E - Ec) / 1000, (z - zmin) / 1000 * VE, -(N - Nc) / 1000)     # x east, y up (exaggerated), z south
az <- CAM_AZ * pi / 180; el <- CAM_EL * pi / 180; dcam <- 300
ctr <- c(0, mean((Z - zmin) / 1000 * VE), 0)
lf <- ctr + dcam * c(-sin(az) * cos(el), sin(el), cos(az) * cos(el))
ORTHO_H <- ORTHO_W * IMG_H / IMG_W
if (!file.exists(f_img)) {
  gi <- expand.grid(j = 1:nc, i = 1:nr)
  V <- to_xyz(Ev[gi$j], Nv[gi$i], Z[cbind(gi$i, gi$j)])
  ix <- function(i, j) (i - 1) * nc + j
  I <- rep(1:(nr - 1), each = nc - 1); J <- rep(1:(nc - 1), times = nr - 1)
  a <- ix(I, J); b <- ix(I, J + 1); cc <- ix(I + 1, J); d <- ix(I + 1, J + 1)
  tri <- rbind(cbind(cc, b, a), cbind(cc, d, b)) - 1                     # counter-clockwise seen from above
  uv <- cbind((gi$j - 1) / (nc - 1), 1 - (gi$i - 1) / (nr - 1))
  sl_w <- values(terrain(wr, "slope", unit = "degrees"), mat = FALSE); sl_w[is.na(sl_w)] <- 0
  tt <- pmin(1, sl_w / 8)^0.7
  p0 <- col2rgb("#f0e3c4") / 255; p1 <- col2rgb("#1d1713") / 255
  tex <- array(0, c(nr, nc, 3)); for (k in 1:3) tex[, , k] <- matrix(p0[k] + tt * (p1[k] - p0[k]), nr, nc, byrow = TRUE)
  f_tex <- proc_path(DAY, "albedo.png"); png::writePNG(tex, f_tex)
  mesh <- smooth_normals_mesh(construct_mesh(vertices = V, indices = tri, texcoords = uv, material = material_list(texture_location = f_tex, ambient = "#2a2a2a")))
  message("Rendering with rayvertex: ", format(nrow(V), big.mark = ","), " vertices, ", format(nrow(tri), big.mark = ","), " triangles")
  rasterize_scene(mesh, filename = f_img, width = IMG_W, height = IMG_H, lookfrom = lf, lookat = ctr, fov = 0, ortho_dimensions = c(ORTHO_W, ORTHO_H), near_plane = 1, far_plane = 800,
                  light_info = directional_light(direction = c(-1, 0.8, 0.35), intensity = 1.15), shadow_map = TRUE, shadow_map_intensity = 0.75, shadow_map_dims = 4,
                  ssao = TRUE, ssao_intensity = 8, ssao_radius = 0.15, background = PAPER, plot = FALSE, fsaa = 2)
}
img3d <- png::readPNG(f_img)
# screen position (inches of the 7.4 in wide image) of a ground point, by the same orthographic camera
fwd <- (ctr - lf) / sqrt(sum((ctr - lf)^2)); rgt <- c(-fwd[3], 0, fwd[1]); rgt <- rgt / sqrt(sum(rgt^2)); upv <- c(rgt[2] * fwd[3] - rgt[3] * fwd[2], rgt[3] * fwd[1] - rgt[1] * fwd[3], rgt[1] * fwd[2] - rgt[2] * fwd[1])
to_screen <- function(E, N, z) { P <- sweep(to_xyz(E, N, z), 2, ctr); cbind(x = (P %*% rgt) / (ORTHO_W / 2), y = (P %*% upv) / (ORTHO_H / 2)) }   # -1..1

# ==============================================================================
# 06. CARTOGRAPHIC DATA PREPARATION
# ==============================================================================
W3 <- 7.4; H3 <- W3 * IMG_H / IMG_W
LAB <- head(C[C$inwin, ], 6)                                              # the six tallest cone-like hills in the render window
sc <- to_screen(LAB$x, LAB$y, LAB$z)
LAB$px <- (sc[, 1] + 1) / 2 * W3; LAB$py <- (sc[, 2] + 1) / 2 * H3; LAB$len <- 0.28 + 0.26 * (seq_len(nrow(LAB)) %% 2)
p_3d <- ggplot() +
  annotation_raster(img3d, xmin = 0, xmax = W3, ymin = 0, ymax = H3, interpolate = FALSE) +
  geom_segment(data = LAB, aes(x = px, xend = px, y = py, yend = py + len), colour = INK, linewidth = 0.2) +
  geom_point(data = LAB, aes(px, py), shape = 21, size = 1.2, fill = PAPER, colour = INK, stroke = 0.4) +
  geom_label(data = LAB, aes(px, py + len + 0.02, label = id), size = 2.2, family = FONT, fontface = "bold", colour = INK, fill = PAPER, linewidth = 0.2, label.padding = unit(0.12, "lines")) +
  annotate("text", x = 0.08, y = H3 - 0.1, label = sprintf("%.0f x %.0f km, vertical exaggeration x%d, sun from the west-south-west", diff(WIN[1:2]) / 1000, diff(WIN[3:4]) / 1000, VE), hjust = 0, vjust = 1, size = 2.1, family = FONT, colour = alpha(INK, 0.8)) +
  coord_fixed(xlim = c(0, W3), ylim = c(0, H3), expand = FALSE) +
  theme_void() + theme(plot.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 0, 0, 0))

# plan view: hillshade of the whole DEM window with every cone-like hill
d2 <- aggregate(dem, 2, "mean")
hs2 <- shade(terrain(d2 * 4, "slope", unit = "radians"), terrain(d2 * 4, "aspect", unit = "radians"), angle = 40, direction = 300)
hv <- values(hs2, mat = FALSE); hv[is.na(hv)] <- 0.64
gcol <- gray(pmin(1, pmax(0.35, 0.5 + 1.1 * (hv - 0.64)))); himg <- matrix(gcol, nrow(hs2), ncol(hs2), byrow = TRUE)
e2 <- ext(hs2)
rose_n <- C$id %in% LAB$id
p_plan <- ggplot() +
  annotation_raster(himg, xmin = xmin(e2) / 1000, xmax = xmax(e2) / 1000, ymin = ymin(e2) / 1000, ymax = ymax(e2) / 1000, interpolate = FALSE) +
  geom_rect(aes(xmin = WIN[1] / 1000, xmax = WIN[2] / 1000, ymin = WIN[3] / 1000, ymax = WIN[4] / 1000), fill = NA, colour = HOT, linewidth = 0.4) +
  geom_point(data = C, aes(x / 1000, y / 1000, size = rel), shape = 21, fill = alpha(HOT, 0.25), colour = HOT, stroke = 0.3) +
  geom_text(data = LAB, aes(x / 1000, y / 1000, label = id), size = 2.0, family = FONT, fontface = "bold", colour = INK, vjust = -1.0) +
  annotate("segment", x = xmin(e2) / 1000 + 6, xend = xmin(e2) / 1000 + 56, y = ymin(e2) / 1000 + 8, yend = ymin(e2) / 1000 + 8, colour = INK, linewidth = 0.5) +
  annotate("text", x = xmin(e2) / 1000 + 6, y = ymin(e2) / 1000 + 12, label = "50 km", hjust = 0, size = 2.0, family = FONT, colour = INK) +
  annotate("text", x = xmax(e2) / 1000 - 4, y = ymax(e2) / 1000 - 4, label = "N", hjust = 1, vjust = 1, size = 2.4, family = FONT, fontface = "bold", colour = INK) +
  scale_size_continuous(range = c(0.6, 2.8), guide = "none") +
  coord_fixed(xlim = c(xmin(e2), xmax(e2)) / 1000, ylim = c(ymin(e2), ymax(e2)) / 1000, expand = FALSE) +
  labs(title = "Where the cone-like hills stand", subtitle = sprintf("%d cone-like hills; circle size = relief; box = 3-D window", nrow(C))) +
  theme_void(base_family = FONT) + theme(plot.title = element_text(size = 7.8, face = "bold", colour = INK, margin = margin(b = 1)), plot.subtitle = element_text(size = 6.0, colour = alpha(INK, 0.7), margin = margin(b = 3)),
                                          plot.background = element_rect(fill = PAPER, colour = NA), panel.border = element_rect(colour = INK, fill = NA, linewidth = 0.25), plot.margin = margin(0, 4, 0, 0))

# rose of nearest-neighbour bearings (undirected, so each pair is drawn in both directions)
rb <- data.frame(b = c(brg[use], (brg[use] + 180) %% 360))
rb$bin <- floor(rb$b / 15) * 15 + 7.5
RB <- aggregate(b ~ bin, rb, length); names(RB)[2] <- "n"
p_rose <- ggplot(RB, aes(bin, n)) +
  geom_col(width = 14, fill = alpha(HOT, 0.8), colour = PAPER, linewidth = 0.2) +
  geom_vline(xintercept = c(AL$dir, AL$dir + 180) %% 360, colour = INK, linewidth = 0.4, linetype = "22") +
  scale_x_continuous(limits = c(0, 360), breaks = c(0, 90, 180, 270), labels = c("N", "E", "S", "W")) +
  coord_polar(start = 0) +
  labs(title = "Cone-to-cone bearings", subtitle = sprintf("nearest neighbour within %d km, n = %d pairs\nmean axis %.0f degrees (dashed), resultant length %.2f, p = %.2f", NN_MAX / 1000, AL$n, AL$dir, AL$R, AL$p)) +
  theme_minimal(base_family = FONT, base_size = 8) +
  theme(text = element_text(colour = INK), panel.grid.major = element_line(colour = alpha(INK, 0.12), linewidth = 0.2), axis.text.y = element_blank(), axis.title = element_blank(), axis.text.x = element_text(size = 6.5, colour = INK),
        plot.title = element_text(size = 7.8, face = "bold", colour = INK), plot.subtitle = element_text(size = 6.0, colour = alpha(INK, 0.7), margin = margin(b = 3)),
        plot.background = element_rect(fill = PAPER, colour = NA), panel.background = element_rect(fill = PAPER, colour = NA), plot.margin = margin(0, 6, 0, 4))

# ==============================================================================
# 07. COMPOSE AND EXPORT
# ==============================================================================
subtitle <- sprintf(paste0("Rendered in 3-D with rayvertex, a software rasteriser for R: %.0f x %.0f km of the Harrat Rahat lava field south-east of Madinah, lit from the west-south-west. ",
                           "The Copernicus DEM shows %d isolated, symmetric rises on smooth ground across a %.0f x %.0f km window (east-west by north-south; median relief %.0f m, tallest %.0f m, median flank slope %.0f degrees), standing out on the plain as cone-like hills. ",
                           "Their alignment is weak: nearest-neighbour bearings favour %.0f degrees from north, but the preference is not statistically significant (p = %.2f)."),
                    diff(WIN[1:2]) / 1000, diff(WIN[3:4]) / 1000, nrow(C), ncol(dem) * 0.1, nrow(dem) * 0.1, median(C$rel), max(C$rel), median(C$slope), AL$dir, AL$p)
combined <- (p_3d / (p_plan | p_rose)) + plot_layout(heights = c(H3, 2.55))
combined <- combined +
  plot_annotation(
    title    = "Harrat Rahat in Relief",
    subtitle = paste(strwrap(subtitle, 118), collapse = "\n"),
    caption  = paste0("#30DayMapChallenge 2026  |  Day ", DAY, ": ", THEME, "\n",
                      paste(strwrap(paste0("Data: Copernicus DEM GLO-30 (ESA, Airbus; AWS Open Data), averaged to 100 m, UTM 37N (EPSG:32637). Tool: rayvertex ", as.character(packageVersion("rayvertex")), " (shadow map and screen-space ambient occlusion, orthographic camera); rayshader could not be installed here (it needs OpenGL through rgl). ",
                                           "Tint: ground is darker where it is steeper, a stand-in for dark basalt. Geology check: 8 of 9 test points across the window fall in 'Cenozoic volcanic rocks (basalt, 2.6-23 Ma)' on the 1:10 million CGMW/BRGM map of Africa via Macrostrat, which is too coarse to show flows, vents or young ages, so no geological map is overlaid. ",
                                           "Cone-like hills: highest 100 m cell within 700 m on the 3 x 3-smoothed DEM, at least ", MIN_REL, " m above the mean of a 500 m ring, a symmetric ring (variability / drop <= ", MAX_CV, "), a flank slope of ", SLOPE_RNG[1], "-", SLOPE_RNG[2], " degrees, and smooth surroundings (variability of the 3 and 5 km rings at most ", SMOOTH_S3, " and ", SMOOTH_S5, " m). ",
                                           "These are volcanic cones, inselbergs or other isolated hills: nothing here dates or identifies them, so no age is implied. Alignment is the doubled-angle mean of nearest-neighbour bearings; the vertical scale of the 3-D view is exaggerated ", VE, " times."), 165), collapse = "\n"),
                      "\nMap and analysis: ", AUTHOR),
    theme = theme(
      plot.background = element_rect(fill = PAPER, colour = NA),
      plot.title    = element_text(family = FONT, face = "bold", size = 23, colour = INK, margin = margin(b = 4)),
      plot.subtitle = element_text(family = FONT, size = 8.6, colour = alpha(INK, 0.85), lineheight = 1.15, margin = margin(b = 8)),
      plot.caption  = element_text(family = FONT, size = 6.1, colour = alpha(INK, 0.7), hjust = 0, lineheight = 1.25),
      plot.margin   = margin(16, 14, 12, 14)))
if (interactive()) print(combined)
save_map(combined, DAY, "new_tool", width = 8, height = 10, bg = PAPER)

# Instagram square (1080 x 1080 px): the map and a title only; captions are in outputs/Instagram_captions.docx
bb3 <- local({ ref <- img3d[1, 1, ]; d <- (abs(img3d[, , 1] - ref[1]) + abs(img3d[, , 2] - ref[2]) + abs(img3d[, , 3] - ref[3])) > 0.05
  r <- range(which(rowSums(d) > 2)); k <- range(which(colSums(d) > 2)); c(x0 = k[1] / ncol(d) * W3, x1 = k[2] / ncol(d) * W3, y0 = (1 - r[2] / nrow(d)) * H3, y1 = (1 - r[1] / nrow(d)) * H3) })
p_3d_sq <- p_3d + coord_fixed(xlim = c(bb3["x0"] - 0.1, bb3["x1"] + 0.1), ylim = c(bb3["y0"] - 0.1, max(bb3["y1"], max(LAB$py + LAB$len + 0.2)) + 0.1), expand = FALSE)
save_insta((p_3d_sq / p_plan) + plot_layout(heights = c(1, 1.5)), DAY, THEME, bg = PAPER, fg = PAL$ink)

write_metadata(
  day = DAY, theme = THEME, title = "Harrat Rahat in Relief",
  area = "Harrat Rahat, western Saudi Arabia: 210 x 165 km DEM window (about 38.5-40.5 E, 23.2-24.6 N) and an 80 x 80 km render window east of Madinah",
  question = "How does the relief of the Harrat Rahat volcanic field preserve its young cones, and are the cone-like hills aligned?",
  main_data = "Copernicus DEM GLO-30 (ESA / Airbus), AWS Open Data, six tiles streamed with GDAL",
  secondary = "none (the Day 3 geological map is 1:10 million and too coarse for flows)",
  period = "DEM acquired 2011-2015",
  crs = "EPSG:32637 (WGS 84 / UTM zone 37N)",
  resolution = "30 m source averaged to 100 m; 3-D render from the 100 m mesh (1.28 million triangles)",
  packages = "rayvertex, terra, sf, ggplot2, ggrepel, patchwork, png, ragg; GDAL command line",
  limitations = paste("Tool change: the plan named rayshader, which cannot be installed here (it needs rgl with OpenGL, and its renderer needs CMake and OpenEXR libraries); rayvertex, by the same author, renders the scene in software.",
                      "No geological map finer than 1:10 million exists in the sources I could reach (8 of 9 points tested across the render window are mapped as Cenozoic volcanic rocks, basalt, 2.6-23 Ma, on that sheet), so lava flows and vent ages are not mapped: the tint is steepness-based and the cone-like hills are found from shape alone, so they may include inselbergs and other isolated hills, and no age or 'young' status is inferred.",
                      sprintf("Alignment is weak and not significant (mean axis %.0f degrees, resultant length %.2f, Rayleigh p = %.2f for %d pairs; bootstrap 95%% interval %.0f-%.0f degrees; east of 570 km E: %.0f degrees, p = %.2f), so no preferred vent direction is claimed.", AL$dir, AL$R, AL$p, AL$n, bs_ci[1], bs_ci[2], AE$dir, AE$p),
                      "Detection thresholds are my choices and were tuned by eye on this window (the first, looser version picked up hills in the basement mountains); counts change with them. The DEM is a surface model on a 100 m grid, so cones below about 300 m across are blurred.",
                      "The 3-D view exaggerates relief ten times and the lighting is artistic."))
