################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      70_welfare_damages
# Purpose:     Value the counterfactual emission changes and build the
#              damage-adjusted welfare measure, Tables 7 and 8
#
# Inputs:      intermediate/welfare_changes.xlsx
#              intermediate/co2_changes.rds
#              intermediate/co2_changes_sector.rds
#              input/scc/scc_reference_values.csv
#
# Outputs:     intermediate/welfare_net_of_damages.rds
#              output/tables/table7_welfare_net_omega100.tex
#              output/tables/table8_welfare_net_robustness_cbam.tex
#
# Method:      dW_net(omega) = dR - omega * (dE / Y_B) * 100, an ex post valuation of
#              the solved emission changes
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

# Results of earlier scripts read by this script
IN_WELFARE_XLSX <- path_intermediate("welfare_changes.xlsx")
IN_CO2_COUNTRY  <- path_intermediate("co2_changes.rds")
IN_CO2_SECTOR   <- path_intermediate("co2_changes_sector.rds")
SCC_FILE        <- path_input("scc", "scc_reference_values.csv")

# Files written by this script
OUT_RDS        <- path_intermediate("welfare_net_of_damages.rds")
OUT_TABLE7_TEX <- path_output("tables", "table7_welfare_net_omega100.tex")
OUT_TABLE8_TEX <- path_output("tables", "table8_welfare_net_robustness_cbam.tex")

# ------------------------------------------------------------------------------
# Step 3: Verify that every input is present
# ------------------------------------------------------------------------------

# Collect the files this script needs
required_files <- c(IN_WELFARE_XLSX, IN_CO2_COUNTRY, IN_CO2_SECTOR, SCC_FILE)

# Stop with a readable message when an input is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[70_welfare_damages] Required input not found:\n  %s\n", f))
  }
}

cat("[70_welfare_damages] All required inputs present.\n")

################################################################################
# SECTION: INPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 4: Read the real-consumption welfare changes
# ------------------------------------------------------------------------------

cat("[70_welfare_damages] Loading welfare, CO2, and SCC inputs...\n")

# Read the welfare changes and name one column per scenario
welfare <- read_excel(IN_WELFARE_XLSX) %>%
  rename(
    dR_bau_cbam = welfare_bau_cbam,
    dR_bau_fta  = welfare_bau_fta,
    dR_cbam_fta = welfare_cbam_fta)

# ------------------------------------------------------------------------------
# Step 5: Read the country-level emission changes
# ------------------------------------------------------------------------------

# Retain the absolute emission change per country and scenario
co2_country <- readRDS(IN_CO2_COUNTRY) %>%
  select(exporter_code,
         dE_bau_cbam = co2_bau_cbam_abs_change_all,
         dE_bau_fta  = co2_bau_fta_abs_change_all,
         dE_cbam_fta = co2_cbam_fta_abs_change_all)

# ------------------------------------------------------------------------------
# Step 6: Recover the expenditure each scenario starts from
# ------------------------------------------------------------------------------

# Read the bilateral panel of 50_results.R, with the model's baseline and CBAM flows
co2_bil <- readRDS(IN_CO2_SECTOR)

# Expenditure of each country, the denominator of the damage-aware welfare,
# in the baseline and in the CBAM equilibrium
country_baselines <- co2_bil %>%
  group_by(exporter_code = importer_code) %>%
  summarise(
    Y_B    = sum(value_bau),
    Y_cbam = sum(value_cbam),
    .groups = "drop")

# ------------------------------------------------------------------------------
# Step 7: Read the social cost of carbon reference values
# ------------------------------------------------------------------------------

# Read the values the paper reports
scc_paper <- read.csv(SCC_FILE, stringsAsFactors = FALSE) %>%
  select(omega_usd_per_tco2)

################################################################################
# SECTION: DAMAGE-ADJUSTED WELFARE
################################################################################

# ------------------------------------------------------------------------------
# Step 8: Assemble one row per country and scenario
# ------------------------------------------------------------------------------

# Join welfare, emissions and baselines, then stack the scenarios; the FTA given CBAM starts
# from the CBAM equilibrium, so its base expenditure is that of BAU-CBAM
country_long <- welfare %>%
  inner_join(co2_country,       by = "exporter_code") %>%
  inner_join(country_baselines, by = "exporter_code") %>%
  pivot_longer(
    cols          = -c(exporter_code, Y_B, Y_cbam),
    names_to      = c(".value", "scenario"),
    names_pattern = "^(dR|dE)_(.+)$") %>%
  mutate(Y_B = ifelse(scenario == "cbam_fta", Y_cbam, Y_B)) %>%
  select(-Y_cbam)

# Stop when the panel is not 28 countries by 3 scenarios
stopifnot(nrow(country_long) == length(COUNTRIES_28) * 3L)

# ------------------------------------------------------------------------------
# Step 9: Price the emission change at each carbon value
# ------------------------------------------------------------------------------

# Deduct the monetised emission change from the real consumption change
welfare_net <- crossing(country_long, scc_paper) %>%
  mutate(dW_net = dR - safe_div(omega_usd_per_tco2 * dE, Y_B) * 100)

# ------------------------------------------------------------------------------
# Step 10: Check the carbon values
# ------------------------------------------------------------------------------

# Stop when the reference values drift from the grid fixed in 00_setup.R
stopifnot(setequal(scc_paper$omega_usd_per_tco2, OMEGA_GRID_ROBUSTNESS))

# ------------------------------------------------------------------------------
# Step 11: Extract the robustness focus and the break-even carbon value
# ------------------------------------------------------------------------------

# India and the EU under CBAM across the carbon-value grid
welfare_focus_cbam <- welfare_net %>%
  filter(scenario == "bau_cbam", exporter_code %in% c("IND", "EUN")) %>%
  select(exporter_code, omega_usd_per_tco2, dW_net) %>%
  pivot_wider(names_from = exporter_code, values_from = dW_net) %>%
  arrange(omega_usd_per_tco2)

# India under CBAM, and the carbon value at which its damage-aware welfare crosses zero
india_cbam <- country_long %>%
  filter(scenario == "bau_cbam", exporter_code == "IND") %>%
  mutate(omega_star = dR * Y_B / (dE * 100))
omega_star_ind_cbam <- india_cbam$omega_star

# Stop when the paper's sentence does not apply: India loses without damages and breaks even
# inside the grid
stopifnot(india_cbam$dR < 0,
          omega_star_ind_cbam > 0,
          omega_star_ind_cbam <= max(OMEGA_GRID_ROBUSTNESS))

cat(sprintf("[70_welfare_damages] India break-even omega* under BAU-CBAM: %.2f USD/tCO2\n",
            omega_star_ind_cbam))

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 12: Save the damage-adjusted welfare panel
# ------------------------------------------------------------------------------

cat("[70_welfare_damages] Writing outputs...\n")

# Save the panel as an R object
saveRDS(welfare_net, OUT_RDS)

# ------------------------------------------------------------------------------
# Step 13: Write Table 7, welfare at the headline carbon value
# ------------------------------------------------------------------------------

# Four decimals, with no minus sign on a value that rounds to zero
fmt4 <- function(x) sub("^-(0[.]0+)$", "\\1", sprintf("%.4f", as.numeric(x)))

# Build the country by scenario table at one carbon value
format_welfare_omega_latex <- function(welfare_net_long, omega_value) {
  df_omega <- welfare_net_long %>%
    filter(omega_usd_per_tco2 == omega_value) %>%
    select(exporter_code, scenario, dW_net) %>%
    pivot_wider(names_from = scenario, values_from = dW_net) %>%
    arrange(exporter_code)
  rows <- apply(df_omega, 1, function(r) {
    sprintf("%s & %s & %s & %s \\\\",
            r[["exporter_code"]],
            fmt4(r[["bau_cbam"]]),
            fmt4(r[["bau_fta"]]),
            fmt4(r[["cbam_fta"]]))
  })
  c(
    "\\begin{table}[ht!]",
    "\\centering",
    "\\footnotesize",
    "\\begin{tabular}{lrrr}",
    "\\toprule",
    "\\textbf{Country} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
    "\\midrule",
    rows,
    "\\bottomrule",
    "\\end{tabular}",
    sprintf("\\caption{Welfare net of carbon damages by country and scenario, carbon valued at \\$%d per tonne under source-based attribution. Cells are the real-consumption change of Table~\\ref{tab:welfare} minus the monetized change in the country's own emissions, in per cent (equation~\\ref{eq:3.19}), at \\$%d per tonne of CO\\textsubscript{2}. Attribution is source-based: each country is credited with the global social value of its abated emissions. Countries, scenarios and source: Tables~\\ref{tab:eu_india_aggregate} and~\\ref{tab:welfare}.}",
            omega_value, omega_value),
    sprintf("\\label{tab:welfare_net_omega%d}", omega_value),
    "\\end{table}",
    "")
}

# Save the headline table
writeLines(format_welfare_omega_latex(welfare_net, OMEGA_SCC), OUT_TABLE7_TEX)

# ------------------------------------------------------------------------------
# Step 14: Write Table 8, welfare across the carbon-value grid
# ------------------------------------------------------------------------------

# Build the India and EU table across the grid, marking the headline value
format_welfare_robustness_latex <- function(focus, headline_omega) {
  paper_mark <- function(om) if (om == headline_omega) "$^{\\dagger}$" else ""
  rows <- vapply(seq_len(nrow(focus)), function(i) {
    om  <- as.integer(focus$omega_usd_per_tco2[i])
    ind <- as.numeric(focus$IND[i])
    eu  <- as.numeric(focus$EUN[i])
    sprintf("\\$%d%s & %s & %s \\\\", om, paper_mark(om), fmt4(ind), fmt4(eu))
  }, character(1))
  c(
    "\\begin{table}[ht!]",
    "\\centering",
    "\\footnotesize",
    "\\begin{tabular}{lrr}",
    "\\toprule",
    "\\textbf{Carbon value $\\omega$ (\\$/tCO\\textsubscript{2})} & \\textbf{India} & \\textbf{EU} \\\\",
    "\\midrule",
    rows,
    "\\bottomrule",
    "\\end{tabular}",
    "\\caption{India's and the EU's welfare net of carbon damages under CBAM, by carbon value, under source-based attribution. Cells are the welfare change under BAU-CBAM net of monetized carbon damages, in per cent, under source-based attribution. Carbon values in USD per tonne of CO\\textsubscript{2}: \\$31, \\citet{nordhaus2017revisiting}; \\$48, the French carbon tax \\citep{douenne2020}; \\$80, the EU ETS price; \\$100, its 2023 peak; \\$190, the U.S. EPA central estimate \\citep{epa2023scghg}; \\$270, the France Strat\\'egie 2030 shadow price \\citep{france2019quinet}. $^{\\dagger}$ marks the value of the main analysis. Source: as in Table~\\ref{tab:eu_india_aggregate} and as cited.}",
    "\\label{tab:welfare_net_robustness_cbam}",
    "\\end{table}",
    "")
}

# Save the robustness table
writeLines(format_welfare_robustness_latex(welfare_focus_cbam, OMEGA_SCC), OUT_TABLE8_TEX)

# ------------------------------------------------------------------------------
# Step 15: Report what was produced
# ------------------------------------------------------------------------------

# Report the carbon values used and India's break-even value
message(sprintf(
  "70_welfare_damages: omega grid %s USD/tCO2, India break-even %.2f",
  paste(sort(unique(welfare_net$omega_usd_per_tco2)), collapse = ", "),
  omega_star_ind_cbam
))
