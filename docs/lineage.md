# Data lineage

How data moves from its source to the final tables.

```mermaid
flowchart LR
  A["SportsDataverse<br/>NBA stats files"] --> B["01_get_data.R"]
  B --> C["data/raw/*.parquet<br/>download_log.csv"]
  C --> D["02_clean.R"]
  N["name_key.R"] --> D
  D --> E["player_stats.csv"]
  E --> F["03_join.R"]
  G["MrBridge salary CSVs<br/>(manual download)"] --> H["data/raw/salaries/"]
  H --> F
  I["salary_cap.csv<br/>name_aliases.csv"] --> F
  N --> F
  F --> J["player_value_base.csv"]
  F --> K["match_report.csv<br/>unmatched logs"]
  J --> L["validate.R"]
  L --> M["validation_report.csv<br/>log_team_mismatches.csv"]
  J --> O["04_explore.R"]
  H --> O
  O --> P["docs/figures/"]
  J --> Q["05_model.R"]
  E --> Q
  H --> Q
  Q --> S["player_value_scores.csv<br/>model_comparison.csv<br/>feature_importance.csv"]
  S --> T["06_model_charts.R"]
  T --> P
  S --> U["07_app_data.R"]
  E --> U
  K --> U
  M --> U
  U --> V["app/data/"]
  V --> R["app/app.R<br/>(Shiny dashboard)"]
  V --> W["08_findings.R"]
  E --> W
  W --> P
  W --> V
```

## Steps

| Step | Reads | Writes | What it does |
|---|---|---|---|
| `R/01_get_data.R` | SportsDataverse files on GitHub | `data/raw/*.parquet`, `data/raw/download_log.csv` | Downloads each file once; logs its web address, time and checksum |
| Manual download | Kaggle (MrBridge) | `data/raw/salaries/` | Files copied unchanged; copies verified by checksum when added |
| `R/02_clean.R` | Raw stats files | `data/processed/player_stats.csv` | Keeps regular season, combines tables, derives teams from game logs, fills positions |
| `R/03_join.R` | `player_stats.csv`, raw salaries, `data/reference/` | `player_value_base.csv`, `match_report.csv`, `log_unmatched_stats.csv`, `log_unmatched_salaries.csv` | Matches salaries, converts to % of cap, logs what did not match |
| `R/validate.R` | `player_value_base.csv`, `data/reference/`, data dictionary | `validation_report.csv`, `log_team_mismatches.csv` | Runs the quality rules; stops on errors |
| `R/04_explore.R` | `player_value_base.csv`, raw minimum salaries | `docs/figures/` | Exploratory charts |
| `R/05_model.R` | `player_value_base.csv`, `player_stats.csv` (prior seasons), raw minimum salaries | `player_value_scores.csv`, `model_comparison.csv`, `feature_importance.csv` | Compares models and scores every player-season |
| `R/06_model_charts.R` | Model outputs | `docs/figures/` | Model accuracy charts |
| `R/07_app_data.R` | Model outputs, `player_stats.csv`, match and validation reports | `app/data/` (not on GitHub) | Prepares the dashboard's data and sorts players into contract lists |
| `app/app.R` | `app/data/` | – | Shiny dashboard |
| `R/08_findings.R` | `app/data/players.csv`, `player_stats.csv` | `data/processed/findings.csv`, `docs/figures/`, `app/data/headline.csv` | Group-level findings with intervals, and the dashboard's headline numbers |

The 2020-21 stats files are used only to give 2021-22 players a prior season.
Processed files are in `data/processed/`. Raw and processed data are not stored
on GitHub. `R/name_key.R`, `R/team_names.R` and `R/contract_group.R` are helpers used by these scripts.

## Season labels

| Source | Label for 2024-25 | Meaning |
|---|---|---|
| Stats files | 2025 | Year the season ends |
| Salary files (`season_year`) | 2024 | Year the season starts |
| Our tables (`season_end`) | 2025 | Year the season ends |

`03_join.R` adds 1 to the salary file's year before joining.
