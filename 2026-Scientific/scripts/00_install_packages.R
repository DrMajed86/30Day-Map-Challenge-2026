# ==============================================================================
# Packages for the 2026 scientific edition.
# NOT run automatically. Review, then run once:  Rscript scripts/00_install_packages.R
# Checked 2026-10-02: the packages below are NOT yet installed on this machine.
# ==============================================================================

needed <- c(
  # used by many days
  "stars", "ggspatial", "exactextractr", "colorspace", "viridis", "scico", "MetBrewer", "cowplot", "tidyterra",
  # networks (Days 24)
  "tidygraph", "ggraph", "sfnetworks",
  # spatial statistics (Day 4)
  "spdep",
  # data access
  "rstac",        # Planetary Computer STAC: Landsat, Sentinel (Days 4, 9, 13)
  "rgbif",        # GBIF (Day 16 alternative)
  "ncdf4",        # NetCDF: OISST, NASA POWER, CRUST1.0 (Days 10, 15, 28)
  "marmap",       # NOAA bathymetry fallback (Day 6)
  "tigris", "tidycensus",   # US Census (Day 11) - tidycensus needs a free key
  # new tools (Day 27 and alternates)
  "rayshader", "whitebox", "duckdb",
  # misc
  "lwgeom", "maptiles", "tmap"
)

missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) install.packages(missing) else message("All packages already installed.")
