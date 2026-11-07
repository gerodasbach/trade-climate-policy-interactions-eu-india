################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      80_tables
# Purpose:     Write the LaTeX files of Tables 3 to 6, C.10, D.11 and D.12
#
# Inputs:      intermediate/trade_changes.rds
#              intermediate/co2_changes_sector.rds
#              intermediate/welfare_changes.xlsx
#              intermediate/tariffs_IND_EUN.csv
#              input/concordance/sector_conversion_scheme.xlsx
#              input/cp2015/sigma_concordance.csv
#
# Outputs:     output/tables/table3_eu_india_agg.tex
#              output/tables/table4_country_agg.tex
#              output/tables/table5_country_sector_cbam.tex
#              output/tables/table6_welfare_changes.tex
#              output/tables/tableC10_tariff_schedule.tex
#              output/tables/tableD11_industry_concordance.tex
#              output/tables/tableD12_cbam_coverage.tex
#              intermediate/sales_changes_eu_india.rds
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

# Scenario results written by the earlier scripts
IN_TRADE_CHANGES   <- path_intermediate("trade_changes.rds")
IN_CO2_SECTOR      <- path_intermediate("co2_changes_sector.rds")
IN_WELFARE_XLSX    <- path_intermediate("welfare_changes.xlsx")
IN_TARIFFS_IND_EUN <- path_intermediate("tariffs_IND_EUN.csv")

# Concordances that supply the printed industry names
SECTOR_CONV_FILE   <- path_input("concordance", "sector_conversion_scheme.xlsx")
SIGMA_CONC_FILE    <- path_input("cp2015", "sigma_concordance.csv")

# Folder of the table files
OUT_DIR <- path_output("tables")

dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)

# ------------------------------------------------------------------------------
# Step 3: Define the number formatting functions
# ------------------------------------------------------------------------------

# A value that rounds to zero prints without a minus sign
drop_negative_zero <- function(s) sub("^-(0[.]?0*)$", "\\1", s)

# Trade values in million USD, one decimal and a thousands separator
fmt_trade <- function(x) drop_negative_zero(formatC(x, format = "f", digits = 1, big.mark = ","))

# Welfare changes in per cent and ad valorem tariff rates, four decimals
fmt_four <- function(x) drop_negative_zero(formatC(x, format = "f", digits = 4))

# Emissions in million tonnes, two decimals. A non-zero value that would print as 0.00
# prints as <0.01 or >-0.01 instead
fmt_co2 <- function(x) {
  out   <- drop_negative_zero(formatC(x, format = "f", digits = 2))
  small <- x != 0 & abs(x) < 0.005
  out[small & x > 0] <- "$<0.01$"
  out[small & x < 0] <- "$>-0.01$"
  out
}

# ------------------------------------------------------------------------------
# Step 4: Define the LaTeX row and file writers
# ------------------------------------------------------------------------------

# Table rows with a label, three trade columns and three emission columns
row_trade_co2 <- function(label, df) {
  sprintf("%s & %s & %s & %s & %s & %s & %s \\\\",
          label,
          fmt_trade(df$Trade_BAU_CBAM),
          fmt_trade(df$Trade_BAU_FTA),
          fmt_trade(df$Trade_CBAM_FTA),
          fmt_co2(df$CO2_BAU_CBAM),
          fmt_co2(df$CO2_BAU_FTA),
          fmt_co2(df$CO2_CBAM_FTA))
}

# Write one table file and report the path
write_tex <- function(lines, filename) {
  path <- file.path(OUT_DIR, filename)
  writeLines(lines, path)
  cat(sprintf("[80_tables]   wrote %s\n", path))
}

################################################################################
# SECTION: TRADE AND EMISSION AGGREGATES
################################################################################

# ------------------------------------------------------------------------------
# Step 5: Read and join the bilateral trade and emission panels
# ------------------------------------------------------------------------------

cat("[80_tables] Adding up the trade and emission changes...\n")

# Keep the three trade changes and name the scenario columns
trade_changes <- readRDS(IN_TRADE_CHANGES) %>%
  select(exporter_code, importer_code, sec_id,
         Trade_BAU_CBAM = bau_cbam_absolute_change,
         Trade_BAU_FTA  = bau_fta_absolute_change,
         Trade_CBAM_FTA = cbam_fta_absolute_change)

# Do the same for the emissions embodied in those flows
co2_changes <- readRDS(IN_CO2_SECTOR) %>%
  select(exporter_code, importer_code, sec_id,
         CO2_BAU_CBAM = co2_bau_cbam_absolute_change,
         CO2_BAU_FTA  = co2_bau_fta_absolute_change,
         CO2_CBAM_FTA = co2_cbam_fta_absolute_change)

# Stop when either panel is not the full bilateral sector set
stopifnot(nrow(trade_changes) == length(COUNTRIES_28)^2 * N_SECTORS,
          nrow(co2_changes)   == length(COUNTRIES_28)^2 * N_SECTORS)

# One panel with the six columns the tables print
changes <- trade_changes %>%
  left_join(co2_changes, by = c("exporter_code", "importer_code", "sec_id"))

# ------------------------------------------------------------------------------
# Step 6: Aggregate the bilateral EUN-IND flows
# ------------------------------------------------------------------------------

# Keep the two directions of EU-India trade and sum over sectors, one row per direction
bilateral <- changes %>%
  filter((exporter_code == "EUN" & importer_code == "IND") |
           (exporter_code == "IND" & importer_code == "EUN")) %>%
  group_by(exporter_code, importer_code) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop")

# ------------------------------------------------------------------------------
# Step 7: Aggregate the home market flows
# ------------------------------------------------------------------------------

# Keep what each of the two economies sells to itself and sum over sectors, one row per economy
home <- changes %>%
  filter((exporter_code == "EUN" & importer_code == "EUN") |
           (exporter_code == "IND" & importer_code == "IND")) %>%
  group_by(exporter_code) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop")

# ------------------------------------------------------------------------------
# Step 8: Aggregate every exporter's sales into the EU and India
# ------------------------------------------------------------------------------

# Keep all flows whose destination is the EU or India, one row per exporter and sector
sales_eu_ind_sector <- changes %>%
  filter(importer_code %in% c("EUN", "IND")) %>%
  group_by(exporter_code, sec_id) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop")

# Sum over sectors, leaving one row per exporter
sales_eu_ind <- sales_eu_ind_sector %>%
  group_by(exporter_code) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop")

# Stop when the exporter dimension is not the full country set
stopifnot(nrow(sales_eu_ind) == length(COUNTRIES_28))

# ------------------------------------------------------------------------------
# Step 9: Save the country totals for Figures 7 and 8
# ------------------------------------------------------------------------------

# Read again by 90_figures.R
saveRDS(sales_eu_ind, path_intermediate("sales_changes_eu_india.rds"))

################################################################################
# SECTION: INDUSTRY GROUP SOURCE DATA
################################################################################

# ------------------------------------------------------------------------------
# Step 10: Split the sectors into CBAM and non-CBAM groups
# ------------------------------------------------------------------------------

cat("[80_tables] Building table5 source data...\n")

# Label the exporter, keep the four CBAM sectors, pool the other eighteen and sum
t5_groups <- sales_eu_ind_sector %>%
  mutate(
    exporter_group = case_when(
      exporter_code == "EUN" ~ "EU",
      exporter_code == "IND" ~ "India",
      TRUE                   ~ "Other"),
    industry_group = ifelse(sec_id %in% CBAM_SECTORS, as.character(sec_id), "Non-CBAM")) %>%
  group_by(exporter_group, industry_group) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop")

# ------------------------------------------------------------------------------
# Step 11: Add the CBAM and all-exporter totals
# ------------------------------------------------------------------------------

# The four CBAM sectors pooled, per exporter
cbam_per_exporter <- t5_groups %>%
  filter(industry_group %in% as.character(CBAM_SECTORS)) %>%
  group_by(exporter_group) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop") %>%
  mutate(industry_group = "CBAM")

# The same pooled across all exporters
cbam_global <- cbam_per_exporter %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum)) %>%
  mutate(exporter_group = "All Exporters", industry_group = "CBAM")

# Every exporter pooled, per industry group
sum_industry <- t5_groups %>%
  group_by(industry_group) %>%
  summarise(across(Trade_BAU_CBAM:CO2_CBAM_FTA, sum), .groups = "drop") %>%
  mutate(exporter_group = "All Exporters")

# Stack the detail rows and the three sets of totals
t5 <- bind_rows(t5_groups, cbam_per_exporter, cbam_global, sum_industry)

################################################################################
# SECTION: MANUSCRIPT TABLES
################################################################################

# ------------------------------------------------------------------------------
# Step 12: Table 3, EU-India aggregate
# ------------------------------------------------------------------------------

cat("[80_tables] Writing table3...\n")

# The three blocks the table reports, bilateral, home market and overall
bilateral_eu  <- bilateral %>% filter(exporter_code == "EUN", importer_code == "IND")
bilateral_ind <- bilateral %>% filter(exporter_code == "IND", importer_code == "EUN")
home_eu       <- home %>% filter(exporter_code == "EUN")
home_ind      <- home %>% filter(exporter_code == "IND")
overall_eu    <- sales_eu_ind %>% filter(exporter_code == "EUN")
overall_ind   <- sales_eu_ind %>% filter(exporter_code == "IND")

# The closing row adds the two economies together
both <- overall_eu %>%
  bind_rows(overall_ind) %>%
  summarise(across(where(is.numeric), sum))

table3_lines <- c(
  "\\begin{table*}[ht!]",
  "\\centering",
  "\\footnotesize",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{lrrr|rrr}",
  "\\toprule",
  "\\textbf{Exporter} & \\multicolumn{3}{c}{\\textbf{Trade Changes}} & \\multicolumn{3}{c}{\\textbf{CO\\textsubscript{2} Emission Changes}} \\\\",
  "\\cmidrule(lr){2-4} \\cmidrule(lr){5-7}",
  " & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
  "\\midrule",
  "\\multicolumn{7}{c}{\\textbf{Exports to the partner: EU to India, India to the EU}} \\\\",
  "\\midrule",
  row_trade_co2("EU", bilateral_eu),
  row_trade_co2("India", bilateral_ind),
  "\\midrule",
  "\\multicolumn{7}{c}{\\textbf{Home-market sales}} \\\\",
  "\\midrule",
  row_trade_co2("EU", home_eu),
  row_trade_co2("India", home_ind),
  "\\midrule[\\heavyrulewidth]",
  "\\multicolumn{7}{c}{\\textbf{Sales into the EU and India together}} \\\\",
  "\\midrule",
  row_trade_co2("EU", overall_eu),
  row_trade_co2("India", overall_ind),
  "\\midrule[\\heavyrulewidth]",
  row_trade_co2("\\textbf{Both}", both),
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{Trade and embodied CO\\textsubscript{2} changes between the EU and India, by scenario. Cells are general-equilibrium changes from the balanced 2014 baseline: trade in million 2014 USD, embodied CO\\textsubscript{2} in million tonnes. In the first block, the EU row is EU exports to India and the India row Indian exports to the EU; in the second, each economy's sales to itself; in the third, the sum of the two, that is, each economy's sales into the EU and India together, not its sales to the world. Both sums the two economies. Scenarios: Section~\\ref{sec:RPM:P}; CBAM $\\times$ FTA is measured from the CBAM equilibrium. Embodied CO\\textsubscript{2} is sales times the exporter's fixed emission intensity. $<0.01$ and $>-0.01$ mark changes smaller than 0.01~Mt. Source: author's computations from OECD ICIO and TECO2, 2021 editions, 2014 data.}",
  "\\label{tab:eu_india_aggregate}",
  "\\end{table*}")

write_tex(table3_lines, "table3_eu_india_agg.tex")

# ------------------------------------------------------------------------------
# Step 13: Table 4, country-level aggregate
# ------------------------------------------------------------------------------

cat("[80_tables] Writing table4...\n")

# A world row that sums every exporter
world_row <- sales_eu_ind %>%
  summarise(across(where(is.numeric), sum))

table4_lines <- c(
  "\\begin{table}[ht!]",
  "\\footnotesize",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{lrrr|rrr}",
  "\\toprule",
  "\\textbf{Exporter} & \\multicolumn{3}{c}{\\textbf{Trade Changes}} & \\multicolumn{3}{c}{\\textbf{CO\\textsubscript{2} Emission Changes}} \\\\",
  "\\cmidrule(lr){2-4} \\cmidrule(lr){5-7}",
  " & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
  "\\midrule",
  row_trade_co2(sales_eu_ind$exporter_code, sales_eu_ind),
  "\\midrule[\\heavyrulewidth]",
  row_trade_co2("\\textbf{World}", world_row),
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{Changes in sales into the EU and India and in embodied CO\\textsubscript{2}, by exporter and scenario. Cells are each exporter's changes in its sales into the EU and into India together, not in its sales to the world, from the balanced 2014 baseline, in million 2014 USD and million tonnes of CO\\textsubscript{2}; for EUN and IND these sales include the home market. Exporters are ISO3 codes, EUN the EU, ROW the rest of the world; World sums all. Scenarios, symbols and source as in Table~\\ref{tab:eu_india_aggregate}.}",
  "\\label{tab:country_aggregate}",
  "\\end{table}")

write_tex(table4_lines, "table4_country_agg.tex")

# ------------------------------------------------------------------------------
# Step 14: Table 5, exporter by industry group
# ------------------------------------------------------------------------------

cat("[80_tables] Writing table5...\n")

# Printed names for the four CBAM sectors
cbam_sector_name <- c("10" = "Chemicals",
                      "13" = "Cement",
                      "14" = "Basic metals",
                      "15" = "Fabricated metal products")

# Attach the printed names, falling back to the group label
t5 <- t5 %>%
  mutate(industry_label = coalesce(cbam_sector_name[industry_group], industry_group))

# The rows of one industry group: EU, India and all exporters, as in the manuscript
rows_t5 <- function(group) {
  r <- t5 %>% filter(industry_group == group)
  r <- r[match(c("EU", "India", "All Exporters"), r$exporter_group), ]
  row_trade_co2(paste(r$exporter_group, "&", r$industry_label), r)
}

table5_lines <- c(
  "\\begin{table*}[ht!]",
  "\\footnotesize",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{llrrr|rrr}",
  "\\toprule",
  "\\textbf{Exporter} & \\textbf{Industry} & \\multicolumn{3}{c}{\\textbf{Trade Changes}} & \\multicolumn{3}{c}{\\textbf{CO\\textsubscript{2} Emission Changes}} \\\\",
  "\\cmidrule(lr){3-5} \\cmidrule(lr){6-8}",
  " & & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
  "\\midrule",
  rows_t5("CBAM"),
  "\\midrule",
  rows_t5("Non-CBAM"),
  "\\midrule[\\heavyrulewidth]",
  "\\multicolumn{8}{c}{\\textbf{CBAM Industries}} \\\\",
  "\\midrule",
  rows_t5("10"),
  "\\midrule",
  rows_t5("13"),
  "\\midrule",
  rows_t5("14"),
  "\\midrule",
  rows_t5("15"),
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{Changes in sales into the EU and India and in embodied CO\\textsubscript{2}, by industry group and scenario. Cells as in Table~\\ref{tab:country_aggregate}: each exporter's changes in its sales into the EU and into India together. The upper panel splits each exporter's sales into the four CBAM-covered industries and the rest; the lower panel reports the four one by one. All Exporters sums the 27 economies and the rest of the world. Scenarios, symbols and source as in Table~\\ref{tab:eu_india_aggregate}.}",
  "\\label{tab:country_sector_cbam}",
  "\\end{table*}")

write_tex(table5_lines, "table5_country_sector_cbam.tex")

# ------------------------------------------------------------------------------
# Step 15: Table 6, welfare changes
# ------------------------------------------------------------------------------

cat("[80_tables] Writing table6...\n")

# Read the welfare changes
welfare <- read_excel(IN_WELFARE_XLSX)

# Stop when the welfare frame is not the full country set
stopifnot(nrow(welfare) == length(COUNTRIES_28))

# One row per country, three scenario columns
welfare_body <- sprintf("%s & %s & %s & %s \\\\",
                        welfare$exporter_code,
                        fmt_four(welfare$welfare_bau_cbam),
                        fmt_four(welfare$welfare_bau_fta),
                        fmt_four(welfare$welfare_cbam_fta))

table6_lines <- c(
  "\\begin{table}[ht!]",
  "\\centering",
  "\\footnotesize",
  "\\begin{tabular}{lrrr}",
  "\\toprule",
  "\\textbf{Country} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
  "\\midrule",
  welfare_body,
  "\\bottomrule",
  "\\end{tabular}",
  "\\caption{Welfare change by country and scenario. Cells are the change in real consumption from the baseline of Table~\\ref{tab:eu_india_aggregate}, in per cent (Section~\\ref{sec:model:welfare}), tariff revenue rebated to the household. Countries are ISO3 codes, EUN the EU, ROW the rest of the world. Scenarios and source as in Table~\\ref{tab:eu_india_aggregate}.}",
  "\\label{tab:welfare}",
  "\\end{table}")

write_tex(table6_lines, "table6_welfare_changes.tex")

# ------------------------------------------------------------------------------
# Step 16: Table C.10, tariff schedule
# ------------------------------------------------------------------------------

cat("[80_tables] Writing tableC10...\n")

# The printed names of the 22 industries, also used by Tables D.11 and D.12
industry_names <- read.csv(SIGMA_CONC_FILE) %>%
  select(sec_id, our_description)

# Read the EU tariff schedule on Indian goods and attach the industry names
tariffs <- read.csv(IN_TARIFFS_IND_EUN) %>%
  left_join(industry_names, by = "sec_id")

# Stop when the schedule is not one row per sector
stopifnot(nrow(tariffs) == N_SECTORS)

# One row per sector, baseline then the three policy scenarios
tariff_body <- sprintf("%d & %s & %s & %s & %s & %s \\\\",
                       tariffs$sec_id,
                       tariffs$our_description,
                       fmt_four(tariffs$TEDR_tariffs),
                       fmt_four(tariffs$cbam_tariff),
                       fmt_four(tariffs$FTA_tariff),
                       fmt_four(tariffs$FTA_cbam_tariff))

tariff_lines <- c(
  "\\begin{table}[ht!]",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{rlrrrr}",
  "\\toprule",
  "\\textbf{Sector} & \\textbf{Industry Description} & \\multicolumn{4}{c}{\\textbf{Policy Scenario}} \\\\",
  "\\cmidrule(lr){3-6}",
  " & & \\textbf{BAU} & \\textbf{BAU-CBAM} & \\textbf{BAU-FTA} & \\textbf{CBAM $\\times$ FTA} \\\\",
  "\\midrule",
  tariff_body,
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{Tariff rates applied by the EU on imports from India, by industry and scenario. Cells are the EU's ad valorem rate on imports from India, averaged over the HS6 lines India sold, as a fraction. BAU is the 2014 applied rate with GSP preferences. BAU-CBAM adds the CBAM charge ad valorem at the carbon prices of 1 April 2023 in the four covered industries. BAU-FTA applies Scenario~1c of \\citet{gallina2020}; CBAM $\\times$ FTA both. Source: TRAINS via WITS; World Bank Carbon Pricing Dashboard; author's computations.}",
  "\\label{tab:tariff_schedule}",
  "\\end{table}")

write_tex(tariff_lines, "tableC10_tariff_schedule.tex")

# ------------------------------------------------------------------------------
# Step 17: Table D.11, industry concordance
# ------------------------------------------------------------------------------

cat("[80_tables] Writing tableD11...\n")

# Collect the ISIC codes of each of the 22 sectors and attach the industry names
industry_concordance <- read_excel(SECTOR_CONV_FILE, sheet = "R") %>%
  group_by(sec_id) %>%
  summarise(isic_codes = paste(sort(unique(TEDR_exporter_industry_code_agg)),
                               collapse = "; "),
            .groups = "drop") %>%
  mutate(isic_codes = gsub("(\\d+)T(\\d+)", "\\1--\\2", isic_codes)) %>%
  left_join(industry_names, by = "sec_id")

# Stop when the concordance is not one row per sector
stopifnot(nrow(industry_concordance) == N_SECTORS)

# Sector 22 pools the services, so its code list is a multirow block
SEC22_CHUNKS <- c(
  "09; 35; 36--39; 41--43;",
  "45--47; 49; 50; 51; 52;",
  "53; 55--56; 58--60;",
  "61; 62--63; 64--66;",
  "68; 69--75; 77--82;",
  "84; 85; 86--88;",
  "90--93; 94--96")
N_CHUNKS_22 <- length(SEC22_CHUNKS)

# One row per sector, then the multirow block of sector 22
sectors_1_21 <- industry_concordance %>% filter(sec_id != 22)
sector_22    <- industry_concordance %>% filter(sec_id == 22)
tableD11_body <- c(
  sprintf("%d & %s & %s \\\\",
          sectors_1_21$sec_id,
          sectors_1_21$our_description,
          sectors_1_21$isic_codes),
  sprintf("\\multirow{%d}{*}{%d} & \\multirow{%d}{*}{%s} & %s \\\\",
          N_CHUNKS_22, sector_22$sec_id, N_CHUNKS_22,
          sector_22$our_description, SEC22_CHUNKS[1]),
  sprintf(" &  & %s \\\\", SEC22_CHUNKS[-1]))

tableD11_lines <- c(
  "\\begin{table}[ht!]",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{rll}",
  "\\toprule",
  "\\textbf{Sector} & \\textbf{Industry Description} & \\textbf{ISIC Rev. 4 codes} \\\\",
  "\\midrule",
  tableD11_body,
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{Concordance from the 22 industries to ISIC Rev.~4. Each row lists the ISIC Rev.~4 divisions of one industry. The OECD BTDIxE key maps HS6 codes to these divisions. Source: OECD ICIO; the 22-industry scheme is the author's.}",
  "\\label{tab:industry_concordance}",
  "\\end{table}")

write_tex(tableD11_lines, "tableD11_industry_concordance.tex")

# ------------------------------------------------------------------------------
# Step 18: Table D.12, CBAM coverage
# ------------------------------------------------------------------------------

cat("[80_tables] Writing tableD12...\n")

# Pair each CBAM sector with the CN and HS chapters Annex I actually covers
cbam_coverage <- data.frame(
  sec_id = CBAM_SECTORS,
  cbam_cn = c(
    "Fertilisers (HS 2808, 2814, 2834, 3102, 3105), hydrogen (HS 2804)",
    "Cement (HS 2523)",
    "Iron and steel (HS Ch.~72--73), aluminium (HS Ch.~76)",
    "Selected fabricated-metal lines per Annex I")) %>%
  left_join(industry_names, by = "sec_id")

# One row per CBAM sector
tableD12_body <- sprintf("%d & %s & %s \\\\",
                         cbam_coverage$sec_id,
                         cbam_coverage$our_description,
                         cbam_coverage$cbam_cn)

tableD12_lines <- c(
  "\\begin{table}[ht!]",
  "\\centering",
  "\\resizebox{\\textwidth}{!}{%",
  "\\begin{tabular}{rll}",
  "\\toprule",
  "\\textbf{Sector} & \\textbf{Industry Description} & \\textbf{CBAM coverage (CN/HS codes)} \\\\",
  "\\midrule",
  tableD12_body,
  "\\bottomrule",
  "\\end{tabular}%",
  "}",
  "\\caption{CBAM coverage of the four covered industries. The last column lists the Annex~I headings of Regulation (EU) 2023/956 in each industry. An industry counts as covered when any of its lines is; its covered trade share is in Section~\\ref{sec:discussion:limitations} and \\ref{sec:appendix3}. Of the 284 Annex~I lines, 281 fall in these four industries; iron ores and kaolin clays fall in mining, electricity is not modelled. Source: Annex~I of the Regulation; the 22-industry scheme is the author's.}",
  "\\label{tab:cbam_coverage}",
  "\\end{table}")

write_tex(tableD12_lines, "tableD12_cbam_coverage.tex")

################################################################################
# SECTION: CLOSING
################################################################################

# ------------------------------------------------------------------------------
# Step 19: Report what was produced
# ------------------------------------------------------------------------------

# Report the country coverage and the world totals the tables print
message(sprintf(
  "80_tables: 7 tables, %d exporters, world trade change %.1f / %.1f / %.1f m USD",
  nrow(sales_eu_ind),
  sum(sales_eu_ind$Trade_BAU_CBAM),
  sum(sales_eu_ind$Trade_BAU_FTA),
  sum(sales_eu_ind$Trade_CBAM_FTA)
))
