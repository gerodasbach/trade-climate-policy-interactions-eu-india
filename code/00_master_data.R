################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      00_master_data
# Purpose:     Run the data preparation, scripts 10 to 40, before the MATLAB
#              solver
#
# Inputs:      code/10_data_creation.R through code/40_cbam_coverage.R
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
    "Trade and Climate Policy Interactions - data preparation\n",
    "================================================================\n",
    "\n",
    sep = "")

# ------------------------------------------------------------------------------
# Step 3: Run scripts 10 to 40
# ------------------------------------------------------------------------------

# Build the gross trade matrix, the CO2 panel and the concordance
source(path_code("10_data_creation.R"))

# Build the four tariff schedules
source(path_code("20_tariffs_creation.R"))

# Map the published trade elasticities onto the 22 sectors
source(path_code("30_trade_elasticities.R"))

# Check for the CEPII BACI file
source(path_code("35_download_baci.R"))

# Draw the CBAM coverage figures
source(path_code("40_cbam_coverage.R"))

# ------------------------------------------------------------------------------
# Step 4: Hand over to MATLAB
# ------------------------------------------------------------------------------

cat("\n",
    "================================================================\n",
    "Data preparation complete.\n",
    "\n",
    "NEXT STEP. Switch to MATLAB and run:\n",
    "    run('matlab/master.m')\n",
    "\n",
    "Then come back to R and run code/00_master_results.R.\n",
    "================================================================\n",
    sep = "")
