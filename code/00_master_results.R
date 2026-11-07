################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      00_master_results
# Purpose:     Run scripts 50 to 90 after the MATLAB solver: results, tables
#              and figures
#
# Inputs:      code/50_results.R through code/90_figures.R
#
# Outputs:     none directly, each sourced script writes its own
#
# Author:      Gero Dasbach
################################################################################

################################################################################
# SECTION: SETUP
################################################################################

# ------------------------------------------------------------------------------
# Step 1: Load project paths and packages
# ------------------------------------------------------------------------------

source(here::here("code", "00_setup.R"))

################################################################################
# SECTION: RUN
################################################################################

# ------------------------------------------------------------------------------
# Step 2: Announce the run
# ------------------------------------------------------------------------------

cat("\n",
    "================================================================\n",
    "Trade and Climate Policy Interactions - tables and figures\n",
    "================================================================\n",
    "\n",
    sep = "")

# ------------------------------------------------------------------------------
# Step 3: Run scripts 50 to 90
# ------------------------------------------------------------------------------

# Read the solver output into trade, CO2 and welfare frames
source(path_code("50_results.R"))

# Decompose the emission changes into scale and composition
source(path_code("60_co2_decomposition.R"))

# Value the emission changes and build the damage-adjusted welfare
source(path_code("70_welfare_damages.R"))

# Write the manuscript tables
source(path_code("80_tables.R"))

# Draw the manuscript figures
source(path_code("90_figures.R"))

# ------------------------------------------------------------------------------
# Step 4: Report where the results are
# ------------------------------------------------------------------------------

cat("\n",
    "================================================================\n",
    "Replication complete.\n",
    "\n",
    "Tables in:  output/tables/\n",
    "Figures in: output/figures/\n",
    "\n",
    "Tables 1 and 2 of the paper are typed in the manuscript,\n",
    "Table 2 from the outputs of this package.\n",
    "================================================================\n",
    sep = "")
