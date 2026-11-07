################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      30_trade_elasticities
# Purpose:     Map the published Caliendo and Parro (2015) elasticities onto
#              the 22 sectors, for the MATLAB solver and for Table A.9
#
# Inputs:      input/cp2015/sigma_concordance.csv
#
# Outputs:     input/matlab_inputs/cp2015_theta_l.xlsx
#              output/tables/tableA9_sigma_estimates.tex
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

# Raw data read by this script
SIGMA_CONC_FILE <- path_input("cp2015", "sigma_concordance.csv")

# Files written by this script
OUT_MATLAB_XLSX <- path_input("matlab_inputs", "cp2015_theta_l.xlsx")
OUT_TABLEA9_TEX <- path_output("tables", "tableA9_sigma_estimates.tex")

# ------------------------------------------------------------------------------
# Step 3: Verify that every input is present
# ------------------------------------------------------------------------------

# Collect the files this script needs
required_files <- c(SIGMA_CONC_FILE)

# Stop with a readable message when an input is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[30_trade_elasticities] Required input not found:\n  %s\n", f))
  }
}

cat("[30_trade_elasticities] All required inputs present.\n")

# Create the output directories when they do not exist
dir.create(path_input("matlab_inputs"), showWarnings = FALSE, recursive = TRUE)
dir.create(path_output("tables"),       showWarnings = FALSE, recursive = TRUE)
dir.create(path_intermediate(), showWarnings = FALSE, recursive = TRUE)

################################################################################
# SECTION: ELASTICITIES
################################################################################

# ------------------------------------------------------------------------------
# Step 4: Read the concordance of the elasticities
# ------------------------------------------------------------------------------

cat("[30_trade_elasticities] Loading the concordance of the elasticities...\n")

# Read the concordance from the CP2015 sectors to the 22 sectors
sigma_conc <- read_csv(SIGMA_CONC_FILE, show_col_types = FALSE)

# Stop when the concordance does not cover the 22 sectors exactly once
stopifnot(nrow(sigma_conc) == N_SECTORS)
stopifnot(all(sigma_conc$sec_id == 1:N_SECTORS))

# ------------------------------------------------------------------------------
# Step 5: Assemble the adopted elasticities
# ------------------------------------------------------------------------------

# Name the substitution elasticity, the trade elasticity and the standard error
sigma_published <- sigma_conc %>%
  mutate(
    sigma_l = sigma_for_manuscript,
    theta_l = theta_for_matlab,
    se      = se_value)

# Retain the columns used by the solver and the manuscript table
sigma_published <- sigma_published %>%
  select(sec_id, our_description, source_method, source_detail,
         sigma_l, theta_l, se, notes)

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 6: Validate the adopted elasticities
# ------------------------------------------------------------------------------

# Stop when any sector lacks an elasticity
stopifnot(!any(is.na(sigma_published$sigma_l)))

# Stop when an elasticity of substitution is not above one
stopifnot(all(sigma_published$sigma_l > 1))

# Stop when the trade elasticity is not the substitution elasticity less one
stopifnot(all(abs(sigma_published$theta_l - (sigma_published$sigma_l - 1)) < 1e-9))

# ------------------------------------------------------------------------------
# Step 7: Export the elasticities for the MATLAB solver
# ------------------------------------------------------------------------------

cat("[30_trade_elasticities] Writing MATLAB-ready theta_l xlsx...\n")

# Keep the sector identifier and the trade elasticity
epsilon_for_matlab <- sigma_published %>%
  transmute(sec_id, epsilon = theta_l)

# Save the trade elasticities for the solver
write_xlsx(epsilon_for_matlab, OUT_MATLAB_XLSX)

# ------------------------------------------------------------------------------
# Step 8: Export the elasticity table for the manuscript
# ------------------------------------------------------------------------------

cat("[30_trade_elasticities] Writing sigma table LaTeX...\n")

# Open the table environment and the header row
latex_lines <- c(
  "\\begin{table}[ht!]",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{rlrr}",
  "\\toprule",
  "\\textbf{Sector} & \\textbf{Industry Description} & \\textbf{$\\hat\\sigma_l$} & \\textbf{SE} \\\\",
  "\\midrule")

# Write one row per sector; a dagger marks the sectors filled by a rule rather
# than read from Table 1, and a dash stands where no standard error is published
for (i in seq_len(nrow(sigma_published))) {
  r <- sigma_published[i, ]
  se_a <- if (is.na(r$se)) "---" else sprintf("%.2f", r$se)
  mark <- if (r$source_method == "direct") "" else "$^{\\dagger}$"
  latex_lines <- c(latex_lines, sprintf(
    "%d & %s & %.2f%s & %s \\\\",
    r$sec_id, gsub("&", "\\\\&", r$our_description),
    r$sigma_l, mark, se_a))
}

# Name the filled sectors and their rules for the caption
rule_names <- c(manuf_mean         = "mean of the manufacturing estimates",
                average            = "mean of Office, Communication and Medical",
                lw2017_calibration = "Larch and Wanner (2017) calibration")
filled <- sigma_published %>% filter(source_method != "direct")
stopifnot(all(filled$source_method %in% names(rule_names)))
filled_groups <- filled %>%
  group_by(source_method) %>%
  summarise(first = min(sec_id), secs = paste(sec_id, collapse = ", "), .groups = "drop") %>%
  arrange(first)
filled_note <- paste(sprintf("%s %s: %s", ifelse(grepl(",", filled_groups$secs), "sectors", "sector"),
                             filled_groups$secs, rule_names[filled_groups$source_method]),
                     collapse = "; ")

# Close the table environment and attach the caption
latex_lines <- c(
  latex_lines,
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  sprintf("\\caption{Elasticities of substitution by industry. $\\hat\\sigma_l$ is the estimated elasticity of substitution for industry $l$; the trade elasticity is $\\hat\\sigma_l - 1$. Values: Table~1 of \\citet{caliendo2015estimates}, 99\\%% sample, mapped to the 22 industries (\\ref{sec:appendix1:elasticities}). SE is the published standard error; --- means none for a value set by rule. $^{\\dagger}$ marks the industries set by rule (%s). Source: \\citet{caliendo2015estimates}, Table~1.}", filled_note),
  "\\label{tab:sigma_estimates}",
  "\\end{table}")

# Save the table file
writeLines(latex_lines, OUT_TABLEA9_TEX)

# ------------------------------------------------------------------------------
# Step 9: Report what was produced
# ------------------------------------------------------------------------------

# Report the number of sectors carried into the solver
message(sprintf(
  "30_trade_elasticities: %d sector elasticities written",
  nrow(sigma_published)
))
