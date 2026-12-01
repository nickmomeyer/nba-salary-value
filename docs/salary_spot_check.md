# Salary spot-check

**Question:** do the salaries in our dataset agree with published reports?

**Method:** 15 player-seasons were drawn at random (seed 2026), one per season
from each of three pay levels: 20% of the cap or more, 8–20%, and 3–8%. Each was
compared with published contract reports through web searches. Salaries below 3%
of the cap were not sampled.

| Result | Count | Player-seasons |
|---|---|---|
| Season salary confirmed | 10 | Towns 2021-22, Simmons 2022-23, Porziņģis 2023-24, Vassell 2024-25, Brunson 2025-26, Risacher 2024-25, Clarke 2025-26, Green 2022-23 (Thunder buyout amount only), Holmgren 2024-25, Smith 2025-26 |
| Consistent with the reported contract total or average, but the season itself was not confirmed | 3 | Grant 2021-22, Allen 2022-23, Okoro 2021-22 |
| Explained difference | 1 | Hartenstein 2023-24: ours is the reported cap hit, which includes $1.05 million in likely bonuses above base salary |
| Unresolved | 1 | McDermott 2023-24: our three seasons add up to $250,000 more than the reported contract total |

## What this means

- Our salary figure is sometimes a **cap hit** rather than base pay.
- For Allen, one blog listed rising yearly amounts; other sources supported a flat amount.
- The sample is small and reports often rely on the same trackers, so this is
  supporting evidence rather than an independent audit.
- Results were read from search summaries, not from every source page.

## Known gaps

- Most players without a salary are in 2024-25 and 2025-26. They are listed in
  `data/processed/log_unmatched_stats.csv`. Missing values are left blank.
- A team label in the stats can reflect a later trade. Example: Desmond Bane's
  2024-25 row says Orlando, while his salary row says Memphis. See
  `data/processed/log_team_mismatches.csv`.
