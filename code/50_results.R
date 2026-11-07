################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      50_results
# Purpose:     Turn the MATLAB solver output into the trade, CO2 and welfare
#              change tables the manuscript rests on
#
# Inputs:      matlab/bau_cbam_Xijs_new_3D.csv
#              matlab/bau_fta_Xijs_new_3D.csv
#              matlab/bau_cbam_Xijs_new_tariffs_3D.csv
#              matlab/bau_fta_Xijs_new_tariffs_3D.csv
#              matlab/cbam_fta_Xijs_new_tariffs_3D.csv
#              matlab/bau_cbam_result_save.csv
#              matlab/bau_fta_result_save.csv
#              matlab/cbam_fta_result_save.csv
#              intermediate/co2_bau_cbam.rds
#
# Outputs:     intermediate/bau_cbam_trade_changes.rds
#              intermediate/trade_changes.rds
#              intermediate/co2_changes_sector.rds
#              intermediate/co2_changes.rds
#              intermediate/welfare_changes.xlsx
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
# Step 2: Declare the input and output files
# ------------------------------------------------------------------------------

# Where the solver wrote its results
MATLAB_DIR <- path_matlab()

# Baseline and counterfactual trade matrices, and the welfare vectors
IN_BAU_CBAM_BAU     <- file.path(MATLAB_DIR, "bau_cbam_Xijs_new_3D.csv")
IN_BAU_CBAM_NEW     <- file.path(MATLAB_DIR, "bau_cbam_Xijs_new_tariffs_3D.csv")
IN_BAU_CBAM_WELFARE <- file.path(MATLAB_DIR, "bau_cbam_result_save.csv")
IN_BAU_FTA_BAU      <- file.path(MATLAB_DIR, "bau_fta_Xijs_new_3D.csv")
IN_BAU_FTA_NEW      <- file.path(MATLAB_DIR, "bau_fta_Xijs_new_tariffs_3D.csv")
IN_BAU_FTA_WELFARE  <- file.path(MATLAB_DIR, "bau_fta_result_save.csv")
IN_CBAM_FTA_NEW     <- file.path(MATLAB_DIR, "cbam_fta_Xijs_new_tariffs_3D.csv")
IN_CBAM_FTA_WELFARE <- file.path(MATLAB_DIR, "cbam_fta_result_save.csv")

# The emissions panel built alongside the tariff schedules
IN_CO2_BAU_CBAM <- path_intermediate("co2_bau_cbam.rds")

# Files written by this script
OUT_BAU_CBAM_TRADE <- path_intermediate("bau_cbam_trade_changes.rds")
OUT_TRADE_CHANGES  <- path_intermediate("trade_changes.rds")
OUT_CO2_SECTOR     <- path_intermediate("co2_changes_sector.rds")
OUT_CO2_COUNTRY    <- path_intermediate("co2_changes.rds")
OUT_WELFARE_XLSX   <- path_intermediate("welfare_changes.xlsx")

# ------------------------------------------------------------------------------
# Step 3: Declare the sample dimensions
# ------------------------------------------------------------------------------

# The solver returns 28 exporters by 616 country-sector columns
countries   <- COUNTRIES_28
n_countries <- length(countries)
n_sectors   <- N_SECTORS

# ------------------------------------------------------------------------------
# Step 4: Verify that every input is present
# ------------------------------------------------------------------------------

# Collect the files this script needs
required_files <- c(
  IN_BAU_CBAM_BAU,    IN_BAU_CBAM_NEW,    IN_BAU_CBAM_WELFARE,
  IN_BAU_FTA_BAU,     IN_BAU_FTA_NEW,     IN_BAU_FTA_WELFARE,
  IN_CBAM_FTA_NEW,    IN_CBAM_FTA_WELFARE,
  IN_CO2_BAU_CBAM)

# Stop and point at the MATLAB step when a solver output is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[50_results] Required input not found:\n  %s\n", f),
         "Have you run matlab/master.m in MATLAB?")
  }
}

cat("[50_results] All required inputs present.\n")

# ------------------------------------------------------------------------------
# Step 5: Define the reshape function
# ------------------------------------------------------------------------------

# Unfold one 28 by 616 solver matrix into long form, one row per exporter, importer and sector
reshape_trade_to_long <- function(path, value_col) {
  m <- read_csv(path, col_names = FALSE, show_col_types = FALSE)
  m %>%
    mutate(exporter_code = 1:n_countries) %>%
    pivot_longer(cols = -exporter_code,
                 names_to  = "col_id",
                 values_to = value_col) %>%
    mutate(
      col_id        = as.integer(gsub("X", "", col_id)),
      sector        = ((col_id - 1) %/% n_countries) + 1,
      importer_code = countries[((col_id - 1) %% n_countries) + 1],
      exporter      = countries[exporter_code]) %>%
    select(exporter, exporter_code, importer_code, sector,
           all_of(value_col))
}

################################################################################
# SECTION: TRADE CHANGES
################################################################################

# ------------------------------------------------------------------------------
# Step 6: Compare the BAU and CBAM equilibria
# ------------------------------------------------------------------------------

cat("[50_results] Reshaping BAU and BAU-CBAM trade matrices...\n")

# Unfold the baseline and the CBAM counterfactual
bau_trade_long  <- reshape_trade_to_long(IN_BAU_CBAM_BAU, "value_bau")
cbam_trade_long <- reshape_trade_to_long(IN_BAU_CBAM_NEW, "value_cbam")

# Take the absolute and percentage change on each bilateral sector flow
bau_cbam_trade_changes <- bau_trade_long %>%
  left_join(cbam_trade_long,
            by = c("exporter", "exporter_code", "importer_code", "sector")) %>%
  mutate(
    bau_cbam_absolute_change   = value_cbam - value_bau,
    bau_cbam_percentage_change = ifelse(value_bau == 0, 0,
                                        (value_cbam - value_bau) / value_bau * 100))

# Save the scenario frame
saveRDS(bau_cbam_trade_changes, OUT_BAU_CBAM_TRADE)

# ------------------------------------------------------------------------------
# Step 7: Compare the BAU and FTA equilibria
# ------------------------------------------------------------------------------

cat("[50_results] Reshaping BAU and BAU-FTA trade matrices...\n")

# Unfold the baseline and the FTA counterfactual
bau_trade_long_fta <- reshape_trade_to_long(IN_BAU_FTA_BAU, "value_bau")
fta_trade_long     <- reshape_trade_to_long(IN_BAU_FTA_NEW, "value_fta")

# Take the absolute and percentage change on each bilateral sector flow
bau_fta_trade_changes <- bau_trade_long_fta %>%
  left_join(fta_trade_long,
            by = c("exporter", "exporter_code", "importer_code", "sector")) %>%
  mutate(
    bau_fta_absolute_change   = value_fta - value_bau,
    bau_fta_percentage_change = ifelse(value_bau == 0, 0,
                                       (value_fta - value_bau) / value_bau * 100))

# ------------------------------------------------------------------------------
# Step 8: Compare the CBAM and the combined equilibria
# ------------------------------------------------------------------------------

cat("[50_results] Reshaping CBAM and CBAM x FTA trade matrices...\n")

# The combined run is solved from BAU, so the FTA given CBAM starts from the CBAM equilibrium
cbam_fta_trade_long <- reshape_trade_to_long(IN_CBAM_FTA_NEW, "value_cbam_fta")

# Take the absolute and percentage change on each bilateral sector flow
cbam_fta_trade_changes <- cbam_trade_long %>%
  left_join(cbam_fta_trade_long,
            by = c("exporter", "exporter_code", "importer_code", "sector")) %>%
  mutate(
    cbam_fta_absolute_change   = value_cbam_fta - value_cbam,
    cbam_fta_percentage_change = ifelse(value_cbam == 0, 0,
                                        (value_cbam_fta - value_cbam) / value_cbam * 100))

# ------------------------------------------------------------------------------
# Step 9: Assemble the master trade change table
# ------------------------------------------------------------------------------

cat("[50_results] Merging the three scenarios into trade_changes...\n")

# Join the three scenarios on the bilateral sector key, keeping the baseline and CBAM flow levels
trade_changes_all <- bau_cbam_trade_changes %>%
  select(exporter_code, importer_code, sector, value_bau, value_cbam,
         bau_cbam_absolute_change, bau_cbam_percentage_change) %>%
  full_join(
    bau_fta_trade_changes %>%
      select(exporter_code, importer_code, sector,
             bau_fta_absolute_change, bau_fta_percentage_change),
    by = c("exporter_code", "importer_code", "sector")) %>%
  full_join(
    cbam_fta_trade_changes %>%
      select(exporter_code, importer_code, sector,
             cbam_fta_absolute_change, cbam_fta_percentage_change),
    by = c("exporter_code", "importer_code", "sector")) %>%
  mutate(exporter_code = countries[exporter_code]) %>%
  rename(sec_id = sector)

# Save the master table
saveRDS(trade_changes_all, OUT_TRADE_CHANGES)

################################################################################
# SECTION: CO2 CHANGES
################################################################################

# ------------------------------------------------------------------------------
# Step 10: Carry the trade changes through to emissions
# ------------------------------------------------------------------------------

cat("[50_results] Computing CO2 emission changes (sector-level)...\n")

# Read the baseline emissions panel
co2 <- readRDS(IN_CO2_BAU_CBAM) %>%
  select(-cbam_tariff)

# Order the columns of the trade changes
trade_changes <- trade_changes_all %>%
  select(exporter_code, importer_code, sec_id,
         value_bau, value_cbam,
         bau_cbam_absolute_change,
         bau_fta_absolute_change,
         cbam_fta_absolute_change,
         bau_cbam_percentage_change,
         bau_fta_percentage_change,
         cbam_fta_percentage_change)

# Emissions move with trade at the fixed baseline intensity, from
# the model's flows in the equilibrium each scenario starts from:
# the baseline, or the CBAM equilibrium for the FTA given CBAM
co2_changes <- co2 %>%
  left_join(trade_changes,
            by = c("exporter_code", "importer_code", "sec_id")) %>%
  mutate(
    CO2 = co2_intensity * value_bau,
    co2_bau_cbam_absolute_change = (bau_cbam_percentage_change * CO2) / 100,
    co2_bau_fta_absolute_change  = (bau_fta_percentage_change  * CO2) / 100,
    co2_cbam_fta_absolute_change = (cbam_fta_percentage_change * co2_intensity * value_cbam) / 100)

# Save the sector level emission changes
saveRDS(co2_changes, OUT_CO2_SECTOR)

# ------------------------------------------------------------------------------
# Step 11: Sum the emission changes to country level
# ------------------------------------------------------------------------------

cat("[50_results] Aggregating CO2 changes to country level...\n")

# Total emissions and changes across all flows
co2_abs_changes_all <- co2_changes %>%
  group_by(exporter_code) %>%
  summarise(
    co2_baueq                   = sum(CO2),
    co2_bau_cbam_abs_change_all = sum(co2_bau_cbam_absolute_change),
    co2_bau_fta_abs_change_all  = sum(co2_bau_fta_absolute_change),
    co2_cbam_fta_abs_change_all = sum(co2_cbam_fta_absolute_change),
    .groups = "drop")

# The same totals excluding domestic flows
co2_abs_changes_inter <- co2_changes %>%
  filter(exporter_code != importer_code) %>%
  group_by(exporter_code) %>%
  summarise(
    co2_baueq                     = sum(CO2),
    co2_bau_cbam_abs_change_inter = sum(co2_bau_cbam_absolute_change),
    co2_bau_fta_abs_change_inter  = sum(co2_bau_fta_absolute_change),
    co2_cbam_fta_abs_change_inter = sum(co2_cbam_fta_absolute_change),
    .groups = "drop")

# Express the all-flow changes in percent of baseline emissions
co2_perc_changes_all <- co2_abs_changes_all %>%
  mutate(
    co2_bau_cbam_cfeq            = co2_baueq + co2_bau_cbam_abs_change_all,
    co2_bau_fta_cfeq             = co2_baueq + co2_bau_fta_abs_change_all,
    co2_cbam_fta_cfeq            = co2_baueq + co2_cbam_fta_abs_change_all,
    co2_bau_cbam_perc_change_all = (co2_bau_cbam_cfeq - co2_baueq) / co2_baueq * 100,
    co2_bau_fta_perc_change_all  = (co2_bau_fta_cfeq  - co2_baueq) / co2_baueq * 100,
    co2_cbam_fta_perc_change_all = (co2_cbam_fta_cfeq - co2_baueq) / co2_baueq * 100)

# Express the international-flow changes in percent of baseline emissions
co2_perc_changes_inter <- co2_abs_changes_inter %>%
  mutate(
    co2_bau_cbam_cfeq              = co2_baueq + co2_bau_cbam_abs_change_inter,
    co2_bau_fta_cfeq               = co2_baueq + co2_bau_fta_abs_change_inter,
    co2_cbam_fta_cfeq              = co2_baueq + co2_cbam_fta_abs_change_inter,
    co2_bau_cbam_perc_change_inter = (co2_bau_cbam_cfeq - co2_baueq) / co2_baueq * 100,
    co2_bau_fta_perc_change_inter  = (co2_bau_fta_cfeq  - co2_baueq) / co2_baueq * 100,
    co2_cbam_fta_perc_change_inter = (co2_cbam_fta_cfeq - co2_baueq) / co2_baueq * 100)

# Bring the four blocks together into the country level table
co2_changes_table <- co2_abs_changes_all %>%
  inner_join(co2_abs_changes_inter, by = "exporter_code") %>%
  inner_join(
    co2_perc_changes_all %>%
      select(exporter_code, co2_bau_cbam_perc_change_all,
             co2_bau_fta_perc_change_all, co2_cbam_fta_perc_change_all),
    by = "exporter_code") %>%
  inner_join(
    co2_perc_changes_inter %>%
      select(exporter_code, co2_bau_cbam_perc_change_inter,
             co2_bau_fta_perc_change_inter, co2_cbam_fta_perc_change_inter),
    by = "exporter_code") %>%
  select(
    exporter_code,
    co2_bau_cbam_abs_change_all, co2_bau_cbam_abs_change_inter,
    co2_bau_fta_abs_change_all,  co2_bau_fta_abs_change_inter,
    co2_cbam_fta_abs_change_all, co2_cbam_fta_abs_change_inter,
    co2_bau_cbam_perc_change_all, co2_bau_cbam_perc_change_inter,
    co2_bau_fta_perc_change_all,  co2_bau_fta_perc_change_inter,
    co2_cbam_fta_perc_change_all, co2_cbam_fta_perc_change_inter)

# Save the country level emission changes
saveRDS(co2_changes_table, OUT_CO2_COUNTRY)

################################################################################
# SECTION: WELFARE CHANGES
################################################################################

# ------------------------------------------------------------------------------
# Step 12: Read the welfare vectors
# ------------------------------------------------------------------------------

cat("[50_results] Building welfare-changes table...\n")

# Read one welfare vector per scenario
bau_cbam_w <- read_csv(IN_BAU_CBAM_WELFARE, col_names = FALSE, show_col_types = FALSE)
bau_fta_w  <- read_csv(IN_BAU_FTA_WELFARE,  col_names = FALSE, show_col_types = FALSE)
cbam_fta_w <- read_csv(IN_CBAM_FTA_WELFARE, col_names = FALSE, show_col_types = FALSE)

# The combined run is solved from BAU; its welfare change given CBAM is the ratio to the CBAM
# welfare change
cbam_fta_w[[1]] <- cbam_fta_w[[1]] / bau_cbam_w[[1]]

# Name each vector after its scenario
colnames(bau_cbam_w)[1] <- "welfare_bau_cbam"
colnames(bau_fta_w)[1]  <- "welfare_bau_fta"
colnames(cbam_fta_w)[1] <- "welfare_cbam_fta"

# ------------------------------------------------------------------------------
# Step 13: Convert the welfare ratios to percentage changes
# ------------------------------------------------------------------------------

# Attach the country labels and restate each ratio as a percentage change
welfare_changes <- cbind(
  data.frame(exporter_code = countries),
  bau_cbam_w, bau_fta_w, cbam_fta_w) %>%
  mutate(across(where(is.numeric), ~ (.x - 1) * 100))

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 14: Validate the assembled results
# ------------------------------------------------------------------------------

# Stop when the master table is not the full bilateral sector panel
stopifnot(nrow(trade_changes_all) == n_countries * n_countries * n_sectors)

# Stop when the country tables do not cover the 28 economies exactly once
stopifnot(nrow(co2_changes_table) == n_countries)
stopifnot(nrow(welfare_changes) == n_countries)

# ------------------------------------------------------------------------------
# Step 15: Export the welfare changes
# ------------------------------------------------------------------------------

# Save the welfare changes as a workbook for the damage adjustment step
write.xlsx(welfare_changes, OUT_WELFARE_XLSX)

# ------------------------------------------------------------------------------
# Step 16: Report what was produced
# ------------------------------------------------------------------------------

# Report the size of the panel and the country coverage
message(sprintf(
  "50_results: %d bilateral sector flows, %d countries",
  nrow(trade_changes_all), nrow(welfare_changes)
))
