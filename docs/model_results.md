# Model results

**Question:** how much of the salary cap would a player's production be expected
to earn, and how does that compare with actual pay?

## Approach

- **Target:** salary as a share of that season's cap.
- **Training data:** 1,861 of 2,867 player-seasons (736 players). Excluded:
  rows without a salary, rookie-scale and two-way contracts, and salaries paid by
  a team the player did not play for. Contract types are partly inferred.
- **Features:** age, position, availability, per-game stats, true shooting, usage,
  net rating and player impact estimate. Some models add prior-season stats.
- **Fairness:** splits are by player, so the same player is never in both training
  and test data. One test set (20% of players) was held out.
- **Choice rule:** the model with the lowest cross-validation error.

## Comparison

RMSE is the typical size of a miss, in percentage points of the cap (lower is
better). R² is the share of variation explained (higher is better).

| Model | CV RMSE | CV R² | Test RMSE | Test R² |
|---|---|---|---|---|
| Average guess | – | – | 9.6 | 0.00 |
| Linear, same season | 4.6 | 0.75 | 5.2 | 0.70 |
| Linear, + prior season | 4.0 | 0.82 | 5.0 | 0.73 |
| Random forest, same season | 4.3 | 0.79 | 4.8 | 0.75 |
| **Random forest, + prior season (chosen)** | **3.7** | **0.84** | **4.6** | **0.77** |
| Random forest, + prior season, gaps use current | 3.7 | 0.84 | 4.5 | 0.78 |

The last two models are effectively tied: their cross-validation errors differ by
0.02 points, against a standard error of about 0.17. The pre-set rule picked the
first. Test results were not used to choose.

One test error of 4.6 points is about $7 million at the 2025-26 cap.

## Scoring every player-season

For scoring, players were split into 10 groups and each group was predicted by a
model trained on the other nine. Among training rows, the average miss is 2.6
points of the cap and R² is 0.83. Tuning settings were chosen using most of these
players, so this can be slightly optimistic. The held-out test result above is the
cleaner estimate.

Predictions are right on average at each level:

| Predicted share of cap | Player-seasons | Average predicted | Average actual |
|---|---|---|---|
| Under 3% | 694 | 1.5% | 1.4% |
| 3–8% | 536 | 4.9% | 4.8% |
| 8–15% | 280 | 11.4% | 11.2% |
| 15–25% | 218 | 19.8% | 20.2% |
| Over 25% | 133 | 28.7% | 29.3% |

![Predicted vs actual](figures/05_predicted_vs_actual.png)
![Feature importance](figures/06_feature_importance.png)

## Limitations

- **Individual estimates are rough.** Misses of several million dollars are normal,
  so small gaps mean little.
- **Defense is mostly invisible.** The features reward scoring and playing time, so
  defensive specialists such as Rudy Gobert can look overpaid.
- **Players on maximum contracts tend to look overpaid.** The model averages similar
  players, so it rarely estimates near the maximum, and it cannot see star power or
  playoff impact. The CBA's maximum salary works the other way: it can hold a
  superstar's pay below their full worth.
- **Past injuries confuse the model.** A player returning after missing a full
  season has no prior stats, so typical values are filled in.
- **Pay often reflects older production.** Contracts are signed years in advance, so
  a gap can reflect timing rather than a bad deal.
- **Rookie and two-way players are not market-priced.** Their estimates mean "pay for
  similar production on other contracts", not "what they should be paid now".
- **Some salaries are missing or imprecise.** Missing ones are mostly in 2024-25 and
  2025-26, and some figures are cap hits. See [salary_spot_check.md](salary_spot_check.md).
- **The dashboard is not published.** The data sources limit how their data can be
  republished.
