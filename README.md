# Replication package for: Trade and Climate Policy Interactions: The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism

Gero Dasbach, University of Lille, CNRS, IESEG School of Management, UMR 9221 - LEM - Lille Économie Management, F-59000 Lille, France

Contact: gero.dasbach@univ-lille.fr

Dasbach, G. (2027). Trade and Climate Policy Interactions: The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism. International Economics, 100765. https://doi.org/10.1016/j.inteco.2026.100765

Version 2.0.0, archived on Zenodo at https://doi.org/10.5281/zenodo.23927410.

## Overview

The paper asks whether the EU-India free trade agreement (FTA) and the EU
Carbon Border Adjustment Mechanism (CBAM) work against each other or can
coexist. It solves a new quantitative trade model with 28 economies and 22
sectors for three scenarios: CBAM alone (BAU-CBAM), the FTA alone (BAU-FTA)
and the two together (CBAM × FTA). This package contains the code and the data
that produce every results table and every figure of the paper from the raw
data: Tables 3 to 8, the four appendix tables and Figures 1 to 8. Tables 1 and
2 are typed in the manuscript. The section Tables and Figures says where the
numbers of Table 2 come from.

The programs run in one direction, from the raw data in `input/` to the tables
and figures in `output/`. The data preparation, the tables and the figures are
done in R. The model is solved in MATLAB. Two master scripts run the R part:
`code/00_master_data.R` before MATLAB and `code/00_master_results.R` after it.

The folders:

| Folder | Content |
|---|---|
| `code/` | The R scripts, numbered in the order they run, and the two master scripts |
| `matlab/` | The solver scripts, the functions they call and the master script `master.m`, and the solver output (nine CSV files) |
| `input/` | The raw data as obtained from the providers, and in `input/matlab_inputs/` the files that R passes to MATLAB |
| `intermediate/` | Data the R scripts build between the raw inputs and the outputs |
| `output/` | The tables and figures of the paper |

All data are publicly available. The Zenodo record holds the package as one
zip, with the CEPII BACI trade file that Figures 5 and 6 need in `input/baci/`.

The code is released under the BSD 3-Clause licence. The text, the results and
the material made for this project (the sector conversion scheme, the
concordance of the trade elasticities and the compilation of carbon values)
are released under Creative Commons Attribution 4.0. Data from third parties
stay under the terms of their providers, stated under each data source below.
`LICENSE.txt` has the full terms.

**How to cite.** Cite the paper for the results and the package for the code
and data.

Dasbach, G., 2026. Trade and Climate Policy Interactions: The Case of an
EU-India FTA and a Carbon Border Adjustment Mechanism. International
Economics, https://doi.org/10.1016/j.inteco.2026.100765.

Dasbach, G., 2026. Replication package for: Trade and Climate Policy
Interactions: The Case of an EU-India FTA and a Carbon Border Adjustment
Mechanism, https://doi.org/10.1016/j.inteco.2026.100765. 
Version 2.0.0. Zenodo. https://doi.org/10.5281/zenodo.23927410

## Data Availability

**OECD Inter-Country Input-Output tables, 2021 release (OECD, 2022a).**
Bilateral gross trade flows, value added and output for 2014, for 67 economies
and 45 industries, aggregated here to 28 economies and 22 sectors. The OECD
terms allow copying, adapting, distributing and sharing the data for any
purpose, with credit to the OECD. The 2014 file is provided unchanged in
`input/icio/`. URL:
https://www.oecd.org/en/data/datasets/inter-country-input-output-tables.html

**OECD Trade in Embodied CO2, 2021 edition (OECD, 2022b).** CO2 emissions from
production, by country and sector, in million tonnes. Divided by gross output,
they give the emission intensities. The OECD terms above apply. The extract
(dataset IO_GHG) is provided as `input/teco2/prod_co2.RDS`. The OECD now
publishes the database under its greenhouse gas footprint indicators. URL:
https://www.oecd.org/en/data/datasets/greenhouse-gas-footprint-indicators.html

**UNCTAD, World Bank and WTO applied tariffs, 2014 (UN, 2023).** MFN and
applied rates at the HS6 level, retrieved through the World Bank's WITS
portal. For the 27 named economies the package holds three WITS query exports
in `input/trains/wits_query/`, for 2014 or the latest earlier year with a
schedule (India, Indonesia and Türkiye: 2013). For the rest of the world it
holds the 2014 MFN schedules of the other WITS reporters (`MFN_H2_data.csv`,
`MFN_H3_data.csv`, `MFN_H4_data.csv`). Appendix C of the paper says how the
rates are built. UNCTAD TRAINS terms of use: free use for research, no resale,
source acknowledged. Provided in `input/trains/`. URL:
https://wits.worldbank.org/

**EU Generalised Scheme of Preferences, 2014.** WITS prices the EU's 2014
imports from China, India, Indonesia and Thailand at the MFN rate, although
all four were GSP beneficiaries in that year. `code/20_tariffs_creation.R`
restores the preference. The GSP rates are WITS's 2014 schedule for the EU's
beneficiary group A34 (`wits_api_EUN_2014_A34_reported.xml`). The
beneficiaries, the sections and the suspensions are transcribed from
Regulation (EU) No 978/2012 (European Union, 2012) and Implementing Regulation
(EU) No 1213/2012 (European Commission, 2012). The WITS terms apply to the
schedule. EUR-Lex content may be reused with acknowledgement of the source.
Provided in `input/trains/eu_gsp_2014/`. URLs:
https://wits.worldbank.org/API/V1/SDMX/V21/datasource/TRN/reporter/918/partner/A34/product/all/year/2014/datatype/reported
and https://eur-lex.europa.eu/eli/reg/2012/978/oj

**FTA tariff cuts (Gallina et al., 2020).** The FTA scenario cuts the tariffs
between the EU and India as in Scenario 1c of Gallina et al. (2020), sector by
sector and in each direction. Step 19 of `code/20_tariffs_creation.R` applies
the cuts. URL:
https://www.europarl.europa.eu/thinktank/en/document/EPRS_STU(2020)642841

**World Bank Carbon Pricing Dashboard, prices on 1 April 2023 (World Bank,
2023).** One carbon price per economy, in dollars per tonne of CO2. Appendix C
of the paper states the rule. Provided as `input/ets/carbon_prices_2023.csv`,
with the instrument behind each figure. World Bank data are CC BY 4.0, with
the attribution "The World Bank: Carbon Pricing Dashboard". URL:
https://carbonpricingdashboard.worldbank.org/

**Caliendo and Parro (2015), Table 1.** The published sector trade
elasticities, 99 per cent sample, transcribed as published. The concordance
from their 20 sectors to the 22 sectors used here was made for this project.
It records the rule behind the five sectors it fills, which Table A.9 of the
paper marks. Provided in `input/cp2015/`. DOI:
https://doi.org/10.1093/restud/rdu035

**OECD conversion key (OECD, 2023) and CEPII product codes.** The chain from
HS6 codes to ISIC Revision 4 to the 22 sectors, with the 284 HS6 lines of
Annex I of the CBAM Regulation flagged. `code/10_data_creation.R` builds the
one concordance that all later scripts use. The OECD key (OECD terms as above)
and the CEPII product codes (Etalab 2.0) are provided in `input/concordance/`.
The sector conversion scheme was made for this project. URL:
https://www.oecd.org/en/data/datasets/bilateral-trade-in-goods-by-industry-and-end-use-category.html

**CEPII BACI HS6 trade flows, version 202401, 2014 (Gaulier and Zignago,
2010).** Used for Figures 5 and 6 only: the CBAM coverage of India's exports
to the EU at the HS6 level, reported in Appendix D. CEPII releases BACI under
the Etalab Open Licence 2.0, which permits redistribution with attribution.
The file `BACI_HS12_Y2014_V202401b.csv` (488 MB) is provided in `input/baci/`.
CEPII offers only its latest release for download, which is why this cross
section is preserved here. URL:
https://www.cepii.fr/CEPII/en/bdd_modele/bdd_modele_item.asp?id=37

**Social cost of carbon reference values.** The six carbon values the paper
uses, compiled for this project. Provided in `input/scc/`. The two euro values
are converted at about 1.08 dollars per euro.

| USD per tonne of CO2 | Source |
|---|---|
| 31 | DICE-2016R (Nordhaus, 2017) |
| 48 | French carbon tax, EUR 44.6 per tonne since 2018 (Douenne, 2020) |
| 80 | EU ETS allowance price, which sets the CBAM certificate price under Article 21 (European Commission, 2023) |
| 100 | EU ETS allowance price at its 2023 peak (World Bank, 2023), the paper's main value |
| 190 | Central estimate of the US EPA (U.S. EPA, 2023) |
| 270 | Shadow price of carbon for 2030, EUR 250 per tonne (Quinet, 2019) |

## Software

R 4.4.2 with the 79 packages listed in `renv.lock`. `renv::restore()` installs
them. renv is an R package that records the package versions of a project and
reinstalls them on another computer. MATLAB R2025a with the Optimization
Toolbox. On Windows nothing else is needed. On Linux and macOS some R packages
need system libraries first, among them GDAL, GEOS, PROJ and UDUNITS. MATLAB
is needed only to solve the model again. The solver output is included in
`matlab/`, so step 5 runs without MATLAB.

The files in `input/matlab_inputs/` are included so that the solver can run
without the data preparation. A full run regenerates them. The code was last
run on a laptop with an Intel Core i7-1370P processor (14 cores), 16 GB of
memory and Windows 11.

## Programs

The scripts are numbered in the order they run. The two functions in
`matlab/helpers/` are adapted from the replication code of Costinot and
Rodríguez-Clare (2014), with the variable names rewritten. Their code carries
no licence. It stays under its authors' copyright and is reused here with
citation.

| Program | Purpose |
|---|---|
| `code/00_setup.R` | Sets the paths, packages and constants for every other script |
| `code/00_master_data.R` | Runs scripts 10 to 40, which prepare the data |
| `code/00_master_results.R` | Runs scripts 50 to 90, which produce the results |
| `code/10_data_creation.R` | Builds the gross trade matrix and the CO2 panel from the OECD tables |
| `code/20_tariffs_creation.R` | Builds the four tariff schedules from the tariff and carbon-price data |
| `code/30_trade_elasticities.R` | Maps the published elasticities onto the 22 sectors and writes Table A.9 |
| `code/35_download_baci.R` | Checks that the BACI file is in `input/baci/` and reports when it is missing |
| `code/40_cbam_coverage.R` | Draws the CBAM coverage of Indian exports to the EU, Figures 5 and 6 |
| `matlab/setup.m` | Sets the paths for the three scenario scripts |
| `matlab/master.m` | Runs the three scenario scripts |
| `matlab/BAU_CBAM.m` | Solves the model for CBAM alone (BAU-CBAM) |
| `matlab/BAU_FTA.m` | Solves the model for the FTA alone (BAU-FTA) |
| `matlab/CBAM_FTA.m` | Solves the model for the FTA and CBAM together (CBAM × FTA) |
| `matlab/helpers/DEK_TRF_SYSTEM_N1.m` | The excess-demand system in changes, solved by `fsolve` |
| `matlab/helpers/DEK_WELFARE2_N1.m` | Computes the changes in wages, prices, expenditure and welfare |
| `code/50_results.R` | Turns the solver output into changes in trade, CO2 and welfare |
| `code/60_co2_decomposition.R` | Decomposes the emission changes into scale and composition effects |
| `code/70_welfare_damages.R` | Computes welfare net of carbon damages at the six carbon values and writes Tables 7 and 8 |
| `code/80_tables.R` | Writes Tables 3 to 6, C.10, D.11 and D.12 |
| `code/90_figures.R` | Draws Figures 1 to 4, 7 and 8 |

## How to Replicate

1. Download the zip from the Zenodo record and unzip it. Open
   `replication-package.Rproj` in RStudio. This sets the working directory and
   activates renv.

2. Install the R packages in the versions the package was built with.

   ```r
   renv::restore()
   ```

3. Data preparation, in R: scripts 10 to 40.

   ```r
   source("code/00_master_data.R")
   ```

4. The solver, in MATLAB, from the package folder.

   ```matlab
   run('matlab/master.m')
   ```

5. Back in R: scripts 50 to 90, the tables and figures.

   ```r
   source("code/00_master_results.R")
   ```

**What success looks like.** Step 5 ends with `Replication complete`, the ten
tables in `output/tables/` and the eight figures in `output/figures/`. Without
the BACI file, step 3 reports Figures 5 and 6 as skipped, and the copies in
the package stay in `output/figures/`.

## Tables and Figures

Table 1 (expected effects) has no program. Table 2 (results by outcome and
scenario) takes its trade numbers from `table3_eu_india_agg.tex`, its welfare
numbers from `table6_welfare_changes.tex` and its emission numbers from
`intermediate/decomposition_world.rds`. The numbers in the text of the paper
come from these tables and figures, from the files in `intermediate/` and, for
a few, from the ICIO and BACI files. The scripts do not print each of them.

| In the paper | Program | Output file |
|---|---|---|
| Table 3 | `code/80_tables.R` | `output/tables/table3_eu_india_agg.tex` |
| Table 4 | `code/80_tables.R` | `output/tables/table4_country_agg.tex` |
| Table 5 | `code/80_tables.R` | `output/tables/table5_country_sector_cbam.tex` |
| Table 6 | `code/80_tables.R` | `output/tables/table6_welfare_changes.tex` |
| Table 7 | `code/70_welfare_damages.R` | `output/tables/table7_welfare_net_omega100.tex` |
| Table 8 | `code/70_welfare_damages.R` | `output/tables/table8_welfare_net_robustness_cbam.tex` |
| Table A.9 | `code/30_trade_elasticities.R` | `output/tables/tableA9_sigma_estimates.tex` |
| Table C.10 | `code/80_tables.R` | `output/tables/tableC10_tariff_schedule.tex` |
| Table D.11 | `code/80_tables.R` | `output/tables/tableD11_industry_concordance.tex` |
| Table D.12 | `code/80_tables.R` | `output/tables/tableD12_cbam_coverage.tex` |
| Figure 1 | `code/90_figures.R` | `output/figures/figure1_sector_intensities.png` |
| Figure 2 | `code/90_figures.R` | `output/figures/figure2_decomposition.png` |
| Figure 3 | `code/90_figures.R` | `output/figures/figure3_welfare_with_without_damages.png` |
| Figure 4 | `code/90_figures.R` | `output/figures/figure4_omega_sensitivity.png` |
| Figure 5 | `code/40_cbam_coverage.R` | `output/figures/figure5_cbam_coverage_btdixe.png` |
| Figure 6 | `code/40_cbam_coverage.R` | `output/figures/figure6_cbam_coverage_baci.png` |
| Figure 7 | `code/90_figures.R` | `output/figures/figure7_country_trade_changes.png` |
| Figure 8 | `code/90_figures.R` | `output/figures/figure8_country_co2_changes.png` |

## References

Caliendo, L., Parro, F., 2015. Estimates of the Trade and Welfare Effects of
NAFTA. The Review of Economic Studies 82, 1–44.
doi:10.1093/restud/rdu035.

Costinot, A., Rodríguez-Clare, A., 2014. Trade Theory with Numbers:
Quantifying the Consequences of Globalization, in: Handbook of International
Economics. Elsevier. volume 4, pp. 197–261.
doi:10.1016/B978-0-444-54314-1.00004-5.

Douenne, T., 2020. The Vertical and Horizontal Distributive Effects of Energy
Taxes: A Case Study of a French Policy. The Energy Journal 41, 231–254.
doi:10.5547/01956574.41.3.tdou.

European Commission, 2012. Commission Implementing Regulation (EU) No
1213/2012, suspending the tariff preferences for certain GSP beneficiary
countries in respect of certain GSP sections for the period 2014 to 2016.
URL: https://eur-lex.europa.eu/eli/reg_impl/2012/1213/oj.

European Commission, 2023. Regulation (EU) 2023/956 of the European
Parliament and of the Council of 10 May 2023 establishing a Carbon Border
Adjustment Mechanism. Official Journal of the European Union L 130, 52–104.
URL: https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32023R0956.

European Union, 2012. Regulation (EU) No 978/2012 of the European Parliament
and of the Council of 25 October 2012 applying a scheme of generalised tariff
preferences and repealing Council Regulation (EC) No 732/2008. Official
Journal of the European Union L 303, 1.
URL: https://eur-lex.europa.eu/eli/reg/2012/978/oj.

Gallina, F., Parenti, M., Vicard, V., 2020. Assessing the Potential Impact of
an EU-India Trade Agreement: Cost of Non-Europe Report. Cecilia Navarra,
European Added Value Unit, DG EPRS
URL: https://www.europarl.europa.eu/thinktank/en/document/EPRS_STU(2020)642841.

Gaulier, G., Zignago, S., 2010. BACI: International Trade Database at the
Product-Level. The 1994-2007 Version. Available at SSRN 1994500
URL: https://ssrn.com/abstract=1994500, doi:10.2139/ssrn.1994500.

Nordhaus, W.D., 2017. Revisiting the Social Cost of Carbon. Proceedings of
the National Academy of Sciences 114, 1518–1523.
doi:10.1073/pnas.1609244114.

OECD, 2022a. OECD Inter-Country Input-Output (ICIO) Tables
URL: https://www.oecd.org/en/data/datasets/inter-country-input-output-tables.html.

OECD, 2022b. Trade in Embodied CO2 (TECO2) Database
URL: https://www.oecd.org/en/data/datasets/greenhouse-gas-footprint-indicators.html.

OECD, 2023. Bilateral Trade in Goods by Industry and End-use (BTDIxE)
URL: https://www.oecd.org/en/data/datasets/bilateral-trade-in-goods-by-industry-and-end-use-category.html.

Quinet, A., 2019. The Value for Climate Action: A Shadow Price of Carbon for
Evaluation of Investments and Public Policies. Report of the Commission chaired
by Alain Quinet. France Stratégie. Paris.
URL: https://www.strategie-plan.gouv.fr/files/files/Publications/English%20Articles/The%20value%20climate/fs-the-value-for-climate-action-final-web.pdf.

UN, 2023. UNTRAINS Database URL: https://trainsonline.unctad.org/home.

U.S. EPA, 2023. Report on the Social Cost of Greenhouse Gases: Estimates
Incorporating Recent Scientific Advances. Technical Report EPA-HQ-OAR-2021-0317.
U.S. Environmental Protection Agency. Washington, DC.
URL: https://cfpub.epa.gov/si/si_public_record_report.cfm?Lab=NCEE&dirEntryID=356357.

World Bank, 2023. Carbon Pricing Dashboard
URL: https://carbonpricingdashboard.worldbank.org/.
