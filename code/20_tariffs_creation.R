################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      20_tariffs_creation
# Purpose:     Build the four counterfactual tariff schedules, BAU, BAU-CBAM,
#              BAU-FTA and CBAM-FTA, as MATLAB ready matrices
#
# Inputs:      input/trains/MFN_H2_data.csv, MFN_H3_data.csv, MFN_H4_data.csv
#              input/trains/WITS_countrycodes.xlsx
#              input/trains/wits_query/ (WITS Advanced Query exports, 27 reporters)
#              input/trains/eu_gsp_2014/ (EU GSP schedule of 2014 and its legal tables)
#              input/concordance/sector_conversion_scheme.xlsx
#              input/icio/ICIO2021_2014.csv
#              input/teco2/prod_co2.RDS
#              input/ets/carbon_prices_2023.csv
#              intermediate/concordance_22sectors.rds
#
# Outputs:     input/matlab_inputs/tariffs_bau.csv
#              input/matlab_inputs/tariffs_fta.csv
#              input/matlab_inputs/tariffs_cbam.csv
#              input/matlab_inputs/tariffs_cbam_fta.csv
#              intermediate/TEDR_tariffs.rds
#              intermediate/co2_bau_cbam.rds
#              intermediate/tariffs_IND_EUN.csv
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
MFN_H2_FILE         <- path_input("trains", "MFN_H2_data.csv")
MFN_H3_FILE         <- path_input("trains", "MFN_H3_data.csv")
MFN_H4_FILE         <- path_input("trains", "MFN_H4_data.csv")
WITS_CODES_FILE     <- path_input("trains", "WITS_countrycodes.xlsx")
WITS_QUERY_DIR      <- path_input("trains", "wits_query")
GSP_SCHEDULE_FILE   <- path_input("trains", "eu_gsp_2014", "wits_api_EUN_2014_A34_reported.xml")
GSP_SECTIONS_FILE   <- path_input("trains", "eu_gsp_2014", "gsp_sections_chapters.csv")
GSP_GRADUATION_FILE <- path_input("trains", "eu_gsp_2014", "gsp_graduation_2014_2016.csv")
GSP_STATUS_FILE     <- path_input("trains", "eu_gsp_2014", "gsp_status_2014_model_economies.csv")
SECTOR_CONV_FILE    <- path_input("concordance", "sector_conversion_scheme.xlsx")
ICIO_FILE           <- path_input("icio", "ICIO2021_2014.csv")
TECO2_FILE          <- path_input("teco2", "prod_co2.RDS")
CARBON_PRICE_FILE   <- path_input("ets", "carbon_prices_2023.csv")
CONCORDANCE_RDS     <- path_intermediate("concordance_22sectors.rds")

# Files written by this script
OUT_TARIFFS_BAU      <- path_input("matlab_inputs", "tariffs_bau.csv")
OUT_TARIFFS_FTA      <- path_input("matlab_inputs", "tariffs_fta.csv")
OUT_TARIFFS_CBAM     <- path_input("matlab_inputs", "tariffs_cbam.csv")
OUT_TARIFFS_CBAM_FTA <- path_input("matlab_inputs", "tariffs_cbam_fta.csv")
OUT_TEDR_RDS         <- path_intermediate("TEDR_tariffs.rds")
OUT_CO2_BAU_CBAM_RDS <- path_intermediate("co2_bau_cbam.rds")

# ------------------------------------------------------------------------------
# Step 3: Declare the country and sector groupings
# ------------------------------------------------------------------------------

# Sample countries that are neither ROW nor EU members
NON_ROW_27 <- c("ARG", "COL", "CRI", "KAZ", "MAR", "PER", "SAU",
                "THA", "VNM", "NZL", "ZAF")
NON_EUN_27 <- c("AUS", "BRA", "CAN", "CHE", "CHN", "IDN", "IND",
                "JPN", "KOR", "MEX", "NOR", "RUS", "TUR", "TWN", "USA")

# The 28 model economies in the row and column order of the solver matrices, and the 27 with own
# schedules
MODEL_COUNTRIES      <- sort(COUNTRIES_28)
IDENTIFIED_ECONOMIES <- setdiff(MODEL_COUNTRIES, "ROW")

# The four CBAM covered industries: chemicals, cement, basic and fabricated metals
CBAM_SECTOR_IDS <- CBAM_SECTORS

# The services and electricity bundle carries no customs tariff
SERVICES_SECTOR_ID <- 22

# Model economies outside the scope of CBAM under Annex III of Regulation 2023/956
CBAM_EXEMPT <- c("NOR", "CHE")

# WITS codes: the European Union reports as one customs territory, and Germany stands for it as
# partner
WITS_EU_REPORTER <- "918"
WITS_EU_PARTNER  <- "276"

# WITS prints rates to two decimals, so a rate rebuilt from a schedule may differ from WITS's by
# 0.005 points
WITS_ROUNDING_TOLERANCE <- 0.0051

# ------------------------------------------------------------------------------
# Step 4: Verify that every input is present
# ------------------------------------------------------------------------------

# Collect the files this script needs
required_files <- c(
  MFN_H2_FILE, MFN_H3_FILE, MFN_H4_FILE, WITS_CODES_FILE,
  GSP_SCHEDULE_FILE, GSP_SECTIONS_FILE, GSP_GRADUATION_FILE, GSP_STATUS_FILE,
  SECTOR_CONV_FILE, ICIO_FILE, TECO2_FILE,
  CARBON_PRICE_FILE, CONCORDANCE_RDS
)

# Stop with a readable message when an input is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[20_tariffs_creation] Required input not found:\n  %s\n", f),
         "Please verify input/ is fully populated. See the README, Data Availability.")
  }
}

# Stop when the WITS query exports are absent
wits_query_files <- list.files(WITS_QUERY_DIR, pattern = "\\.csv$", full.names = TRUE)
if (length(wits_query_files) == 0) {
  stop("[20_tariffs_creation] WITS query directory missing or empty: ",
       WITS_QUERY_DIR)
}

cat("[20_tariffs_creation] All required inputs present.\n")

################################################################################
# SECTION: MFN TARIFFS
################################################################################

# ------------------------------------------------------------------------------
# Step 5: Read the TRAINS tariff files
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Loading TRAINS MFN tariffs (H2 + H3 + H4)...\n")

# Read the three HS nomenclature vintages, all columns as character
mfn_h2 <- read_csv(MFN_H2_FILE, col_types = cols(.default = "c"))
mfn_h3 <- read_csv(MFN_H3_FILE, col_types = cols(.default = "c"))
mfn_h4 <- read_csv(MFN_H4_FILE, col_types = cols(.default = "c"))

# Retain the reporter, year, product and tariff columns
mfn_keep_cols <- c("NomenCode", "Reporter_ISO_N", "Year", "ProductCode", "SimpleAverage")
mfn_h2 <- mfn_h2[, mfn_keep_cols]
mfn_h3 <- mfn_h3[, mfn_keep_cols]
mfn_h4 <- mfn_h4[, mfn_keep_cols]

# Stack the three vintages
mfn_data <- rbind(mfn_h2, mfn_h3, mfn_h4)

cat(sprintf("[20_tariffs_creation] Loading %d WITS query export(s)...\n", length(wits_query_files)))

# Read one WITS query export: one row per reporter, partner, HS6 line
# and duty type, for the lines the partner exported to the reporter;
# the simple average runs over the national lines inside the HS6 line
read_wits_query <- function(p) {
  read_csv(p, locale = locale(encoding = "latin1"),
           col_types = cols(.default = "c")) %>%
    transmute(Reporter_ISO_N = Reporter,
              Partner_ISO_N  = Partner,
              HS6            = Product,
              tariff_year    = as.integer(`Tariff Year`),
              nomenclature   = `Native Nomen`,
              duty_type      = DutyType,
              rate           = as.numeric(`Simple Average`))
}

# Stack the exports; a reporter downloaded twice appears once
wits_query <- bind_rows(lapply(wits_query_files, read_wits_query)) %>%
  distinct()

# Stop on a duty type other than the applied (AHS) and MFN rates
stopifnot(all(wits_query$duty_type %in% c("AHS", "MFN")))

# ------------------------------------------------------------------------------
# Step 6: Attach the WITS country codes
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Padding and merging WITS country codes...\n")

# Read the WITS reporter code table
WITS_countrycodes <- read_excel(WITS_CODES_FILE, sheet = "Sheet1")

# Pad two digit reporter codes to three digits
WITS_countrycodes <- WITS_countrycodes %>%
  mutate(Reporter_ISO_N = ifelse(
    nchar(as.character(Reporter_ISO_N)) == 2,
    str_pad(as.character(Reporter_ISO_N), width = 3, pad = "0"),
    as.character(Reporter_ISO_N)))

# Pad one digit reporter codes to three digits
WITS_countrycodes <- WITS_countrycodes %>%
  mutate(Reporter_ISO_N = ifelse(
    nchar(as.character(Reporter_ISO_N)) == 1,
    str_pad(as.character(Reporter_ISO_N), width = 3, pad = "0"),
    as.character(Reporter_ISO_N)))

# Merge the ISO3 codes onto the MFN records and drop the columns no longer needed
mfn_data <- merge(mfn_data, WITS_countrycodes, by = "Reporter_ISO_N") %>%
  na.omit() %>%
  subset(select = -c(Reporter_ISO_N, NomenCode, CountryName))

# Rename the product column to the project convention
colnames(mfn_data)[colnames(mfn_data) == "ProductCode"] <- "HS6"

# Convert the tariff rate to numeric
mfn_data$SimpleAverage <- as.numeric(mfn_data$SimpleAverage)

# The query's reporter is the importer and its partner the exporter; Germany stands for the European
# Union
stopifnot(identical(WITS_countrycodes$importer_code[WITS_countrycodes$Reporter_ISO_N == WITS_EU_REPORTER], "EUN"))
wits_query <- wits_query %>%
  left_join(WITS_countrycodes %>% select(Reporter_ISO_N, importer_code),
            by = "Reporter_ISO_N") %>%
  left_join(WITS_countrycodes %>%
              select(Partner_ISO_N = Reporter_ISO_N, exporter_code = importer_code),
            by = "Partner_ISO_N") %>%
  mutate(exporter_code = ifelse(Partner_ISO_N == WITS_EU_PARTNER, "EUN", exporter_code))

# ------------------------------------------------------------------------------
# Step 7: Keep one tariff year per reporter
# ------------------------------------------------------------------------------

# Each reporter's schedule is its 2014 schedule, or its latest earlier one where WITS holds none for
# 2014
reporter_years <- wits_query %>%
  filter(tariff_year <= BASE_YEAR) %>%
  group_by(importer_code) %>%
  summarise(tariff_year = max(tariff_year), .groups = "drop")

# Keep the rows of that year
wits_query <- wits_query %>%
  inner_join(reporter_years, by = c("importer_code", "tariff_year"))

# Stop when a reporter is not one of the 27 identified economies, or one of them has no schedule
stopifnot(all(wits_query$importer_code %in% IDENTIFIED_ECONOMIES))
missing_reporters <- setdiff(IDENTIFIED_ECONOMIES, unique(wits_query$importer_code))
if (length(missing_reporters) > 0) {
  stop("[20_tariffs_creation] No WITS query schedule for: ",
       paste(missing_reporters, collapse = ", "), ". See the README, tariff data.")
}

# Keep the partners among the 27 economies, never the reporter itself
wits_query <- wits_query %>%
  filter(exporter_code %in% IDENTIFIED_ECONOMIES, exporter_code != importer_code)

# Stop when a line is reported twice for the same reporter, partner and duty type
stopifnot(!any(duplicated(wits_query[, c("importer_code", "exporter_code", "HS6", "duty_type")])))

# Report the tariff year and nomenclature of every schedule
schedule_info <- wits_query %>%
  distinct(importer_code, tariff_year, nomenclature) %>%
  arrange(importer_code)
stopifnot(!any(duplicated(schedule_info$importer_code)))
cat("[20_tariffs_creation]   schedules (importer: year, nomenclature):",
    paste(sprintf("%s: %d %s", schedule_info$importer_code, schedule_info$tariff_year,
                  schedule_info$nomenclature), collapse = ", "), "\n")

# ------------------------------------------------------------------------------
# Step 8: Attach the 22 sector identifiers
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Mapping HS6 lines to the 22 sectors...\n")

# Read the concordance built by 10_data_creation.R, one sector per HS6 line
CBAM_sector_table <- readRDS(CONCORDANCE_RDS)
hs6_sector <- CBAM_sector_table %>%
  distinct(HS6, sec_id)
stopifnot(!any(duplicated(hs6_sector$HS6)))

# Report the query lines the concordance does not place, codes of older HS revisions among them
unplaced <- wits_query %>%
  filter(!(HS6 %in% hs6_sector$HS6)) %>%
  distinct(importer_code, HS6) %>%
  count(importer_code, name = "n_lines")
if (nrow(unplaced) > 0) {
  cat("[20_tariffs_creation]   HS6 lines without a sector (importer: lines):",
      paste(sprintf("%s: %d", unplaced$importer_code, unplaced$n_lines), collapse = ", "), "\n")
}

# The services and electricity bundle carries no tariff, so its lines are left out
hs6_sector <- hs6_sector %>%
  filter(sec_id != SERVICES_SECTOR_ID)

# Map the query lines and the MFN lines to their sectors
wits_lines <- wits_query %>%
  inner_join(hs6_sector, by = "HS6")
mfn_tedr <- mfn_data %>%
  inner_join(hs6_sector, by = "HS6")

# ------------------------------------------------------------------------------
# Step 9: Recode importers outside the sample to Rest of World
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Recoding non-sample importers to ROW...\n")

# Flag the EU, the non-ROW sample and the non-EU sample importers
mfn_tedr <- mfn_tedr %>%
  mutate(
    EUN    = ifelse(importer_code == "EUN",        1, 0),
    nonROW = ifelse(importer_code %in% NON_ROW_27, 1, 0),
    nonEUN = ifelse(importer_code %in% NON_EUN_27, 1, 0)
  )

# Assign every remaining importer to Rest of World
mfn_tedr <- mfn_tedr %>%
  mutate(importer_code = ifelse(
    nonEUN != 1 & nonROW != 1 & EUN != 1, "ROW", importer_code))

# The bulk MFN schedules serve the Rest of World only; the 27 economies come from the WITS query
# exports
mfn_tedr <- mfn_tedr %>%
  filter(importer_code == "ROW")

# Stop when a Rest of World schedule is not from 2014
stopifnot(all(mfn_tedr$Year == as.character(BASE_YEAR)))

################################################################################
# SECTION: BAU SCHEDULE
################################################################################

# ------------------------------------------------------------------------------
# Step 10: Aggregate the MFN tariffs to importer and sector level
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Aggregating MFN tariffs to sec_id x importer level...\n")

# One MFN rate per importer and line: the 27 economies from the MFN rows of the WITS query exports
mfn_lines <- wits_lines %>%
  filter(duty_type == "MFN") %>%
  group_by(importer_code, HS6, sec_id) %>%
  summarise(n_rates  = n_distinct(rate[!is.na(rate)]),
            mfn_line = mean(rate, na.rm = TRUE),
            .groups = "drop") %>%
  mutate(mfn_line = ifelse(is.nan(mfn_line), NA_real_, mfn_line))

# Stop when an importer reports two MFN rates for one line
stopifnot(all(mfn_lines$n_rates <= 1))

# The Rest of World: the mean over its reporters of each line's MFN rate
mfn_lines_row <- mfn_tedr %>%
  group_by(importer_code, HS6, sec_id) %>%
  summarise(mfn_line = mean(SimpleAverage, na.rm = TRUE), .groups = "drop")

# Stack the 27 economies and the Rest of World
mfn_lines <- bind_rows(
  mfn_lines %>% select(importer_code, HS6, sec_id, mfn_line),
  mfn_lines_row)

# An MFN schedule with fewer than half of its lines rated is specific duties without ad valorem
# equivalents (Switzerland in TRAINS); it is set aside
mfn_rated_share <- mfn_lines %>%
  group_by(importer_code) %>%
  summarise(rated_share = mean(!is.na(mfn_line)), .groups = "drop")
mfn_unusable <- mfn_rated_share$importer_code[mfn_rated_share$rated_share < 0.5]
cat("[20_tariffs_creation]   MFN schedules set aside (under half of the lines rated):",
    paste(mfn_unusable, collapse = ", "), "\n")

# The importer's MFN simple average over the rated lines of each sector
mfn_tedr_tariffs <- mfn_lines %>%
  filter(!(importer_code %in% mfn_unusable)) %>%
  group_by(importer_code, sec_id) %>%
  summarize(mfn_TEDR_tariffs = mean(mfn_line, na.rm = TRUE), .groups = "drop") %>%
  mutate(mfn_TEDR_tariffs = ifelse(is.nan(mfn_TEDR_tariffs), NA_real_, mfn_TEDR_tariffs))

# ------------------------------------------------------------------------------
# Step 11: Expand the tariffs to bilateral country pairs
# ------------------------------------------------------------------------------

# Build every exporter, importer and sector combination of the model
dyads <- expand.grid(exporter_code = MODEL_COUNTRIES,
                     importer_code = MODEL_COUNTRIES,
                     sec_id        = seq_len(N_SECTORS),
                     stringsAsFactors = FALSE)

# Attach the importer side MFN rates to each dyad
mfn_tedr_tariffs <- dyads %>%
  left_join(mfn_tedr_tariffs, by = c("importer_code", "sec_id"))

# ------------------------------------------------------------------------------
# Step 12: Prepare the preferential tariffs
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Loading preferential tariffs (WITS applied rates and the EU GSP)...\n")

# The effectively applied (AHS) rates of the WITS query exports, line by line
pref_lines <- wits_lines %>%
  filter(duty_type == "AHS") %>%
  select(importer_code, exporter_code, HS6, sec_id, rate)

# WITS schedule of the EU's GSP beneficiary group (A34) for 2014, one SDMX series
# per HS6 line with a GSP preference: the simple average over the national lines
# of the GSP rate, or of the MFN rate where a national line has no preference
gsp_xml    <- paste(readLines(GSP_SCHEDULE_FILE, warn = FALSE, encoding = "UTF-8"), collapse = "")
gsp_series <- regmatches(gsp_xml, gregexpr("<Series [^>]*>[[:space:]]*<Obs [^>]*/>", gsp_xml))[[1]]

# Read one attribute from every series, NA where the attribute is absent
sdmx_attribute <- function(x, name) {
  matches <- regmatches(x, regexec(paste0(" ", name, "=\"([^\"]*)\""), x))
  vapply(matches, function(m) if (length(m) == 2) m[2] else NA_character_, character(1))
}

# One row per series, with the attributes the checks below need
gsp_schedule <- data.frame(
  HS6          = sdmx_attribute(gsp_series, "PRODUCTCODE"),
  reporter     = sdmx_attribute(gsp_series, "REPORTER"),
  partner      = sdmx_attribute(gsp_series, "PARTNER"),
  year         = sdmx_attribute(gsp_series, "TIME_PERIOD"),
  tariff_type  = sdmx_attribute(gsp_series, "TARIFFTYPE"),
  nomenclature = sdmx_attribute(gsp_series, "NOMENCODE"),
  gsp_rate     = suppressWarnings(as.numeric(sdmx_attribute(gsp_series, "OBS_VALUE"))),
  stringsAsFactors = FALSE)

# Stop unless the file is the EU's 2014 GSP schedule in HS 2012, one series per HS6 line
stopifnot(nrow(gsp_schedule) > 0)
stopifnot(all(gsp_schedule$reporter == WITS_EU_REPORTER))
stopifnot(all(gsp_schedule$partner == "A34"))
stopifnot(all(gsp_schedule$year == as.character(BASE_YEAR)))
stopifnot(all(gsp_schedule$tariff_type == "PREF"))
stopifnot(all(gsp_schedule$nomenclature == "H4"))
stopifnot(!any(duplicated(gsp_schedule$HS6)))

# Annex V of Regulation (EU) No 978/2012: the HS chapters of each GSP section
gsp_sections <- read_csv(GSP_SECTIONS_FILE, col_types = cols(.default = "c"))
stopifnot(!any(duplicated(gsp_sections$hs_chapter)))

# Implementing Regulation (EU) No 1213/2012: the sections suspended for a beneficiary from 2014 to
# 2016
gsp_graduation <- read_csv(GSP_GRADUATION_FILE, col_types = cols(.default = "c"))
stopifnot(all(gsp_graduation$gsp_section %in% gsp_sections$gsp_section))

# Annex II of Regulation (EU) No 978/2012 in 2014: the model economies in the general arrangement
gsp_status <- read_csv(GSP_STATUS_FILE, col_types = cols(.default = "c"))
stopifnot(setequal(gsp_status$iso3, setdiff(IDENTIFIED_ECONOMIES, "EUN")))
gsp_beneficiaries <- gsp_status$iso3[gsp_status$general_arrangement_2014 == "1"]
cat("[20_tariffs_creation]   GSP beneficiaries among the model economies:",
    paste(gsp_beneficiaries, collapse = ", "), "\n")

# Every GSP line belongs to a section through its HS chapter
gsp_schedule <- gsp_schedule %>%
  mutate(hs_chapter = substr(HS6, 1, 2)) %>%
  left_join(gsp_sections, by = "hs_chapter")
stopifnot(!any(is.na(gsp_schedule$gsp_section)))

# A beneficiary pays the GSP rate on a line unless the line's section is suspended for it
gsp_lines <- crossing(exporter_code = gsp_beneficiaries,
                      gsp_schedule %>% select(HS6, gsp_section, gsp_rate)) %>%
  anti_join(gsp_graduation %>% select(exporter_code = iso3, gsp_section),
            by = c("exporter_code", "gsp_section")) %>%
  filter(!is.na(gsp_rate)) %>%
  select(exporter_code, HS6, gsp_rate)

# Check on Viet Nam, which has no suspended section and which WITS prices at the GSP rate: the lower
# of the MFN and GSP rates must reproduce WITS's applied rate, up to WITS's rounding to two decimals
vnm_check <- wits_lines %>%
  filter(importer_code == "EUN", exporter_code == "VNM") %>%
  select(HS6, duty_type, rate) %>%
  pivot_wider(names_from = duty_type, values_from = rate) %>%
  left_join(gsp_lines %>% filter(exporter_code == "VNM") %>% select(HS6, gsp_rate),
            by = "HS6") %>%
  mutate(constructed = ifelse(!is.na(gsp_rate), pmin(MFN, gsp_rate), MFN)) %>%
  filter(!is.na(AHS), !is.na(constructed))
vnm_reproduced <- mean(abs(vnm_check$AHS - vnm_check$constructed) <= WITS_ROUNDING_TOLERANCE)
cat(sprintf("[20_tariffs_creation]   Viet Nam check: %d lines, %.1f%% reproduced within 0.005 points\n",
            nrow(vnm_check), 100 * vnm_reproduced))
stopifnot(nrow(vnm_check) > 1000, vnm_reproduced > 0.99)

# On the EU's imports from a beneficiary, a line's applied rate is the lower of
# WITS's applied rate and the GSP rate, beyond WITS's rounding; WITS reports the MFN
# rate for China, India, Indonesia and Thailand, whose sections were partly suspended
pref_lines <- pref_lines %>%
  left_join(gsp_lines %>% mutate(importer_code = "EUN"),
            by = c("importer_code", "exporter_code", "HS6")) %>%
  mutate(
    rate_wits  = rate,
    gsp_lowers = !is.na(gsp_rate) & !is.na(rate) & gsp_rate < rate - WITS_ROUNDING_TOLERANCE,
    rate       = ifelse(gsp_lowers, gsp_rate, rate)) %>%
  select(-gsp_rate)

# Report the lines the GSP lowered and the mean applied rate before and after, by beneficiary
gsp_report <- pref_lines %>%
  filter(importer_code == "EUN", exporter_code %in% gsp_beneficiaries) %>%
  group_by(exporter_code) %>%
  summarise(lines     = n(),
            lowered   = sum(gsp_lowers),
            mean_wits = mean(rate_wits, na.rm = TRUE),
            mean_gsp  = mean(rate, na.rm = TRUE),
            .groups = "drop")
cat("[20_tariffs_creation]   EU lines lowered by the GSP (exporter: lowered of traded lines, mean rate before and after):\n")
cat(paste(sprintf("    %s: %d of %d, %.2f to %.2f percent", gsp_report$exporter_code, gsp_report$lowered,
                  gsp_report$lines, gsp_report$mean_wits, gsp_report$mean_gsp), collapse = "\n"), "\n")

# ------------------------------------------------------------------------------
# Step 13: Aggregate the preferential tariffs to sector level
# ------------------------------------------------------------------------------

# The applied rate of a dyad and sector is the simple average of its
# HS6 applied rates over the lines the exporter sold to the importer,
# which is how WITS aggregates bilateral applied rates above HS6
pref_tedr_tariffs <- pref_lines %>%
  group_by(importer_code, exporter_code, sec_id) %>%
  summarize(pref_TEDR_tariffs = mean(rate, na.rm = TRUE),
            n_lines_traded    = n(),
            n_lines_rated     = sum(!is.na(rate)),
            n_lines_gsp       = sum(gsp_lowers),
            .groups = "drop") %>%
  mutate(pref_TEDR_tariffs = ifelse(n_lines_rated == 0, NA_real_, pref_TEDR_tariffs))

# ------------------------------------------------------------------------------
# Step 14: Combine the MFN and preferential rates into the applied tariff
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Combining MFN and preferential into TEDR tariffs...\n")

# Within country sales and the services bundle carry no tariff; a dyad
# with rated traded lines takes their average; a dyad without one, the
# Rest of World as exporter included, takes the importer's MFN average
TEDR_tariffs <- mfn_tedr_tariffs %>%
  left_join(pref_tedr_tariffs, by = c("importer_code", "exporter_code", "sec_id")) %>%
  mutate(
    tariff_source = case_when(
      exporter_code == importer_code ~ "domestic",
      sec_id == SERVICES_SECTOR_ID   ~ "services",
      !is.na(pref_TEDR_tariffs)      ~ "applied rate, traded lines",
      !is.na(mfn_TEDR_tariffs)       ~ "MFN sector average",
      TRUE                           ~ "missing"),
    TEDR_tariffs = case_when(
      tariff_source %in% c("domestic", "services")  ~ 0,
      tariff_source == "applied rate, traded lines" ~ pref_TEDR_tariffs,
      tariff_source == "MFN sector average"         ~ mfn_TEDR_tariffs,
      TRUE                                          ~ NA_real_))

# ------------------------------------------------------------------------------
# Step 15: Fill the remaining Swiss tariff gaps
# ------------------------------------------------------------------------------

# A cell with neither rate, in practice a Swiss one, takes the importer's
# mean rate on its other partners in the sector, and zero where none exists
fill_rates <- TEDR_tariffs %>%
  filter(tariff_source == "applied rate, traded lines") %>%
  group_by(importer_code, sec_id) %>%
  summarise(fill_TEDR_tariffs = mean(TEDR_tariffs), .groups = "drop")

# Fill the missing cells and record which rule filled them
TEDR_tariffs <- TEDR_tariffs %>%
  left_join(fill_rates, by = c("importer_code", "sec_id")) %>%
  mutate(
    tariff_source = case_when(
      tariff_source == "missing" & !is.na(fill_TEDR_tariffs) ~ "importer sector mean",
      tariff_source == "missing"                             ~ "zero",
      TRUE ~ tariff_source),
    TEDR_tariffs = case_when(
      tariff_source == "importer sector mean" ~ fill_TEDR_tariffs,
      tariff_source == "zero"                 ~ 0,
      TRUE ~ TEDR_tariffs)) %>%
  select(-fill_TEDR_tariffs)

# Report how the grid was filled
cat("[20_tariffs_creation]   tariff cells by source:\n")
print(as.data.frame(TEDR_tariffs %>% count(tariff_source)))

# Stop when a cell is still unrated
stopifnot(!any(is.na(TEDR_tariffs$TEDR_tariffs)))

# Convert the rates from percent to decimal
TEDR_tariffs$TEDR_tariffs <- TEDR_tariffs$TEDR_tariffs / 100

# Save the applied tariff panel
saveRDS(TEDR_tariffs, OUT_TEDR_RDS)

# ------------------------------------------------------------------------------
# Step 16: Define the tariff matrix builder
# ------------------------------------------------------------------------------

# Fold a long exporter by importer by sector table into the 28 by 616 solver matrix
build_tariff_matrix <- function(df, value_col) {
  df_arr <- df %>%
    select(exporter_code, importer_code, sec_id, all_of(value_col)) %>%
    arrange(sec_id, importer_code, exporter_code)
  exporters <- unique(df_arr$exporter_code)
  importers <- unique(df_arr$importer_code)
  n_exp <- length(exporters)
  n_imp <- length(importers)
  M <- matrix(0, nrow = n_exp, ncol = N_SECTORS * n_imp)
  for (i in seq_along(exporters)) {
    cur_exp <- exporters[i]
    col <- numeric(N_SECTORS * n_imp)
    for (s in 1:N_SECTORS) {
      sub_df <- df_arr[df_arr$exporter_code == cur_exp & df_arr$sec_id == s, ]
      if (nrow(sub_df) > 0) {
        for (j in seq_along(importers)) {
          cur_imp <- importers[j]
          v <- sub_df[[value_col]][sub_df$importer_code == cur_imp]
          if (length(v) > 0) {
            col[(s - 1) * n_imp + j] <- v[1]
          }
        }
      }
    }
    M[i, ] <- col
  }
  M
}

# ------------------------------------------------------------------------------
# Step 17: Build the BAU tariff matrix
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Building BAU tariff matrix...\n")

# Retain the dyad, sector and applied rate
TEDR_tariffs_BAU <- TEDR_tariffs %>%
  select(exporter_code, importer_code, sec_id, TEDR_tariffs)

# Fold the applied rates into the MATLAB matrix
tariffs_bau <- build_tariff_matrix(TEDR_tariffs_BAU, "TEDR_tariffs")

# Stop when the matrix does not have the expected shape
stopifnot(identical(dim(tariffs_bau), c(28L, 616L)))

################################################################################
# SECTION: FTA SCHEDULE
################################################################################

# ------------------------------------------------------------------------------
# Step 18: Flag the European Union side of each dyad
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Building EU-IND FTA tariff matrix...\n")

# Flag the European Union as importer
TEDR_tariffs$EU_importer <- ifelse(TEDR_tariffs$importer_code == "EUN", 1, 0)

# Flag the European Union as exporter
TEDR_tariffs$EU_exporter <- ifelse(TEDR_tariffs$exporter_code == "EUN", 1, 0)

# Turkey sits in the customs union and grants EU access without receiving it
TEDR_tariffs$EU_exporter[TEDR_tariffs$importer_code == "TUR"] <- 0

# Carry the panel forward under its FTA name
tariffs_g <- TEDR_tariffs

# ------------------------------------------------------------------------------
# Step 19: Apply the Gallina et al. (2020) Scenario 1c tariff cuts
# ------------------------------------------------------------------------------

# Sectors receiving the standard ninety percent cut
broad_90 <- c("3", "4", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15",
              "16", "17", "18", "21", "22")

# Cut these sectors to ten percent of the applied rate on the EU-India dyad
tariffs_g$FTA_tariff <- ifelse(
  (tariffs_g$exporter_code == "IND" & tariffs_g$EU_importer == 1 &
     tariffs_g$sec_id %in% broad_90) |
    (tariffs_g$importer_code == "IND" & tariffs_g$EU_exporter == 1 &
       tariffs_g$sec_id %in% broad_90),
  tariffs_g$TEDR_tariffs * 0.1, tariffs_g$TEDR_tariffs)

# Cut motor vehicles and other transport equipment by half in both directions
tariffs_g$FTA_tariff <- ifelse(
  (tariffs_g$exporter_code == "IND" & tariffs_g$EU_importer == 1 &
     tariffs_g$sec_id %in% c("19", "20")) |
    (tariffs_g$importer_code == "IND" & tariffs_g$EU_exporter == 1 &
       tariffs_g$sec_id %in% c("19", "20")),
  tariffs_g$TEDR_tariffs * 0.5, tariffs_g$FTA_tariff)

# Cut agriculture by ten percent on Indian exports to the EU
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$exporter_code == "IND" & tariffs_g$EU_importer == 1 &
    tariffs_g$sec_id == "1",
  tariffs_g$TEDR_tariffs * 0.9, tariffs_g$FTA_tariff)

# Cut agriculture by twenty percent on EU exports to India
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$importer_code == "IND" & tariffs_g$EU_exporter == 1 &
    tariffs_g$sec_id == "1",
  tariffs_g$TEDR_tariffs * 0.8, tariffs_g$FTA_tariff)

# Cut fishing by ninety percent on Indian exports to the EU
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$exporter_code == "IND" & tariffs_g$EU_importer == 1 &
    tariffs_g$sec_id == "2",
  tariffs_g$TEDR_tariffs * 0.1, tariffs_g$FTA_tariff)

# Cut fishing by seventy percent on EU exports to India
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$importer_code == "IND" & tariffs_g$EU_exporter == 1 &
    tariffs_g$sec_id == "2",
  tariffs_g$TEDR_tariffs * 0.3, tariffs_g$FTA_tariff)

# Cut food, beverages and tobacco by forty percent on Indian exports to the EU
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$exporter_code == "IND" & tariffs_g$EU_importer == 1 &
    tariffs_g$sec_id == "5",
  tariffs_g$TEDR_tariffs * 0.6, tariffs_g$FTA_tariff)

# Cut food, beverages and tobacco by thirty percent on EU exports to India
tariffs_g$FTA_tariff <- ifelse(
  tariffs_g$importer_code == "IND" & tariffs_g$EU_exporter == 1 &
    tariffs_g$sec_id == "5",
  tariffs_g$TEDR_tariffs * 0.7, tariffs_g$FTA_tariff)

# ------------------------------------------------------------------------------
# Step 20: Build the FTA tariff matrix
# ------------------------------------------------------------------------------

# Retain the dyad, sector and FTA rate
TEDR_tariffs_FTA <- tariffs_g %>%
  select(exporter_code, importer_code, sec_id, FTA_tariff)

# Fold the FTA rates into the MATLAB matrix
tariffs_fta <- build_tariff_matrix(TEDR_tariffs_FTA, "FTA_tariff")

# Stop when the matrix does not have the expected shape
stopifnot(identical(dim(tariffs_fta), c(28L, 616L)))

################################################################################
# SECTION: CBAM SCHEDULE
################################################################################

# ------------------------------------------------------------------------------
# Step 21: Rebuild the bilateral CO2 panel
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Reconstructing CO2 panel for CBAM...\n")
cat("[20_tariffs_creation]   loading ICIO 2014 and reshaping it to long form (several minutes)...\n")

# Read the input output table
icio_2014 <- read_csv(ICIO_FILE, show_col_types = FALSE,
                      name_repair = "unique_quiet") %>%
  column_to_rownames("...1")

# Remove the household services category, which is out of scope
icio_2014 <- icio_2014[!grepl("97T98", names(icio_2014))]
icio_2014 <- icio_2014[!grepl("97T98", rownames(icio_2014)), ]

# Pivot to long form and sum across the importing industries
icio_long <- icio_2014 %>%
  rownames_to_column("exporter_industry") %>%
  pivot_longer(
    cols = -exporter_industry,
    names_to = "importer_industry",
    values_to = "values") %>%
  separate(exporter_industry,
           into = c("exporter_code", "exporter_industry_code"),
           sep = "_") %>%
  separate(importer_industry,
           into = c("importer_code", "importer_industry_code"),
           sep = "_") %>%
  filter(!is.na(importer_industry_code)) %>%
  select(-importer_industry_code) %>%
  group_by(exporter_code, exporter_industry_code, importer_code) %>%
  summarise(values = sum(values, na.rm = TRUE), .groups = "drop")

# Sum the Mexican and Chinese sub-national splits into their parent countries
icio_long <- icio_long %>%
  mutate(
    exporter_code = case_when(
      exporter_code %in% c("MEX", "MX1", "MX2") ~ "MEX",
      exporter_code %in% c("CHN", "CN1", "CN2") ~ "CHN",
      TRUE ~ exporter_code),
    importer_code = case_when(
      importer_code %in% c("MEX", "MX1", "MX2") ~ "MEX",
      importer_code %in% c("CHN", "CN1", "CN2") ~ "CHN",
      TRUE ~ importer_code)) %>%
  group_by(exporter_code, exporter_industry_code, importer_code) %>%
  summarise(values = sum(values, na.rm = TRUE), .groups = "drop")

# ------------------------------------------------------------------------------
# Step 22: Compute the CO2 intensity of gross output
# ------------------------------------------------------------------------------

# Read the production based emissions for the baseline year
co2_2014 <- readRDS(TECO2_FILE) %>%
  select(exporter_code = COU,
         exporter_industry_code = IND,
         year = Time,
         co2 = ObsValue) %>%
  mutate(
    across(c(year, co2), as.numeric),
    exporter_industry_code = str_replace(exporter_industry_code, "D", "")) %>%
  filter(year == BASE_YEAR) %>%
  select(-year)

# Attach the 22 sector classification; the ICIO rows outside it (taxes less subsidies, value added,
# output) are not industries and drop out here
sector_conversion_R <- read_excel(SECTOR_CONV_FILE, sheet = "R") %>%
  select(exporter_industry_code = TEDR_exporter_industry_code_agg, sec_id) %>%
  distinct()
icio_long <- icio_long %>%
  inner_join(sector_conversion_R, by = "exporter_industry_code")

# Gross output of each ICIO country and industry, with its emissions
icio_output <- icio_long %>%
  group_by(exporter_code, exporter_industry_code, sec_id) %>%
  summarise(gross_output = sum(values, na.rm = TRUE), .groups = "drop") %>%
  left_join(co2_2014, by = c("exporter_code", "exporter_industry_code"))

# Stop when an ICIO industry has no emission record
missing_co2 <- icio_output %>% filter(is.na(co2))
if (nrow(missing_co2) > 0) {
  stop("[20_tariffs_creation] TECO2 has no emissions for: ",
       paste(sprintf("%s-%s", missing_co2$exporter_code, missing_co2$exporter_industry_code), collapse = ", "))
}

# ------------------------------------------------------------------------------
# Step 23: Aggregate the CO2 intensities to the model's countries and sectors
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Aggregating CO2 intensities to the 28 economies and 22 sectors...\n")

# Apply the EU and Rest of World aggregations to the producing countries
icio_output <- icio_output %>%
  mutate(
    exporter_code = ifelse(exporter_code %in% EU_COUNTRIES,  "EUN", exporter_code),
    exporter_code = ifelse(exporter_code %in% ROW_COUNTRIES, "ROW", exporter_code))

# Emission intensity of each economy and sector as the ratio of summed emissions to summed output,
# in tonnes of CO2 per USD
co2_intensity_model <- icio_output %>%
  group_by(exporter_code, sec_id) %>%
  summarise(co2 = sum(co2), gross_output = sum(gross_output), .groups = "drop") %>%
  mutate(co2_intensity = co2 / gross_output)

# Stop when the intensities do not cover every economy and sector
stopifnot(nrow(co2_intensity_model) == length(MODEL_COUNTRIES) * N_SECTORS)
stopifnot(all(is.finite(co2_intensity_model$co2_intensity)))

# Bilateral flows of the model's economies and sectors, with the emissions embodied in them
co2_in_exports <- icio_long %>%
  mutate(
    exporter_code = ifelse(exporter_code %in% EU_COUNTRIES,  "EUN", exporter_code),
    importer_code = ifelse(importer_code %in% EU_COUNTRIES,  "EUN", importer_code),
    exporter_code = ifelse(exporter_code %in% ROW_COUNTRIES, "ROW", exporter_code),
    importer_code = ifelse(importer_code %in% ROW_COUNTRIES, "ROW", importer_code)) %>%
  group_by(exporter_code, importer_code, sec_id) %>%
  summarise(values = sum(values, na.rm = TRUE), .groups = "drop") %>%
  left_join(co2_intensity_model %>% select(exporter_code, sec_id, co2_intensity),
            by = c("exporter_code", "sec_id")) %>%
  mutate(CO2 = co2_intensity * values)

# Stop when the bilateral panel is not the full grid
stopifnot(nrow(co2_in_exports) == length(MODEL_COUNTRIES)^2 * N_SECTORS)

# ------------------------------------------------------------------------------
# Step 24: Prepare the carbon prices
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Loading carbon-pricing data...\n")

# Carbon price of each model economy in USD per tonne on 1 April 2023: the national ETS
# price, or else the national carbon tax, as Article 3(29) of Regulation 2023/956 counts them
carbon_pricing <- read.csv(CARBON_PRICE_FILE, stringsAsFactors = FALSE) %>%
  transmute(importer_code = iso3,
            ets_price     = as.numeric(price_usd_cbam_definition))

# Stop when an economy is missing or listed twice
stopifnot(setequal(carbon_pricing$importer_code, MODEL_COUNTRIES))
stopifnot(!any(duplicated(carbon_pricing$importer_code)))
stopifnot(all(is.finite(carbon_pricing$ets_price)))

cat(sprintf("[20_tariffs_creation]   EU price %.2f USD/t; economies with a positive price: %s\n",
            carbon_pricing$ets_price[carbon_pricing$importer_code == "EUN"],
            paste(carbon_pricing$importer_code[carbon_pricing$ets_price > 0], collapse = ", ")))

# ------------------------------------------------------------------------------
# Step 25: Compute the CBAM tariff
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Building CBAM tariff matrix...\n")

# Attach the importer carbon price and the exporter carbon price
co2_cbam <- co2_in_exports
co2_cbam$ets_price  <- carbon_pricing$ets_price[match(co2_cbam$importer_code,
                                                      carbon_pricing$importer_code)]
co2_cbam$cbam_price <- carbon_pricing$ets_price[match(co2_cbam$exporter_code,
                                                      carbon_pricing$importer_code)]

# The charge adds the importer's carbon price in excess of the exporter's,
# times the exporter's emission intensity, to the applied tariff on EU
# imports in the four covered industries from economies within scope
co2_cbam <- merge(TEDR_tariffs %>%
                    select(exporter_code, importer_code, sec_id, TEDR_tariffs),
                  co2_cbam, by = c("exporter_code", "importer_code", "sec_id")) %>%
  mutate(
    cbam_covered   = importer_code == "EUN" & exporter_code != "EUN" &
              !(exporter_code %in% CBAM_EXEMPT) & sec_id %in% CBAM_SECTOR_IDS,
    co2_price_diff = ifelse(cbam_covered, pmax(ets_price - cbam_price, 0), 0),
    cbam_charge    = co2_price_diff * co2_intensity,
    cbam_tariff    = TEDR_tariffs + cbam_charge)

# Report the charge on Indian exports to the EU in the covered industries
ind_charge <- co2_cbam[co2_cbam$exporter_code == "IND" & co2_cbam$importer_code == "EUN" &
                         co2_cbam$sec_id %in% CBAM_SECTOR_IDS, ]
cat("[20_tariffs_creation]   CBAM charge on Indian exports to the EU (ad valorem):",
    paste(sprintf("sector %d: %.4f", ind_charge$sec_id, ind_charge$cbam_charge), collapse = "; "), "\n")

# Retain the emissions, intensity and CBAM rate for the later scripts
co2_bau_cbam <- co2_cbam %>%
  select(exporter_code, importer_code, sec_id,
         CO2, co2_intensity, cbam_tariff)

# ------------------------------------------------------------------------------
# Step 26: Build the CBAM tariff matrix
# ------------------------------------------------------------------------------

# Retain the dyad, sector and CBAM rate
TEDR_tariffs_CBAM <- co2_bau_cbam %>%
  select(exporter_code, importer_code, sec_id, cbam_tariff)

# Fold the CBAM rates into the MATLAB matrix
tariffs_cbam <- build_tariff_matrix(TEDR_tariffs_CBAM, "cbam_tariff")

# Stop when the matrix does not have the expected shape
stopifnot(identical(dim(tariffs_cbam), c(28L, 616L)))

################################################################################
# SECTION: COMBINED SCHEDULE
################################################################################

# ------------------------------------------------------------------------------
# Step 27: Layer the FTA cuts on top of the CBAM tariff
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Building CBAM x FTA combined tariff matrix...\n")

# The FTA cuts the customs tariff on the EU-India dyad; the CBAM charge stays in full
co2_fta_cbam <- co2_cbam %>%
  select(exporter_code, importer_code, sec_id, cbam_charge) %>%
  left_join(
    tariffs_g %>%
      select(exporter_code, importer_code, sec_id, FTA_tariff),
    by = c("exporter_code", "importer_code", "sec_id")) %>%
  mutate(FTA_cbam_tariff = FTA_tariff + cbam_charge) %>%
  select(exporter_code, importer_code, sec_id, FTA_cbam_tariff)

# Fold the combined rates into the MATLAB matrix
tariffs_cbam_fta <- build_tariff_matrix(co2_fta_cbam, "FTA_cbam_tariff")

# Stop when the matrix does not have the expected shape
stopifnot(identical(dim(tariffs_cbam_fta), c(28L, 616L)))

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 28: Validate the four schedules
# ------------------------------------------------------------------------------

# Stop when any schedule carries a negative rate
stopifnot(all(tariffs_bau      >= 0, na.rm = TRUE))
stopifnot(all(tariffs_fta      >= 0, na.rm = TRUE))
stopifnot(all(tariffs_cbam     >= 0, na.rm = TRUE))
stopifnot(all(tariffs_cbam_fta >= 0, na.rm = TRUE))

# Stop when the CBAM schedule does not weakly exceed the BAU schedule
stopifnot(all(tariffs_cbam >= tariffs_bau - 1e-12, na.rm = TRUE))

# Stop when the combined schedule is not the FTA schedule plus the CBAM charge
stopifnot(max(abs(tariffs_cbam_fta - (tariffs_fta + (tariffs_cbam - tariffs_bau)))) < 1e-12)

# ------------------------------------------------------------------------------
# Step 29: Export the four schedules
# ------------------------------------------------------------------------------

cat("[20_tariffs_creation] Writing tariff matrices...\n")

# Create the output directories when they do not exist
dir.create(path_input("matlab_inputs"), showWarnings = FALSE, recursive = TRUE)
dir.create(path_output("tables"),       showWarnings = FALSE, recursive = TRUE)
dir.create(path_intermediate(), showWarnings = FALSE, recursive = TRUE)

# Save the baseline schedule
write.csv(tariffs_bau, OUT_TARIFFS_BAU)

# Save the three counterfactual schedules
write.csv(tariffs_fta,      OUT_TARIFFS_FTA)
write.csv(tariffs_cbam,     OUT_TARIFFS_CBAM)
write.csv(tariffs_cbam_fta, OUT_TARIFFS_CBAM_FTA)

# Save the CO2 and CBAM panel read by 50_results.R
saveRDS(co2_bau_cbam, OUT_CO2_BAU_CBAM_RDS)

# ------------------------------------------------------------------------------
# Step 30: Export the India to EU schedule for the appendix table
# ------------------------------------------------------------------------------

# Collect the four rates on the India to EU dyad
tariffs_IND_EUN <- TEDR_tariffs_BAU %>%
  full_join(TEDR_tariffs_CBAM, by = c("exporter_code", "importer_code", "sec_id")) %>%
  full_join(co2_fta_cbam %>%
              select(exporter_code, importer_code, sec_id, FTA_cbam_tariff),
            by = c("exporter_code", "importer_code", "sec_id")) %>%
  full_join(tariffs_g %>%
              select(exporter_code, importer_code, sec_id, FTA_tariff),
            by = c("exporter_code", "importer_code", "sec_id")) %>%
  filter(exporter_code == "IND", importer_code == "EUN") %>%
  arrange(sec_id)

# Save the schedule behind the appendix tariff table
write.csv(tariffs_IND_EUN, path_intermediate("tariffs_IND_EUN.csv"))

# ------------------------------------------------------------------------------
# Step 31: Report what was produced
# ------------------------------------------------------------------------------

# Report the shape of the four schedules
message(sprintf(
  "20_tariffs_creation: four %d x %d tariff matrices written",
  nrow(tariffs_bau), ncol(tariffs_bau)
))
