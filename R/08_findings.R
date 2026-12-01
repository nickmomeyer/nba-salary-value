# 08_findings.R
# Purpose: group-level findings with uncertainty. No player names or individual
# salaries, so the results can be shown without publishing player-level data.

library(tidyverse)

set.seed(2026)

scores <- read_csv(
  "app/data/players.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
)
has_prior <- read_csv(
  "data/processed/player_stats.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
) |>
  transmute(player_id, season_end = season_end + 1, has_prior = TRUE)

# Regular rotation players only: small samples make gaps noisy.
rotation <- scores |>
  left_join(has_prior, by = c("player_id", "season_end")) |>
  mutate(has_prior = coalesce(has_prior, FALSE)) |>
  filter(min >= 1000, !is.na(salary_usd), list != "Paid by another team")

# A player's seasons are related, so resample whole players, not single rows.
# The interval covers sampling of players only, not errors in the model itself.
interval <- function(data, value, times = 2000) {
  by_player <- data |>
    summarise(total = sum(.data[[value]]), n = n(), .by = player_id)
  draws <- replicate(times, {
    i <- sample.int(nrow(by_player), replace = TRUE)
    sum(by_player$total[i]) / sum(by_player$n[i])
  })
  quantile(draws, c(0.025, 0.975))
}

group_gap <- function(data, label) {
  ci <- interval(data, "value_gap_pct_cap")
  tibble(
    group = label, player_seasons = nrow(data), players = n_distinct(data$player_id),
    mean_pay = mean(data$salary_pct_cap), mean_estimate = mean(data$predicted_pct_cap),
    mean_gap = mean(data$value_gap_pct_cap), low = ci[[1]], high = ci[[2]],
    share_less = mean(data$verdict == "Paid less than estimate"),
    share_close = mean(data$verdict == "Close to estimate"),
    share_more = mean(data$verdict == "Paid more than estimate")
  )
}

market <- filter(rotation, list == "Market contracts")
rookie <- filter(rotation, list == "Rookie scale")

# First-year players have no prior season, so the model fills in typical values
# and their estimates are the least reliable. Show years 2-4 separately.
groups <- bind_rows(
  group_gap(market, "Market contracts"),
  group_gap(rookie, "Rookie scale (all)"),
  group_gap(filter(rookie, has_prior), "Rookie scale with a prior season"),
  group_gap(filter(rotation, list == "Two-way"), "Two-way")
)
print(groups, width = Inf)

# Within market contracts: age and position.
age_groups <- market |>
  mutate(age_band = cut(age, c(17, 24, 27, 30, 33, 50),
    labels = c("24 and under", "25-27", "28-30", "31-33", "34 and over")
  )) |>
  group_split(age_band) |>
  map(\(d) group_gap(d, as.character(d$age_band[1]))) |>
  list_rbind()
print(age_groups, width = Inf)

position_groups <- market |>
  mutate(position_group = str_extract(position, "^[^-]+")) |>
  filter(position_group != "Unknown") |>
  group_split(position_group) |>
  map(\(d) group_gap(d, d$position_group[1])) |>
  list_rbind()
print(position_groups, width = Inf)

season_groups <- market |>
  group_split(season) |>
  map(\(d) group_gap(d, d$season[1])) |>
  list_rbind()
print(season_groups, width = Inf)

# Chart: contract lists and age groups with their intervals.
chart_rows <- bind_rows(
  groups |> filter(group %in% c("Market contracts", "Rookie scale with a prior season")) |>
    mutate(set = "Contract list"),
  age_groups |> mutate(set = "Age, market contracts", group = paste("Age", group))
) |>
  mutate(group = fct_rev(fct_inorder(group)), set = fct_inorder(set))

p_findings <- ggplot(chart_rows, aes(mean_gap, group)) +
  geom_vline(xintercept = 0, colour = "#666666", linetype = "dashed") +
  geom_errorbar(aes(xmin = low, xmax = high), orientation = "y", width = 0.2, colour = "#257de0") +
  geom_point(size = 3, colour = "#257de0") +
  facet_grid(rows = vars(set), scales = "free_y", space = "free_y") +
  scale_x_continuous(
    breaks = seq(-0.02, 0.08, 0.02), labels = scales::label_percent(accuracy = 1)
  ) +
  labs(
    title = "Experienced rookie-scale players stand out most",
    subtitle = "Average estimate minus salary, as a share of the cap (players with 1,000+ minutes)",
    x = "Right of zero = paid less than the estimate", y = NULL,
    caption = "Bars are 95% intervals from resampling players. They do not include errors in the model."
  ) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid.minor = element_blank(),
    panel.grid.major = element_line(colour = "#e6e6e6", linewidth = 0.3),
    plot.title = element_text(colour = "#191919", face = "bold"),
    plot.subtitle = element_text(colour = "#666666"),
    plot.caption = element_text(colour = "#666666", hjust = 0),
    axis.text = element_text(colour = "#666666"),
    strip.text.y = element_blank(),
    plot.title.position = "plot", plot.caption.position = "plot",
    plot.background = element_rect(fill = "#ffffff", colour = NA)
  )
ggsave("docs/figures/07_findings.png", p_findings, width = 8, height = 4.5, dpi = 150)

bind_rows(
  mutate(groups, set = "Contract list"),
  mutate(age_groups, set = "Age (market)"),
  mutate(position_groups, set = "Position (market)"),
  mutate(season_groups, set = "Season (market)")
) |>
  write_csv("data/processed/findings.csv")

# Headline numbers for the dashboard's value boxes, in dollars at the latest cap.
rookie_row <- filter(groups, group == "Rookie scale with a prior season")
latest_cap <- read_csv("data/reference/salary_cap.csv", show_col_types = FALSE) |>
  slice_max(season_end, n = 1)
tibble(
  rookie_gap = rookie_row$mean_gap,
  rookie_low = rookie_row$low,
  rookie_high = rookie_row$high,
  rookie_gap_usd = rookie_row$mean_gap * latest_cap$salary_cap_usd
) |>
  write_csv("app/data/headline.csv")
