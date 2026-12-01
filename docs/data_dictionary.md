# Data dictionary

**Table:** `data/processed/player_value_base.csv` (not stored on GitHub; rebuild it with the scripts)
**One row per:** player per regular season (2021-22 to 2025-26)
**Rows:** 2,867

`R/validate.R` fails if a column in the table is missing from this file.

**Sources**

- **Stats**: NBA stats files published by SportsDataverse (season stats, bio, rosters, game logs)
- **Salary**: MrBridge "NBA Salary Cap & Contracts 2016-2026", which credits HoopsHype (snapshot 2026-07-07)
- **Cap**: official NBA announcements, linked in `data/reference/salary_cap.csv`
- **Derived**: calculated by our scripts

## Identity and season

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `player_id` | NBA player ID | text | Stats | Connects a player's seasons |
| `player_name` | Player name as given that season | text | Stats | Spelling can vary by season |
| `name_key` | Simplified name used for matching | text | Derived | No accents, punctuation, capitals or suffix (`R/name_key.R`) |
| `season` | Season label | text | Derived | e.g. 2024-25 |
| `season_end` | Year the season ends | integer | Stats | 2025 means 2024-25 |
| `age` | Player age as published | number | Stats | Years |

## Position and team

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `position` | Listed position | text | Stats (rosters) / Derived | Borrowed from the closest other season if missing; otherwise Unknown |
| `position_source` | Where `position` came from | text | Derived | roster, other season, unknown |
| `main_team` | Team the player played the most minutes for | text | Derived from game logs | Use this for team analysis |
| `teams_played` | All teams played for, most minutes first | text | Derived from game logs | Separated by `; ` |
| `team_label_source` | Team label published in the season stats | text | Stats | Can reflect a later trade; kept for traceability only |
| `team_id` | NBA ID of `team_label_source` | integer | Stats | Same caution as above |
| `team_count` | Number of teams played for | integer | Stats | |
| `teams_in_logs` | Number of teams in the game logs | integer | Derived | Checked against `team_count` |
| `games_in_logs` | Number of games in the game logs | integer | Derived | Compared with `gp` |

## Season totals

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `gp` | Games played | integer | Stats | Can exceed 82 for players on several teams |
| `min` | Minutes played | number | Stats | Season total |
| `fgm` | Field goals made | integer | Stats | Season total |
| `fga` | Field goals attempted | integer | Stats | Season total |
| `fg3_m` | Three-pointers made | integer | Stats | Season total |
| `fg3_a` | Three-pointers attempted | integer | Stats | Season total |
| `ftm` | Free throws made | integer | Stats | Season total |
| `fta` | Free throws attempted | integer | Stats | Season total |
| `oreb` | Offensive rebounds | integer | Stats | Season total |
| `dreb` | Defensive rebounds | integer | Stats | Season total |
| `reb` | Rebounds | integer | Stats | Season total |
| `ast` | Assists | integer | Stats | Season total |
| `tov` | Turnovers | integer | Stats | Season total |
| `stl` | Steals | integer | Stats | Season total |
| `blk` | Blocks | integer | Stats | Season total |
| `pf` | Personal fouls | integer | Stats | Season total |
| `pts` | Points | integer | Stats | Season total |
| `plus_minus` | Team's point margin while the player was on court | number | Stats | Season total, points |

## Advanced stats

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `off_rating` | Team points per 100 possessions while on court | number | Stats | Points |
| `def_rating` | Points allowed per 100 possessions while on court | number | Stats | Points; lower is better |
| `net_rating` | Offensive minus defensive rating | number | Stats | Points |
| `ast_pct` | Share of teammates' made shots assisted while on court | number | Stats | 0 to 1 |
| `oreb_pct` | Share of available offensive rebounds taken | number | Stats | 0 to 1 |
| `dreb_pct` | Share of available defensive rebounds taken | number | Stats | 0 to 1 |
| `reb_pct` | Share of available rebounds taken | number | Stats | 0 to 1 |
| `efg_pct` | Shooting percentage with extra credit for threes | number | Stats | Fraction; can exceed 1 |
| `ts_pct` | True shooting: efficiency including threes and free throws | number | Stats | Fraction; can exceed 1 in small samples |
| `usg_pct` | Share of team plays used while on court | number | Stats | 0 to 1 |
| `pace` | Possessions per 48 minutes while on court | number | Stats | Possessions |
| `pie` | Player Impact Estimate: share of game events contributed | number | Stats | Fraction; can be negative |
| `poss` | Possessions played | integer | Stats | Season total |

## Physical and draft

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `player_height_inches` | Height | number | Stats (bio) | Inches |
| `player_weight` | Weight | number | Stats (bio) | Pounds; 8 missing |
| `draft_year` | Draft year, or Undrafted | text | Stats (bio) | |
| `draft_round` | Draft round, or Undrafted | text | Stats (bio) | 22 missing; 6 rows say 0 |
| `draft_number` | Overall pick, or Undrafted | text | Stats (bio) | 27 missing |

## Salary and matching

| Column | Description | Type | Source | Units / notes |
|---|---|---|---|---|
| `salary_usd` | **Salary used for modelling** | number | Derived | US dollars; equals `salary_largest`. Can be a cap hit |
| `salary_pct_cap` | **Model target:** `salary_usd` / `salary_cap_usd` | number | Derived | Fraction; 0.25 means 25% |
| `salary_cap_usd` | Salary cap that season | number | Cap | US dollars |
| `salary_largest` | Largest single salary row | number | Salary | US dollars |
| `salary_largest_team` | Team paying the largest salary | text | Salary | |
| `salary_total` | Sum of all salary rows | number | Derived | US dollars |
| `salary_total_pct_cap` | `salary_total` / `salary_cap_usd` | number | Derived | Fraction |
| `salary_rows` | Number of salary rows | integer | Derived | More than 1 means several payments |
| `salary_teams` | All teams paying the player | text | Salary | Separated by `; ` |
| `salary_from_other_team` | Several salary rows, and the largest is from a team the player did not play for | true/false | Derived | Upper bound on former-team payouts; includes some real midseason trades |
| `two_way_any` | Any salary row is flagged two-way | true/false | Salary | |
| `salary_key` | Simplified name matched in the salary file | text | Derived | Missing if no exact match and no alias |
| `match_method` | How the salary was matched | text | Derived | exact name, reviewed alias, unmatched |
| `has_salary` | Whether a salary was found | true/false | Derived | FALSE rows are excluded from training |
