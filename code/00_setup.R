################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      00_setup
# Purpose:     Load the packages, set the project folder, the constants of the
#              paper and the paths; every other script sources this one
#
# Inputs:      none
#
# Outputs:     none
#
# Author:      Gero Dasbach
################################################################################

################################################################################
# SECTION: PACKAGES AND PROJECT FOLDER
################################################################################

# ------------------------------------------------------------------------------
# Step 1: Load the packages
# ------------------------------------------------------------------------------

# renv::restore() installs them in the versions the paper was produced with
suppressPackageStartupMessages({

  # Paths relative to the project folder
  library(here)

  # Data handling
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(tibble)

  # Excel files
  library(readxl)
  library(writexl)
  library(openxlsx)

  # Figures; ggsave() draws them with ragg
  library(ggplot2)
  library(ggrepel)
  library(gridExtra)
  library(scales)
  library(ragg)

  # Maps, Figures 7 and 8
  library(sf)
  library(rnaturalearth)
  library(rnaturalearthdata)
  library(units)
  library(patchwork)

  # Checksum of the BACI file
  library(digest)
})

# ------------------------------------------------------------------------------
# Step 2: Set the project folder
# ------------------------------------------------------------------------------

# Every path is relative to the folder that holds replication-package.Rproj
PROJECT_ROOT <- here::here()

# Stop when R was not started in that folder
stopifnot(file.exists(file.path(PROJECT_ROOT, "replication-package.Rproj")))

# ------------------------------------------------------------------------------
# Step 3: Fix the number notation
# ------------------------------------------------------------------------------

# Write numbers in full, never in scientific notation
options(scipen = 999)

################################################################################
# SECTION: PROJECT CONSTANTS
################################################################################

# ------------------------------------------------------------------------------
# Step 4: Fix the baseline year
# ------------------------------------------------------------------------------

# The model is calibrated to a single cross section
BASE_YEAR <- 2014L

# ------------------------------------------------------------------------------
# Step 5: Fix the country set
# ------------------------------------------------------------------------------

# 27 individually identified economies plus Rest of World
COUNTRIES_28 <- c(
  "ARG", "AUS", "BRA", "CAN", "CHE", "CHN", "COL", "CRI", "EUN", "IDN",
  "IND", "JPN", "KAZ", "KOR", "MAR", "MEX", "NOR", "NZL", "PER", "ROW",
  "RUS", "SAU", "THA", "TUR", "TWN", "USA", "VNM", "ZAF"
)

# Stop when the country set is not the expected size
stopifnot(length(COUNTRIES_28) == 28L)

# Countries collapsed into the Rest of World aggregate
ROW_COUNTRIES <- c("BRN", "CHL", "ISL", "ISR", "HKG", "KHM", "LAO", "MMR",
                   "MYS", "PHL", "SGP", "ROW", "TUN")

# Member states collapsed into the single European Union agent
EU_COUNTRIES  <- c("AUT", "BEL", "BGR", "CYP", "CZE", "DEU", "DNK", "ESP",
                   "EST", "FIN", "FRA", "GBR", "GRC", "HRV", "HUN", "IRL",
                   "ITA", "LUX", "LVA", "LTU", "MLT", "NLD", "POL", "PRT",
                   "ROU", "SVK", "SVN", "SWE")

# ------------------------------------------------------------------------------
# Step 6: Fix the industry set
# ------------------------------------------------------------------------------

# 22 sectors aggregated from ISIC Rev. 4, see the README, Data Availability
N_SECTORS <- 22L

# The four industries covered by EU CBAM Regulation 2023/956
CBAM_SECTORS <- c(10L, 13L, 14L, 15L)

# Stop when the CBAM set is not the expected size
stopifnot(length(CBAM_SECTORS) == 4L)

# ------------------------------------------------------------------------------
# Step 7: Fix the social cost of carbon
# ------------------------------------------------------------------------------

# Headline carbon value in USD per tonne, close to the 2023 EU ETS peak
OMEGA_SCC <- 100

# Robustness grid in USD per tonne, the values in input/scc/scc_reference_values.csv
OMEGA_GRID_ROBUSTNESS <- c(31, 48, 80, 100, 190, 270)

# ------------------------------------------------------------------------------
# Step 8: Fix the scenario labels
# ------------------------------------------------------------------------------

# The three counterfactuals and their printed labels
SCENARIO_LABELS <- c(bau_cbam = "BAU-CBAM",
                     bau_fta  = "BAU-FTA",
                     cbam_fta = "CBAM \u00d7 FTA")

# ------------------------------------------------------------------------------
# Step 9: Define the colour palette
# ------------------------------------------------------------------------------

# One palette across every figure in the manuscript
CEPII_DARK_GREEN  <- "#055050"   # Scale, primary highlight
CEPII_LIGHT_GREEN <- "#028271"   # Composition, secondary highlight
CEPII_DARK_VIOLET <- "#5a2829"   # accent, focus countries
CEPII_LIGHT_GREY  <- "#cccccc"   # non-focus elements

################################################################################
# SECTION: PATHS
################################################################################

# ------------------------------------------------------------------------------
# Step 10: Define the path functions
# ------------------------------------------------------------------------------

# Manuscript tables and figures go to output, frames passed between scripts to intermediate
path_input        <- function(...) here::here("input",  ...)
path_output       <- function(...) here::here("output", ...)
path_intermediate <- function(...) here::here("intermediate", ...)
path_matlab       <- function(...) here::here("matlab", ...)
path_code         <- function(...) here::here("code",   ...)

# ------------------------------------------------------------------------------
# Step 11: Define the safe division function
# ------------------------------------------------------------------------------

# Divide safely, returning zero where the denominator is missing or zero
safe_div <- function(num, denom) {
  ifelse(is.na(denom) | denom == 0, 0, num / denom)
}

# ------------------------------------------------------------------------------
# Step 12: Warn when an input directory is absent
# ------------------------------------------------------------------------------

# Directories the data creation scripts expect to find
required_input_dirs <- c("baci", "concordance", "cp2015", "ets", "icio",
                         "matlab_inputs", "scc", "teco2", "trains")

# Warn rather than stop, since not every script needs every directory
for (d in required_input_dirs) {
  if (!dir.exists(path_input(d))) {
    cat("[00_setup] WARNING: input directory missing:", path_input(d), "\n")
    cat("           Create it before running data creation scripts.\n")
  }
}

################################################################################
# SECTION: CLOSING
################################################################################

# ------------------------------------------------------------------------------
# Step 13: Report the settings in force
# ------------------------------------------------------------------------------

cat("[00_setup] Year:", BASE_YEAR,
    "| Countries:", length(COUNTRIES_28),
    "| Sectors:", N_SECTORS,
    "| CBAM:", paste(CBAM_SECTORS, collapse = ","),
    "| omega_SCC:", OMEGA_SCC, "USD/tCO2\n")
