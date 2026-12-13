# 00_download_data.R
# Downloads D1, D2 and D4 and saves the original files in data/raw/.
# Run once. D3 comes from 00b_download_psa_cpi.R.

library(WDI)       # World Bank data
library(jsonlite)  # WHO data comes as JSON
library(readr)     # write_csv()

# World Bank indicators (our name = World Bank code)
wb_indicators <- c(
  life_exp      = "SP.DYN.LE00.IN",    # life expectancy at birth, years
  gdp_pc        = "NY.GDP.PCAP.PP.KD", # GDP per person, PPP, constant 2021 intl $
  health_exp_pc = "SH.XPD.CHEX.PC.CD", # health spending per person, US$
  urban_pct     = "SP.URB.TOTL.IN.ZS", # % of people in cities
  basic_water   = "SH.H2O.BASW.ZS",    # % with basic drinking water
  fertility     = "SP.DYN.TFRT.IN"     # births per woman
)

# D1: World Bank, 2015-2019
# extra = TRUE adds region and income group
d1 <- WDI(country = "all", indicator = wb_indicators,
          start = 2015, end = 2019, extra = TRUE)
write_csv(d1, "data/raw/d1_worldbank_2015_2019.csv")

# D4: same indicators, 2010-2014, for validation
d4 <- WDI(country = "all", indicator = wb_indicators,
          start = 2010, end = 2014, extra = TRUE)
write_csv(d4, "data/raw/d4_worldbank_2010_2014.csv")

# D2: WHO Global Health Observatory
who_url <- "https://ghoapi.azureedge.net/api/"

# doctors per 10,000 people
doctors <- fromJSON(paste0(who_url, "HWF_0001"))$value
write_csv(doctors, "data/raw/d2_who_doctors.csv")

# DTP3 immunization coverage, 1-year-olds (%)
immun <- fromJSON(paste0(who_url, "WHS4_100"))$value
write_csv(immun, "data/raw/d2_who_immunization.csv")

# check the row counts
cat("D1 rows:", nrow(d1), "\n")
cat("D4 rows:", nrow(d4), "\n")
cat("D2 doctors rows:", nrow(doctors), "\n")
cat("D2 immunization rows:", nrow(immun), "\n")
cat("Date accessed:", format(Sys.Date()), "\n")
