# 01_cleaning.R
# Part A: cleans the raw files, joins D1 and D2, and saves the results in data/processed/.
# Run after 00_download_data.R and 00b_download_psa_cpi.R.

library(tidyverse)  # dplyr, tidyr, readr, stringr, lubridate
library(janitor)    # clean_names()

set.seed(2027)

# log table: one row per cleaning step
cleaning_log <- tibble(dataset = character(), step = character(),
                       rows_before = integer(), rows_after = integer(),
                       reason = character())
log_step <- function(dataset, step, before, after, reason) {
  cleaning_log <<- add_row(cleaning_log, dataset = dataset, step = step,
                           rows_before = before, rows_after = after,
                           reason = reason)
}

# 1. Import
# clean_names() turns column names into lowercase_with_underscores
d1_raw  <- read_csv("data/raw/d1_worldbank_2015_2019.csv", show_col_types = FALSE) |> clean_names()
d4_raw  <- read_csv("data/raw/d4_worldbank_2010_2014.csv", show_col_types = FALSE) |> clean_names()
doc_raw <- read_csv("data/raw/d2_who_doctors.csv",          show_col_types = FALSE) |> clean_names()
imm_raw <- read_csv("data/raw/d2_who_immunization.csv",     show_col_types = FALSE) |> clean_names()
d3_raw  <- read_csv("data/raw/d3_psa_cpi_health.csv",       show_col_types = FALSE) |> clean_names()

glimpse(d1_raw)
glimpse(doc_raw)
glimpse(d3_raw)

# 2. D2 WHO data: countries only, one value per country and year
clean_who <- function(df, value_name, label) {
  before <- nrow(df)
  out <- df |>
    filter(spatial_dim_type == "COUNTRY") |>                 # drop regional and global totals
    select(iso3c = spatial_dim, year = time_dim, value = numeric_value) |>
    distinct(iso3c, year, .keep_all = TRUE)                  # one row per country and year
  log_step(label, "Keep countries only, remove duplicates", before, nrow(out),
           "The WHO file also holds regional, income-group and global totals")
  rename(out, !!value_name := value)
}
doctors <- clean_who(doc_raw, "doctors_per10k", "D2 doctors")
immun   <- clean_who(imm_raw, "dtp3_immun_pct", "D2 immunization")

# 3. D1 and D4 World Bank data: same steps for both
clean_wb <- function(df, label) {

  # 3a. remove group totals such as "World" and "East Asia & Pacific"
  before <- nrow(df)
  df <- df |> filter(!is.na(region), region != "Aggregates")
  log_step(label, "Remove aggregates", before, nrow(df),
           "Rows like 'World' or 'Low income' are group totals, not countries")

  # 3b. keep the columns we use and remove duplicates
  before <- nrow(df)
  df <- df |>
    select(country, iso3c, year, region, income,
           life_exp, gdp_pc, health_exp_pc, urban_pct, basic_water, fertility) |>
    distinct()
  log_step(label, "Select variables, remove duplicates", before, nrow(df),
           "Drop unused columns such as capital and longitude. No exact duplicates found")

  # 3c. join the WHO data by country code and year
  before <- nrow(df)
  df <- df |>
    left_join(doctors, by = c("iso3c", "year")) |>
    left_join(immun,   by = c("iso3c", "year"))
  stopifnot(nrow(df) == before)  # stop if the join adds rows
  log_step(label, "Left join WHO doctors and immunization", before, nrow(df),
           "Key is iso3c and year. Row count stays the same, so the key is unique")

  # 3d. drop territories with no WHO data in any year (Aruba, Guam, Hong Kong...)
  no_who <- df |> group_by(iso3c) |>
    summarise(all_missing = all(is.na(dtp3_immun_pct)) & all(is.na(doctors_per10k))) |>
    filter(all_missing) |> pull(iso3c)
  before <- nrow(df)
  df <- df |> filter(!iso3c %in% no_who)
  log_step(label, "Drop territories with no WHO data", before, nrow(df),
           "WHO reports on member states only, so these places never join")

  # 3e. missing values
  # life_exp is our outcome, so we drop those rows instead of filling them
  before <- nrow(df)
  df <- df |> filter(!is.na(life_exp))
  log_step(label, "Drop rows with missing life expectancy", before, nrow(df),
           "We never fill in the outcome variable")

  # WHO reports doctors every few years and the number moves slowly,
  # so a gap takes the same country's nearest year
  df <- df |> arrange(iso3c, year) |> group_by(iso3c) |>
    fill(doctors_per10k, dtp3_immun_pct, .direction = "downup") |> ungroup()

  # anything still missing takes the median of its income group
  # (median because these variables are skewed)
  num_vars <- c("gdp_pc", "health_exp_pc", "basic_water", "doctors_per10k", "dtp3_immun_pct")
  df <- df |> group_by(income) |>
    mutate(across(all_of(num_vars), ~ if_else(is.na(.x), median(.x, na.rm = TRUE), .x))) |>
    ungroup()
  log_step(label, "Impute remaining NAs", nrow(df), nrow(df),
           "Same country nearest year for WHO data, then income-group median")

  # 3f. shorter region names, income as an ordered factor
  df <- df |>
    mutate(
      region = recode(region,
        "East Asia & Pacific" = "East Asia & Pacific",
        "Europe & Central Asia" = "Europe & C. Asia",
        "Latin America & Caribbean" = "Latin America",
        "Middle East, North Africa, Afghanistan & Pakistan" = "Middle East & N. Africa",
        "North America" = "North America",
        "South Asia" = "South Asia",
        "Sub-Saharan Africa" = "Sub-Saharan Africa"),
      region = factor(region),
      income = factor(income, levels = c("Low income", "Lower middle income",
                                         "Upper middle income", "High income")),
      year   = as.integer(year)
    )

  df
}

d1 <- clean_wb(d1_raw, "D1 (2015-2019)")
d4 <- clean_wb(d4_raw, "D4 (2010-2014)")

# 4. Outliers, IQR rule
# We count them but keep them. Rich countries do spend far more on health,
# so these are real values. The regression uses a log to handle the skew.
iqr_flag <- function(x) {
  q <- quantile(x, c(.25, .75), na.rm = TRUE)
  i <- q[2] - q[1]
  x < q[1] - 1.5 * i | x > q[2] + 1.5 * i
}
outlier_table <- d1 |>
  summarise(across(c(life_exp, gdp_pc, health_exp_pc, urban_pct, basic_water,
                     fertility, doctors_per10k, dtp3_immun_pct),
                   ~ sum(iqr_flag(.x)))) |>
  pivot_longer(everything(), names_to = "variable", values_to = "n_outliers")
print(outlier_table)

# 5. New variable for Part F
# high_life_exp = 1 when life expectancy is above the D1 median
le_median <- median(d1$life_exp)
d1 <- d1 |> mutate(high_life_exp = as.integer(life_exp > le_median))
d4 <- d4 |> mutate(high_life_exp = as.integer(life_exp > le_median))  # D4 uses the D1 cut-off

# 6. D3 PSA Health CPI: build a date column and check for gaps
d3 <- d3_raw |>
  mutate(date = make_date(year, match(month, month.abb), 1)) |>
  arrange(date) |>
  distinct(date, .keep_all = TRUE)
stopifnot(all(diff(d3$date) %in% 28:31))   # stop if a month is missing
log_step("D3 Health CPI", "Create date, check for missing months", nrow(d3_raw), nrow(d3),
         "Part H needs a complete monthly series")

# 7. Save
write_csv(d1, "data/processed/analysis_data.csv")
write_csv(d4, "data/processed/validation_data.csv")
write_csv(d3, "data/processed/cpi_health_ts.csv")
write_csv(cleaning_log,  "data/processed/cleaning_log.csv")
write_csv(outlier_table, "data/processed/outlier_table.csv")

cat("\nFinal D1 rows:", nrow(d1), "| countries:", n_distinct(d1$iso3c),
    "| NAs left:", sum(is.na(d1)), "\n")
cat("Final D4 rows:", nrow(d4), "| D3 months:", nrow(d3), "\n")
cat("Life expectancy median cut-off:", round(le_median, 2), "years\n")
print(cleaning_log)
