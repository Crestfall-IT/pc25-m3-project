# What Drives Life Expectancy, and Where Are Philippine Health Prices Heading?

PC25 Milestone 3 Final Project: Industry Analytics & Predictive Dashboard
Sector: Health. Decision-maker: Department of Health (DOH), Philippines.

## Members

- Yuan Gabriel Cano
- Lorane Ann R. Alvarez
- Mhike Ic Dela Cruz
- Rossel Garlit

## Project summary

We study which health-system factors link to longer life expectancy across 193 countries, and forecast the Philippine Health Consumer Price Index for the next 12 months. The report covers data cleaning, exploratory analysis, hypothesis tests, linear and logistic regression, ANCOVA and time-series forecasting.

## Datasets

| ID | Dataset | Publisher | Link |
|---|---|---|---|
| D1 | World Development Indicators 2015-2019 | World Bank | https://data.worldbank.org (R package `WDI`) |
| D2a | Medical doctors per 10,000 (HWF_0001) | WHO Global Health Observatory | https://ghoapi.azureedge.net/api/HWF_0001 |
| D2b | DTP3 immunization coverage (WHS4_100) | WHO Global Health Observatory | https://ghoapi.azureedge.net/api/WHS4_100 |
| D3 | Monthly CPI, 06 Health, Philippines (2018=100) | Philippine Statistics Authority | https://openstat.psa.gov.ph |
| D4 | World Development Indicators 2010-2014 | World Bank | https://data.worldbank.org (R package `WDI`) |

Full details: `data/data_inventory.csv`.

## How to run

1. Open `pc25-m3-project.Rproj` in RStudio.
2. Install the packages once (in the Console):

```r
install.packages(c("tidyverse", "janitor", "knitr", "rmarkdown", "car", "lmtest",
                   "sandwich", "effectsize", "emmeans", "caret", "pROC", "forecast",
                   "flexdashboard", "plotly", "DT", "here", "WDI", "jsonlite", "httr"))
```

3. Run the scripts in order (only needed to re-download or re-clean the data; the raw and processed files are already in the repo):
   - `scripts/00_download_data.R` downloads D1, D2 and D4
   - `scripts/00b_download_psa_cpi.R` downloads D3
   - `scripts/01_cleaning.R` cleans and joins the data
4. Knit `report.Rmd` first. It saves the model results the dashboard reads.
5. Knit `dashboard.Rmd`.

## Repository structure

```
pc25-m3-project/
├── README.md
├── report.Rmd / report.html          # technical report (Parts A to I)
├── dashboard.Rmd / dashboard.html    # executive dashboard (4 pages)
├── data/
│   ├── raw/                          # original downloads, never edited
│   ├── processed/                    # cleaned data and saved model results
│   └── data_inventory.csv
├── scripts/                          # download and cleaning scripts
├── figures/
└── slides/                           # final presentation (PDF)
```
