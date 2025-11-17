# IQR-based performance comparison for multiple datasets
# Processes: temp 00, temp 03, 2nd set, 3rd set with their respective ground truths
# Generates individual plots per dataset + summary comparisons

library(tidyverse)
library(grid)
library(latex2exp)
library(ggtext)

# Define all datasets to process
datasets <- list(
  list(
    name = "1st_set_temp00",
    csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 00/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 00",
    truth_csv = "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
    display_name = "1ST SET - TEMP 00"
  ),
  list(
    name = "1st_set_temp03",
    csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 03/nutrition_results_ellmer_1pic_temp03.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 03",
    truth_csv = "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
    display_name = "1ST SET - TEMP 03"
  ),
  list(
    name = "2nd_set",
    csv = "results/different_pics_number/50 pics - 1 pic - 2nd set/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 2nd set",
    truth_csv = "nutrition5k_rgb/set 2 (seed 321) - temp 01/truth_nutritional_content.csv",
    display_name = "2ND SET"
  ),
  list(
    name = "3rd_set",
    csv = "results/different_pics_number/50 pics - 1 pic - 3rd set/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 3rd set",
    truth_csv = "nutrition5k_rgb/set 3 (seed 995) - temp 01/truth_nutritional_content.csv",
    display_name = "3RD SET"
  )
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
all_datasets_iqr <- list()
all_errors_list <- list()

# ============================================
# PROCESS EACH DATASET INDIVIDUALLY
# ============================================

for (dataset in datasets) {
  dataset_name <- dataset$name
  csv_file <- dataset$csv
  output_dir <- dataset$output_dir
  truth_csv <- dataset$truth_csv
  display_name <- dataset$display_name

  cat("\n", strrep("=", 70), "\n")
  cat("Processing:", display_name, "\n")
  cat(strrep("=", 70), "\n")

  if (!file.exists(csv_file)) {
    cat("WARNING: File not found:", csv_file, "\n")
    next
  }

  if (!file.exists(truth_csv)) {
    cat("WARNING: Truth file not found:", truth_csv, "\n")
    next
  }

  # Read truth data
  truth <- read_csv(truth_csv, show_col_types = FALSE)

  # Clean truth data
  truth_clean <- truth |>
    mutate(dish_id = str_extract(picture, "dish_\\d+")) |>
    select(-model, -description, -picture)

  # Read predictions
  preds <- read_csv(csv_file, show_col_types = FALSE)

  # Clean prediction picture names (extract base dish ID)
  preds_clean <- preds |>
    mutate(dish_id = str_extract(picture, "dish_\\d+"))

  # Merge with truth
  merged <- preds_clean |>
    inner_join(truth_clean, by = "dish_id", suffix = c("_pred", "_true"))

  # Calculate normalized errors
  plot_df <- merged |>
    pivot_longer(
      cols = all_of(paste0(rep(nutrients, each = 2), c("_pred", "_true"))),
      names_to = c("nutrient", "type"),
      names_sep = "_",
      values_to = "value"
    ) |>
    pivot_wider(names_from = "type", values_from = "value") |>
    mutate(norm_error = (pred - true) / true) |>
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
  all_datasets_iqr[[dataset_name]] <- iqr_df |>
    mutate(dataset = display_name)

  # Store error data for faceted plots
  errors_df <- merged |>
    pivot_longer(
      cols = all_of(paste0(rep(nutrients, each = 2), c("_pred", "_true"))),
      names_to = c("nutrient", "type"),
      names_sep = "_",
      values_to = "value"
    ) |>
    pivot_wider(names_from = "type", values_from = "value") |>
    mutate(norm_error = (pred - true) / true,
           dataset = display_name)

  all_errors_list[[dataset_name]] <- errors_df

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
      title = TeX(paste0("Distribution of normalized errors $[(\\hat{x} - x) / x]$ per model - ", display_name)),
      subtitle = "References: **0 = perfect**, -1 = minimum under estimates (all zeros), 1 = +100% over estimates (double values), etc.",
      x = "Normalized error", y = NULL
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

  p <- p + coord_cartesian(xlim = c(-1.9, 7))

  # Save individual plot
  output_file <- file.path(output_dir, "error_boxplots_highlight_with_iqr_1pic.png")
  ggsave(output_file, p, width = 16, height = 9, dpi = 300, bg = "white")
  cat("Saved:", output_file, "\n")

  # Save IQR data for this dataset
  iqr_output_file <- file.path(output_dir, "iqr_summary_all_setups.csv")
  write_csv(iqr_df |> mutate(dataset = display_name), iqr_output_file)
  cat("Saved:", iqr_output_file, "\n")

  # Save best model info
  best_model_file <- file.path(output_dir, "best_models_per_setup_iqr.csv")
  write_csv(iqr_df |> slice(1) |> mutate(dataset = display_name), best_model_file)
  cat("Saved:", best_model_file, "\n")

  # Print summary
  cat("Best model:", best_model, "| IQR =", round(iqr_df$iqr[1], 3), "\n")
  cat("Worst model:", worst_model, "| IQR =", round(iqr_df$iqr[nrow(iqr_df)], 3), "\n\n")
}

# ============================================
# CREATE SUMMARY PLOTS COMPARING ALL DATASETS
# ============================================

cat("\n", strrep("=", 70), "\n")
cat("Creating summary comparison plots...\n")
cat(strrep("=", 70), "\n")

# Combine all IQR data
summary_iqr <- bind_rows(all_datasets_iqr)

# Calculate overall best IQR per dataset
best_per_dataset <- summary_iqr |>
  group_by(dataset) |>
  slice_min(iqr, n = 1) |>
  ungroup()

cat("\nBest model per dataset:\n")
print(best_per_dataset |> select(dataset, model, iqr))

# Create comparison bar plot
p_summary <- summary_iqr |>
  ggplot(aes(x = iqr, y = reorder(paste0(model, " (", dataset, ")"), iqr), fill = dataset)) +
  geom_bar(stat = "identity") +
  labs(
    title = "Model Performance Comparison Across All Datasets (IQR-based)",
    subtitle = "Lower IQR = more consistent predictions (less variability in normalized errors)",
    x = "Interquartile Range (IQR) of Normalized Errors",
    y = "Model (Dataset)",
    fill = "Dataset"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    legend.position = "bottom",
    panel.grid.major.y = element_blank()
  )

ggsave("results/different_pics_number/iqr_comparison_all_setups.png",
       p_summary, width = 14, height = 16, dpi = 300, bg = "white")
cat("Saved: results/different_pics_number/iqr_comparison_all_setups.png\n")

# Combine all error data
all_errors <- bind_rows(all_errors_list)

# Get top 5 models per dataset by IQR
top_models_per_dataset <- summary_iqr |>
  group_by(dataset) |>
  slice_min(iqr, n = 5) |>
  pull(model) |>
  unique()

# Filter for top models
all_errors_filtered <- all_errors |>
  filter(model %in% top_models_per_dataset)

# Create faceted plot
p_faceted <- all_errors_filtered |>
  ggplot(aes(x = norm_error, y = reorder(model, norm_error, FUN = function(x) IQR(x, na.rm = TRUE)), fill = dataset)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "black") +
  geom_boxplot(width = 0.6, na.rm = TRUE) +
  facet_wrap(~ dataset, ncol = 2, scales = "free_y") +
  labs(
    title = "Normalized Error Distribution: Top 5 Models per Dataset",
    subtitle = "Comparing error consistency across different datasets and temperatures",
    x = "Normalized error [(pred - true) / true]",
    y = "Model",
    fill = "Dataset"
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

# Create IQR distribution by dataset (box of boxes)
p_dataset_iqr <- summary_iqr |>
  ggplot(aes(x = dataset, y = iqr, fill = dataset)) +
  geom_boxplot(width = 0.5, na.rm = TRUE) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 2) +
  labs(
    title = "IQR Distribution by Dataset",
    subtitle = "Each point represents a model's IQR for that dataset",
    x = "Dataset",
    y = "IQR of Normalized Errors"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    legend.position = "none",
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

ggsave("results/different_pics_number/iqr_distribution_by_setup.png",
       p_dataset_iqr, width = 12, height = 8, dpi = 300, bg = "white")
cat("Saved: results/different_pics_number/iqr_distribution_by_setup.png\n")

# Save summary tables to main results folder
write_csv(summary_iqr, "results/different_pics_number/iqr_summary_all_datasets_combined.csv")
cat("Saved: results/different_pics_number/iqr_summary_all_datasets_combined.csv\n")

write_csv(best_per_dataset, "results/different_pics_number/best_models_per_dataset_iqr.csv")
cat("Saved: results/different_pics_number/best_models_per_dataset_iqr.csv\n")

cat("\n", strrep("=", 70), "\n")
cat("ALL PROCESSING COMPLETE\n")
cat(strrep("=", 70), "\n")
cat("Generated files:\n")
cat("- 4 individual boxplots (one per dataset) in their respective folders\n")
cat("- 8 individual CSV files (IQR summary + best model per dataset)\n")
cat("- 3 summary comparison plots in results/different_pics_number/\n")
cat("- 2 combined CSV summary tables in results/different_pics_number/\n")
