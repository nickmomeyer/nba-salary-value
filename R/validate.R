# validate.R
# Purpose: automated data quality rules, run every time the data is rebuilt.
# "error" rules stop the script; "warning" rules are reported for review.

library(tidyverse)

source("R/name_key.R")
source("R/team_names.R")

data <- read_csv(
  "data/processed/player_value_base.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
)
aliases <- read_csv("data/reference/name_aliases.csv", show_col_types = FALSE)

# Every column must be described in the data dictionary. Names there are in backticks.
dictionary <- read_lines("docs/data_dictionary.md")
documented <- str_match(dictionary, "^\\| `([a-z0-9_]+)` \\|")[, 2]
undocumented <- setdiff(names(data), documented)
not_in_data <- setdiff(na.omit(documented), names(data))

# Compare every team a player appeared for with every team paying them. A
# mismatch can still be real: a player can be waived, then paid by a team they
# never played for.
data <- data |>
  mutate(
    team_name = unname(team_names[main_team]),
    team_agrees = map2_lgl(
      coalesce(salary_teams, ""), teams_played,
      \(paying, played) {
        any(unname(team_names[str_split_1(played, "; ")]) %in% str_split_1(paying, "; "))
      }
    )
  )

alias_rows <- filter(data, match_method == "reviewed alias")
exception_keys <- make_name_key(aliases$stats_name[aliases$team_check == "exception"])

rule <- function(name, severity, failures) {
  tibble(rule = name, severity = severity, failures = failures)
}

results <- bind_rows(
  rule("Every team abbreviation is recognised", "error", sum(is.na(data$team_name))),
  rule("Every player-season has a team from game logs", "error", sum(is.na(data$main_team))),
  rule("Team count agrees between season stats and game logs", "error",
       sum(data$team_count != data$teams_in_logs, na.rm = TRUE)),
  rule("Games differ between season stats and game logs", "warning",
       sum(data$gp != data$games_in_logs, na.rm = TRUE)),
  rule("Source team label was not a team the player played for (corrected)", "warning",
       sum(!map2_lgl(data$team_label_source, data$teams_played, \(l, t) l %in% str_split_1(t, "; ")))),
  rule("Every column is in the data dictionary", "error", length(undocumented)),
  rule("Data dictionary has no columns missing from the data", "error", length(not_in_data)),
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
       sum(data$salary_pct_cap > 0.45, na.rm = TRUE)),
  rule("Salary cap is present for every row", "error", sum(is.na(data$salary_cap_usd))),
  rule("Position is present or marked Unknown", "error", sum(is.na(data$position))),
  rule("Alias matches agree on team (documented exceptions allowed)", "warning",
       sum(!alias_rows$team_agrees & !alias_rows$name_key %in% exception_keys)),
  rule("Exact-name matches where teams differ (trade or waiver?)", "warning",
       sum(data$match_method == "exact name" & !data$team_agrees)),
  rule("Modelled salary is from a team the player did not play for", "warning",
       sum(data$salary_from_other_team)),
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
  select(season, player_name, match_method, main_team, teams_played, team_label_source,
         salary_teams, salary_total) |>
  write_csv("data/processed/log_team_mismatches.csv", na = "")

print(results, n = Inf, width = Inf)
if (any(results$result == "FAIL")) {
  stop("Data quality errors found. See data/processed/validation_report.csv")
}
message("All error-level checks passed")
