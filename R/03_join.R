# 03_join.R
# Purpose: match salaries to player stats, convert salary to % of cap, and log
# every record that did not match. Run 02_clean.R first.

library(tidyverse)

source("R/name_key.R")
source("R/team_names.R")

# ---- Load -------------------------------------------------------------------

stats <- read_csv(
  "data/processed/player_stats.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
) |>
  # 2020-21 is kept in player_stats.csv only for prior-season features.
  filter(season_end >= 2022)

# The salary file's season_year is the year a season STARTS (2025 = 2025-26).
# Our stats use the year it ENDS, so convert before joining.
salaries <- read_csv("data/raw/salaries/player_salaries.csv", show_col_types = FALSE) |>
  mutate(season_end = season_year + 1, salary_key = make_name_key(player)) |>
  filter(season_end %in% unique(stats$season_end))

caps <- read_csv("data/reference/salary_cap.csv", show_col_types = FALSE) |>
  select(season_end, salary_cap_usd)

aliases <- read_csv("data/reference/name_aliases.csv", show_col_types = FALSE) |>
  mutate(name_key = make_name_key(stats_name), alias_key = make_name_key(salary_name)) |>
  select(name_key, alias_key)

# ---- One salary row per player-season ----------------------------------------

# A player can be paid by several teams in one season (for example, waived and
# signed elsewhere). Keep both the total and the largest single salary, because
# which one to model is a separate decision.
salary_by_player <- salaries |>
  summarise(
    salary_total = sum(salary),
    salary_largest = max(salary),
    salary_largest_team = team[which.max(salary)],
    salary_rows = n(),
    salary_teams = paste(unique(team), collapse = "; "),
    two_way_any = any(two_way),
    .by = c(season_end, salary_key)
  )

# ---- Match --------------------------------------------------------------------

# Try the exact simplified name first; use a reviewed alias only if that fails.
exact_keys <- salary_by_player |>
  transmute(season_end, name_key = salary_key, exact = TRUE)

matched <- stats |>
  left_join(exact_keys, by = c("season_end", "name_key")) |>
  left_join(aliases, by = "name_key") |>
  mutate(
    exact = coalesce(exact, FALSE),
    salary_key = if_else(exact, name_key, alias_key)
  ) |>
  left_join(salary_by_player, by = c("season_end", "salary_key")) |>
  left_join(caps, by = "season_end") |>
  mutate(
    match_method = case_when(
      is.na(salary_total) ~ "unmatched",
      exact ~ "exact name",
      .default = "reviewed alias"
    ),
    # Decision: model the largest single salary, the closest thing here to one
    # contract's price. salary_total stays available for comparison.
    salary_usd = salary_largest,
    salary_pct_cap = salary_usd / salary_cap_usd,
    salary_total_pct_cap = salary_total / salary_cap_usd,
    # Decision: rows without a salary are excluded from model training.
    has_salary = !is.na(salary_usd),
    # TRUE when the player has several salary rows and the one we model is from a
    # team they did not play for, such as a former team's payout.
    salary_from_other_team = has_salary & salary_rows > 1 & map2_lgl(
      salary_largest_team, teams_played,
      \(paying, played) !paying %in% team_names[str_split_1(played, "; ")]
    )
  ) |>
  select(-exact)

stopifnot(nrow(matched) == nrow(stats)) # joining must never add or drop players

# ---- Logs ---------------------------------------------------------------------

# If the player has a salary in another season, this is probably a hole in the
# source rather than a spelling problem.
unmatched_stats <- matched |>
  filter(match_method == "unmatched") |>
  mutate(
    likely_reason = if_else(
      name_key %in% salaries$salary_key | alias_key %in% salaries$salary_key,
      "Player has a salary in another season; this season is missing",
      "Name not found in salary data; missing or spelled differently"
    )
  ) |>
  select(season, player_id, player_name, main_team, gp, min, likely_reason) |>
  arrange(desc(min))

unmatched_salaries <- salary_by_player |>
  anti_join(filter(matched, match_method != "unmatched"), by = c("season_end", "salary_key")) |>
  arrange(desc(salary_total))

match_report <- matched |>
  summarise(
    players = n(),
    matched = sum(match_method != "unmatched"),
    by_alias = sum(match_method == "reviewed alias"),
    match_rate = round(100 * matched / players, 1),
    match_rate_by_minutes =
      round(100 * sum(min[match_method != "unmatched"]) / sum(min), 1),
    .by = season
  )

# ---- Save ---------------------------------------------------------------------

write_csv(select(matched, -alias_key), "data/processed/player_value_base.csv", na = "")
write_csv(unmatched_stats, "data/processed/log_unmatched_stats.csv", na = "")
write_csv(unmatched_salaries, "data/processed/log_unmatched_salaries.csv", na = "")
write_csv(match_report, "data/processed/match_report.csv", na = "")

print(match_report, width = Inf)
message(
  nrow(unmatched_stats), " stats rows and ", nrow(unmatched_salaries),
  " salary player-seasons logged as unmatched"
)
