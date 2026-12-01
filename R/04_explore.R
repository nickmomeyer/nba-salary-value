# 04_explore.R
# Purpose: exploratory charts that help decide how to treat contract types.
# The contract groups here are APPROXIMATIONS: the salary file has no
# contract-type column beyond a two-way flag.

library(tidyverse)

dir.create("docs/figures", showWarnings = FALSE, recursive = TRUE)

data <- read_csv(
  "data/processed/player_value_base.csv",
  col_types = cols(
    player_id = col_character(), draft_year = col_character(),
    draft_round = col_character(), draft_number = col_character()
  ),
  show_col_types = FALSE
)

minimums <- read_csv("data/raw/salaries/min_salaries.csv", show_col_types = FALSE) |>
  transmute(season_end = season_year + 1, vet_min_usd = ten_year_veteran_minimum)

# First-round picks are usually on rookie-scale deals for their first four
# seasons. Late signings and players who were waived will be misplaced.
# "Minimum range" means at or below the 10-year veteran minimum, so it can
# include some cheap deals that were not minimum contracts.
explore <- data |>
  filter(has_salary) |>
  left_join(minimums, by = "season_end") |>
  mutate(
    draft_start = suppressWarnings(as.numeric(draft_year)),
    seasons_since_draft = season_end - 1 - draft_start,
    contract_group = case_when(
      two_way_any ~ "Two-way",
      coalesce(draft_round == "1" & between(seasons_since_draft, 0, 3), FALSE) ~ "Rookie scale (approx.)",
      salary_usd <= vet_min_usd ~ "Minimum range",
      .default = "Likely open market"
    ) |>
      factor(levels = c("Likely open market", "Rookie scale (approx.)", "Minimum range", "Two-way")),
    ppg = pts / gp
  )

theme_set(
  theme_minimal(base_size = 12) +
    theme(
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = "#e6e6e6", linewidth = 0.3),
      plot.title = element_text(colour = "#191919", face = "bold"),
      plot.subtitle = element_text(colour = "#666666"),
      plot.caption = element_text(colour = "#666666", hjust = 0),
      axis.text = element_text(colour = "#666666"),
      plot.title.position = "plot", plot.caption.position = "plot",
      plot.background = element_rect(fill = "#ffffff", colour = NA)
    )
)
blue <- "#257de0"
pct <- scales::label_percent(accuracy = 1)
save_chart <- function(plot, name, height = 5) {
  ggsave(file.path("docs/figures", name), plot, width = 8, height = height, dpi = 150)
}

# 1. How different are the groups' salaries?
p1 <- explore |>
  ggplot(aes(salary_pct_cap, fct_rev(contract_group))) +
  geom_boxplot(fill = blue, alpha = 0.25, colour = blue, width = 0.55, outlier.alpha = 0.35) +
  scale_x_continuous(labels = pct) +
  labs(
    title = "Pay levels differ sharply by contract group",
    subtitle = "Salary as a share of the cap, 2021-22 to 2025-26",
    x = "Share of salary cap", y = NULL,
    caption = "Groups are approximations; the source has no full contract-type field."
  )
save_chart(p1, "01_salary_by_contract_group.png", 4)

# 2. Does scoring relate to pay the same way in each group?
p2 <- explore |>
  filter(min >= 500, contract_group != "Two-way") |>
  ggplot(aes(ppg, salary_pct_cap)) +
  geom_point(colour = blue, alpha = 0.3, size = 1.6) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "#f47230", linewidth = 0.9) +
  facet_wrap(~contract_group) +
  scale_y_continuous(labels = pct) +
  labs(
    title = "Scoring and pay are linked differently in each group",
    subtitle = "Players with at least 500 minutes; line is a straight-line fit",
    x = "Points per game", y = "Share of salary cap",
    caption = "Scoring is one simple measure of production, used here only for exploration."
  )
save_chart(p2, "02_scoring_vs_salary.png", 4.5)

# 3. Is pay related to age?
p3 <- explore |>
  filter(min >= 500, age <= 38) |>
  summarise(median_pay = median(salary_pct_cap), players = n(), .by = age) |>
  ggplot(aes(age, median_pay)) +
  geom_line(colour = blue, linewidth = 0.9) +
  geom_point(colour = blue, size = 2.4) +
  scale_y_continuous(labels = pct, limits = c(0, NA)) +
  labs(
    title = "Median pay by age",
    subtitle = "Players with at least 500 minutes, all contract groups",
    x = "Age", y = "Median share of salary cap",
    caption = "Few players at the oldest ages, so the right end is noisy."
  )
save_chart(p3, "03_pay_by_age.png")

# 4. Where are the missing salaries?
p4 <- data |>
  summarise(missing = sum(!has_salary), .by = season) |>
  ggplot(aes(season, missing)) +
  geom_col(fill = blue, width = 0.55) +
  geom_text(aes(label = missing), vjust = -0.5, colour = "#191919", size = 4) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(
    title = "Missing salaries are concentrated in the last two seasons",
    subtitle = "Players with stats but no salary in the source",
    x = NULL, y = "Players"
  )
save_chart(p4, "04_missing_salaries.png", 4)

explore |>
  summarise(
    player_seasons = n(),
    median_pct_cap = round(median(salary_pct_cap), 3),
    cor_with_ppg = round(cor(ppg[min >= 500], salary_pct_cap[min >= 500]), 2),
    .by = contract_group
  ) |>
  arrange(contract_group) |>
  print(width = Inf)

explore |>
  summarise(flagged_payer = sum(salary_from_other_team), .by = contract_group) |>
  print()
explore |> filter(min >= 500, age <= 38) |> count(age) |> print(n = Inf)
