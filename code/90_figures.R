################################################################################
# Title:       Trade and Climate Policy Interactions: The Case of an EU-India
#              FTA and a Carbon Border Adjustment Mechanism
# Journal:     International Economics
# Script:      90_figures
# Purpose:     Draw Figures 1 to 4, 7 and 8
#
# Inputs:      intermediate/co2_changes_sector.rds
#              intermediate/decomposition_world.rds
#              intermediate/welfare_net_of_damages.rds
#              intermediate/sales_changes_eu_india.rds
#
# Outputs:     output/figures/figure1_sector_intensities.png
#              output/figures/figure2_decomposition.png
#              output/figures/figure3_welfare_with_without_damages.png
#              output/figures/figure4_omega_sensitivity.png
#              output/figures/figure7_country_trade_changes.png
#              output/figures/figure8_country_co2_changes.png
#
# Note:        Figures 5 and 6 come from 40_cbam_coverage.R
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
IN_DECOMP_WORLD  <- path_intermediate("decomposition_world.rds")
IN_WELFARE_NET   <- path_intermediate("welfare_net_of_damages.rds")
IN_SALES_CHANGES <- path_intermediate("sales_changes_eu_india.rds")
IN_CO2_SECTOR    <- path_intermediate("co2_changes_sector.rds")

# Files written by this script
OUT_FIG_1 <- path_output("figures", "figure1_sector_intensities.png")
OUT_FIG_2 <- path_output("figures", "figure2_decomposition.png")
OUT_FIG_3 <- path_output("figures", "figure3_welfare_with_without_damages.png")
OUT_FIG_4 <- path_output("figures", "figure4_omega_sensitivity.png")
OUT_FIG_7 <- path_output("figures", "figure7_country_trade_changes.png")
OUT_FIG_8 <- path_output("figures", "figure8_country_co2_changes.png")

dir.create(path_output("figures"), showWarnings = FALSE, recursive = TRUE)

################################################################################
# SECTION: FIGURE 1, SECTOR PROFILE OF EU-INDIA TRADE
################################################################################

# ------------------------------------------------------------------------------
# Step 3: Read the baseline panel
# ------------------------------------------------------------------------------

cat("[90_figures] Building figure 1 (sector intensities)...\n")

# Open a graphics device that writes no file, so R leaves no Rplots.pdf behind
pdf(NULL)

# Baseline trade, emission intensities and embodied emissions per bilateral sector flow
co2_bil <- readRDS(IN_CO2_SECTOR)

# ------------------------------------------------------------------------------
# Step 4: Build the sector series of the two directions
# ------------------------------------------------------------------------------

# Exports in billion USD, emission intensity in tonnes per million USD, embodied emissions in Mt,
# and a mark for the four CBAM covered sectors, so they can be shaded apart
sector_series <- co2_bil %>%
  transmute(exporter_code, importer_code, sec_id,
            value_bn = value_bau / 1000,
            intensity_t_per_million = co2_intensity * 1e6,
            co2_mt = CO2,
            CBAM = factor(ifelse(sec_id %in% CBAM_SECTORS, 1, 0)))

# India's exports to the EU and the EU's exports to India
ind_to_eu <- sector_series %>% filter(exporter_code == "IND", importer_code == "EUN")
eu_to_ind <- sector_series %>% filter(exporter_code == "EUN", importer_code == "IND")

# Stop when a direction is not one row per sector
stopifnot(nrow(ind_to_eu) == N_SECTORS,
          nrow(eu_to_ind) == N_SECTORS)

# ------------------------------------------------------------------------------
# Step 5: Define the shared scale, theme and panel function
# ------------------------------------------------------------------------------

# Shade the CBAM sectors in the accent colour and the rest in grey
cbam_fill <- scale_fill_manual(
  values = c("0" = CEPII_LIGHT_GREY, "1" = CEPII_DARK_VIOLET),
  labels = c("0" = "Non-CBAM", "1" = "CBAM"))

# One theme across the six panels
theme_fig1 <- theme_minimal(base_size = 14) +
  theme(
    axis.text.x      = element_text(size = 12, color = "black"),
    axis.text.y      = element_text(size = 12, color = "black"),
    axis.title       = element_text(size = 14, face = "bold"),
    legend.title     = element_blank(),
    legend.text      = element_text(size = 12),
    panel.grid.major.x = element_blank(),
    panel.grid.minor   = element_blank(),
    panel.background = element_rect(fill = "white", color = "black"))

# One panel, a bar per sector
sector_panel <- function(df, column, xlab, ylab) {
  ggplot(df, aes(x = factor(sec_id), y = .data[[column]], fill = CBAM)) +
    geom_col() +
    labs(x = xlab, y = ylab) +
    cbam_fill +
    theme_fig1
}

# ------------------------------------------------------------------------------
# Step 6: Assemble the two columns and save Figure 1
# ------------------------------------------------------------------------------

# India's side, three panels stacked
ind_column <- arrangeGrob(
  sector_panel(ind_to_eu, "value_bn",                NULL,       "Exports IND -> EU\n(bn USD)"),
  sector_panel(ind_to_eu, "intensity_t_per_million", NULL,       "CO2 intensity\n(t per M USD)"),
  sector_panel(ind_to_eu, "co2_mt",                  "Industry", "Embodied CO2\n(Mt)"),
  ncol = 1)

# The EU's side, three panels stacked
eu_column <- arrangeGrob(
  sector_panel(eu_to_ind, "value_bn",                NULL,       "Exports EU -> IND\n(bn USD)"),
  sector_panel(eu_to_ind, "intensity_t_per_million", NULL,       "CO2 intensity\n(t per M USD)"),
  sector_panel(eu_to_ind, "co2_mt",                  "Industry", "Embodied CO2\n(Mt)"),
  ncol = 1)

# Place the two columns side by side
figure1 <- arrangeGrob(ind_column, eu_column, ncol = 2)

ggsave(OUT_FIG_1, figure1,
       width = 14, height = 10, dpi = 600, bg = "white")
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_1))

################################################################################
# SECTION: FIGURE 2, SCALE AND COMPOSITION EFFECTS
################################################################################

# ------------------------------------------------------------------------------
# Step 7: Reshape the world decomposition to long form
# ------------------------------------------------------------------------------

cat("[90_figures] Building figure 2 (decomposition)...\n")

decomp_world <- readRDS(IN_DECOMP_WORLD)

# One row per scenario, group of sectors and effect
decomp_long <- decomp_world %>%
  select(scenario_label, sector_group, Scale = WSE, Composition = WCE) %>%
  pivot_longer(cols = c(Scale, Composition),
               names_to = "effect", values_to = "value") %>%
  mutate(
    scenario_label = factor(scenario_label, levels = SCENARIO_LABELS),
    sector_group = factor(sector_group,
                          levels = c("all", "CBAM", "non-CBAM"),
                          labels = c("All sectors", "CBAM", "Non-CBAM")),
    effect = factor(effect, levels = c("Scale", "Composition")))

# Stop when a scenario label failed to match one of the three levels
stopifnot(!any(is.na(decomp_long$scenario_label)))

# ------------------------------------------------------------------------------
# Step 8: Draw and save Figure 2
# ------------------------------------------------------------------------------

# One theme across Figures 2, 3 and 4
theme_fig234 <- theme_bw(base_size = 16) +
  theme(
    panel.grid.major.x = element_blank(),
    strip.background   = element_rect(fill = CEPII_LIGHT_GREY, color = NA),
    strip.text         = element_text(face = "bold", size = 16),
    axis.text.x        = element_text(size = 14),
    axis.text.y        = element_text(size = 14),
    axis.title.y       = element_text(size = 16,
                                      margin = margin(r = 8)))

# Paired bars per group of sectors, one facet per scenario
figure2 <- ggplot(decomp_long,
                  aes(x = sector_group, y = value, fill = effect)) +
  geom_col(position = position_dodge(0.85), width = 0.75) +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.4) +
  facet_wrap(~ scenario_label, nrow = 1) +
  scale_fill_manual(values = c("Scale" = CEPII_DARK_GREEN,
                               "Composition" = CEPII_LIGHT_GREEN),
                    name = NULL) +
  scale_y_continuous(breaks = pretty_breaks(6)) +
  labs(x = NULL,
       y = expression("Effect on emissions  ("*Mt~CO[2]*")")) +
  theme_fig234 +
  theme(
    legend.position = "top",
    legend.text     = element_text(size = 16),
    legend.key.size = unit(0.8, "cm"))

ggsave(OUT_FIG_2, figure2,
       width = 11, height = 5, dpi = 600, bg = "white")
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_2))

################################################################################
# SECTION: FIGURE 3, WELFARE WITH AND WITHOUT DAMAGES
################################################################################

# ------------------------------------------------------------------------------
# Step 9: Select the countries the figure names
# ------------------------------------------------------------------------------

cat("[90_figures] Building figure 3 (welfare with and without damages)...\n")

welfare_net <- readRDS(IN_WELFARE_NET)

# Hold the carbon value at the headline level and label the scenarios
welfare_focus <- welfare_net %>%
  filter(omega_usd_per_tco2 == OMEGA_SCC) %>%
  mutate(scenario_label = SCENARIO_LABELS[scenario])

# The ten third countries that move most, on either welfare measure
key_countries <- welfare_focus %>%
  group_by(exporter_code) %>%
  summarise(max_abs = max(abs(dR), abs(dW_net))) %>%
  arrange(desc(max_abs)) %>%
  filter(!exporter_code %in% c("EUN", "IND")) %>%
  slice_head(n = 10) %>%
  pull(exporter_code)

# The two parties to the agreement are always shown
countries_to_plot <- c("EUN", "IND", key_countries)

# ------------------------------------------------------------------------------
# Step 10: Reshape to one row per country and welfare measure
# ------------------------------------------------------------------------------

# The x axis holds the two measures, welfare gross of damages and net of them
welfare_plot_data <- welfare_focus %>%
  filter(exporter_code %in% countries_to_plot) %>%
  pivot_longer(c(dR, dW_net), names_to = "metric", values_to = "value") %>%
  mutate(
    scenario_label = factor(scenario_label, levels = SCENARIO_LABELS),
    is_focus = exporter_code %in% c("EUN", "IND"))

# Axis levels in maths, omega = 0 and omega = the headline value, units in the caption
omega_labels <- c(expression(omega == 0), as.expression(bquote(omega == .(OMEGA_SCC))))

# ------------------------------------------------------------------------------
# Step 11: Draw and save Figure 3
# ------------------------------------------------------------------------------

# One slope per country, the EU and India picked out against the third countries
figure3 <- ggplot(welfare_plot_data,
                  aes(x = metric, y = value,
                      group = exporter_code)) +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.4) +
  geom_line(aes(color = is_focus,
                alpha = is_focus,
                linewidth = is_focus)) +
  geom_point(aes(color = is_focus, size = is_focus)) +
  geom_text_repel(
    data = welfare_plot_data %>% filter(metric == "dW_net"),
    aes(label = exporter_code, color = is_focus),
    seed               = 42,
    hjust              = 0,
    nudge_x            = 0.10,
    direction          = "y",
    min.segment.length = 0,
    segment.size       = 0.25,
    segment.color      = CEPII_LIGHT_GREY,
    size               = 4.5,
    box.padding        = 0.20,
    point.padding      = 0.10,
    max.overlaps       = Inf) +
  scale_color_manual(values = c("FALSE" = CEPII_LIGHT_GREY,
                                "TRUE"  = CEPII_DARK_VIOLET),
                     guide = "none") +
  scale_alpha_manual(values = c("FALSE" = 0.55, "TRUE"  = 1.0),
                     guide = "none") +
  scale_linewidth_manual(values = c("FALSE" = 0.4, "TRUE"  = 0.9),
                         guide = "none") +
  scale_size_manual(values = c("FALSE" = 1.4, "TRUE"  = 2.4),
                    guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(7)) +
  scale_x_discrete(labels = omega_labels) +
  facet_wrap(~ scenario_label, nrow = 1) +
  labs(x = NULL,
       y = "Welfare change (% of baseline real consumption)") +
  theme_fig234 +
  expand_limits(x = c(0.5, 2.9))

ggsave(OUT_FIG_3, figure3,
       width = 12, height = 6, dpi = 600, bg = "white")
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_3))

################################################################################
# SECTION: FIGURE 4, CARBON VALUE SENSITIVITY
################################################################################

# ------------------------------------------------------------------------------
# Step 12: Compute India's break-even carbon value
# ------------------------------------------------------------------------------

cat("[90_figures] Building figure 4 (omega sensitivity under BAU-CBAM)...\n")

# Trace the two parties across the carbon value grid, under CBAM alone
welfare_omega <- welfare_net %>%
  filter(scenario == "bau_cbam", exporter_code %in% c("IND", "EUN")) %>%
  mutate(country = ifelse(exporter_code == "IND", "India", "EU"))

# The carbon value at which India's welfare change turns positive
india_cbam <- welfare_omega %>%
  filter(exporter_code == "IND") %>%
  slice(1)
omega_star_ind_cbam <- with(india_cbam, dR * Y_B / (dE * 100))

# Put each country's name at the right-hand end of its line
label_pos <- welfare_omega %>%
  filter(omega_usd_per_tco2 == max(omega_usd_per_tco2))

y_max <- max(welfare_omega$dW_net)

# ------------------------------------------------------------------------------
# Step 13: Draw and save Figure 4
# ------------------------------------------------------------------------------

# Two lines over the carbon value grid with the break-even and the headline marked
figure4 <- ggplot(welfare_omega,
                  aes(x = omega_usd_per_tco2, y = dW_net, color = country)) +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.4) +
  geom_vline(xintercept = OMEGA_SCC, color = "grey40", linewidth = 0.6) +
  geom_vline(xintercept = omega_star_ind_cbam, color = CEPII_DARK_VIOLET,
             linewidth = 0.6, linetype = "dashed") +
  geom_line(linewidth = 1.2) +
  geom_point(size = 2.6) +
  geom_text(data = label_pos,
            aes(label = country),
            hjust = -0.15, vjust = 0.5, size = 5, fontface = "bold") +
  annotate("text",
           x = omega_star_ind_cbam, y = y_max * 0.92,
           label = sprintf("\u03c9* \u2248 $%d", round(omega_star_ind_cbam)),
           color = CEPII_DARK_VIOLET, size = 4.5,
           hjust = -0.15, fontface = "italic") +
  annotate("text",
           x = OMEGA_SCC, y = y_max * 0.92,
           label = sprintf("paper benchmark  $%d", OMEGA_SCC),
           color = "grey40", size = 4.0,
           hjust = -0.10, fontface = "italic") +
  scale_x_continuous(breaks = OMEGA_GRID_ROBUSTNESS,
                     limits = c(25, 300)) +
  scale_y_continuous(breaks = pretty_breaks(6)) +
  scale_color_manual(values = c("India" = CEPII_DARK_VIOLET,
                                "EU"    = CEPII_DARK_GREEN),
                     guide = "none") +
  labs(
    x = expression("Social cost of carbon " * omega ~ " ($/tCO"[2] * ")"),
    y = "Welfare change (% of baseline real consumption)") +
  theme_fig234 +
  theme(axis.title.x = element_text(size = 16,
                                    margin = margin(t = 8)))

ggsave(OUT_FIG_4, figure4,
       width = 9, height = 5.5, dpi = 600, bg = "white")
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_4))

################################################################################
# SECTION: FIGURES 7 AND 8, COUNTRY MAPS
################################################################################

# ------------------------------------------------------------------------------
# Step 14: Build the country geometry, with the EU dissolved into one shape
# ------------------------------------------------------------------------------

cat("[90_figures] Building figures 7 and 8 (country maps)...\n")

# Country outlines, dropping Antarctica and Greenland
world <- ne_countries(scale = "medium", returnclass = "sf") %>%
  filter(!iso_a3 %in% c("ATA", "GRL")) %>%
  mutate(area_m2 = st_area(geometry))

# France through its sovereignty code, so the overseas departments come with it
fra_all <- world %>% filter(sov_a3 == "FR1")
eu_rest <- world %>% filter(iso_a3 %in% EU_COUNTRIES & iso_a3 != "FRA")

# Merge the member states into a single EU shape
eu_all  <- bind_rows(eu_rest, fra_all) %>%
  mutate(iso_a3 = "EUN") %>%
  group_by(iso_a3) %>%
  summarise(geometry = st_union(geometry))

# Keep the non-EU countries large enough to read at print size
world_non_eu <- world %>%
  filter(!iso_a3 %in% EU_COUNTRIES & area_m2 > set_units(1e10, m^2))

world_clean <- bind_rows(world_non_eu, eu_all)

# ------------------------------------------------------------------------------
# Step 15: Join the country results onto the geometry
# ------------------------------------------------------------------------------

# Attach each exporter's trade and emission changes to its shape, rounded to what the legend prints
sales_eu_ind <- readRDS(IN_SALES_CHANGES)
world_data <- world_clean %>%
  left_join(sales_eu_ind, by = c("iso_a3" = "exporter_code")) %>%
  mutate(across(Trade_BAU_CBAM:CO2_CBAM_FTA, ~ round(.x, 1)))

# ------------------------------------------------------------------------------
# Step 16: Define the map functions
# ------------------------------------------------------------------------------

# One map, with the scale centred on zero and the two extremes marked
country_map <- function(var, legend_label, low_col, high_col) {
  min_val <- min(world_data[[var]], na.rm = TRUE)
  max_val <- max(world_data[[var]], na.rm = TRUE)
  breaks_vals <- unique(c(min_val, 0, max_val))

  ggplot(world_data) +
    geom_sf(aes(fill = .data[[var]]),
            color = "grey40", size = 0.1) +
    scale_fill_gradient2(
      low = low_col, mid = "white", high = high_col,
      midpoint = 0, limits = c(min_val, max_val),
      breaks = breaks_vals,
      labels = format(breaks_vals, big.mark = ","),
      name = legend_label) +
    theme_void() +
    theme(
      legend.position = "bottom",
      legend.title    = element_text(size = 12, face = "bold"),
      legend.text     = element_text(size = 10)) +
    guides(fill = guide_colorbar(
      barwidth = 12, barheight = 0.7, title.position = "top"))
}

# A trade map, with green for a gain
trade_map <- function(var) {
  country_map(var, "Change in Million 2014 USD", CEPII_DARK_VIOLET, CEPII_DARK_GREEN)
}

# An emission map, with the poles flipped, so violet always marks the adverse direction
co2_map <- function(var) {
  country_map(var, "Change in Million Tonnes of CO2", CEPII_DARK_GREEN, CEPII_DARK_VIOLET)
}

# ------------------------------------------------------------------------------
# Step 17: Stack the maps into Figures 7 and 8
# ------------------------------------------------------------------------------

# Figure 7 stacks the three trade maps, one per scenario
figure7 <- wrap_plots(
  trade_map("Trade_BAU_CBAM"),
  trade_map("Trade_BAU_FTA"),
  trade_map("Trade_CBAM_FTA"),
  ncol = 1)

# Figure 8 stacks the three emission maps, one per scenario
figure8 <- wrap_plots(
  co2_map("CO2_BAU_CBAM"),
  co2_map("CO2_BAU_FTA"),
  co2_map("CO2_CBAM_FTA"),
  ncol = 1)

ggsave(OUT_FIG_7, figure7,
       width = 10, height = 18, dpi = 600, bg = "white")
ggsave(OUT_FIG_8, figure8,
       width = 10, height = 18, dpi = 600, bg = "white")
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_7))
cat(sprintf("[90_figures]   wrote %s\n", OUT_FIG_8))

################################################################################
# SECTION: CLOSING
################################################################################

# ------------------------------------------------------------------------------
# Step 18: Report what was produced
# ------------------------------------------------------------------------------

# Close the device opened before the figure work
dev.off()

# Report the figure count and India's break-even carbon value
message(sprintf(
  "90_figures: 6 figures, India break-even omega %.2f USD/tCO2",
  omega_star_ind_cbam
))
