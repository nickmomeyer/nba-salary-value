# Findings

**Question:** which NBA players are paid less or more than their on-court
production suggests?

These findings are about groups, so they do not publish individual salaries. They
cover players with at least 1,000 minutes in a season, 2021-22 to 2025-26. "Gap"
means the model's estimate minus actual pay, as points of the salary cap. A
positive gap means paid less than the estimate. Salaries paid by a team the player
did not play for are left out.

## 1. Rookie-scale players show the largest gap

Rookie-scale players with a prior NBA season earned an average of **4.3%** of the
cap, against an estimate of **10.0%** for similar production on other contracts.
The gap is **5.7 points** (95% interval 4.8 to 6.7), or about $8.8 million at the
2025-26 cap. Nearly half (48%) were paid less than their estimate by more than the
model's typical miss.

Rookie pay is set by the collective bargaining agreement, so a gap is expected. The
result measures how large it is, under this model. Rookie status is inferred from
draft round and years since the draft.

## 2. Most other contracts are close to the estimate

Among market contracts, the average gap is **0.0 points** (-0.5 to 0.4). **72%** of
player-seasons are within the model's typical miss (4.6 points, ≈ $7M at the 2025-26 cap), 13% are paid less,
and 14% are paid more. The near-zero average is expected, because the model learned
from this group. It does not show that individual players are paid fairly.

## 3. Age patterns are modest

Within market contracts, players aged 31-33 were paid **1.5 points more** than
estimated (gap -1.5, interval -2.6 to -0.5). Players aged 24 and under were paid
**0.7 points less** (0.1 to 1.2). Age is already a feature in the model, so these
leftover patterns could reflect contract timing or model limits, not only market
behavior. Several groups were compared, so small ones may be chance.

## 4. No clear position or season pattern

For guards, forwards and centers, and for each season, the interval includes zero.

![Group gaps](figures/07_findings.png)

## Why to be careful

- The intervals come from resampling players. They do not include errors in the
  model, the inferred contract types or the salary data.
- The model mostly measures scoring and playing time. Defense is largely invisible.
- Rookie-scale players were not in the training data, so their estimates extend the
  model to a different group of players.
- A player with no prior season gets typical values filled in. This is why first-year
  players are excluded from finding 1.
- Contracts are signed in advance, so a gap can reflect timing rather than value.

For accuracy and method, see [model_results.md](model_results.md).
