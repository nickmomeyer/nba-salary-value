# 01_get_data.R
# Purpose: download raw NBA stats once and save them untouched in data/raw/.
# Run from the project folder. Files already on disk are skipped.
#
# Source: SportsDataverse's pre-built NBA Stats files (the files hoopR's
# load_nba_stats_*() functions read). We download them directly because hoopR
# needs the large arrow package to read them and does not keep the originals.
#
# IMPORTANT: file names use the year a season ENDS (2025 means 2024-25).

library(tidyverse)
library(nanoparquet)

raw_dir <- "data/raw"
log_path <- file.path(raw_dir, "download_log.csv")
base_url <- "https://github.com/sportsdataverse/sportsdataverse-data/releases/download"

# 2021-22 through 2025-26, plus 2020-21 (used only for prior-season features)
season_end_years <- 2021:2026

# Each table lives in a "release" (a folder of files on GitHub).
tables <- tribble(
  ~release,                 ~table,
  "nba_stats_leaguedash",   "player_stats_base",
  "nba_stats_leaguedash",   "player_stats_advanced",
  "nba_stats_leaguedash",   "player_bio",
  "nba_stats_rosters",      "rosters",
  # One row per player per game: shows which team they actually played for.
  "nba_stats_player_game_logs", "player_game_logs"
)

# One row for every table and season combination.
downloads <- crossing(tables, season_end = season_end_years) |>
  mutate(
    file = str_glue("{table}_{season_end}.parquet"),
    url  = str_glue("{base_url}/{release}/{file}"),
    path = file.path(raw_dir, file)
  )

download_once <- function(url, path) {
  if (file.exists(path)) {
    message("Already have ", basename(path))
    return(invisible(NULL))
  }

  # Download to a temporary name first so that an interrupted download
  # is never mistaken for a finished file.
  partial <- paste0(path, ".partial")
  on.exit(unlink(partial), add = TRUE)
  download.file(url, partial, mode = "wb", quiet = TRUE)
  read_parquet(partial) # stops here if the file is damaged
  if (!file.rename(partial, path)) stop("Could not save ", path)

  # Lineage: record where and when we got the file. The checksum is a
  # fingerprint that changes if the file is ever edited.
  tibble(
    file = basename(path),
    url = url,
    downloaded_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    bytes = file.size(path),
    md5 = unname(tools::md5sum(path))
  ) |>
    write_csv(log_path, append = file.exists(log_path))

  message("Downloaded ", basename(path))
  Sys.sleep(1) # be polite to the server
}

walk2(as.character(downloads$url), downloads$path, download_once)

# Summarise what we have so problems are visible straight away.
summarise_file <- function(path, file, table, season_end, ...) {
  data <- read_parquet(path)
  # The rosters season_type column is unreliable, so only use it for stats.
  # Game logs spell the season type differently and have one row per game.
  is_game_log <- table == "player_game_logs"
  regular <- if (table == "rosters") {
    data
  } else {
    filter(data, season_type %in% c("Regular Season", "regular-season"))
  }
  tibble(
    file = as.character(file),
    season_matches = all(as.integer(data$season) == season_end),
    total_rows = nrow(data),
    regular_season_rows = if (table == "rosters") NA_integer_ else nrow(regular),
    unique_players = n_distinct(regular$player_id),
    duplicate_rows = if (is_game_log) {
      nrow(regular) - nrow(distinct(regular, player_id, game_id))
    } else {
      nrow(regular) - n_distinct(regular$player_id)
    },
    max_games = if ("gp" %in% names(regular)) max(regular$gp) else NA_real_,
    missing_player_id = sum(is.na(regular$player_id))
  )
}

pmap(downloads, summarise_file) |>
  list_rbind() |>
  print(n = Inf, width = Inf)
