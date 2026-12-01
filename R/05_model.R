# 05_model.R
# Purpose: estimate what a player's production is worth as a share of the cap.
# Compares a linear regression with a random forest, with and without
# prior-season stats, then scores every player-season.
#
# Two rules keep the results honest:
#   1. Splits are made by PLAYER, so a player is never in both training and test.
#   2. Every player is scored by a model that never saw that player.

library(tidyverse)
library(tidymodels)
library(ranger) # random forest engine; loaded by name so renv records it

source("R/contract_group.R")
set.seed(2026)

# ---- Features -----------------------------------------------------------------

# Per-game and rate stats, so that games missed show up only in availability.
# 2020-21 had 72 games per team; every other season had 82.
add_features <- function(data) {
  data |>
    mutate(
      availability = pmin(gp / if_else(season_end == 2021, 72, 82), 1),
      mpg = min / gp, ppg = pts / gp, rpg = reb / gp, apg = ast / gp,
      spg = stl / gp, bpg = blk / gp, topg = tov / gp, fg3a_pg = fg3_a / gp
    )
}

current_features <- c(
  "age", "position_group", "availability", "mpg", "ppg", "rpg", "apg", "spg",
  "bpg", "topg", "fg3a_pg", "ts_pct", "usg_pct", "net_rating", "pie"
)
prior_features <- c(
  "prior_availability", "prior_mpg", "prior_ppg", "prior_rpg", "prior_apg",
  "prior_ts_pct", "prior_usg_pct", "prior_net_rating", "prior_pie"
)

# player_stats.csv also holds 2020-21, which exists only to supply prior seasons.
prior <- read_csv(
  "data/processed/player_stats.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
) |>
  add_features() |>
  transmute(
    player_id, season_end = season_end + 1, has_prior = 1,
    across(all_of(str_remove(prior_features, "prior_")), identity, .names = "prior_{.col}")
  )

players <- read_csv(
  "data/processed/player_value_base.csv",
  col_types = cols(
    player_id = col_character(), draft_year = col_character(),
    draft_round = col_character(), draft_number = col_character()
  ),
  show_col_types = FALSE
) |>
  add_contract_group() |>
  add_features() |>
  left_join(prior, by = c("player_id", "season_end")) |>
  mutate(
    has_prior = coalesce(has_prior, 0),
    # Use the first listed position: G-F counts as G.
    position_group = factor(str_extract(position, "^[^-]+"), levels = c("G", "F", "C", "Unknown")),
    # Decision: learn from contracts that are not rookie-scale, not two-way, and
    # not paid by a team the player did not play for. Rows with no salary cannot
    # be used.
    used_for_training = has_salary & !two_way_any & !rookie_scale & !salary_from_other_team,
    used_for_training = coalesce(used_for_training, FALSE)
  )

# Alternative to the median fill: with no prior season, reuse this season's
# numbers, so a star returning from injury is not treated as average.
for (column in prior_features) {
  current <- str_remove(column, "prior_")
  players[[paste0("filled_", column)]] <- coalesce(players[[column]], players[[current]])
}

train_pool <- filter(players, used_for_training)
message(
  nrow(train_pool), " of ", nrow(players), " player-seasons can train the model (",
  n_distinct(train_pool$player_id), " players)"
)

# ---- Split and folds ----------------------------------------------------------

split <- group_initial_split(train_pool, group = player_id, prop = 0.8)
train <- training(split)
test <- testing(split)
stopifnot(length(intersect(train$player_id, test$player_id)) == 0)
folds <- group_vfold_cv(train, group = player_id, v = 10)

# ---- Models -------------------------------------------------------------------

as_formula <- function(features) reformulate(features, response = "salary_pct_cap")

# A quadratic in age lets pay rise and then fall with age.
linear_recipe <- function(features) {
  recipe(as_formula(features), data = train) |>
    step_impute_median(all_numeric_predictors()) |>
    step_poly(age, degree = 2) |>
    step_dummy(all_nominal_predictors()) |>
    step_zv(all_predictors())
}
forest_recipe <- function(features) {
  recipe(as_formula(features), data = train) |>
    step_impute_median(all_numeric_predictors())
}

linear_spec <- linear_reg() |> set_engine("lm")
forest_spec <- rand_forest(mtry = tune(), min_n = tune(), trees = 500) |>
  set_engine("ranger", importance = "permutation", seed = 2026, num.threads = 2) |>
  set_mode("regression")

feature_sets <- list(
  same = current_features,
  prior = c(current_features, prior_features, "has_prior"),
  filled = c(current_features, paste0("filled_", prior_features), "has_prior")
)

metrics <- metric_set(rmse, rsq)
forest_grid <- crossing(mtry = c(3, 5, 8), min_n = c(5, 15, 30))

fit_candidate <- function(label, features, kind) {
  message("Cross-validating: ", label)
  if (kind == "linear") {
    wf <- workflow(linear_recipe(features), linear_spec)
    res <- fit_resamples(wf, folds, metrics = metrics)
    stats <- collect_metrics(res)
  } else {
    wf <- workflow(forest_recipe(features), forest_spec)
    res <- tune_grid(wf, folds, grid = forest_grid, metrics = metrics)
    best <- select_best(res, metric = "rmse")
    wf <- finalize_workflow(wf, best)
    stats <- collect_metrics(res) |> semi_join(best, by = ".config")
  }
  cv <- stats |> select(.metric, mean, std_err) |>
    pivot_wider(names_from = .metric, values_from = c(mean, std_err))
  test_pred <- predict(fit(wf, train), test)$.pred
  list(
    workflow = wf,
    summary = tibble(
      model = label, cv_rmse = cv$mean_rmse, cv_rmse_se = cv$std_err_rmse, cv_r2 = cv$mean_rsq,
      test_rmse = rmse_vec(test$salary_pct_cap, test_pred),
      test_r2 = rsq_vec(test$salary_pct_cap, test_pred)
    )
  )
}

candidates <- list(
  linear_same = fit_candidate("Linear, same season", feature_sets$same, "linear"),
  linear_prior = fit_candidate("Linear, + prior season", feature_sets$prior, "linear"),
  forest_same = fit_candidate("Random forest, same season", feature_sets$same, "forest"),
  forest_prior = fit_candidate("Random forest, + prior season", feature_sets$prior, "forest"),
  forest_filled = fit_candidate("Random forest, + prior season (gaps use current)", feature_sets$filled, "forest")
)

# Always guessing the training average is the bar every model must beat.
average_guess <- tibble(
  model = "Average guess", cv_rmse = NA_real_, cv_rmse_se = NA_real_, cv_r2 = NA_real_,
  test_rmse = rmse_vec(test$salary_pct_cap, rep(mean(train$salary_pct_cap), nrow(test))),
  test_r2 = 0
)

comparison <- bind_rows(average_guess, list_rbind(unname(map(candidates, "summary"))))
print(comparison, width = Inf)

# Choose by cross-validation only; the test set is for reporting.
best_name <- names(candidates)[which.min(map_dbl(candidates, \(x) x$summary$cv_rmse))]
best_workflow <- candidates[[best_name]]$workflow
message("Chosen by cross-validation: ", candidates[[best_name]]$summary$model)

# ---- Score everyone with a model that never saw them --------------------------

# Reset the seed so these folds do not depend on how many models ran above.
set.seed(2026)
score_folds <- tibble(player_id = unique(players$player_id)) |>
  mutate(fold = sample(rep_len(1:10, n())))
players <- left_join(players, score_folds, by = "player_id")

predict_fold <- function(k) {
  fitted <- fit(best_workflow, filter(train_pool, player_id %in% score_folds$player_id[score_folds$fold != k]))
  target <- filter(players, fold == k)
  target |> transmute(player_id, season_end, predicted_pct_cap = predict(fitted, target)$.pred)
}
predictions <- map(1:10, predict_fold) |> list_rbind()

scored <- players |>
  left_join(predictions, by = c("player_id", "season_end")) |>
  mutate(
    # A salary cannot be below zero.
    predicted_pct_cap = pmax(predicted_pct_cap, 0),
    predicted_salary_usd = predicted_pct_cap * salary_cap_usd,
    # Positive = production worth more than pay (underpaid).
    value_gap_pct_cap = predicted_pct_cap - salary_pct_cap,
    value_gap_usd = predicted_salary_usd - salary_usd
  )
stopifnot(nrow(scored) == nrow(players), !anyNA(scored$predicted_pct_cap))

# ---- Save ---------------------------------------------------------------------

scored |>
  select(
    player_id, player_name, season, season_end, position, main_team, age, gp, min,
    contract_group, used_for_training, salary_from_other_team, salary_usd, salary_pct_cap,
    predicted_salary_usd, predicted_pct_cap, value_gap_usd, value_gap_pct_cap
  ) |>
  write_csv("data/processed/player_value_scores.csv", na = "")
write_csv(comparison, "data/processed/model_comparison.csv", na = "")

final_fit <- fit(best_workflow, train_pool)
engine <- extract_fit_engine(final_fit)
importance <- if (inherits(engine, "ranger")) {
  tibble(feature = names(engine$variable.importance), importance = engine$variable.importance)
} else {
  tidy(engine) |> transmute(feature = term, importance = abs(statistic)) |>
    filter(feature != "(Intercept)")
}
importance <- arrange(importance, desc(importance))
write_csv(importance, "data/processed/feature_importance.csv")
print(importance, n = 15)
