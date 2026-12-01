# 07_app_data.R
# Purpose: prepare the small data files the Shiny app reads.
# Run after 05_model.R. Output stays on this computer (app/data is ignored by Git).

library(tidyverse)

source("R/team_names.R")

read_processed <- function(file) {
  read_csv(
    file.path("data/processed", file),
    col_types = cols(player_id = col_character()), show_col_types = FALSE
  )
}

scores <- read_processed("player_value_scores.csv")
stats <- read_processed("player_stats.csv") |>
  transmute(
    player_id, season_end,
    ppg = pts / gp, rpg = reb / gp, apg = ast / gp, mpg = min / gp,
    ts_pct, usg_pct, net_rating
  )

# A gap smaller than the model's typical test error is too small to call.
latest_cap <- read_csv("data/reference/salary_cap.csv", show_col_types = FALSE) |>
  slice_max(season_end, n = 1)
chosen <- read_csv("data/processed/model_comparison.csv", show_col_types = FALSE) |>
  filter(!is.na(cv_rmse)) |>
  slice_min(cv_rmse, n = 1) |>
  mutate(typical_miss_usd = test_rmse * latest_cap$salary_cap_usd, cap_season = latest_cap$season)
typical_miss <- chosen$test_rmse

app_data <- scores |>
  left_join(stats, by = c("player_id", "season_end")) |>
  mutate(
    team_name = unname(team_names[main_team]),
    # Separate lists, so pay set by rules does not crowd out market contracts.
    list = case_when(
      is.na(salary_usd) ~ "No salary",
      contract_group == "Two-way" ~ "Two-way",
      salary_from_other_team ~ "Paid by another team",
      contract_group == "Rookie scale (approx.)" ~ "Rookie scale",
      .default = "Market contracts"
    ),
    verdict = case_when(
      is.na(value_gap_pct_cap) ~ NA_character_,
      value_gap_pct_cap >= typical_miss ~ "Paid less than estimate",
      value_gap_pct_cap <= -typical_miss ~ "Paid more than estimate",
      .default = "Close to estimate"
    )
  )
stopifnot(nrow(app_data) == nrow(scores))

quality <- read_csv("data/processed/validation_report.csv", show_col_types = FALSE)
match_report <- read_csv("data/processed/match_report.csv", show_col_types = FALSE)

dir.create("app/data", showWarnings = FALSE, recursive = TRUE)
write_csv(app_data, "app/data/players.csv", na = "")
write_csv(quality, "app/data/quality.csv")
write_csv(match_report, "app/data/match_report.csv")
write_csv(chosen, "app/data/chosen_model.csv")
print(count(app_data, list))
print(count(app_data, verdict))
