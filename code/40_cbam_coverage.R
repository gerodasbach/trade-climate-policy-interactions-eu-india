################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      40_cbam_coverage
# Purpose:     Draw the CBAM coverage of Indian goods exports to the EU in
#              2014, at industry level and at HS6 level, Figures 5 and 6
#
# Inputs:      input/icio/ICIO2021_2014.csv
#              input/concordance/sector_conversion_scheme.xlsx
#              input/concordance/product_codes_HS12_V202401.csv
#              input/baci/BACI_HS12_Y2014_V202401b.csv (optional)
#              input/baci/country_codes_V202401.csv (optional)
#              intermediate/concordance_22sectors.rds
#
# Outputs:     output/figures/figure5_cbam_coverage_btdixe.png (when BACI is present)
#              output/figures/figure6_cbam_coverage_baci.png (when BACI is present)
#
# Note:        Figures 5 and 6 need the BACI file from the Zenodo record; without it
#              both figures are skipped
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

# Raw data and results of earlier scripts read by this script
ICIO_FILE        <- path_input("icio", "ICIO2021_2014.csv")
CONCORDANCE_RDS  <- path_intermediate("concordance_22sectors.rds")
SECTOR_CONV_FILE <- path_input("concordance", "sector_conversion_scheme.xlsx")
BACI_PRODUCTS    <- path_input("concordance", "product_codes_HS12_V202401.csv")
BACI_FILE        <- path_input("baci", "BACI_HS12_Y2014_V202401b.csv")
BACI_COUNTRIES   <- path_input("baci", "country_codes_V202401.csv")

# Figures written by this script
OUT_FIG_5 <- path_output("figures", "figure5_cbam_coverage_btdixe.png")
OUT_FIG_6 <- path_output("figures", "figure6_cbam_coverage_baci.png")

# ------------------------------------------------------------------------------
# Step 3: Declare the country and sector groupings
# ------------------------------------------------------------------------------

# The appendix figures use the 27 member states, the model folds the United Kingdom into the EU
EU_COUNTRIES_27 <- c("AUT", "BEL", "BGR", "CYP", "CZE", "DNK", "EST", "FIN",
                     "FRA", "DEU", "GRC", "HRV", "HUN", "IRL", "ITA", "LUX",
                     "LVA", "LTU", "MLT", "NLD", "POL", "PRT", "ROU", "ESP",
                     "SVK", "SVN", "SWE")

# Goods industries
GOODS_SEC_IDS <- 1:21

# ------------------------------------------------------------------------------
# Step 4: Verify the inputs and establish whether BACI is available
# ------------------------------------------------------------------------------

# Figures 5 and 6 are drawn only when both BACI files are present
has_baci <- file.exists(BACI_FILE) && file.exists(BACI_COUNTRIES)

# Collect the files this script cannot run without
required_files <- c(ICIO_FILE, CONCORDANCE_RDS, SECTOR_CONV_FILE,
                    BACI_PRODUCTS)

# Stop with a readable message when one of them is missing
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("[40_cbam_coverage] Required input not found:\n  %s\n", f),
         "Please verify input/ is fully populated. See the README, Data Availability.")
  }
}

cat("[40_cbam_coverage] All required inputs present.\n")

# Create the figure directory when it does not exist
dir.create(path_output("figures"), showWarnings = FALSE, recursive = TRUE)

################################################################################
# SECTION: INDIA TO EU TRADE PANEL
################################################################################

if (!has_baci) {

  # Report the skip and carry on, since both figures rest on the BACI flows
  cat("[40_cbam_coverage] BACI 2014 file not available, skipping figures 5 and 6\n")
  cat("[40_cbam_coverage] See the README, Data Availability, for how to obtain it\n")

} else {

# ------------------------------------------------------------------------------
# Step 5: Read the ICIO 2014 cross section
# ------------------------------------------------------------------------------

  cat("[40_cbam_coverage] Loading ICIO 2014 (~80 MB) and reshaping it to long form (several minutes)...\n")

  # Read the input output table
  icio_2014 <- read_csv(ICIO_FILE, show_col_types = FALSE,
                        name_repair = "unique_quiet") %>%
    column_to_rownames("...1")

  # Remove the household services category, which is out of scope
  icio_2014 <- icio_2014[!grepl("97T98", names(icio_2014))]
  icio_2014 <- icio_2014[!grepl("97T98", rownames(icio_2014)), ]

# ------------------------------------------------------------------------------
# Step 6: Reshape to bilateral flows by exporting industry
# ------------------------------------------------------------------------------

  # Pivot to long form and sum across the importing industries and final demand
  icio_long <- icio_2014 %>%
    rownames_to_column("exporter_industry") %>%
    pivot_longer(cols = -exporter_industry,
                 names_to = "importer_industry",
                 values_to = "values") %>%
    separate(exporter_industry,
             into = c("exporter_code", "exporter_industry_code"),
             sep = "_") %>%
    separate(importer_industry,
             into = c("importer_code", "importer_industry_code"),
             sep = "_") %>%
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
# Step 7: Keep the Indian goods exports to the 27 member states
# ------------------------------------------------------------------------------

  # Read the industry code to sector identifier lookup
  sector_conv_R_for_panel <- read_excel(SECTOR_CONV_FILE, sheet = "R") %>%
    rename(exporter_industry_code = TEDR_exporter_industry_code_agg) %>%
    select(exporter_industry_code, sec_id) %>%
    distinct()

  # Filter to the India to EU dyads and aggregate to the 22 sector goods industries
  co2_in_goods_exports <- icio_long %>%
    filter(exporter_code == "IND",
           importer_code %in% EU_COUNTRIES_27) %>%
    left_join(sector_conv_R_for_panel, by = "exporter_industry_code",
              relationship = "many-to-many") %>%
    filter(!is.na(sec_id)) %>%
    group_by(exporter_code, importer_code, sec_id) %>%
    summarise(values = sum(values, na.rm = TRUE), .groups = "drop") %>%
    rename(exporter_industry_code = sec_id) %>%
    filter(exporter_industry_code %in% GOODS_SEC_IDS)

################################################################################
# SECTION: FIGURE 5, INDUSTRY LEVEL COVERAGE
################################################################################

# ------------------------------------------------------------------------------
# Step 8: Attach the CBAM flags at HS6 granularity
# ------------------------------------------------------------------------------

  cat("[40_cbam_coverage] Building figure 5 (BACI and TEDR sides)...\n")

  # Open a graphics device that writes no file, so R leaves no Rplots.pdf behind
  pdf(NULL)

  # Read the HS6 concordance with its CBAM flags
  CBAM_table <- readRDS(CONCORDANCE_RDS)

  # Read the BACI product codes and pad them to six digits
  product_codes_BACI <- read.csv(BACI_PRODUCTS)
  product_codes_BACI$code <- sprintf("%06d", product_codes_BACI$code)
  colnames(product_codes_BACI)[colnames(product_codes_BACI) == "code"] <- "HS6"

  # Attach the product codes to the CBAM concordance
  TEDR_BACI_HS6 <- merge(CBAM_table, product_codes_BACI, by = "HS6")

  # Drop the duplicated description column carried in by the merge
  if ("description.x" %in% colnames(TEDR_BACI_HS6)) {
    TEDR_BACI_HS6 <- TEDR_BACI_HS6 %>% select(-description.x)
  }

  # Name the surviving description column
  if ("description.y" %in% colnames(TEDR_BACI_HS6)) {
    TEDR_BACI_HS6 <- TEDR_BACI_HS6 %>%
      rename(BACI_description = description.y)
  }

  # Remove duplicate rows
  TEDR_BACI_HS6 <- TEDR_BACI_HS6[!duplicated(TEDR_BACI_HS6), ]

  # Read the BACI country codes
  country_codes_BACI <- read.csv(BACI_COUNTRIES)

  # Country groupings used to flag the exporter and importer sides
  OECD_LIST <- c("AUS", "CAN", "CHL", "COL", "CRI", "ISL", "ISR", "JPN",
                 "KOR", "MEX", "NZL", "NOR", "CHE", "TUR", "GBR", "USA")
  NON_OECD_LIST <- c("ARG", "BRA", "BRN", "KHM", "CHN", "IDN", "IND", "HKG",
                     "KAZ", "LAO", "MYS", "MAR", "MMR", "PER", "PHL", "RUS",
                     "SAU", "SGP", "ZAF", "TWN", "THA", "TUN", "VNM")

  # Flag each BACI country and name the columns for the exporter or importer side
  build_country_codes <- function(role) {
    cc <- country_codes_BACI %>%
      select(country_code, country_iso3) %>%
      mutate(
        EU_flag      = country_iso3 %in% EU_COUNTRIES_27,
        OECD_flag    = country_iso3 %in% OECD_LIST,
        nonOECD_flag = country_iso3 %in% NON_OECD_LIST,
        IND_flag     = country_iso3 == "IND",
        ROW_flag     = !(country_iso3 %in% EU_COUNTRIES_27 |
                         country_iso3 %in% OECD_LIST |
                         country_iso3 %in% NON_OECD_LIST |
                         country_iso3 == "IND"))
    cc$country_iso3[cc$ROW_flag] <- "ROW"
    cc <- cc %>%
      transmute(country_code,
                iso          = country_iso3,
                EU           = as.integer(EU_flag),
                OECD         = as.integer(OECD_flag),
                nonOECD      = as.integer(nonOECD_flag),
                IND          = as.integer(IND_flag),
                ROW          = as.integer(ROW_flag))
    if (role == "exporter") {
      cc <- cc %>% rename(
        exporter_country_code = country_code,
        exporter_code         = iso,
        EU_exporter           = EU,
        OECD_exporter         = OECD,
        non_OECD_exporter     = nonOECD,
        IND_exporter          = IND,
        ROW_exporter          = ROW)
    } else {
      cc <- cc %>% rename(
        importer_country_code = country_code,
        importer_code         = iso,
        EU_importer           = EU,
        OECD_importer         = OECD,
        non_OECD_importer     = nonOECD,
        IND_importer          = IND,
        ROW_importer          = ROW)
    }
    cc
  }

  # Build the two sides
  exporter_codes_BACI <- build_country_codes("exporter")
  importer_codes_BACI <- build_country_codes("importer")

  # Read the BACI trade flows and pad the product codes
  cat("[40_cbam_coverage]   loading BACI 2014 (~488 MB, several minutes)...\n")
  BACI <- read.csv(BACI_FILE) %>%
    select(i, j, k, v) %>%
    mutate(k = sprintf("%06d", k)) %>%
    rename(exporter_country_code = i,
           importer_country_code = j)

  # Attach the exporter flags
  df2 <- merge(BACI, exporter_codes_BACI,
               by = "exporter_country_code", all.x = TRUE)

  # Attach the importer flags
  df2 <- merge(df2, importer_codes_BACI,
               by = "importer_country_code", all.x = TRUE) %>%
    select(exporter_code, importer_code, k, v,
           EU_importer, IND_exporter)

  # Keep the India to EU flows
  BACI_EU_IND <- df2 %>%
    filter(EU_importer == 1, IND_exporter == 1) %>%
    select(-EU_importer, -IND_exporter)
  colnames(BACI_EU_IND)[colnames(BACI_EU_IND) == "k"] <- "HS6"

  # Attach the CBAM flags of each HS6 line and keep the goods industries
  TEDR_BACI <- merge(CBAM_table, BACI_EU_IND, by = "HS6") %>%
    filter(sec_id %in% GOODS_SEC_IDS)
  TEDR_BACI <- TEDR_BACI[!duplicated(TEDR_BACI), ]

# ------------------------------------------------------------------------------
# Step 9: Aggregate exports by industry and coverage status
# ------------------------------------------------------------------------------

  # Sum the BACI exports within industry and CBAM flag, in billion USD
  EU_IND_imports <- TEDR_BACI %>%
    group_by(exporter_industry_code = sec_id, CBAM_sector, CBAM) %>%
    summarise(EU_IND_imports = sum(v), .groups = "drop") %>%
    mutate(EU_IND_imports_billion = EU_IND_imports / 1000000)

  # Treat the coverage flag as a factor so the bars stack
  EU_IND_imports$CBAM <- as.factor(EU_IND_imports$CBAM)

  # Report the covered share of each industry's exports and the covered total
  coverage <- EU_IND_imports %>%
    group_by(exporter_industry_code) %>%
    summarise(total_bn   = sum(EU_IND_imports_billion),
              covered_bn = sum(EU_IND_imports_billion[CBAM == "1"]),
              .groups = "drop") %>%
    filter(covered_bn > 0)
  cat("[40_cbam_coverage]   covered share of exports (industry: share):",
      paste(sprintf("%d: %.4f", coverage$exporter_industry_code, coverage$covered_bn / coverage$total_bn),
            collapse = ", "), "\n")
  cat(sprintf("[40_cbam_coverage]   CBAM goods %.3f billion USD of %.3f billion USD goods exports\n",
              sum(coverage$covered_bn), sum(EU_IND_imports$EU_IND_imports_billion)))

# ------------------------------------------------------------------------------
# Step 10: Draw the left panel, exports split by coverage
# ------------------------------------------------------------------------------

  # Stacked bars, violet for the covered share and grey for the rest
  figure5_left <- ggplot(EU_IND_imports, aes(
      x    = exporter_industry_code,
      y    = EU_IND_imports_billion,
      fill = CBAM)) +
    geom_bar(position = "stack", stat = "identity") +
    xlab("Industry") +
    ylab("Exports in Current Billion USD") +
    scale_fill_manual(
      values = c("1" = CEPII_DARK_VIOLET, "0" = CEPII_LIGHT_GREY),
      labels = c("1" = "CBAM",            "0" = "No CBAM")) +
    scale_x_continuous(breaks = 1:21) +
    theme(
      plot.title       = element_text(size = 0),
      axis.title.x     = element_text(size = 24, face = "bold"),
      axis.title.y     = element_text(size = 24, face = "bold"),
      axis.text.x      = element_text(size = 18, angle = 90,
                                      vjust = 0.5, hjust = 1,
                                      color = "black"),
      axis.text.y      = element_text(size = 18, color = "black"),
      panel.background = element_rect(fill = "white", color = "black"),
      panel.grid.major = element_blank(),
      panel.grid.minor = element_blank(),
      legend.key       = element_rect(fill = "white", color = "black"),
      legend.title     = element_text(size = 20, face = "bold"),
      legend.text      = element_text(size = 18),
      legend.position  = "right",
      plot.margin      = margin(10, 30, 10, 30))

# ------------------------------------------------------------------------------
# Step 11: Draw the right panel, exports without the coverage overlay
# ------------------------------------------------------------------------------

  # Sum the ICIO exports by industry, in billion USD
  EU_IND_imports_TEDR <- co2_in_goods_exports %>%
    group_by(exporter_industry_code) %>%
    summarise(EU_IND_imports_TEDR = sum(values / 1000),
              .groups = "drop") %>%
    arrange(exporter_industry_code)

  # Plain bars in the primary palette colour
  figure5_right <- ggplot(EU_IND_imports_TEDR, aes(
      x = factor(exporter_industry_code),
      y = EU_IND_imports_TEDR)) +
    geom_bar(stat = "identity", fill = CEPII_DARK_GREEN) +
    xlab("Industry") +
    ylab("Exports in Current Billion USD") +
    theme(
      plot.title       = element_text(size = 0),
      axis.title.x     = element_text(size = 24, face = "bold"),
      axis.title.y     = element_text(size = 24, face = "bold"),
      axis.text.x      = element_text(size = 18, angle = 90,
                                      vjust = 0.5, hjust = 1,
                                      color = "black"),
      axis.text.y      = element_text(size = 18, color = "black"),
      panel.background = element_rect(fill = "white", color = "black"),
      panel.grid.major = element_blank(),
      panel.grid.minor = element_blank(),
      legend.position  = "none",
      plot.margin      = margin(10, 30, 10, 30))

# ------------------------------------------------------------------------------
# Step 12: Combine the panels and save Figure 5
# ------------------------------------------------------------------------------

  # Give the left panel three fifths of the canvas so its 21 bars stay legible
  figure5 <- arrangeGrob(
    figure5_left, figure5_right,
    ncol   = 2,
    widths = c(3, 2))

  # Save the combined figure
  ggsave(
    filename = OUT_FIG_5,
    plot     = figure5,
    width    = 13.4,
    height   = 6.7,
    dpi      = 600,
    units    = "in",
    bg       = "white")

  cat(sprintf("[40_cbam_coverage] figure5_cbam_coverage_btdixe.png written to %s\n", OUT_FIG_5))

################################################################################
# SECTION: FIGURE 6, HS6 LEVEL COVERAGE
################################################################################

# ------------------------------------------------------------------------------
# Step 13: Draw Figure 6 from the same BACI flows
# ------------------------------------------------------------------------------

  cat("[40_cbam_coverage] Building figure 6 (BACI side)...\n")

  # Sum exports within sector and coverage status, in billion USD
  EU_IND_imports_BACI <- TEDR_BACI %>%
    group_by(sec_id, CBAM_sector, CBAM) %>%
    summarise(EU_IND_imports_BACI = sum(v / 1000000),
              .groups = "drop") %>%
    arrange(sec_id)

  # Order the coverage flag so uncovered stacks below covered
  EU_IND_imports_BACI$CBAM <- factor(EU_IND_imports_BACI$CBAM, levels = c("0", "1"))

  # Keep the four CBAM covered industries
  EU_IND_imports_BACI_CBAM <- EU_IND_imports_BACI %>%
    filter(CBAM_sector == 1)

  # Draw the HS6 level coverage within the four covered industries
  figure6 <- ggplot(EU_IND_imports_BACI_CBAM, aes(
      fill = CBAM,
      y    = EU_IND_imports_BACI,
      x    = factor(sec_id))) +
    geom_bar(position = "stack", stat = "identity") +
    xlab("Industry") +
    ylab("Exports in Current Billion USD") +
    theme_minimal() +
    theme(
      axis.text.x      = element_text(angle = 90, vjust = 0.5,
                                      hjust = 1, size = 18,
                                      color = "black"),
      axis.text.y      = element_text(size = 18, color = "black"),
      axis.title.x     = element_text(size = 24, face = "bold",
                                      color = "black"),
      axis.title.y     = element_text(size = 24, face = "bold",
                                      color = "black"),
      legend.title     = element_text(size = 22, face = "bold",
                                      color = "black"),
      legend.text      = element_text(size = 20, color = "black"),
      plot.title       = element_text(size = 0),
      panel.background = element_rect(fill = "white", color = "black"),
      legend.key       = element_rect(fill = "white", color = "black"),
      legend.position  = "right",
      panel.grid.major = element_blank(),
      panel.grid.minor = element_blank()) +
    scale_fill_manual(
      values = c("1" = CEPII_DARK_VIOLET, "0" = CEPII_LIGHT_GREY),
      labels = c("1" = "CBAM",            "0" = "No CBAM")) +
    scale_x_discrete(labels = c("10", "13", "14", "15"))

  # Save the figure
  ggsave(
    filename = OUT_FIG_6,
    plot     = figure6,
    width    = 7.3,
    height   = 6.7,
    dpi      = 600,
    units    = "in",
    bg       = "white")

  cat(sprintf("[40_cbam_coverage] figure6_cbam_coverage_baci.png written to %s\n", OUT_FIG_6))

  # Close the device opened before the figure work
  dev.off()

}

################################################################################
# SECTION: OUTPUTS
################################################################################

# ------------------------------------------------------------------------------
# Step 14: Report what was produced
# ------------------------------------------------------------------------------

# Name the figures written, when they were drawn
cat("\n[40_cbam_coverage] DONE.\n")
if (has_baci) cat(sprintf("[40_cbam_coverage]   %s\n", OUT_FIG_5))
if (has_baci) cat(sprintf("[40_cbam_coverage]   %s\n", OUT_FIG_6))
