# Data dictionary: model scores

**Table:** `data/processed/player_value_scores.csv` (rebuilt by `R/05_model.R`; not stored on GitHub)
**One row per:** player per regular season, 2021-22 to 2025-26

Columns also in the main table (`player_id`, `player_name`, `season`,
`season_end`, `position`, `main_team`, `age`, `gp`, `min`, `salary_usd`,
`salary_pct_cap`, `salary_from_other_team`) are described in
[data_dictionary.md](data_dictionary.md).

| Column | Description | Units / notes |
|---|---|---|
| `contract_group` | Approximate contract type | Rookie scale is inferred from draft round and years since the draft; minimum range is inferred from salary |
| `used_for_training` | Whether the row could train the model | TRUE only for rows with a salary that are not rookie-scale, not two-way, and not flagged in `salary_from_other_team` |
| `predicted_pct_cap` | Estimated value as a share of the cap | Fraction; never below 0 |
| `predicted_salary_usd` | `predicted_pct_cap` × that season's cap | US dollars |
| `value_gap_pct_cap` | Predicted minus actual share of the cap | Positive means paid less than the estimate |
| `value_gap_usd` | Predicted minus actual salary | US dollars; missing if there is no salary |

Every prediction comes from a model that never saw that player. For players not
used in training (for example, rookies), read the estimate as "pay for similar
production on other contracts", not as a claim about their deal.
