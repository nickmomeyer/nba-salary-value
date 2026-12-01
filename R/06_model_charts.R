# 06_model_charts.R
# Purpose: charts and a summary table describing how well the model works.
# No player names, so these can be shown without publishing individual salaries.

library(tidyverse)

scores <- read_csv(
  "data/processed/player_value_scores.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
)
importance <- read_csv("data/processed/feature_importance.csv", show_col_types = FALSE)
trained <- filter(scores, used_for_training)

blue <- "#257de0"
pct <- scales::label_percent(accuracy = 1)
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

p_calibration <- trained |>
  ggplot(aes(predicted_pct_cap, salary_pct_cap)) +
  geom_abline(slope = 1, intercept = 0, colour = "#666666", linetype = "dashed") +
  geom_point(colour = blue, alpha = 0.25, size = 1.5) +
  scale_x_continuous(labels = pct) +
  scale_y_continuous(labels = pct) +
  labs(
    title = "Predicted and actual pay track each other, with wide scatter",
    subtitle = "Each dot is a player-season scored by a model that never saw that player",
    x = "Predicted share of cap", y = "Actual share of cap",
    caption = "Dashed line = prediction equals pay. Dots above it are paid more than predicted."
  )
ggsave("docs/figures/05_predicted_vs_actual.png", p_calibration, width = 8, height = 5.5, dpi = 150)

# Plain names for readers; any feature not listed keeps its code name.
labels <- c(
  ppg = "points per game", mpg = "minutes per game", topg = "turnovers per game",
  apg = "assists per game", rpg = "rebounds per game", spg = "steals per game",
  bpg = "blocks per game", fg3a_pg = "three-point attempts per game",
  ts_pct = "true shooting", usg_pct = "usage rate", pie = "player impact estimate",
  net_rating = "net rating", availability = "availability", age = "age",
  position_group = "position", has_prior = "has a prior season"
)
plain_name <- function(feature) {
  base <- str_remove(feature, "^prior_")
  name <- coalesce(unname(labels[base]), base)
  str_to_sentence(if_else(str_starts(feature, "prior_"), paste("prior-season", name), name))
}

p_importance <- importance |>
  mutate(feature = plain_name(feature)) |>
  slice_max(importance, n = 10) |>
  mutate(feature = fct_reorder(feature, importance)) |>
  ggplot(aes(importance, feature)) +
  geom_col(fill = blue, width = 0.6) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05)), labels = NULL) +
  labs(
    title = "Scoring and minutes matter most",
    subtitle = "Ten most important features in the chosen random forest",
    x = "Relative importance (permutation)", y = NULL,
    caption = "Related features share credit, so treat the exact order as approximate."
  )
ggsave("docs/figures/06_feature_importance.png", p_importance, width = 8, height = 4.5, dpi = 150)

# Are predictions right on average at each predicted level?
calibration <- trained |>
  mutate(predicted_band = cut(
    predicted_pct_cap, c(-Inf, 0.03, 0.08, 0.15, 0.25, Inf),
    labels = c("under 3%", "3-8%", "8-15%", "15-25%", "over 25%")
  )) |>
  summarise(
    player_seasons = n(), predicted = round(mean(predicted_pct_cap), 3),
    actual = round(mean(salary_pct_cap), 3),
    .by = predicted_band
  ) |>
  arrange(predicted_band)
print(calibration)

trained |>
  mutate(miss = predicted_pct_cap - salary_pct_cap) |>
  summarise(
    rmse = sqrt(mean(miss^2)),
    r2 = cor(predicted_pct_cap, salary_pct_cap)^2,
    mean_abs_miss_pct_cap = mean(abs(miss))
  ) |>
  print()
