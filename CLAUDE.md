# NBA Player Value vs. Salary — Project Brief

## About me and why this project exists
I'm Nick Momeyer, a senior MIS major at Penn State Behrend. I'm building this project for my application to the **NBPA (National Basketball Players Association) Data & Analytics Internship**. The posting asks for: R (especially Tidyverse), statistics and predictive modeling, data validation, resolving discrepancies across datasets, dashboards/visualizations, Git, and a passion for basketball.

My background is **data governance** (Erie Insurance: data lineage, data dictionaries, data quality rules, cross-validating outputs). This project should show that strength alongside modeling and visualization.

**I need to understand and explain every part of this in an interview.** So:
- Explain what you're doing and why before each major step, in plain language.
- Prefer clear, readable code over clever code. Comment the *why*, not the obvious.
- When there's a real decision (a modeling choice, a data-cleaning rule), give me the options and a recommendation, and let me choose.
- After each working session, give me a 3–5 bullet summary of what we built and what I should be able to explain.

## The question
**Which NBA players are underpaid or overpaid relative to their on-court production?**

Build a model that estimates what a player's production is "worth" (as a share of the salary cap), compare it to what they're actually paid, and surface the biggest gaps. This connects directly to the NBPA's work: player compensation is at the heart of collective bargaining.

## Tech stack
- **Language:** R, using the Tidyverse throughout (dplyr, tidyr, readr, stringr, purrr, ggplot2)
- **Modeling:** tidymodels (recipes, parsnip, rsample, tune, yardstick)
- **Dashboard:** Shiny (with bslib for clean styling, plotly or ggiraph for interactivity), deployed free to shinyapps.io so I have a live link for my resume
- **Version control:** Git + GitHub. Commit after each meaningful step with clear messages. I'm new to Git, so explain commands the first few times.
- **Reproducibility:** use `renv` to lock package versions

## Data
- **Player stats:** NBA stats via the `hoopR` package (or Basketball-Reference if needed). Include traditional and advanced stats (e.g., minutes, points, rebounds, assists, TS%, usage, BPM/VORP or similar, win shares, games played) plus age and position.
- **Salaries:** player salaries by season (e.g., Basketball-Reference contracts/salary pages or HoopsHype). Check each site's terms/bot policy, scrape politely (rate limit, cache raw pages locally so we never re-scrape), and never hammer a site.
- **Salary cap by season:** so salaries can be converted to **% of cap**, which makes seasons comparable.
- **Seasons:** roughly 2021-22 through 2025-26 (the most recent complete seasons). Confirm what's available.

Save raw downloads untouched in `data/raw/`. All cleaning goes in scripts that write to `data/processed/`. Raw data is never edited by hand.

## Data governance — this is my differentiator, do it properly
1. **Data dictionary** (`docs/data_dictionary.md`): every column in the final dataset — name, description, type, source, units, and any derivation.
2. **Lineage** (`docs/lineage.md`): a simple diagram or table showing raw source → script → processed table → model → dashboard.
3. **Data quality rules** (`R/validate.R`): explicit, automated checks that run every time — e.g., no duplicate player-seasons, salaries > 0, stats within plausible ranges, games played ≤ 82, every stats row matched to a salary row or logged as unmatched.
4. **Join/discrepancy handling:** player names won't match perfectly between sources (accents like Jokić, suffixes like Jr./III, nicknames, traded players with multiple team rows). Build a documented matching process, log every unmatched or ambiguous record to a file, and report the match rate. This directly mirrors the posting's "identify and resolve discrepancies across datasets."

## Modeling plan
- **Target:** salary as % of the salary cap.
- **Important nuance:** rookie-scale and minimum contracts aren't set by the open market, and many contracts were signed years earlier. Handle this deliberately (e.g., train on veteran/open-market contracts, then score everyone, or include contract type as a feature) — present the options to me first.
- **Features:** production stats, advanced metrics, age, minutes/availability, position. Consider using prior-season stats too, since contracts are based on past performance.
- **Models:** start with a simple, explainable baseline (linear regression), then try one stronger model (random forest or XGBoost). Use proper train/test splits and cross-validation. Report RMSE and R² and compare.
- **Outputs:** predicted value vs. actual salary for each player-season, the "value gap" in dollars and % of cap, and which features matter most (variable importance).
- Be honest about limitations: the model measures production value, not everything teams pay for (defense that stats miss, marketing, cap timing, injuries).

## Dashboard (Shiny)
- **Overview:** scatter plot of predicted value vs. actual salary, colored by over/underpaid, hover for player details
- **Leaderboards:** most underpaid and most overpaid players, filterable by season, team, position
- **Player lookup:** pick a player → their salary vs. estimated value over the seasons, plus key stats
- **Team view:** total payroll efficiency by team
- **About tab:** the question, data sources, method, data quality results, and limitations in plain English
- Clean, professional look. Deploy to shinyapps.io.

## Repository structure
```
nba-salary-value/
├── CLAUDE.md
├── README.md
├── R/                # numbered scripts: 01_get_data.R, 02_clean.R, 03_join.R, validate.R, 04_model.R ...
├── data/raw/
├── data/processed/
├── docs/             # data_dictionary.md, lineage.md, findings.md
├── app/              # Shiny app
└── renv.lock
```

## README (this is what recruiters read first)
Short and visual: the question, a headline finding or two, a screenshot and live link to the dashboard, the approach (data → governance → model → dashboard), how to reproduce it, and limitations.

## One-week schedule (3–5 hours/day)
- **Day 1:** Set up repo, renv, GitHub remote, folder structure. Pull stats and salary data; cache raw files.
- **Day 2:** Clean data, convert salaries to % of cap, build the player-matching process, write validation rules, log discrepancies.
- **Day 3:** Data dictionary + lineage docs. Exploratory charts. Decide how to handle rookie/min contracts.
- **Day 4:** Baseline model + stronger model, cross-validation, compare, compute value gaps.
- **Day 5:** Build the Shiny app.
- **Day 6:** Polish the app, deploy to shinyapps.io, write findings.
- **Day 7:** README, screenshots, final cleanup, and a walkthrough where you quiz me on how each part works.

## How to work with me
- Start each session by checking where we left off (git log, open tasks) and proposing the plan for the day.
- Ask before installing anything big or making a major design decision.
- Keep commits small and frequent, and push to GitHub at the end of each day.
