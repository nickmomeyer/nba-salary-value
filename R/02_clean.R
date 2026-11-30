# 02_clean.R
# Purpose: turn the raw stats files into one row per player per season.
# Reads data/raw/, writes data/processed/. Raw files are never changed.

library(tidyverse)
library(nanoparquet)

source("R/name_key.R")

season_end_years <- 2022:2026

read_table <- function(table) {
  season_end_years |>
    map(\(year) {
      read_parquet(str_glue("data/raw/{table}_{year}.parquet")) |>
        as_tibble() |>
        mutate(season_end = year, player_id = as.character(player_id))
    }) |>
    list_rbind()
}

# The stats files mix regular season and playoffs. Salaries pay for the regular
# season, and playoff stats exist only for some teams, so we keep regular season.
regular_only <- function(data) filter(data, season_type == "Regular Season")

base <- read_table("player_stats_base") |>
  regular_only() |>
  select(
    player_id, season_end, player_name, team_id, team_abbreviation, team_count,
    age, gp, min, fgm, fga, fg3_m, fg3_a, ftm, fta,
    oreb, dreb, reb, ast, tov, stl, blk, pf, pts, plus_minus
  )

advanced <- read_table("player_stats_advanced") |>
  regular_only() |>
  select(
    player_id, season_end, off_rating, def_rating, net_rating,
    ast_pct, oreb_pct, dreb_pct, reb_pct, efg_pct, ts_pct, usg_pct, pace, pie, poss
  )

bio <- read_table("player_bio") |>
  regular_only() |>
  select(
    player_id, season_end, player_height_inches, player_weight,
    draft_year, draft_round, draft_number
  )

# Rosters do not list everyone who played, so some positions stay missing.
rosters <- read_table("rosters") |>
  select(player_id, season_end, position)

# Stop if a table has two rows for a player-season: joining it would
# silently duplicate rows.
stop_if_duplicates <- function(data, label) {
  duplicates <- count(data, player_id, season_end) |> filter(n > 1)
  if (nrow(duplicates) > 0) stop(label, " has duplicate player-seasons")
}
iwalk(
  list(base = base, advanced = advanced, bio = bio, rosters = rosters),
  stop_if_duplicates
)

keys <- c("player_id", "season_end")

player_stats <- base |>
  left_join(advanced, by = keys) |>
  left_join(bio, by = keys) |>
  left_join(rosters, by = keys) |>
  mutate(
    season = str_glue("{season_end - 1}-{str_sub(season_end, 3, 4)}") |> as.character(),
    name_key = make_name_key(player_name),
    position = na_if(str_trim(position), "")
  ) |>
  relocate(player_id, player_name, name_key, season, season_end, position)

# A left join should never change the number of rows.
stopifnot(nrow(player_stats) == nrow(base))

write_csv(player_stats, "data/processed/player_stats.csv", na = "")
message("Wrote ", nrow(player_stats), " player-seasons to data/processed/player_stats.csv")
