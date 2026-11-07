################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      60_co2_decomposition
# Purpose:     Split each scenario's emission change into a scale and a
#              composition effect, at country and world level
#
# Inputs:      intermediate/co2_changes_sector.rds
#
# Outputs:     intermediate/decomposition_world.rds
#
# Method:      Antweiler, Copeland and Taylor (2001) identity with log-mean Divisia
#              weights; the technique effect is zero by construction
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

# The panel of 50_results.R read by this script
IN_CO2_SECTOR <- path_intermediate("co2_changes_sector.rds")

# File written by this script
OUT_WORLD_RDS <- path_intermediate("decomposition_world.rds")

# ------------------------------------------------------------------------------
# Step 3: Define the logarithmic mean
# ------------------------------------------------------------------------------

# Logarithmic mean, the weight that closes the log-additive identity in absolute terms
log_mean <- function(a, b) {
  same <- abs(a - b) < 1e-12
  bad  <- is.na(a) | is.na(b) | a <= 0 | b <= 0
  out  <- ifelse(same, a, (a - b) / log(a / b))
  out[bad] <- 0
  out
}

################################################################################
# SECTION: BILATERAL DATA
################################################################################

# ------------------------------------------------------------------------------
# Step 4: Read the bilateral emissions and trade changes
# ------------------------------------------------------------------------------

cat("[60_co2_decomposition] Loading bilateral CO2 and trade...\n")

# Read the panel produced by 50_results.R
co2_bil <- readRDS(IN_CO2_SECTOR)

# Stop when the panel is not the full bilateral sector set
stopifnot(nrow(co2_bil) == length(COUNTRIES_28)^2 * N_SECTORS)

# ------------------------------------------------------------------------------
# Step 5: Aggregate to country and sector level
# ------------------------------------------------------------------------------

# Sum output, emissions and their changes within each country and sector
# Output is the solver's baseline flow
cs <- co2_bil %>%
  group_by(exporter_code, sec_id) %>%
  summarise(
    Y_B          = sum(value_bau, na.rm = TRUE),
    E_B          = sum(CO2, na.rm = TRUE),
    dY_bau_cbam  = sum(bau_cbam_absolute_change, na.rm = TRUE),
    dY_bau_fta   = sum(bau_fta_absolute_change,  na.rm = TRUE),
    dY_cbam_fta  = sum(cbam_fta_absolute_change, na.rm = TRUE),
    dE_bau_cbam  = sum(co2_bau_cbam_absolute_change, na.rm = TRUE),
    dE_bau_fta   = sum(co2_bau_fta_absolute_change,  na.rm = TRUE),
    dE_cbam_fta  = sum(co2_cbam_fta_absolute_change, na.rm = TRUE),
    .groups = "drop") %>%
  # Derive the counterfactual levels; the FTA given CBAM moves from the CBAM equilibrium
  mutate(
    Y_C_bau_cbam  = Y_B + dY_bau_cbam,
    Y_C_bau_fta   = Y_B + dY_bau_fta,
    Y_C_cbam_fta  = Y_C_bau_cbam + dY_cbam_fta,
    E_C_bau_cbam  = E_B + dE_bau_cbam,
    E_C_bau_fta   = E_B + dE_bau_fta,
    E_C_cbam_fta  = E_C_bau_cbam + dE_cbam_fta)

# Stop when the panel is not 28 countries by 22 sectors
stopifnot(nrow(cs) == length(COUNTRIES_28) * N_SECTORS)

################################################################################
# SECTION: DECOMPOSITION
################################################################################

# ------------------------------------------------------------------------------
# Step 6: Define the split of one scenario
# ------------------------------------------------------------------------------

# The FTA given CBAM starts from the CBAM equilibrium: its base levels are those of BAU-CBAM
start_from_cbam <- function(ct) {
  ct %>%
    mutate(Ybar_B = Ybar_C_bau_cbam,
           Ebar_B = Ebar_C_bau_cbam,
           ebar_B = ebar_C_bau_cbam)
}

# Split one scenario's emission change into scale and composition, in Mt via the log-mean weight
decompose_lmdi <- function(ct, scenario) {
  Y_C_col    <- paste0("Ybar_C_",  scenario)
  E_C_col    <- paste0("Ebar_C_",  scenario)
  ebar_C_col <- paste0("ebar_C_",  scenario)
  dE_col     <- paste0("dE_",      scenario)
  ct %>%
    select(exporter_code, Ybar_B, ebar_B, Ebar_B,
           Ybar_C = all_of(Y_C_col),
           Ebar_C = all_of(E_C_col),
           ebar_C = all_of(ebar_C_col),
           dE     = all_of(dE_col)) %>%
    mutate(
      scenario        = scenario,
      dlog_Ybar       = ifelse(Ybar_B > 0 & Ybar_C > 0, log(Ybar_C / Ybar_B), 0),
      dlog_ebar       = ifelse(ebar_B > 0 & ebar_C > 0, log(ebar_C / ebar_B), 0),
      L               = log_mean(Ebar_C, Ebar_B),
      Scale           = L * dlog_Ybar,
      Composition     = L * dlog_ebar) %>%
    select(-Ybar_C, -Ebar_C, -ebar_C)
}

# ------------------------------------------------------------------------------
# Step 7: Define the decomposition of a group of sectors
# ------------------------------------------------------------------------------

# Sum a group of sectors to country totals, split each scenario, then sum to world level
decompose_group <- function(cs_df, group_name) {

  # Total output and emissions per country, baseline and counterfactual
  country_totals <- cs_df %>%
    group_by(exporter_code) %>%
    summarise(
      Ybar_B          = sum(Y_B),
      Ebar_B          = sum(E_B),
      Ybar_C_bau_cbam = sum(Y_C_bau_cbam),
      Ybar_C_bau_fta  = sum(Y_C_bau_fta),
      Ybar_C_cbam_fta = sum(Y_C_cbam_fta),
      Ebar_C_bau_cbam = sum(E_C_bau_cbam),
      Ebar_C_bau_fta  = sum(E_C_bau_fta),
      Ebar_C_cbam_fta = sum(E_C_cbam_fta),
      .groups = "drop") %>%
    # Derive the average emission intensity and the changes in emissions
    mutate(
      ebar_B          = safe_div(Ebar_B,          Ybar_B),
      ebar_C_bau_cbam = safe_div(Ebar_C_bau_cbam, Ybar_C_bau_cbam),
      ebar_C_bau_fta  = safe_div(Ebar_C_bau_fta,  Ybar_C_bau_fta),
      ebar_C_cbam_fta = safe_div(Ebar_C_cbam_fta, Ybar_C_cbam_fta),
      dE_bau_cbam     = Ebar_C_bau_cbam - Ebar_B,
      dE_bau_fta      = Ebar_C_bau_fta  - Ebar_B,
      dE_cbam_fta     = Ebar_C_cbam_fta - Ebar_C_bau_cbam)

  # Stack the three scenarios and attach their printed labels
  decomp_country <- bind_rows(
      decompose_lmdi(country_totals, "bau_cbam"),
      decompose_lmdi(country_totals, "bau_fta"),
      decompose_lmdi(start_from_cbam(country_totals), "cbam_fta")) %>%
    mutate(sector_group   = group_name,
           scenario_label = SCENARIO_LABELS[scenario])

  # Stop when the two effects do not add back to the observed emission change
  closure_gap <- decomp_country$dE - decomp_country$Scale - decomp_country$Composition
  stopifnot(max(abs(closure_gap)) < 1e-6)

  # World totals, in Mt and in percent of baseline emissions
  decomp_country %>%
    group_by(scenario, scenario_label, sector_group) %>%
    summarise(
      WE           = sum(dE),
      WSE          = sum(Scale),
      WCE          = sum(Composition),
      Ebar_B_world = sum(Ebar_B),
      .groups = "drop") %>%
    mutate(
      pct_WE  = safe_div(WE,  Ebar_B_world) * 100,
      pct_WSE = safe_div(WSE, Ebar_B_world) * 100,
      pct_WCE = safe_div(WCE, Ebar_B_world) * 100)
}

# ------------------------------------------------------------------------------
# Step 8: Decompose all sectors, the covered sectors and the rest
# ------------------------------------------------------------------------------

# Stack the three groups in a fixed order
decomp_world <- bind_rows(
    decompose_group(cs, "all"),
    decompose_group(cs %>% filter(sec_id %in% CBAM_SECTORS), "CBAM"),
    decompose_group(cs %>% filter(!(sec_id %in% CBAM_SECTORS)), "non-CBAM")) %>%
  arrange(scenario,
          factor(sector_group, levels = c("all", "CBAM", "non-CBAM")))

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 9: Check the size of the table
# ------------------------------------------------------------------------------

# Stop when the table does not cover the three scenarios three ways
stopifnot(nrow(decomp_world) == length(SCENARIO_LABELS) * 3L)

# ------------------------------------------------------------------------------
# Step 10: Save the world decomposition
# ------------------------------------------------------------------------------

cat("[60_co2_decomposition] Writing outputs...\n")

# Save the world decomposition, all sectors and the two groups
saveRDS(decomp_world, OUT_WORLD_RDS)

# ------------------------------------------------------------------------------
# Step 11: Report what was produced
# ------------------------------------------------------------------------------

# Report the size of the world table
message(sprintf(
  "60_co2_decomposition: %d rows, three scenarios by three groups of sectors",
  nrow(decomp_world)
))
