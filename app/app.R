# NBA player value vs. salary dashboard
# Run from the project folder: shiny::runApp("app")
# Data comes from R/07_app_data.R.

library(shiny)
library(bslib)
library(plotly)
library(tidyverse)

# ---- Data -----------------------------------------------------------------------

players <- read_csv(
  "data/players.csv",
  col_types = cols(player_id = col_character()), show_col_types = FALSE
)
quality <- read_csv("data/quality.csv", show_col_types = FALSE)
match_report <- read_csv("data/match_report.csv", show_col_types = FALSE)
chosen_model <- read_csv("data/chosen_model.csv", show_col_types = FALSE)
typical_miss <- chosen_model$test_rmse
# Headline numbers for the value boxes, written by R/08_findings.R.
headline <- read_csv("data/headline.csv", show_col_types = FALSE)

seasons <- sort(unique(players$season), decreasing = TRUE)
team_list <- players |> distinct(team_name, main_team) |> arrange(team_name)
teams <- setNames(team_list$main_team, team_list$team_name)
# Listed positions such as G-F are grouped by the first one, as in the model.
players <- mutate(players, position_group = str_extract(position, "^[^-]+"))
positions <- c("All" = "All", "Guards" = "G", "Forwards" = "F", "Centers" = "C", "Unknown" = "Unknown")
lists <- c("Market contracts", "Rookie scale", "Two-way", "Paid by another team")

# Names can vary by season, so use each player's latest one.
player_names <- players |>
  slice_max(season_end, n = 1, by = player_id) |>
  arrange(player_name)
player_choices <- setNames(player_names$player_id, player_names$player_name)

# ---- Look and formatting ----------------------------------------------------------

navy <- "#0b1533"
# Blue and orange were checked for color-blind readers, in both modes.
light_colors <- list(
  less = "#0062ff", close = "#8b93a3", more = "#ff5a1f",
  ink = "#131a2e", muted = "#5c657a", grid = "#e4e8f0", surface = "#ffffff"
)
dark_colors <- list(
  less = "#3f8cff", close = "#8790a3", more = "#f56a1c",
  ink = "#eef1f8", muted = "#a7b0c4", grid = "#2b3550", surface = "#151c2f"
)
verdicts <- c("Paid less than estimate", "Close to estimate", "Paid more than estimate")
verdict_colors <- function(pal) setNames(c(pal$less, pal$close, pal$more), verdicts)
# Shapes back up the colors for readers who cannot tell them apart.
verdict_shapes <- c(
  "Paid less than estimate" = "circle",
  "Close to estimate" = "diamond",
  "Paid more than estimate" = "square"
)

millions <- function(x) {
  ifelse(is.na(x), "–", paste0(ifelse(x < 0, "-", ""), "$", sprintf("%.1fM", abs(x) / 1e6)))
}
gap_text <- function(x) ifelse(is.na(x), "–", paste0(ifelse(x > 0, "+", ""), millions(x)))
percent1 <- function(x) ifelse(is.na(x), "–", sprintf("%.1f%%", 100 * x))

gap_percent <- function(x) ifelse(is.na(x), "–", paste0(ifelse(x > 0, "+", ""), percent1(x)))

plot_font <- "Barlow, sans-serif"

style_plot <- function(p, x_title, y_title, pal) {
  p |>
    layout(
      xaxis = list(title = x_title, gridcolor = pal$grid, zeroline = FALSE),
      yaxis = list(title = y_title, gridcolor = pal$grid, zeroline = FALSE),
      font = list(color = pal$ink, family = plot_font, size = 14),
      paper_bgcolor = pal$surface, plot_bgcolor = pal$surface,
      hoverlabel = list(
        bgcolor = navy, bordercolor = navy, align = "left",
        font = list(color = "#ffffff", family = plot_font, size = 14)
      ),
      legend = list(orientation = "h", y = 1.12)
    ) |>
    config(displayModeBar = FALSE)
}

empty_plot <- function(message, pal) {
  plotly_empty(type = "scatter", mode = "markers") |>
    layout(
      title = list(text = message, font = list(size = 14, color = pal$muted)),
      paper_bgcolor = pal$surface, plot_bgcolor = pal$surface
    ) |>
    config(displayModeBar = FALSE)
}

# A dark box with a colored edge; the edge is never the only signal.
stat_box <- function(title, value, note, edge) {
  value_box(
    title = title, value = value, p(class = "stat-note", note),
    theme = value_box_theme(bg = navy, fg = "#ffffff"),
    class = paste("stat-box", edge)
  )
}

styles <- "
  .one-line td, .one-line th { white-space: nowrap; padding: 0.35rem 0.5rem !important; }
  .one-line { overflow-x: auto; font-size: 0.9rem; }
  .navbar { border-bottom: 4px solid #ff5a1f !important; }
  .navbar-brand { font-family: 'Barlow Condensed', sans-serif; font-weight: 700;
    text-transform: uppercase; letter-spacing: 0.03em; font-size: 1.6rem; }
  .card-header { font-family: 'Barlow Condensed', sans-serif; font-weight: 600;
    font-size: 1.25rem !important; letter-spacing: 0.02em; }
  .stat-box { border: 0; border-left: 6px solid #8b93a3; min-height: 0 !important; }
  .stat-box .value-box-area { padding: 0.9rem 1.1rem !important; justify-content: flex-start !important; }
  .stat-box.edge-blue { border-left-color: #3f8cff; }
  .stat-box.edge-orange { border-left-color: #ff5a1f; }
  .stat-box .value-box-title { text-transform: uppercase; letter-spacing: 0.05em; font-size: 0.85rem; }
  .stat-box .value-box-value { font-family: 'Barlow Condensed', sans-serif; font-weight: 700; font-size: 2.5rem; line-height: 1.1; }
  /* Own grid: bslib columns stack on phones, and these fit two per row. */
  .stat-row { display: grid; gap: 0.75rem; margin-bottom: 1.25rem; grid-template-columns: repeat(4, minmax(0, 1fr)); }
  .stat-row.three { grid-template-columns: repeat(3, minmax(0, 1fr)); }
  .stat-row .bslib-value-box { margin: 0; }
  .stat-note { font-size: 0.85rem; margin: 0; opacity: 0.9; font-weight: 400; line-height: 1.3; }
  @media (max-width: 991px) { .stat-row { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
  @media (max-width: 575px) {
    .stat-row.three { grid-template-columns: repeat(2, minmax(0, 1fr)); }
    .stat-row.three > :last-child { grid-column: span 2; }
    .stat-box .value-box-area { padding: 0.7rem 0.75rem !important; }
    .stat-box .value-box-title { font-size: 0.75rem; }
    .stat-box .value-box-value { font-size: 1.9rem; }
    .stat-note { font-size: 0.78rem; }
  }
  .table { --bs-table-bg: transparent; }
  [data-bs-theme=dark] { --bs-body-bg: #0b1020; --bs-body-color: #eef1f8; --bs-card-bg: #151c2f;
    --bs-border-color: #2b3550; --bs-secondary-color: #a7b0c4; --bs-link-color: #6aa5ff; --bs-link-color-rgb: 106,165,255; }
  [data-bs-theme=dark] .card, [data-bs-theme=dark] .bslib-card { --bs-card-bg: #151c2f; --bs-card-cap-bg: #151c2f; }
  [data-bs-theme=dark] .text-muted { color: #a7b0c4 !important; }
"

# Plain-English notes for checks that flag rows we know about.
flag_notes <- c(
  "Games differ between season stats and game logs" =
    "One player's game count differs by one between two NBA files. Too small to matter.",
  "Source team label was not a team the player played for (corrected)" =
    "The source labelled these players with a later team. We use the team from game logs instead.",
  "Multi-team players over 82 games" =
    "Players traded midseason can play more than 82 games. Both cases are real.",
  "Exact-name matches where teams differ (trade or waiver?)" =
    "The paying team differs from the team played for. Trades and waivers can cause this; logged, not each checked by hand.",
  "Modelled salary is from a team the player did not play for" =
    "Often a former team's payout or a trade. Left out of training and listed separately, except two-way players.",
  "Stats rows without a salary (logged)" =
    "The salary source has no figure for these players. Left blank and not used in training."
)

# ---- UI ---------------------------------------------------------------------------

minutes_slider <- function(id) {
  sliderInput(id, "Minimum minutes", min = 0, max = 2500, value = 1000, step = 100)
}

ui <- page_navbar(
  title = "NBA value vs. salary",
  theme = bs_theme(
    version = 5, preset = "shiny", primary = "#0062ff",
    base_font = font_google("Barlow", wght = c(400, 500, 600)),
    heading_font = font_google("Barlow Condensed", wght = c(600, 700))
  ),
  navbar_options = navbar_options(bg = navy, theme = "dark", underline = TRUE),
  fillable = FALSE,
  header = tags$style(HTML(styles)),
  nav_panel(
    "Overview",
    div(
      class = "stat-row",
      stat_box(
        "Pay variation explained", sprintf("%.0f%%", 100 * chosen_model$test_r2),
        "R² on players held out for testing", "edge-blue"
      ),
      stat_box(
        "Typical miss", sprintf("≈ $%.0fM", chosen_model$typical_miss_usd / 1e6),
        sprintf("%.1f points of the %s cap", 100 * typical_miss, chosen_model$cap_season), "edge-orange"
      ),
      stat_box(
        "Rookie-scale surplus", sprintf("≈ $%.1fM", headline$rookie_gap_usd / 1e6),
        sprintf(
          "Average estimate above pay: %.1f points of the cap (95%% interval %.1f to %.1f)",
          100 * headline$rookie_gap, 100 * headline$rookie_low, 100 * headline$rookie_high
        ), "edge-blue"
      ),
      stat_box(
        "Player-seasons analyzed", format(nrow(players), big.mark = ","),
        sprintf("%s to %s", min(seasons), max(seasons)), "edge-orange"
      )
    ),
    layout_sidebar(
      sidebar = sidebar(
        selectInput("ov_season", "Season", seasons),
        selectInput("ov_list", "Contracts", c("All", lists)),
        minutes_slider("ov_minutes"),
        p(class = "text-muted small",
          "Dots below the dashed line are paid less than the model's estimate.",
          sprintf(
            "Grey dots are within the model's typical miss (%.1f points of the cap, ≈ $%.0fM), so too close to call.",
            100 * typical_miss, chosen_model$typical_miss_usd / 1e6
          ))
      ),
      card(
        full_screen = TRUE,
        card_header("Estimated value vs. actual salary"),
        plotlyOutput("overview_plot", height = "560px")
      )
    )
  ),
  nav_panel(
    "Leaderboards",
    layout_sidebar(
      sidebar = sidebar(
        selectInput("lb_list", "Contracts", lists),
        selectInput("lb_season", "Season", c("All seasons", seasons), selected = seasons[1]),
        selectInput("lb_team", "Team", c("All", teams)),
        selectInput("lb_position", "Position", positions),
        minutes_slider("lb_minutes"),
        uiOutput("lb_note")
      ),
      layout_columns(
        # Stacked, so every column has room.
        col_widths = 12,
        card(card_header("Most underpaid vs. estimate"), div(class = "one-line", tableOutput("lb_under"))),
        card(card_header("Most overpaid vs. estimate"), div(class = "one-line", tableOutput("lb_over")))
      )
    )
  ),
  nav_panel(
    "Player lookup",
    layout_sidebar(
      sidebar = sidebar(
        selectizeInput("pl_player", "Player", choices = NULL),
        p(class = "text-muted small", "Type a name to search.")
      ),
      uiOutput("pl_boxes"),
      card(
        full_screen = TRUE,
        card_header("Salary vs. estimated value"),
        plotlyOutput("player_plot", height = "340px")
      ),
      card(card_header("Key stats by season"), div(class = "one-line", tableOutput("player_table")))
    )
  ),
  nav_panel(
    "Teams",
    layout_sidebar(
      sidebar = sidebar(
        selectInput("tm_season", "Season", seasons),
        selectInput("tm_list", "Contracts", c("Market contracts", "All except paid by another team")),
        p(class = "text-muted small",
          "Adds up players by the team they played the most minutes for.",
          "This is not the team's official payroll: it leaves out players with no",
          "salary in our data, players who did not play, and salaries paid by another team.",
          "Including rookies lifts most teams, because rookie pay is set low by rules.")
      ),
      card(
        full_screen = TRUE,
        card_header("Estimated value minus salary, by team"),
        plotlyOutput("team_plot", height = "780px", fill = FALSE)
      ),
      card(card_header("Team totals"), tableOutput("team_table"))
    )
  ),
  nav_panel(
    "About",
    layout_columns(
      col_widths = c(7, 5),
      card(
        card_header("What this shows"),
        p(strong("Question: "), "which NBA players are paid less or more than players with",
          "similar production?"),
        p(strong("Method: "), "a random forest estimates each player's salary as a share of the",
          "salary cap, using this season's and last season's stats. It learns from contracts that are",
          "not rookie-scale, not two-way, and not paid by another team. Each player is scored by a",
          "model that never saw them."),
        p(strong("Accuracy: "), textOutput("accuracy", inline = TRUE)),
        p(strong("Sources: "), "statistics originate from NBA.com, downloaded through",
          "SportsDataverse. Salaries: MrBridge \"NBA Salary Cap & Contracts 2016-2026\", which",
          "credits HoopsHype. Salary caps: official NBA announcements."),
        h5("Limitations"),
        tags$ul(
          tags$li("Individual estimates are rough. Small gaps mean little."),
          tags$li("Defense is mostly invisible to the model, so defenders can look overpaid."),
          tags$li("Players on maximum contracts tend to look overpaid: the model averages similar players,",
            "so it rarely estimates near the maximum, and it cannot see star power or playoff impact.",
            "The CBA's maximum salary works the other way: it can hold a superstar's pay below their full worth."),
          tags$li("Contracts are signed years ahead, so a gap can reflect timing."),
          tags$li("Rookie and two-way pay is set largely by rules, so those players are listed separately."),
          tags$li("Contract types are partly inferred, and some salaries are cap hits."),
          tags$li("Some salaries are missing, mostly in 2024-25 and 2025-26.")
        ),
        p(
          "Built by Nick Momeyer. ",
          a("View the code on GitHub", href = "https://github.com/nickmomeyer/nba-salary-value", target = "_blank", rel = "noopener")
        )
      ),
      div(
        card(card_header("Players matched to a salary"), tableOutput("match_table")),
        card(card_header("Data quality checks"), tableOutput("quality_table"))
      )
    )
  ),
  nav_spacer(),
  nav_item(input_dark_mode(id = "color_mode", mode = "light"))
)

# ---- Server -----------------------------------------------------------------------

server <- function(input, output, session) {
  # Charts are drawn by plotly, so they need the colors of the current mode.
  pal <- reactive(if (identical(input$color_mode, "dark")) dark_colors else light_colors)

  updateSelectizeInput(
    session, "pl_player", choices = player_choices,
    selected = unname(player_choices["LeBron James"]), server = TRUE
  )

  # Overview
  overview_data <- reactive({
    data <- players |>
      filter(season == input$ov_season, min >= input$ov_minutes, !is.na(salary_usd))
    if (input$ov_list != "All") data <- filter(data, list == input$ov_list)
    data
  })

  output$overview_plot <- renderPlotly({
    data <- overview_data()
    if (nrow(data) == 0) return(empty_plot("No players match these filters", pal()))
    top <- max(data$salary_usd, data$predicted_salary_usd) / 1e6 * 1.05
    colors <- verdict_colors(pal())
    plot_ly(
      data,
      x = ~ predicted_salary_usd / 1e6, y = ~ salary_usd / 1e6,
      type = "scatter", mode = "markers",
      color = ~ factor(verdict, verdicts), colors = colors,
      symbol = ~ factor(verdict, verdicts), symbols = verdict_shapes,
      marker = list(size = 11, opacity = 0.95, line = list(color = pal()$surface, width = 1)),
      hoverinfo = "text",
      text = ~ paste0(
        "<b>", player_name, "</b>  ", main_team,
        "<br>Salary <b>", millions(salary_usd), "</b>  Estimate <b>", millions(predicted_salary_usd), "</b>",
        "<br>Gap <b>", gap_text(value_gap_usd), "</b>  ", list,
        "<br>", sprintf("%.1f pts, %.1f reb, %.1f ast", ppg, rpg, apg)
      )
    ) |>
      layout(shapes = list(list(
        type = "line", x0 = 0, y0 = 0, x1 = top, y1 = top,
        line = list(color = pal()$muted, dash = "dash", width = 1.5)
      ))) |>
      style_plot("Estimated value ($ millions)", "Actual salary ($ millions)", pal())
  })

  # Leaderboards
  leaderboard_data <- reactive({
    data <- players |>
      filter(list == input$lb_list, min >= input$lb_minutes)
    if (input$lb_season != "All seasons") data <- filter(data, season == input$lb_season)
    if (input$lb_team != "All") data <- filter(data, main_team == input$lb_team)
    if (input$lb_position != "All") data <- filter(data, position_group == input$lb_position)
    data
  })

  # Rank by share of cap, so seasons with different caps are comparable.
  leaderboard_table <- function(data) {
    hide <- if (input$lb_season == "All seasons") character() else "Season"
    data |>
      transmute(
        Player = player_name, Season = season, Team = main_team,
        Salary = millions(salary_usd), Estimate = millions(predicted_salary_usd),
        Gap = gap_text(value_gap_usd), `Gap (% of cap)` = gap_percent(value_gap_pct_cap)
      ) |>
      # With one season chosen, the column would repeat the same value.
      select(!any_of(hide))
  }
  underpaid <- reactive({
    leaderboard_data() |> filter(value_gap_pct_cap > 0) |>
      arrange(desc(value_gap_pct_cap)) |> slice_head(n = 15)
  })
  overpaid <- reactive({
    leaderboard_data() |> filter(value_gap_pct_cap < 0) |>
      arrange(value_gap_pct_cap) |> slice_head(n = 15)
  })
  output$lb_under <- renderTable(leaderboard_table(underpaid()), striped = TRUE, width = "100%")
  output$lb_over <- renderTable(leaderboard_table(overpaid()), striped = TRUE, width = "100%")

  output$lb_note <- renderUI({
    note <- switch(input$lb_list,
      "Market contracts" = "Contracts the model learned from.",
      "Rookie scale" = "Rookie pay is set largely by rules. The gap compares it with similar production on other contracts. Groups are approximate.",
      "Two-way" = "Two-way pay is set by rules. The gap compares it with similar production on other contracts.",
      "Paid by another team" = "The largest salary came from a team the player did not play for, so the gap may not describe their current deal. Some are ordinary trades."
    )
    p(class = "text-muted small", note)
  })

  # Player lookup
  player_data <- reactive({
    req(input$pl_player)
    players |> filter(player_id == input$pl_player) |> arrange(season_end)
  })

  # Latest season only. A missing salary shows a dash rather than an older figure.
  output$pl_boxes <- renderUI({
    latest <- slice_max(player_data(), season_end, n = 1)
    edge <- case_when(
      is.na(latest$verdict) ~ "edge-none",
      latest$verdict == "Paid less than estimate" ~ "edge-blue",
      latest$verdict == "Paid more than estimate" ~ "edge-orange",
      .default = "edge-none"
    )
    div(
      class = "stat-row three",
      stat_box(paste("Salary,", latest$season), millions(latest$salary_usd), latest$team_name, "edge-orange"),
      stat_box(paste("Estimate,", latest$season), millions(latest$predicted_salary_usd), "From a model that never saw this player", "edge-blue"),
      stat_box(
        paste("Gap,", latest$season), gap_text(latest$value_gap_usd),
        if (is.na(latest$verdict)) "No salary in our data" else latest$verdict, edge
      )
    )
  })

  output$player_plot <- renderPlotly({
    data <- player_data()
    plot <- plot_ly(data, x = ~season) |>
      add_trace(
        y = ~ predicted_salary_usd / 1e6, type = "scatter", mode = "lines+markers",
        name = "Estimated value", line = list(color = pal()$less, width = 3.5),
        marker = list(color = pal()$less, size = 11),
        hovertemplate = "Estimate: $%{y:.1f}M<extra></extra>"
      )
    # A player with no salary in any season gets only the estimate line.
    if (any(!is.na(data$salary_usd))) {
      plot <- plot |> add_trace(
        y = ~ salary_usd / 1e6, type = "scatter", mode = "lines+markers",
        name = "Actual salary", line = list(color = pal()$more, width = 3.5, dash = "dash"),
        marker = list(color = pal()$more, size = 11, symbol = "square"),
        hovertemplate = "Salary: $%{y:.1f}M<extra></extra>"
      )
    }
    plot |>
      layout(hovermode = "x unified") |>
      style_plot("", "$ millions", pal()) |>
      layout(
        # Start at zero, with headroom so the top marker is not cut off.
        yaxis = list(range = c(
          0, 1.1 * max(c(data$predicted_salary_usd, data$salary_usd), na.rm = TRUE) / 1e6
        ))
      )
  })

  output$player_table <- renderTable(
    player_data() |>
      transmute(
        Season = season, Team = main_team, Age = as.integer(age), Games = as.integer(gp),
        Min = sprintf("%.1f", mpg), Pts = sprintf("%.1f", ppg), Reb = sprintf("%.1f", rpg),
        Ast = sprintf("%.1f", apg), `True shooting` = percent1(ts_pct),
        Usage = percent1(usg_pct), Salary = millions(salary_usd),
        Estimate = millions(predicted_salary_usd), Gap = gap_text(value_gap_usd),
        List = list
      ),
    striped = TRUE, width = "100%"
  )

  # Teams
  team_data <- reactive({
    data <- players |>
      filter(season == input$tm_season, !is.na(salary_usd), list != "Paid by another team")
    if (input$tm_list == "Market contracts") data <- filter(data, list == "Market contracts")
    data |>
      summarise(
        players = n(), salary = sum(salary_usd), estimate = sum(predicted_salary_usd),
        .by = c(main_team, team_name)
      ) |>
      mutate(gap = estimate - salary) |>
      arrange(desc(gap))
  })

  output$team_plot <- renderPlotly({
    data <- team_data() |> mutate(
      main_team = fct_reorder(main_team, gap),
      direction = if_else(gap >= 0, "Estimate above salary", "Salary above estimate")
    )
    plot_ly(
      data, x = ~ gap / 1e6, y = ~main_team, type = "bar", orientation = "h",
      color = ~direction,
      colors = c("Estimate above salary" = pal()$less, "Salary above estimate" = pal()$more),
      hoverinfo = "text", textposition = "none",
      text = ~ paste0(
        "<b>", team_name, "</b><br>Salary <b>", millions(salary), "</b>  Estimate <b>", millions(estimate), "</b>",
        "<br>Gap <b>", gap_text(gap), "</b><br>Players counted: ", players
      )
    ) |>
      style_plot("Estimated value minus salary (millions of dollars)", "", pal()) |>
      layout(
        bargap = 0.35,
        xaxis = list(tickformat = "$,.0f", ticksuffix = "M", automargin = TRUE),
        # Show every team label instead of letting plotly skip some.
        yaxis = list(tickmode = "linear", dtick = 1, automargin = TRUE)
      )
  })

  output$team_table <- renderTable(
    team_data() |>
      transmute(
        Team = team_name, Players = as.integer(players), Salary = millions(salary),
        Estimate = millions(estimate), Gap = gap_text(gap)
      ),
    striped = TRUE, width = "100%"
  )

  # About
  output$accuracy <- renderText(sprintf(
    "on players held out for testing, the typical miss is %.1f points of the cap (≈ $%.0fM at the %s cap; R² %.2f). On the charts, gaps smaller than that are called close to the estimate.",
    100 * typical_miss, chosen_model$typical_miss_usd / 1e6, chosen_model$cap_season, chosen_model$test_r2
  ))
  output$match_table <- renderTable(
    match_report |>
      transmute(
        Season = season, Players = as.integer(players), Matched = as.integer(matched),
        Rate = paste0(match_rate, "%")
      ),
    width = "100%"
  )
  # A flagged check without a note is new, so it is not called expected.
  output$quality_table <- renderTable(
    quality |>
      mutate(
        note = coalesce(unname(flag_notes[rule]), ""),
        order = match(result, c("FAIL", "review", "pass"))
      ) |>
      arrange(order) |>
      transmute(
        Check = rule,
        Result = case_when(
          result == "FAIL" ~ "Failed",
          result == "pass" ~ "Passed",
          note != "" ~ "Flagged (expected)",
          .default = "Flagged (needs review)"
        ),
        Rows = as.integer(failures),
        `What it means` = if_else(result == "review", note, "")
      ),
    width = "100%"
  )
}

shinyApp(ui, server)
