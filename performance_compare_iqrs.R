# IQR-based performance comparison for all Ellmer setups
# Generates individual plots per setup + one summary plot comparing all setups
# Install if needed: install.packages(c("tidyverse", "grid", "latex2exp", "ggtext"))
#
# NOTE: IQR calculation uses MAD-normalization (errors scaled by Median Absolute Deviation)
# instead of simple /true normalization for robustness to small true values

library(tidyverse)
library(grid)
library(latex2exp)
library(ggtext)

# Read truth data once
truth <- read_csv("nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv")

# Clean truth data
truth_clean <- truth |>
  mutate(dish_id = str_extract(picture, "dish_\\d+")) |>
  select(-model, -description, -picture)

# Define all setups to process
setups <- list(
  list(name = "1pic",
       csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 01/nutrition_results_ellmer_1pic.csv",
       output_suffix = "1pic")
  # list(name = "stereo_2pics",
  #      csv = "results/different_pics_number/nutrition_results_ellmer_stereo_2pics.csv",
  #      output_suffix = "stereo_2pics"),
  # list(name = "3pics",
  #      csv = "results/different_pics_number/nutrition_results_ellmer_3pics.csv",
  #      output_suffix = "3pics"),
  # list(name = "5pics",
  #      csv = "results/different_pics_number/nutrition_results_ellmer_5pics.csv",
  #      output_suffix = "5pics")
)

nutrients <- c("kcal", "carbs", "proteins", "fat")

# Color palette
palette_vals <- c(
  best = "#0070C0",
  worst = "#D11919",
  highlight = "#107C10",
  other = "#CCCCCC"
)

# Storage for summary data
all_setups_iqr <- list()

# ============================================
# PROCESS EACH SETUP INDIVIDUALLY
# ============================================

for (setup in setups) {
  setup_name <- setup$name
  csv_file <- setup$csv
  output_suffix <- setup$output_suffix

  cat("\n", strrep("=", 60), "\n")
  cat("Processing:", setup_name, "\n")
  cat(strrep("=", 60), "\n")

  if (!file.exists(csv_file)) {
    cat("WARNING: File not found:", csv_file, "\n")
    next
  }

  # Read predictions
  preds <- read_csv(csv_file, show_col_types = FALSE)

  # Clean prediction picture names (extract base dish ID)
  preds_clean <- preds |>
    mutate(dish_id = str_extract(picture, "dish_\\d+"))

  # Merge with truth
  merged <- preds_clean |>
    inner_join(truth_clean, by = "dish_id", suffix = c("_pred", "_true"))

  # Calculate normalized errors
  # Using MAD-based normalization for robustness to small true values
  plot_df <- merged |>
    pivot_longer(
      cols = all_of(paste0(rep(nutrients, each = 2), c("_pred", "_true"))),
      names_to = c("nutrient", "type"),
      names_sep = "_",
      values_to = "value"
    ) |>
    pivot_wider(names_from = "type", values_from = "value") |>
    group_by(nutrient) |>
    mutate(
      # Scale by MAD (Median Absolute Deviation) for each nutrient
      scale_factor = mad(true, na.rm = TRUE, constant = 1),
      norm_error = (pred - true) / scale_factor
    ) |>
    ungroup() |>
    group_by(model) |>
    summarise(errors = list(norm_error)) |>
    unnest(cols = errors)

  # Calculate IQR per model
  iqr_df <- plot_df |>
    group_by(model) |>
    summarise(iqr = IQR(errors, na.rm = TRUE)) |>
    arrange(iqr)

  best_model <- iqr_df$model[1]
  worst_model <- iqr_df$model[nrow(iqr_df)]
  highlight_mod <- "" # can be customized

  iqr_df <- iqr_df |>
    mutate(ratio = iqr / iqr_df$iqr[iqr_df$model == best_model])

  # Store for summary
  all_setups_iqr[[setup_name]] <- iqr_df |>
    mutate(setup = setup_name)

  # Prepare plot data
  plot_df <- plot_df |>
    mutate(
      model = factor(plot_df$model, levels = iqr_df$model),
      color_cat = case_when(
        plot_df$model == best_model ~ "best",
        plot_df$model == worst_model ~ "worst",
        plot_df$model == highlight_mod ~ "highlight",
        TRUE ~ "other"
      )
    )

  # Create boxplot
  p <- plot_df |>
    ggplot(aes(x = errors, y = model, fill = color_cat)) +
    geom_vline(xintercept = 0, linetype = "dashed", colour = "black") +
    geom_vline(
      xintercept = c(-1, 1, 3, 5, 7),
      linetype = "dotted",
      colour = "grey50"
    ) +
    geom_boxplot(width = 0.5, outlier.colour = "#CCCCCC", na.rm = TRUE) +
    scale_fill_manual(values = palette_vals) +
    labs(
      title = TeX(paste0("Distribution of MAD-normalized errors per model - ", toupper(setup_name))),
      subtitle = "Errors scaled by MAD for robustness. References: **0 = perfect prediction**, positive = overestimation, negative = underestimation.",
      x = "MAD-normalized error", y = NULL
    ) +
    theme_minimal(base_size = 14) +
    scale_x_continuous(
      breaks = c(-1, 0, 1, 3, 5, 7),
      position = "top"
    ) +
    theme(
      plot.subtitle = element_markdown(),
      legend.position = "none",
      panel.grid.major.y = element_blank(),
      axis.text.y = element_text(
        face = ifelse(
          levels(plot_df$model) %in% c(best_model, worst_model, highlight_mod),
          "bold", "plain"
        ),
        colour = case_when(
          levels(plot_df$model) == best_model ~ palette_vals["best"],
          levels(plot_df$model) == worst_model ~ palette_vals["worst"],
          levels(plot_df$model) == highlight_mod ~ palette_vals["highlight"],
          TRUE ~ "#666666"
        )
      ),
      axis.title.x = element_blank()
    )

  # Add IQR annotations
  for (i in seq_len(nrow(iqr_df))) {
    m_name <- iqr_df$model[i]
    iqr_val <- round(iqr_df$iqr[i], 3)
    ratio_val <- round(iqr_df$ratio[i], 2)
    label <- if (m_name == best_model) {
      paste0("IQR=", iqr_val)
    } else if (m_name == highlight_mod) {
      paste0("IQR=", iqr_val, " (×", ratio_val, ")")
    } else if (m_name == worst_model) {
      paste0("IQR=", iqr_val, " (×", ratio_val, ")")
    } else {
      paste0("×", ratio_val)
    }
    col_lab <- if (m_name == best_model) {
      palette_vals["best"]
    } else if (m_name == worst_model) {
      palette_vals["worst"]
    } else if (m_name == highlight_mod) {
      palette_vals["highlight"]
    } else {
      "#666666"
    }

    p <- p + annotate(
      "text",
      x = -1.05, y = m_name, label = label,
      hjust = 1,
      colour = col_lab,
      fontface = ifelse(
        m_name %in% c(best_model, worst_model, highlight_mod),
        "bold",
        "plain"
      )
    )
  }

  # NOTE: With MAD normalization, error scale may differ from previous /true normalization
  # Adjust xlim if needed after inspecting results
  p <- p + coord_cartesian(xlim = c(-1.9, 7))

  # Save individual plot
  output_file <- paste0("results/different_pics_number/error_boxplots_highlight_with_iqr_", output_suffix, ".png")
  ggsave(output_file, p, width = 16, height = 9, dpi = 300, bg = "white")
  cat("Saved:", output_file, "\n")

  # Print summary
  cat("Best model:", best_model, "| IQR =", round(iqr_df$iqr[1], 3), "\n")
  cat("Worst model:", worst_model, "| IQR =", round(iqr_df$iqr[nrow(iqr_df)], 3), "\n\n")
}

# ============================================
# CREATE SUMMARY PLOT COMPARING ALL SETUPS
# ============================================

# Check if we have multiple setups to compare
if (length(all_setups_iqr) >= 2) {

cat("\n", strrep("=", 60), "\n")
cat("Creating summary comparison plot...\n")
cat(strrep("=", 60), "\n")

# Combine all IQR data
summary_iqr <- bind_rows(all_setups_iqr)

# Calculate overall best IQR per setup
best_per_setup <- summary_iqr |>
  group_by(setup) |>
  slice_min(iqr, n = 1) |>
  ungroup()

cat("\nBest model per setup:\n")
print(best_per_setup |> select(setup, model, iqr))

# Create comparison bar plot
p_summary <- summary_iqr |>
  ggplot(aes(x = iqr, y = reorder(paste0(model, " (", setup, ")"), iqr), fill = setup)) +
  geom_bar(stat = "identity") +
  labs(
    title = "Model Performance Comparison Across All Setups (IQR-based)",
    subtitle = "Lower IQR = more consistent predictions (less variability in normalized errors)",
    x = "Interquartile Range (IQR) of Normalized Errors",
    y = "Model (Setup)",
    fill = "Setup"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    legend.position = "bottom",
    panel.grid.major.y = element_blank()
  )

ggsave("results/different_pics_number/iqr_comparison_all_setups.png",
       p_summary, width = 14, height = 12, dpi = 300, bg = "white")
cat("Saved: results/different_pics_number/iqr_comparison_all_setups.png\n")

# Create faceted boxplot summary (if we have raw error data)
# This requires re-processing all setups with error data preserved

cat("\nCreating faceted boxplot summary...\n")

all_errors_list <- list()

for (setup in setups) {
  setup_name <- setup$name
  csv_file <- setup$csv

  if (!file.exists(csv_file)) next

  preds <- read_csv(csv_file, show_col_types = FALSE)
  preds_clean <- preds |>
    mutate(dish_id = str_extract(picture, "dish_\\d+"))

  merged <- preds_clean |>
    inner_join(truth_clean, by = "dish_id", suffix = c("_pred", "_true"))

  errors_df <- merged |>
    pivot_longer(
      cols = all_of(paste0(rep(nutrients, each = 2), c("_pred", "_true"))),
      names_to = c("nutrient", "type"),
      names_sep = "_",
      values_to = "value"
    ) |>
    pivot_wider(names_from = "type", values_from = "value") |>
    group_by(nutrient) |>
    mutate(
      scale_factor = mad(true, na.rm = TRUE, constant = 1),
      norm_error = (pred - true) / scale_factor,
      setup = setup_name
    ) |>
    ungroup()

  all_errors_list[[setup_name]] <- errors_df
}

all_errors <- bind_rows(all_errors_list)

# Get top 5 models per setup by IQR
top_models_per_setup <- summary_iqr |>
  group_by(setup) |>
  slice_min(iqr, n = 5) |>
  pull(model) |>
  unique()

# Filter for top models
all_errors_filtered <- all_errors |>
  filter(model %in% top_models_per_setup)

# Create faceted plot
p_faceted <- all_errors_filtered |>
  ggplot(aes(x = norm_error, y = reorder(model, norm_error, FUN = function(x) IQR(x, na.rm = TRUE)), fill = setup)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "black") +
  geom_boxplot(width = 0.6, na.rm = TRUE) +
  facet_wrap(~ setup, ncol = 2, scales = "free_y") +
  labs(
    title = "MAD-Normalized Error Distribution: Top 5 Models per Setup",
    subtitle = "Comparing error consistency across different image configurations (errors scaled by MAD)",
    x = "MAD-normalized error [(pred - true) / MAD(true)]",
    y = "Model",
    fill = "Setup"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    legend.position = "none",
    panel.grid.major.y = element_blank(),
    strip.text = element_text(face = "bold", size = 12)
  ) +
  scale_x_continuous(limits = c(-2, 7), breaks = c(-1, 0, 1, 3, 5, 7))

ggsave("results/different_pics_number/error_boxplots_faceted_all_setups.png",
       p_faceted, width = 16, height = 12, dpi = 300, bg = "white")
cat("Saved: results/different_pics_number/error_boxplots_faceted_all_setups.png\n")

# Create IQR comparison by setup (box of boxes)
p_setup_iqr <- summary_iqr |>
  ggplot(aes(x = setup, y = iqr, fill = setup)) +
  geom_boxplot(width = 0.5, na.rm = TRUE) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 2) +
  labs(
    title = "IQR Distribution by Setup",
    subtitle = "Each point represents a model's IQR for that setup (MAD-normalized errors)",
    x = "Setup",
    y = "IQR of MAD-Normalized Errors"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    legend.position = "none",
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

ggsave("results/different_pics_number/iqr_distribution_by_setup.png",
       p_setup_iqr, width = 10, height = 8, dpi = 300, bg = "white")
cat("Saved: results/different_pics_number/iqr_distribution_by_setup.png\n")

# Save summary table
write_csv(summary_iqr, "results/different_pics_number/iqr_summary_all_setups.csv")
cat("Saved: results/different_pics_number/iqr_summary_all_setups.csv\n")

write_csv(best_per_setup, "results/different_pics_number/best_models_per_setup_iqr.csv")
cat("Saved: results/different_pics_number/best_models_per_setup_iqr.csv\n")

cat("\n", strrep("=", 60), "\n")
cat("ALL PROCESSING COMPLETE\n")
cat(strrep("=", 60), "\n")
cat("Generated files:\n")
cat("- 4 individual boxplots (one per setup)\n")
cat("- 3 summary comparison plots\n")
cat("- 2 CSV summary tables\n")

} else {
  # Save summary table for single setup
  summary_iqr <- bind_rows(all_setups_iqr)
  write_csv(summary_iqr, "results/different_pics_number/iqr_summary_all_setups.csv")
  cat("Saved: results/different_pics_number/iqr_summary_all_setups.csv\n")
  
  best_per_setup <- summary_iqr |>
    group_by(setup) |>
    slice_min(iqr, n = 1) |>
    ungroup()
  write_csv(best_per_setup, "results/different_pics_number/best_models_per_setup_iqr.csv")
  cat("Saved: results/different_pics_number/best_models_per_setup_iqr.csv\n")
  
  cat("\n", strrep("=", 60), "\n")
  cat("PROCESSING COMPLETE\n")
  cat(strrep("=", 60), "\n")
  cat("Generated files:\n")
  cat("- 1 individual boxplot for single setup\n")
  cat("- 2 CSV summary tables\n")
  cat("\nNote: Comparison plots require 2+ setups.\n")
  cat("Uncomment more setups in the list to generate comparison plots.\n")
}
