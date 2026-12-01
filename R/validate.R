# validate.R
# Purpose: automated data quality rules, run every time the data is rebuilt.
# "error" rules stop the script; "warning" rules are reported for review.

library(tidyverse)

source("R/name_key.R")

data <- read_csv(
  "data/processed/player_value_base.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
)
aliases <- read_csv("data/reference/name_aliases.csv", show_col_types = FALSE)

# The salary file uses full team names and the stats use abbreviations.
team_names <- c(
  ATL = "Atlanta Hawks", BOS = "Boston Celtics", BKN = "Brooklyn Nets",
  CHA = "Charlotte Hornets", CHI = "Chicago Bulls", CLE = "Cleveland Cavaliers",
  DAL = "Dallas Mavericks", DEN = "Denver Nuggets", DET = "Detroit Pistons",
  GSW = "Golden State Warriors", HOU = "Houston Rockets", IND = "Indiana Pacers",
  LAC = "Los Angeles Clippers", LAL = "Los Angeles Lakers", MEM = "Memphis Grizzlies",
  MIA = "Miami Heat", MIL = "Milwaukee Bucks", MIN = "Minnesota Timberwolves",
  NOP = "New Orleans Pelicans", NYK = "New York Knicks", OKC = "Oklahoma City Thunder",
  ORL = "Orlando Magic", PHI = "Philadelphia 76ers", PHX = "Phoenix Suns",
  POR = "Portland Trail Blazers", SAC = "Sacramento Kings", SAS = "San Antonio Spurs",
  TOR = "Toronto Raptors", UTA = "Utah Jazz", WAS = "Washington Wizards"
)

# Stats list one team per season, so a mismatch can simply mean a trade or waiver.
data <- data |>
  mutate(
    team_name = unname(team_names[team_abbreviation]),
    team_agrees = map2_lgl(
      coalesce(salary_teams, ""), coalesce(team_name, "?"),
      \(teams, team) team %in% str_split_1(teams, "; ")
    )
  )

alias_rows <- filter(data, match_method == "reviewed alias")
exception_keys <- make_name_key(aliases$stats_name[aliases$team_check == "exception"])

rule <- function(name, severity, failures) {
  tibble(rule = name, severity = severity, failures = failures)
}

results <- bind_rows(
  rule("Every team abbreviation is recognised", "error", sum(is.na(data$team_name))),
  rule("No duplicate player-seasons", "error",
       nrow(data) - nrow(distinct(data, player_id, season_end))),
  rule("Player ID, name, season and age are never missing", "error",
       sum(!complete.cases(select(data, player_id, player_name, season, age)))),
  rule("Games are 1 to 82 (more only for multi-team players)", "error",
       sum(data$gp < 1 | (data$gp > 82 & data$team_count == 1))),
  rule("Multi-team players over 82 games", "warning",
       sum(data$gp > 82 & data$team_count > 1)),
  # 48 minutes is a regulation game; 60 leaves room for overtime.
  rule("Minutes are above 0 and at most 60 per game", "error",
       sum(data$min <= 0 | data$min > data$gp * 60)),
  rule("Age is between 18 and 45", "error", sum(data$age < 18 | data$age > 45)),
  rule("Shots made never exceed shots attempted", "error",
       sum(data$fgm > data$fga | data$fg3_m > data$fg3_a | data$ftm > data$fta)),
  rule("Usage is between 0 and 1", "error", sum(data$usg_pct < 0 | data$usg_pct > 1)),
  rule("True shooting is between 0 and 1.5", "error", sum(data$ts_pct < 0 | data$ts_pct > 1.5)),
  rule("Salary is above 0 when present", "error", sum(data$salary_total <= 0, na.rm = TRUE)),
  rule("Largest salary never exceeds total salary", "error",
       sum(data$salary_largest > data$salary_total, na.rm = TRUE)),
  rule("No single salary is above 45% of the cap", "error",
       sum(data$salary_largest_pct_cap > 0.45, na.rm = TRUE)),
  rule("Salary cap is present for every row", "error", sum(is.na(data$salary_cap_usd))),
  rule("Position is present or marked Unknown", "error", sum(is.na(data$position))),
  rule("Alias matches agree on team (documented exceptions allowed)", "warning",
       sum(!alias_rows$team_agrees & !alias_rows$name_key %in% exception_keys)),
  rule("Exact-name matches where teams differ (trade or waiver?)", "warning",
       sum(data$match_method == "exact name" & !data$team_agrees)),
  rule("Stats rows without a salary (logged)", "warning",
       sum(data$match_method == "unmatched"))
) |>
  mutate(result = case_when(
    is.na(failures) ~ "FAIL",
    failures == 0 ~ "pass",
    severity == "error" ~ "FAIL",
    .default = "review"
  ))

write_csv(results, "data/processed/validation_report.csv")

data |>
  filter(!team_agrees, match_method != "unmatched") |>
  select(season, player_name, match_method, team_abbreviation, team_count,
         salary_teams, salary_total) |>
  write_csv("data/processed/log_team_mismatches.csv", na = "")

print(results, n = Inf, width = Inf)
if (any(results$result == "FAIL")) {
  stop("Data quality errors found. See data/processed/validation_report.csv")
}
message("All error-level checks passed")
