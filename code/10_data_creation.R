################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      10_data_creation
# Purpose:     Build the gross trade matrix for MATLAB, the CO2 intensity
#              panel, and the HS6 to 22 sector concordance
#
# Inputs:      input/icio/ICIO2021_2014.csv
#              input/icio/icio_readme.xlsx
#              input/teco2/prod_co2.RDS
#              input/concordance/sector_conversion_scheme.xlsx
#              input/concordance/BTDIxEConvKey.xlsx
#              input/concordance/product_codes_HS12_V202401.csv
#
# Outputs:     input/matlab_inputs/gross_trade_MATLAB.csv
#              intermediate/co2_intensity.rds
#              intermediate/concordance_22sectors.rds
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
ICIO_FILE          <- path_input("icio", "ICIO2021_2014.csv")
ICIO_README_FILE   <- path_input("icio", "icio_readme.xlsx")
TECO2_FILE         <- path_input("teco2", "prod_co2.RDS")
SECTOR_CONV_FILE   <- path_input("concordance", "sector_conversion_scheme.xlsx")
BTDIXE_KEY_FILE    <- path_input("concordance", "BTDIxEConvKey.xlsx")
BACI_PRODUCTS_FILE <- path_input("concordance", "product_codes_HS12_V202401.csv")

# Files written by this script
OUT_GROSS_TRADE   <- path_input("matlab_inputs", "gross_trade_MATLAB.csv")
OUT_CO2_INTENSITY <- path_intermediate("co2_intensity.rds")
OUT_CONCORDANCE   <- path_intermediate("concordance_22sectors.rds")

# ------------------------------------------------------------------------------
# Step 3: Declare the industries of the services bundle
# ------------------------------------------------------------------------------

# ICIO industry codes collapsed into the services and electricity bundle
SERVICES_ICIO_CODES <- c("09", "35", "36T39", "41T43", "45T47", "49", "50",
                         "51", "52", "53", "55T56", "58T60", "61", "62T63",
                         "64T66", "68", "69T75", "77T82", "84", "85", "86T88",
                         "90T93", "94T96")

# ------------------------------------------------------------------------------
# Step 4: Verify that every input is present
# ------------------------------------------------------------------------------

# Collect the files this script needs
required_files <- c(
  ICIO_FILE, ICIO_README_FILE, TECO2_FILE,
  SECTOR_CONV_FILE, BTDIXE_KEY_FILE, BACI_PRODUCTS_FILE
)

# Stop with a readable message when an input is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[10_data_creation] Required input not found:\n  %s\n", f),
         "Please verify input/ is fully populated. See the README, Data Availability.")
  }
}

cat("[10_data_creation] All required inputs present.\n")

################################################################################
# SECTION: OECD ICIO METADATA
################################################################################

# ------------------------------------------------------------------------------
# Step 5: Prepare the industry list
# ------------------------------------------------------------------------------

cat("[10_data_creation] Loading OECD ICIO metadata...\n")

# Read the 45 ICIO industries from the readme workbook
industries_icio <- read_xlsx(
  ICIO_README_FILE, sheet = "Area_Activities", range = "G3:J48"
)

# Rename the industry columns to the project convention
colnames(industries_icio)[colnames(industries_icio) == 'Code']        <- 'industry_code'
colnames(industries_icio)[colnames(industries_icio) == 'Industry']    <- 'industry_descr'
colnames(industries_icio)[colnames(industries_icio) == 'ISIC Rev.4']  <- 'isic_rev4'

# Strip the section letter prefix from the industry code
industries_icio$exporter_industry_code <- sub("^[A-Z]+", "", industries_icio$industry_code)

# Replace the underscore separator with the historical T convention
industries_icio$exporter_industry_code <- gsub("_", "T", industries_icio$exporter_industry_code)

# ------------------------------------------------------------------------------
# Step 6: Prepare the final demand categories
# ------------------------------------------------------------------------------

# Read the final demand items from the readme workbook
demand_items <- read_xlsx(
  ICIO_README_FILE, sheet = "Structure", range = "C30:D36",
  .name_repair = "unique_quiet"
)

# Rename the demand columns to the project convention
colnames(demand_items)[colnames(demand_items) == '`Demand items`'] <- 'demand_code'
colnames(demand_items)[colnames(demand_items) == '...2']           <- 'demand_descr'

# Count the demand items
N_DEMAND_ITEMS <- nrow(demand_items)

# Stop when the ICIO 2021 demand structure is not the expected one
stopifnot(N_DEMAND_ITEMS == 6L)

################################################################################
# SECTION: ICIO 2014 CROSS SECTION
################################################################################

# ------------------------------------------------------------------------------
# Step 7: Read the ICIO 2014 cross section
# ------------------------------------------------------------------------------

cat("[10_data_creation] Loading ICIO 2014 (~80 MB, this takes ~30 sec)...\n")

# Read the input output table
y <- read_csv(ICIO_FILE, show_col_types = FALSE,
              name_repair = "unique_quiet")

# Move the first column into the row names
y <- y %>% column_to_rownames("...1")

# ------------------------------------------------------------------------------
# Step 8: Drop the household services category
# ------------------------------------------------------------------------------

# Remove the 97T98 columns, which are out of scope
y <- y[!grepl("97T98", names(y))]

# Remove the 97T98 rows, which are out of scope
y <- y[!grepl("97T98", rownames(y)), ]

################################################################################
# SECTION: COUNTRY AGGREGATION
################################################################################

# ------------------------------------------------------------------------------
# Step 9: Aggregate the Mexico and China sub-national splits over rows
# ------------------------------------------------------------------------------

# Sum MX1 and MX2 into MEX and CN1 and CN2 into CHN, row side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% c("MEX", "MX1", "MX2") ~ "MEX",
    country %in% c("CHN", "CN1", "CN2") ~ "CHN",
    TRUE                                ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

cat("[10_data_creation] Aggregating MEX/CHN sub-national splits...\n")

# ------------------------------------------------------------------------------
# Step 10: Aggregate the Mexico and China sub-national splits over columns
# ------------------------------------------------------------------------------

# Transpose so the columns become rows
y <- as_tibble(t(y), rownames = NA)

# Sum MX1 and MX2 into MEX and CN1 and CN2 into CHN, column side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% c("MEX", "MX1", "MX2") ~ "MEX",
    country %in% c("CHN", "CN1", "CN2") ~ "CHN",
    TRUE                                ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose back to the original orientation
y <- as_tibble(t(y), rownames = NA)

# ------------------------------------------------------------------------------
# Step 11: Aggregate the Rest of World countries
# ------------------------------------------------------------------------------

cat("[10_data_creation] Aggregating ROW countries...\n")

# Sum the residual economies into ROW, row side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% ROW_COUNTRIES ~ "ROW",
    TRUE                       ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose so the columns become rows
y <- as_tibble(t(y), rownames = NA)

# Sum the residual economies into ROW, column side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% ROW_COUNTRIES ~ "ROW",
    TRUE                       ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose back to the original orientation
y <- as_tibble(t(y), rownames = NA)

# ------------------------------------------------------------------------------
# Step 12: Aggregate the European Union member states
# ------------------------------------------------------------------------------

cat("[10_data_creation] Aggregating EU member states to EUN...\n")

# Sum the member states into EUN, row side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% EU_COUNTRIES ~ "EUN",
    TRUE                      ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose so the columns become rows
y <- as_tibble(t(y), rownames = NA)

# Sum the member states into EUN, column side
y <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(country = case_when(
    country %in% EU_COUNTRIES ~ "EUN",
    TRUE                      ~ country
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose back to the original orientation
y <- as_tibble(t(y), rownames = NA)

################################################################################
# SECTION: SECTOR AGGREGATION
################################################################################

# ------------------------------------------------------------------------------
# Step 13: Collapse the non-goods industries into the services bundle
# ------------------------------------------------------------------------------

cat("[10_data_creation] Aggregating non-goods industries into the services category...\n")

# Sum the services industries into category 35, row side
y_rows <- y %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(category = case_when(
    category %in% SERVICES_ICIO_CODES ~ "35",
    TRUE                              ~ category
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose so the columns become rows
y_columns <- as_tibble(t(y_rows), rownames = NA)

# Sum the services industries into category 35, column side
y_columns <- y_columns %>%
  rownames_to_column("country_category") %>%
  separate(country_category, into = c("country", "category"), sep = "_") %>%
  mutate(category = case_when(
    category %in% SERVICES_ICIO_CODES ~ "35",
    TRUE                              ~ category
  )) %>%
  group_by(country, category) %>%
  mutate(across(everything(), sum)) %>%
  unite(rownames, c(country, category), sep = "_", na.rm = TRUE) %>%
  distinct() %>%
  column_to_rownames("rownames")

# Transpose back to the original orientation
y_columns <- as_tibble(t(y_columns), rownames = NA)

# Convert the aggregated table to a numeric matrix
y_mat <- as.matrix(y_columns)

################################################################################
# SECTION: GROSS TRADE MATRIX
################################################################################

# ------------------------------------------------------------------------------
# Step 14: Slice the intermediate and final demand blocks
# ------------------------------------------------------------------------------

# Sample dimensions after aggregation
N <- length(COUNTRIES_28)
S <- N_SECTORS

# Take the intermediate input block, NS by NS
Z_mat <- y_mat[1:(N * S), 1:(N * S)]

# Take the final demand block, NS by N times the demand items
F_mat_raw <- y_mat[1:(N * S), (N * S + 1):(N * S + N * N_DEMAND_ITEMS)]

# ------------------------------------------------------------------------------
# Step 15: Sum final demand over the demand categories
# ------------------------------------------------------------------------------

cat("[10_data_creation] Summing final demand over the 6 demand categories...\n")

# Collapse the demand items so each country holds a single final demand column
F_mat <- as_tibble(t(F_mat_raw), rownames = NA, colnames = NA) %>%
  rownames_to_column("country_demand") %>%
  separate(country_demand, into = c("country", "demand"), sep = "_") %>%
  select(-demand) %>%
  group_by(country) %>%
  mutate(across(everything(), sum)) %>%
  distinct() %>%
  mutate(country_demand = paste0(country, "_finaldemand")) %>%
  ungroup() %>%
  select(-country) %>%
  column_to_rownames("country_demand")

# Transpose back to the original orientation
F_mat <- t(F_mat)

# ------------------------------------------------------------------------------
# Step 16: Combine the intermediate and final demand blocks
# ------------------------------------------------------------------------------

cat("[10_data_creation] Combining Z + F into gross_trade matrix...\n")

# Bind the two blocks side by side
gross_trade_mat <- cbind(Z_mat, F_mat)

# Carry the row labels of the intermediate block
rownames(gross_trade_mat) <- rownames(Z_mat)

# ------------------------------------------------------------------------------
# Step 17: Map the ICIO industry codes onto the 22 sector identifiers
# ------------------------------------------------------------------------------

cat("[10_data_creation] Mapping ICIO industry codes to 22-sector sec_id...\n")

# Read the sector conversion scheme
sector_conv <- read_excel(SECTOR_CONV_FILE)

# Build the lookup from ICIO industry code to sec_id
sector_map <- setNames(
  as.character(sector_conv$sec_id),
  sector_conv$TEDR_exporter_industry_code_agg
)

# Split the row labels and attach the sec_id
gross_trade_tbl <- as_tibble(gross_trade_mat, rownames = "unit") %>%
  separate(unit, into = c("country", "sector"), sep = "_") %>%
  mutate(sector_new = sector_map[sector]) %>%
  mutate(unit_new = paste(country, sector_new, sep = "_"))

# Collect any industry code the lookup does not cover
unmapped <- gross_trade_tbl %>%
  filter(is.na(sector_new) & sector != "finaldemand") %>%
  distinct(sector)

# Warn when an industry code was not mapped
if (nrow(unmapped) > 0) {
  warning("[10_data_creation] Unmapped ICIO sectors: ",
          paste(unmapped$sector, collapse = ", "))
}

# Sum the rows that now share a sec_id
gross_trade_tbl_new <- gross_trade_tbl %>%
  group_by(unit_new) %>%
  summarise(across(where(is.numeric), \(x) sum(x, na.rm = TRUE))) %>%
  ungroup()

# Convert back to a matrix keyed by country and sec_id
gross_trade_mat_new <- gross_trade_tbl_new %>%
  column_to_rownames("unit_new") %>%
  as.matrix()

# Sort rows and columns alphabetically
gross_trade_mat_new <- gross_trade_mat_new[order(rownames(gross_trade_mat_new)), ]
gross_trade_mat_new <- gross_trade_mat_new[, order(colnames(gross_trade_mat_new))]

# Split the column labels into country and sector
col_split      <- strsplit(colnames(gross_trade_mat_new), "_")
col_country    <- sapply(col_split, `[`, 1)
col_sector     <- sapply(col_split, `[`, 2)

# Apply the same sec_id lookup to the columns
col_sector_new <- sector_map[col_sector]
colnames(gross_trade_mat_new) <- paste(col_country, col_sector_new, sep = "_")

# Sort the columns again under the new labels
gross_trade_mat_new <- gross_trade_mat_new[, order(colnames(gross_trade_mat_new))]

# Replace missing cells with zero
gross_trade_mat_new[is.na(gross_trade_mat_new)] <- 0

# Carry the matrix forward under its export name
gross_trade_MATLAB <- gross_trade_mat_new

# ------------------------------------------------------------------------------
# Step 18: Sort the rows and columns of the matrix for MATLAB
# ------------------------------------------------------------------------------

cat("[10_data_creation] Sorting rows and columns...\n")

# Sort the rows alphabetically
gross_trade_MATLAB <- gross_trade_MATLAB[order(rownames(gross_trade_MATLAB)), ]

# Separate the sector columns from the final demand columns
numeric_cols <- colnames(gross_trade_MATLAB)[!grepl("_NA$", colnames(gross_trade_MATLAB))]
na_cols      <- colnames(gross_trade_MATLAB)[grepl("_NA$", colnames(gross_trade_MATLAB))]

# Order the sector columns by country and then by sector number
col_split <- strcapture("([A-Z]+)_([0-9]+)", numeric_cols,
                        proto = list(country = character(), sector = integer()))
ordered_numeric_cols <- numeric_cols[order(col_split$country, col_split$sector)]

# Place the final demand columns at the end
final_col_order    <- c(ordered_numeric_cols, na_cols)
gross_trade_MATLAB <- gross_trade_MATLAB[, final_col_order]

# Separate the sector rows from the final demand rows
rownames_vec <- rownames(gross_trade_MATLAB)
row_split    <- strcapture("([A-Z]+)_([0-9]+|NA)", rownames_vec,
                           proto = list(country = character(), sector = character()))
row_split$sector_num <- suppressWarnings(as.numeric(row_split$sector))
numeric_rows <- rownames_vec[!is.na(row_split$sector_num)]
na_rows      <- rownames_vec[is.na(row_split$sector_num)]

# Order the sector rows by country and then by sector number
ordered_numeric_rows <- numeric_rows[order(
  row_split$country[!is.na(row_split$sector_num)],
  row_split$sector_num[!is.na(row_split$sector_num)]
)]

# Place the final demand rows at the end
final_row_order    <- c(ordered_numeric_rows, na_rows)
gross_trade_MATLAB <- gross_trade_MATLAB[final_row_order, ]

# Rename the final demand labels from the NA placeholder
new_names <- gsub("_NA$", "_finaldemand", na_cols)
colnames(gross_trade_MATLAB)[colnames(gross_trade_MATLAB) %in% na_cols] <- new_names
rownames(gross_trade_MATLAB)[rownames(gross_trade_MATLAB) %in% na_cols] <- new_names

################################################################################
# SECTION: CO2 INTENSITIES
################################################################################

# ------------------------------------------------------------------------------
# Step 19: Prepare the production based CO2 panel
# ------------------------------------------------------------------------------

cat("[10_data_creation] Computing CO2 intensities for 2014...\n")

# Read the OECD production based emissions
co2_raw <- readRDS(TECO2_FILE)

# Retain and rename the variables used in the project
co2_raw <- co2_raw %>%
  select(
    exporter_code          = COU,
    exporter_industry_code = IND,
    year                   = Time,
    co2                    = ObsValue
  )

# Convert the year and emissions to numeric and harmonise the industry code
co2_raw <- co2_raw %>%
  mutate(
    across(c(year, co2), as.numeric),
    exporter_industry_code = str_replace(exporter_industry_code, "D", "")
  )

# Keep the baseline year
co2_raw <- co2_raw %>%
  filter(year == BASE_YEAR)

################################################################################
# SECTION: HS6 CONCORDANCE
################################################################################

# ------------------------------------------------------------------------------
# Step 20: Prepare the OECD BTDIxE conversion key
# ------------------------------------------------------------------------------

cat("[10_data_creation] Building HS6 concordance...\n")

# Read the HS6 to ISIC conversion key
btdixe <- read_excel(BTDIXE_KEY_FILE, sheet = "FromHSToISICToEC")

# Rename the product and label columns to the project convention
colnames(btdixe)[colnames(btdixe) == 'product'] <- 'HS6'
colnames(btdixe)[colnames(btdixe) == 'label']   <- 'OECD_HS6_label'

# Keep one ISIC description per HS6 code: the HS 2012 row where it exists, the nearest other
# revision otherwise
hs_revision_preference <- c("4", "5", "3", "2", "1", "0")
btdixe <- btdixe %>%
  mutate(hs_rank = match(HS, hs_revision_preference)) %>%
  arrange(HS6, hs_rank) %>%
  distinct(HS6, .keep_all = TRUE)

# Retain the HS6 code, its label, and the ISIC description
btdixe <- btdixe[, c("HS6", "OECD_HS6_label", "Desci4")]

# BTDIxE codes the printing lines at three digits (D181), the conversion scheme at two (D18)
btdixe$Desci4[btdixe$Desci4 == "D181"] <- "D18"

# ------------------------------------------------------------------------------
# Step 21: Prepare the CEPII BACI product codes
# ------------------------------------------------------------------------------

# Read the BACI product codes
baci_products <- read.csv(BACI_PRODUCTS_FILE)

# Pad the product codes to six digits
baci_products$code <- sprintf("%06d", baci_products$code)

# Rename the code column to the project convention
colnames(baci_products)[colnames(baci_products) == 'code'] <- 'HS6'

# ------------------------------------------------------------------------------
# Step 22: Assemble the HS6 to 22 sector concordance
# ------------------------------------------------------------------------------

# Merge on the HS6 code, base merge is used because it sorts by the key
btdixe_baci <- merge(btdixe, baci_products, by = "HS6")

# Drop the OECD label, which is not used later
btdixe_baci <- btdixe_baci[, !(colnames(btdixe_baci) %in% "OECD_HS6_label")]

# Remove duplicate rows
btdixe_baci <- btdixe_baci[!duplicated(btdixe_baci), ]

# Read the sector conversion scheme and remove the stray whitespace around its ISIC codes
sector_conv_R <- read_excel(SECTOR_CONV_FILE, sheet = "R")
sector_conv_R$Desci4 <- trimws(sector_conv_R$Desci4)

# Merge the sector conversion onto the HS6 concordance
concordance_hs6 <- merge(sector_conv_R, btdixe_baci, by = "Desci4")

# Stop when an HS6 line maps to more than one sector
stopifnot(!any(duplicated(concordance_hs6$HS6)))

# ------------------------------------------------------------------------------
# Step 23: Flag the CBAM covered lines and industries
# ------------------------------------------------------------------------------

# List the HS6 codes covered by the EU CBAM Regulation 2023/956 Annex I
CBAM_HS6_CODES <- c(
  "250700", "252310", "252321", "252329", "252330", "252390", "260112",
  "271600", "280410", "280800", "281410", "281420", "283421", "310210",
  "310221", "310229", "310230", "310240", "310250", "310260", "310280",
  "310290", "310510", "310520", "310530", "310540", "310551", "310559",
  "310590", "720110", "720120", "720150", "720211", "720219", "720241",
  "720249", "720260", "720310", "720390", "720510", "720521", "720529",
  "720610", "720690", "720711", "720712", "720719", "720720", "720810",
  "720825", "720826", "720827", "720836", "720837", "720838", "720839",
  "720840", "720851", "720852", "720853", "720854", "720890", "720915",
  "720916", "720917", "720918", "720925", "720926", "720927", "720928",
  "720990", "721011", "721012", "721020", "721030", "721041", "721049",
  "721050", "721061", "721069", "721070", "721090", "721113", "721114",
  "721119", "721123", "721129", "721190", "721210", "721220", "721230",
  "721240", "721250", "721260", "721310", "721320", "721391", "721399",
  "721410", "721420", "721430", "721491", "721499", "721510", "721550",
  "721590", "721610", "721621", "721622", "721631", "721632", "721633",
  "721640", "721650", "721661", "721669", "721691", "721699", "721710",
  "721720", "721730", "721790", "721810", "721891", "721899", "721911",
  "721912", "721913", "721914", "721921", "721922", "721923", "721924",
  "721931", "721932", "721933", "721934", "721935", "721990", "722011",
  "722012", "722020", "722090", "722100", "722211", "722219", "722220",
  "722230", "722240", "722300", "722410", "722490", "722511", "722519",
  "722530", "722540", "722550", "722591", "722592", "722599", "722611",
  "722619", "722620", "722691", "722692", "722699", "722710", "722720",
  "722790", "722810", "722820", "722830", "722840", "722850", "722860",
  "722870", "722880", "722920", "722990", "730110", "730120", "730210",
  "730230", "730240", "730290", "730300", "730411", "730419", "730422",
  "730423", "730424", "730429", "730431", "730439", "730441", "730449",
  "730451", "730459", "730490", "730511", "730512", "730519", "730520",
  "730531", "730539", "730590", "730611", "730619", "730621", "730629",
  "730630", "730640", "730650", "730661", "730669", "730690", "730711",
  "730719", "730721", "730722", "730723", "730729", "730791", "730792",
  "730793", "730799", "730810", "730820", "730830", "730840", "730890",
  "730900", "731010", "731021", "731029", "731100", "731811", "731812",
  "731813", "731814", "731815", "731816", "731819", "731821", "731822",
  "731823", "731824", "731829", "732611", "732619", "732620", "732690",
  "760110", "760120", "760310", "760320", "760410", "760421", "760429",
  "760511", "760519", "760521", "760529", "760611", "760612", "760691",
  "760692", "760711", "760719", "760720", "760810", "760820", "760900",
  "761010", "761090", "761100", "761210", "761290", "761300", "761410",
  "761490", "761610", "761691", "761699"
)

# Flag the covered HS6 lines and the four covered industries
concordance_hs6 <- concordance_hs6 %>%
  mutate(
    CBAM        = as.integer(HS6 %in% CBAM_HS6_CODES),
    CBAM_sector = as.integer(sec_id %in% CBAM_SECTORS)
  )

################################################################################
# SECTION: VALIDATION AND OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 24: Validate the gross trade matrix
# ------------------------------------------------------------------------------

# Stop when the matrix does not hold the expected number of sector rows
stopifnot(nrow(gross_trade_MATLAB) == N * S)

# Stop when the four CBAM industries are not all present in the concordance
stopifnot(all(CBAM_SECTORS %in% concordance_hs6$sec_id))

# Stop when no HS6 line was flagged as CBAM covered
stopifnot(sum(concordance_hs6$CBAM) > 0)

# ------------------------------------------------------------------------------
# Step 25: Export the results
# ------------------------------------------------------------------------------

cat("[10_data_creation] Writing outputs...\n")

# Create the output directories when they do not exist
dir.create(path_input("matlab_inputs"), showWarnings = FALSE, recursive = TRUE)
dir.create(path_output("tables"),       showWarnings = FALSE, recursive = TRUE)
dir.create(path_intermediate(), showWarnings = FALSE, recursive = TRUE)

# Save the gross trade matrix for the MATLAB solver
write.csv(gross_trade_MATLAB, OUT_GROSS_TRADE)

# Save the CO2 intensity panel for 50_results.R
saveRDS(co2_raw, OUT_CO2_INTENSITY)

# Save the HS6 concordance for 40_cbam_coverage.R and 80_tables.R
saveRDS(concordance_hs6, OUT_CONCORDANCE)

# ------------------------------------------------------------------------------
# Step 26: Report what was produced
# ------------------------------------------------------------------------------

# Report the matrix dimensions and the concordance size
message(sprintf(
  "10_data_creation: gross trade matrix %d x %d, concordance %d HS6 lines",
  nrow(gross_trade_MATLAB), ncol(gross_trade_MATLAB), nrow(concordance_hs6)
))







