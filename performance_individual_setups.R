# Performance analysis for each Ellmer setup individually
# Runs performance_stereo.R logic for each CSV file separately
# Install if needed: install.packages(c("ggplot2", "dplyr", "tidyr"))

library(ggplot2)
library(dplyr)
library(tidyr)

# Function to calculate RMSLE (Root Mean Squared Log Error)
# Using log1p and pmax for numerical stability and negative value handling
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

# Function to calculate sMAPE (symmetric Mean Absolute Percentage Error)
# Using if_else for robust zero handling with standard sMAPE formula
calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

# Read true values from nutrition5k dataset (shared across all setups)
true_values <- read.csv("nutrition5k_rgb/truth_nutritional_content.csv", stringsAsFactors = FALSE)

# Prepare truth data once - Fix naming mismatch
truth_nutrients <- true_values %>%
  select(picture, kcal, carbs, proteins, fat) %>%
  mutate(picture = gsub("_rgb$", "", picture)) %>%  # Remove _rgb suffix
  distinct()

# Define all CSV files to process
csv_configs <- list(
  list(
    name = "1pic",
    input_csv = "results/different_pics_number/nutrition_results_ellmer_1pic.csv",
    output_prefix = "ellmer_1pic"
  ),
  list(
    name = "stereo_2pics",
    input_csv = "results/different_pics_number/nutrition_results_ellmer_stereo_2pics.csv",
    output_prefix = "ellmer_stereo_2pics"
  ),
  list(
    name = "3pics",
    input_csv = "results/different_pics_number/nutrition_results_ellmer_3pics.csv",
    output_prefix = "ellmer_3pics"
  ),
  list(
    name = "5pics",
    input_csv = "results/different_pics_number/nutrition_results_ellmer_5pics.csv",
    output_prefix = "ellmer_5pics"
  )
)

# Process each setup individually
for (config in csv_configs) {
  setup_name <- config$name
  input_csv <- config$input_csv
  output_prefix <- config$output_prefix

  cat("\n", strrep("=", 60), "\n")
  cat("Processing:", setup_name, "\n")
  cat(strrep("=", 60), "\n")

  # Check if file exists
  if (!file.exists(input_csv)) {
    cat("WARNING: File not found:", input_csv, "\n")
    next
  }

  # Load predictions for this setup
  predictions <- read.csv(input_csv, stringsAsFactors = FALSE)

  # Rename columns in predictions to avoid confusion
  names(predictions)[names(predictions) %in% c("kcal", "carbs", "proteins", "fat", "fibres")] <-
    paste0(names(predictions)[names(predictions) %in% c("kcal", "carbs", "proteins", "fat", "fibres")], "_pred")

  # Debug: Check what's in picture columns before join
  cat("Sample predictions$picture values:\n")
  print(head(predictions$picture, 5))

  # Clean picture names - remove camera suffixes (e.g., _camera_A) for stereo setup
  predictions <- predictions %>%
    mutate(picture = gsub("_camera_[A-Z]$", "", picture))

  # Merge predictions with true values
  comparison <- predictions %>%
    left_join(truth_nutrients, by = "picture")

  # Debug: Check join results
  cat("Join results - rows with valid kcal values:", sum(!is.na(comparison$kcal)), "out of", nrow(comparison), "\n")

  # Calculate errors for each nutrient (MAE, RMSLE, sMAPE) - excluding fibres (NA in dataset)
  comparison <- comparison %>%
    mutate(
      # MAE (Mean Absolute Error) - for interpretable units
      kcal_error = abs(kcal_pred - kcal),
      carbs_error = abs(carbs_pred - carbs),
      proteins_error = abs(proteins_pred - proteins),
      fat_error = abs(fat_pred - fat)
    )

  # Calculate metrics per model with macro-average aggregation
  metrics_by_model <- comparison %>%
    group_by(model) %>%
    summarise(
      # MAE (Mean Absolute Error) - interpretable in real units
      MAE_kcal = mean(kcal_error, na.rm = TRUE),
      MAE_carbs = mean(carbs_error, na.rm = TRUE),
      MAE_proteins = mean(proteins_error, na.rm = TRUE),
      MAE_fat = mean(fat_error, na.rm = TRUE),

      # RMSLE - exact formula
      RMSLE_kcal = calculate_rmsle(kcal_pred, kcal),
      RMSLE_carbs = calculate_rmsle(carbs_pred, carbs),
      RMSLE_proteins = calculate_rmsle(proteins_pred, proteins),
      RMSLE_fat = calculate_rmsle(fat_pred, fat),

      # sMAPE - exact formula with if_else
      sMAPE_kcal = calculate_smape(kcal_pred, kcal),
      sMAPE_carbs = calculate_smape(carbs_pred, carbs),
      sMAPE_proteins = calculate_smape(proteins_pred, proteins),
      sMAPE_fat = calculate_smape(fat_pred, fat),
      .groups = 'drop'
    ) %>%
    mutate(
      # Macro-average aggregation: simple arithmetic mean across 4 nutrients (excluding fibres - NA in dataset)
      Overall_MAE = (MAE_kcal + MAE_carbs + MAE_proteins + MAE_fat) / 4,
      Overall_RMSLE = (RMSLE_kcal + RMSLE_carbs + RMSLE_proteins + RMSLE_fat) / 4,
      Overall_sMAPE = (sMAPE_kcal + sMAPE_carbs + sMAPE_proteins + sMAPE_fat) / 4
    ) %>%
    arrange(Overall_RMSLE)  # Sort by RMSLE as primary metric

  # Save performance metrics
  output_csv <- paste0("results/different_pics_number/model_performance_", output_prefix, ".csv")
  write.csv(metrics_by_model, output_csv, row.names = FALSE)
  cat("Saved:", output_csv, "\n")

  # ============================================
  # VISUALIZATIONS
  # ============================================

  # Bar plot 1: Overall RMSLE by model (primary metric)
  p1 <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_RMSLE), y = Overall_RMSLE)) +
    geom_bar(stat = "identity", fill = "steelblue") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (RMSLE) -", toupper(setup_name)),
         subtitle = "Root Mean Squared Log Error - Lower is better (Primary Metric)",
         x = "Model",
         y = "RMSLE") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(paste0("results/different_pics_number/performance_overall_rmsle_", output_prefix, ".png"),
         p1, width = 10, height = 8, bg = "white")

  # Bar plot 2: Overall sMAPE by model
  p1_smape <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_sMAPE), y = Overall_sMAPE)) +
    geom_bar(stat = "identity", fill = "darkgreen") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (sMAPE) -", toupper(setup_name)),
         subtitle = "Symmetric Mean Absolute Percentage Error - Lower is better",
         x = "Model",
         y = "sMAPE (%)") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(paste0("results/different_pics_number/performance_overall_smape_", output_prefix, ".png"),
         p1_smape, width = 10, height = 8, bg = "white")

  # Bar plot 3: Overall MAE by model
  p1_mae <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_MAE), y = Overall_MAE)) +
    geom_bar(stat = "identity", fill = "darkorange") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (MAE) -", toupper(setup_name)),
         subtitle = "Mean Absolute Error - Lower is better",
         x = "Model",
         y = "MAE (mixed units)") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(paste0("results/different_pics_number/performance_overall_mae_", output_prefix, ".png"),
         p1_mae, width = 10, height = 8, bg = "white")

  # Nutrient-specific performance for all metrics
  # Select top 5 models for cleaner visualization
  top_models <- metrics_by_model$model[seq_len(min(5, nrow(metrics_by_model)))]

  # RMSLE by nutrient (excluding fibres - NA in dataset)
  rmsle_long <- metrics_by_model %>%
    select(model, RMSLE_kcal, RMSLE_carbs, RMSLE_proteins, RMSLE_fat) %>%
    pivot_longer(cols = starts_with("RMSLE_"),
                 names_to = "nutrient",
                 values_to = "rmsle") %>%
    mutate(nutrient = gsub("RMSLE_", "", nutrient))

  rmsle_long_top <- rmsle_long %>% filter(model %in% top_models)

  p2_rmsle <- ggplot(rmsle_long_top, aes(x = nutrient, y = rmsle, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (RMSLE) -", toupper(setup_name)),
         subtitle = "Root Mean Squared Log Error per nutrient",
         x = "Nutrient",
         y = "RMSLE") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(paste0("results/different_pics_number/performance_by_nutrient_rmsle_", output_prefix, ".png"),
         p2_rmsle, width = 12, height = 8, bg = "white")

  # sMAPE by nutrient (excluding fibres - NA in dataset)
  smape_long <- metrics_by_model %>%
    select(model, sMAPE_kcal, sMAPE_carbs, sMAPE_proteins, sMAPE_fat) %>%
    pivot_longer(cols = starts_with("sMAPE_"),
                 names_to = "nutrient",
                 values_to = "smape") %>%
    mutate(nutrient = gsub("sMAPE_", "", nutrient))

  smape_long_top <- smape_long %>% filter(model %in% top_models)

  p2_smape <- ggplot(smape_long_top, aes(x = nutrient, y = smape, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (sMAPE) -", toupper(setup_name)),
         subtitle = "Symmetric Mean Absolute Percentage Error per nutrient",
         x = "Nutrient",
         y = "sMAPE (%)") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(paste0("results/different_pics_number/performance_by_nutrient_smape_", output_prefix, ".png"),
         p2_smape, width = 12, height = 8, bg = "white")

  # MAE by nutrient (excluding fibres - NA in dataset)
  mae_long <- metrics_by_model %>%
    select(model, MAE_kcal, MAE_carbs, MAE_proteins, MAE_fat) %>%
    pivot_longer(cols = starts_with("MAE_"),
                 names_to = "nutrient",
                 values_to = "mae") %>%
    mutate(nutrient = gsub("MAE_", "", nutrient))

  mae_long_top <- mae_long %>% filter(model %in% top_models)

  p2_mae <- ggplot(mae_long_top, aes(x = nutrient, y = mae, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (MAE) -", toupper(setup_name)),
         subtitle = "Mean Absolute Error per nutrient (mixed units)",
         x = "Nutrient",
         y = "MAE") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(paste0("results/different_pics_number/performance_by_nutrient_mae_", output_prefix, ".png"),
         p2_mae, width = 12, height = 8, bg = "white")

  # Scatter plot: Predicted vs True for best model (kcal as example)
  best_model <- metrics_by_model$model[1]
  best_model_data <- comparison %>% filter(model == best_model)

  p3 <- ggplot(best_model_data, aes(x = kcal, y = kcal_pred)) +
    geom_point(size = 3, alpha = 0.7, color = "steelblue") +
    geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "red", size = 1) +
    geom_smooth(method = "lm", se = TRUE, alpha = 0.2, color = "blue") +
    labs(title = paste("Best Model (", toupper(setup_name), "):", best_model),
         subtitle = "Predicted vs True Calories",
         x = "True kcal",
         y = "Predicted kcal") +
    theme_minimal() +
    annotate("text", x = max(best_model_data$kcal)*0.1, y = max(best_model_data$kcal_pred)*0.9,
             label = paste("RMSLE:", round(metrics_by_model$RMSLE_kcal[1], 3), "\n",
                          "sMAPE:", round(metrics_by_model$sMAPE_kcal[1], 1), "%\n",
                          "MAE:", round(metrics_by_model$MAE_kcal[1], 1), "kcal"),
             hjust = 0, size = 4)

  ggsave(paste0("results/different_pics_number/best_model_scatter_", output_prefix, ".png"),
         p3, width = 8, height = 8, bg = "white")

  # Create comprehensive comparison plot RMSLE vs sMAPE
  p4 <- ggplot(metrics_by_model, aes(x = Overall_RMSLE, y = Overall_sMAPE)) +
    geom_point(size = 3, alpha = 0.7) +
    geom_text(aes(label = model), hjust = -0.1, vjust = -0.5, size = 3, check_overlap = TRUE) +
    labs(title = paste("RMSLE vs sMAPE Comparison -", toupper(setup_name)),
         subtitle = "Models closer to origin are better (Macro-Average Aggregation)",
         x = "Overall RMSLE (Primary Metric)",
         y = "Overall sMAPE (%)") +
    theme_minimal()

  ggsave(paste0("results/different_pics_number/rmsle_vs_smape_", output_prefix, ".png"),
         p4, width = 10, height = 8, bg = "white")

  cat("Generated 9 visualization plots for", setup_name, "\n")

  # Print summary for this setup
  cat("\n--- Best Model Summary ---\n")
  cat("Best model:", best_model, "\n")
  cat("Overall RMSLE:", round(metrics_by_model$Overall_RMSLE[1], 4), "\n")
  cat("Overall sMAPE:", round(metrics_by_model$Overall_sMAPE[1], 2), "%\n")
  cat("Overall MAE:", round(metrics_by_model$Overall_MAE[1], 2), "\n\n")
}

cat("\n", strrep("=", 60), "\n")
cat("ALL SETUPS PROCESSED SUCCESSFULLY\n")
cat(strrep("=", 60), "\n")
cat("Results saved to: results/different_pics_number/\n")
cat("- 4 CSV files (model_performance_*.csv)\n")
cat("- 36 PNG visualization files (9 per setup)\n")
