# NBA Player Value vs. Salary

**Which NBA players are paid less or more than their on-court production suggests?**

I estimated each player's production as a share of the salary cap, compared it with
actual pay for 2021-22 to 2025-26, and built a dashboard to explore the gaps.

Built by [Nick Momeyer](https://github.com/nickmomeyer) in R (tidyverse, tidymodels, Shiny).

## Headline findings

For players with at least 1,000 minutes in a season:

- **Rookie-scale players show the largest gap.** Those with a prior NBA season earned
  4.3% of the cap on average, against an estimate of 10.0% for similar production on
  other contracts (gap of 5.7 points, 95% interval 4.8 to 6.7).
- **Most market contracts are close to the estimate.** 72% of player-seasons fall within
  the model's typical miss of 4.6 points of the cap (≈ $7M at the 2025-26 cap).

The intervals do not include errors in the model. Details: [findings](docs/findings.md).

![Group gaps](docs/figures/07_findings.png)

## Dashboard

The app has an overview, leaderboards, player lookup, team view and an about page.
**It runs locally and is not published**, because the data sources limit how their
data can be republished.

![Overview tab](docs/figures/app_overview.png)
![Teams tab](docs/figures/app_teams.png)

Dark mode:

![Overview tab in dark mode](docs/figures/app_overview_dark.png)

## Approach

| Stage | What I did |
|---|---|
| **Data** | Season stats and game logs, player salaries, and official salary caps. Raw files are cached and never edited. |
| **Governance** | [Data dictionary](docs/data_dictionary.md), [lineage](docs/lineage.md), automated checks in `R/validate.R` that stop on errors, and logs of every unmatched record |
| **Matching** | Simplified names plus a [reviewed alias list](data/reference/name_aliases.csv): 98.1% of 2,867 player-seasons matched to a salary |
| **Model** | Linear regression and random forest, with cross-validation, and training and test data split by player. Every player is scored by a model that never saw them. |
| **Dashboard** | Shiny, with bslib and plotly |

Examples of problems the checks and reviews found:

- **Wrong team labels:** 39 player-seasons were labelled with a later team. I rebuilt
  teams from game logs.
- **Mismatched season labels:** one source labels seasons by start year, another by end year.
- **Missing salaries:** most gaps are in the last two seasons, so I excluded those rows
  from training and say so.
- **Salary spot-check:** 15 random player-seasons compared with published reports;
  results, including one unresolved difference, are [documented](docs/salary_spot_check.md).

## Model results

| Model | Test RMSE (points of cap) | Test R² |
|---|---|---|
| Average guess | 9.6 | 0.00 |
| Linear, same season | 5.2 | 0.70 |
| Linear, + prior season | 5.0 | 0.73 |
| Random forest, same season | 4.8 | 0.75 |
| **Random forest, + prior season (chosen by cross-validation)** | **4.6** | **0.77** |

Full comparison: [model results](docs/model_results.md).

## Reproduce it

You need R 4.6.2. Raw data is not in this repository.

1. Open the project in RStudio and install the locked packages:
   ```r
   renv::restore()
   ```
2. Download the salary CSV files from
   [MrBridge's dataset](https://www.kaggle.com/datasets/mrbridge/nba-salary-cap-contracts-2016-2026)
   into `data/raw/salaries/`. Check its terms first.
3. Run the scripts in order. Step 05 takes several minutes.
   ```r
   source("R/01_get_data.R")
   source("R/02_clean.R")
   source("R/03_join.R")
   source("R/validate.R")
   source("R/04_explore.R")
   source("R/05_model.R")
   source("R/06_model_charts.R")
   source("R/07_app_data.R")
   source("R/08_findings.R")
   ```
4. Start the dashboard:
   ```r
   shiny::runApp("app")
   ```

## Limitations

- Individual estimates are rough, so small gaps mean little.
- The model mostly measures scoring and playing time. Defense is largely invisible.
- Players on maximum contracts tend to look overpaid: the model averages similar
  players, so it rarely estimates near the maximum, and it cannot see star power or
  playoff impact. The CBA's maximum salary works the other way: it can hold a
  superstar's pay below their full worth.
- Contracts are signed years in advance, so a gap can reflect timing.
- Contract types are partly inferred. Rookie-scale players were not in the training
  data, so their estimates stretch the model to a different group.
- Some salaries are missing or are cap hits rather than base pay.

## Data sources and credit

- **Statistics originate from NBA.com**, downloaded from
  [SportsDataverse](https://github.com/sportsdataverse/sportsdataverse-data) release files.
- **Salaries:** MrBridge (mr-bridge.com), "NBA Salary Cap & Contracts 2016-2026",
  which credits HoopsHype and is provided for research and educational use.
- **Salary caps:** official NBA announcements, linked in
  [salary_cap.csv](data/reference/salary_cap.csv).

Rights to the source data belong to their owners. This is a non-commercial student
project, not affiliated with or endorsed by the NBA, the NBPA or any team.
