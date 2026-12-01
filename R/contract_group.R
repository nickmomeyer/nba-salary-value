# contract_group.R
# Approximate contract groups. The salary file has no full contract-type column.
#
# First-round picks are usually on rookie-scale deals for their first four
# seasons, so late signings and waived players can be misplaced. "Minimum range"
# means at or below the 10-year veteran minimum and can include other cheap deals.

add_contract_group <- function(data) {
  minimums <- readr::read_csv("data/raw/salaries/min_salaries.csv", show_col_types = FALSE) |>
    dplyr::transmute(season_end = season_year + 1, vet_min_usd = ten_year_veteran_minimum)

  data |>
    dplyr::left_join(minimums, by = "season_end") |>
    dplyr::mutate(
      seasons_since_draft = season_end - 1 - suppressWarnings(as.numeric(draft_year)),
      rookie_scale = dplyr::coalesce(
        draft_round == "1" & dplyr::between(seasons_since_draft, 0, 3), FALSE
      ),
      contract_group = dplyr::case_when(
        is.na(salary_usd) ~ "No salary",
        two_way_any ~ "Two-way",
        rookie_scale ~ "Rookie scale (approx.)",
        salary_usd <= vet_min_usd ~ "Minimum range",
        .default = "Likely open market"
      ) |>
        factor(levels = c(
          "Likely open market", "Rookie scale (approx.)", "Minimum range",
          "Two-way", "No salary"
        ))
    )
}
