# 00b_download_psa_cpi.R
# D3: Philippine monthly CPI for Health (2018 = 100), PSA OpenSTAT.
# Table 0012M4ACP22, January 2018 onward.
# We use the PSA API because the OpenSTAT table page kept showing an error.

library(httr)      # sends the request to PSA
library(jsonlite)  # reads the JSON reply
library(dplyr)
library(readr)

api_url <- "https://openstat.psa.gov.ph/PXWeb/api/v1/en/DB/2M/PI/CPI/2018NEW/0012M4ACP22.px"

# 1. Read the table's codes
meta <- fromJSON(api_url)$variables

# look up the code for "06 - HEALTH" instead of typing a number
commodity   <- meta[meta$code == "Commodity Description", ]
health_code <- commodity$values[[1]][commodity$valueTexts[[1]] == "06 - HEALTH"]

years   <- meta$values[meta$code == "Year"][[1]]           # all years
periods <- as.character(0:11)                              # Jan to Dec, no "Ave"

# 2. Ask PSA for the Philippines, Health, all months
query <- list(
  query = list(
    list(code = "Geolocation",           selection = list(filter = "item", values = list("0"))),  # PHILIPPINES
    list(code = "Commodity Description", selection = list(filter = "item", values = as.list(health_code))),
    list(code = "Year",                  selection = list(filter = "item", values = as.list(years))),
    list(code = "Period",                selection = list(filter = "item", values = as.list(periods)))
  ),
  response = list(format = "json")
)

res <- POST(api_url, body = query, encode = "json")
stop_for_status(res)
out <- fromJSON(content(res, as = "text", encoding = "UTF-8"))

# 3. Turn the reply into a table: year, month, value
year_labels <- setNames(meta$valueTexts[meta$code == "Year"][[1]], years)
month_names <- month.abb  # Jan, Feb, ...

d3 <- tibble(
  year      = as.integer(year_labels[sapply(out$data$key, `[`, 3)]),
  month     = month_names[as.integer(sapply(out$data$key, `[`, 4)) + 1],
  cpi_health = suppressWarnings(as.numeric(unlist(out$data$values)))
) |>
  arrange(year, match(month, month_names)) |>
  filter(!is.na(cpi_health))   # future months have no value yet

write_csv(d3, "data/raw/d3_psa_cpi_health.csv")

cat("D3 months downloaded:", nrow(d3), "\n")
cat("From", d3$month[1], d3$year[1], "to", tail(d3$month, 1), tail(d3$year, 1), "\n")
print(head(d3))
