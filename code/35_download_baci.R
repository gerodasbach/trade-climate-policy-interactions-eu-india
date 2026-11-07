################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      35_download_baci
# Purpose:     Check that the CEPII BACI trade file for 2014 is in input/baci/
#              and report when it is missing
#
# Inputs:      input/baci/BACI_HS12_Y2014_V202401b.csv, when present
#
# Outputs:     none
#
# Note:        Only Figures 5 and 6 need this file; without it they are skipped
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

# ------------------------------------------------------------------------------
# Step 2: Declare the file
# ------------------------------------------------------------------------------

# Where the BACI cross section belongs
BACI_TARGET_FILE <- path_input("baci", "BACI_HS12_Y2014_V202401b.csv")

################################################################################
# SECTION: CHECK
################################################################################

# ------------------------------------------------------------------------------
# Step 3: Report whether the file is present
# ------------------------------------------------------------------------------

# The zip of the Zenodo record holds the file in input/baci/
if (file.exists(BACI_TARGET_FILE)) {
  cat(sprintf("[35_download_baci] BACI file present at\n   %s\n", BACI_TARGET_FILE))
} else {
  cat(sprintf("[35_download_baci] BACI file not found at\n   %s\n", BACI_TARGET_FILE))
  cat("[35_download_baci] The run goes on without the BACI file. Figures 5 and 6 are skipped.\n")
  cat("[35_download_baci] To draw them, put the BACI file of the Zenodo record in input/baci/.\n")
}
