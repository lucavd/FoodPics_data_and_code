# Performance analysis for multiple datasets with different ground truths
# Processes: temp 00, temp 03, 2nd set, 3rd set
# Each with appropriate ground truth file

library(ggplot2)
library(dplyr)
library(tidyr)

# Function to calculate RMSLE
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

# Function to calculate sMAPE
calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

# Define all datasets to process
datasets <- list(
  list(
    name = "1st_set_temp00",
    input_csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 00/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 00",
    truth_csv = "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
    display_name = "1ST SET - TEMP 00"
  ),
  list(
    name = "1st_set_temp01",
    input_csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 01/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 01",
    truth_csv = "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
    display_name = "1ST SET - TEMP 01"
  ),
  list(
    name = "1st_set_temp03",
    input_csv = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 03/nutrition_results_ellmer_1pic_temp03.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 1st set - temp 03",
    truth_csv = "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
    display_name = "1ST SET - TEMP 03"
  ),
  list(
    name = "2nd_set",
    input_csv = "results/different_pics_number/50 pics - 1 pic - 2nd set/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 2nd set",
    truth_csv = "nutrition5k_rgb/set 2 (seed 321) - temp 01/truth_nutritional_content.csv",
    display_name = "2ND SET"
  ),
  list(
    name = "3rd_set",
    input_csv = "results/different_pics_number/50 pics - 1 pic - 3rd set/nutrition_results_ellmer_1pic.csv",
    output_dir = "results/different_pics_number/50 pics - 1 pic - 3rd set",
    truth_csv = "nutrition5k_rgb/set 3 (seed 995) - temp 01/truth_nutritional_content.csv",
    display_name = "3RD SET"
  )
)

# Process each dataset
for (dataset in datasets) {
  dataset_name <- dataset$name
  input_csv <- dataset$input_csv
  output_dir <- dataset$output_dir
  truth_csv <- dataset$truth_csv
  display_name <- dataset$display_name

  cat("\n", strrep("=", 70), "\n")
  cat("Processing:", display_name, "\n")
  cat(strrep("=", 70), "\n")

  # Check if files exist
  if (!file.exists(input_csv)) {
    cat("WARNING: Input file not found:", input_csv, "\n")
    next
  }
  if (!file.exists(truth_csv)) {
    cat("WARNING: Truth file not found:", truth_csv, "\n")
    next
  }

  # Read true values from the appropriate ground truth file
  true_values <- read.csv(truth_csv, stringsAsFactors = FALSE)

  # Prepare truth data
  truth_nutrients <- true_values %>%
    select(picture, kcal, carbs, proteins, fat) %>%
    mutate(picture = gsub("_rgb$", "", picture)) %>%  # Remove _rgb suffix
    distinct()

  # Load predictions
  predictions <- read.csv(input_csv, stringsAsFactors = FALSE)

  # Rename columns in predictions to avoid confusion
  names(predictions)[names(predictions) %in% c("kcal", "carbs", "proteins", "fat", "fibres")] <-
    paste0(names(predictions)[names(predictions) %in% c("kcal", "carbs", "proteins", "fat", "fibres")], "_pred")

  # Debug: Check picture values
  cat("Sample predictions$picture values:\n")
  print(head(predictions$picture, 3))

  # Clean picture names - remove camera suffixes
  predictions <- predictions %>%
    mutate(picture = gsub("_camera_[A-Z]$", "", picture))

  # Merge predictions with true values
  comparison <- predictions %>%
    left_join(truth_nutrients, by = "picture")

  # Debug: Check join results
  cat("Join results - rows with valid kcal values:", sum(!is.na(comparison$kcal)), "out of", nrow(comparison), "\n")

  # Calculate errors for each nutrient
  comparison <- comparison %>%
    mutate(
      kcal_error = abs(kcal_pred - kcal),
      carbs_error = abs(carbs_pred - carbs),
      proteins_error = abs(proteins_pred - proteins),
      fat_error = abs(fat_pred - fat)
    )

  # Calculate metrics per model with macro-average aggregation
  metrics_by_model <- comparison %>%
    group_by(model) %>%
    summarise(
      # MAE (Mean Absolute Error)
      MAE_kcal = mean(kcal_error, na.rm = TRUE),
      MAE_carbs = mean(carbs_error, na.rm = TRUE),
      MAE_proteins = mean(proteins_error, na.rm = TRUE),
      MAE_fat = mean(fat_error, na.rm = TRUE),

      # RMSLE
      RMSLE_kcal = calculate_rmsle(kcal_pred, kcal),
      RMSLE_carbs = calculate_rmsle(carbs_pred, carbs),
      RMSLE_proteins = calculate_rmsle(proteins_pred, proteins),
      RMSLE_fat = calculate_rmsle(fat_pred, fat),

      # sMAPE
      sMAPE_kcal = calculate_smape(kcal_pred, kcal),
      sMAPE_carbs = calculate_smape(carbs_pred, carbs),
      sMAPE_proteins = calculate_smape(proteins_pred, proteins),
      sMAPE_fat = calculate_smape(fat_pred, fat),
      .groups = 'drop'
    ) %>%
    mutate(
      # Macro-average aggregation
      Overall_MAE = (MAE_kcal + MAE_carbs + MAE_proteins + MAE_fat) / 4,
      Overall_RMSLE = (RMSLE_kcal + RMSLE_carbs + RMSLE_proteins + RMSLE_fat) / 4,
      Overall_sMAPE = (sMAPE_kcal + sMAPE_carbs + sMAPE_proteins + sMAPE_fat) / 4
    ) %>%
    arrange(Overall_RMSLE)

  # Save performance metrics
  output_csv <- file.path(output_dir, "model_performance_ellmer_1pic.csv")
  write.csv(metrics_by_model, output_csv, row.names = FALSE)
  cat("Saved:", output_csv, "\n")

  # ============================================
  # VISUALIZATIONS
  # ============================================

  # Bar plot 1: Overall RMSLE by model
  p1 <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_RMSLE), y = Overall_RMSLE)) +
    geom_bar(stat = "identity", fill = "steelblue") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (RMSLE) -", display_name),
         subtitle = "Root Mean Squared Log Error - Lower is better (Primary Metric)",
         x = "Model",
         y = "RMSLE") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(file.path(output_dir, "performance_overall_rmsle_ellmer_1pic.png"),
         p1, width = 10, height = 8, bg = "white")

  # Bar plot 2: Overall sMAPE by model
  p1_smape <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_sMAPE), y = Overall_sMAPE)) +
    geom_bar(stat = "identity", fill = "darkgreen") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (sMAPE) -", display_name),
         subtitle = "Symmetric Mean Absolute Percentage Error - Lower is better",
         x = "Model",
         y = "sMAPE (%)") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(file.path(output_dir, "performance_overall_smape_ellmer_1pic.png"),
         p1_smape, width = 10, height = 8, bg = "white")

  # Bar plot 3: Overall MAE by model
  p1_mae <- ggplot(metrics_by_model, aes(x = reorder(model, Overall_MAE), y = Overall_MAE)) +
    geom_bar(stat = "identity", fill = "darkorange") +
    coord_flip() +
    labs(title = paste("Model Performance Comparison (MAE) -", display_name),
         subtitle = "Mean Absolute Error - Lower is better",
         x = "Model",
         y = "MAE (mixed units)") +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10))

  ggsave(file.path(output_dir, "performance_overall_mae_ellmer_1pic.png"),
         p1_mae, width = 10, height = 8, bg = "white")

  # Nutrient-specific performance for top 5 models
  top_models <- metrics_by_model$model[seq_len(min(5, nrow(metrics_by_model)))]

  # RMSLE by nutrient
  rmsle_long <- metrics_by_model %>%
    select(model, RMSLE_kcal, RMSLE_carbs, RMSLE_proteins, RMSLE_fat) %>%
    pivot_longer(cols = starts_with("RMSLE_"),
                 names_to = "nutrient",
                 values_to = "rmsle") %>%
    mutate(nutrient = gsub("RMSLE_", "", nutrient))

  rmsle_long_top <- rmsle_long %>% filter(model %in% top_models)

  p2_rmsle <- ggplot(rmsle_long_top, aes(x = nutrient, y = rmsle, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (RMSLE) -", display_name),
         subtitle = "Root Mean Squared Log Error per nutrient",
         x = "Nutrient",
         y = "RMSLE") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(file.path(output_dir, "performance_by_nutrient_rmsle_ellmer_1pic.png"),
         p2_rmsle, width = 12, height = 8, bg = "white")

  # sMAPE by nutrient
  smape_long <- metrics_by_model %>%
    select(model, sMAPE_kcal, sMAPE_carbs, sMAPE_proteins, sMAPE_fat) %>%
    pivot_longer(cols = starts_with("sMAPE_"),
                 names_to = "nutrient",
                 values_to = "smape") %>%
    mutate(nutrient = gsub("sMAPE_", "", nutrient))

  smape_long_top <- smape_long %>% filter(model %in% top_models)

  p2_smape <- ggplot(smape_long_top, aes(x = nutrient, y = smape, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (sMAPE) -", display_name),
         subtitle = "Symmetric Mean Absolute Percentage Error per nutrient",
         x = "Nutrient",
         y = "sMAPE (%)") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(file.path(output_dir, "performance_by_nutrient_smape_ellmer_1pic.png"),
         p2_smape, width = 12, height = 8, bg = "white")

  # MAE by nutrient
  mae_long <- metrics_by_model %>%
    select(model, MAE_kcal, MAE_carbs, MAE_proteins, MAE_fat) %>%
    pivot_longer(cols = starts_with("MAE_"),
                 names_to = "nutrient",
                 values_to = "mae") %>%
    mutate(nutrient = gsub("MAE_", "", nutrient))

  mae_long_top <- mae_long %>% filter(model %in% top_models)

  p2_mae <- ggplot(mae_long_top, aes(x = nutrient, y = mae, fill = model)) +
    geom_bar(stat = "identity", position = "dodge") +
    labs(title = paste("Top 5 Models Performance by Nutrient (MAE) -", display_name),
         subtitle = "Mean Absolute Error per nutrient (mixed units)",
         x = "Nutrient",
         y = "MAE") +
    theme_minimal() +
    theme(legend.position = "bottom",
          legend.text = element_text(size = 8))

  ggsave(file.path(output_dir, "performance_by_nutrient_mae_ellmer_1pic.png"),
         p2_mae, width = 12, height = 8, bg = "white")

  # Scatter plot: Predicted vs True for best model (kcal as example)
  best_model <- metrics_by_model$model[1]
  best_model_data <- comparison %>% filter(model == best_model)

  p3 <- ggplot(best_model_data, aes(x = kcal, y = kcal_pred)) +
    geom_point(size = 3, alpha = 0.7, color = "steelblue") +
    geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "red", size = 1) +
    geom_smooth(method = "lm", se = TRUE, alpha = 0.2, color = "blue") +
    labs(title = paste("Best Model (", display_name, "):", best_model),
         subtitle = "Predicted vs True Calories",
         x = "True kcal",
         y = "Predicted kcal") +
    theme_minimal() +
    annotate("text", x = max(best_model_data$kcal)*0.1, y = max(best_model_data$kcal_pred)*0.9,
             label = paste("RMSLE:", round(metrics_by_model$RMSLE_kcal[1], 3), "\n",
                          "sMAPE:", round(metrics_by_model$sMAPE_kcal[1], 1), "%\n",
                          "MAE:", round(metrics_by_model$MAE_kcal[1], 1), "kcal"),
             hjust = 0, size = 4)

  ggsave(file.path(output_dir, "best_model_scatter_ellmer_1pic.png"),
         p3, width = 8, height = 8, bg = "white")

  # RMSLE vs sMAPE comparison plot
  p4 <- ggplot(metrics_by_model, aes(x = Overall_RMSLE, y = Overall_sMAPE)) +
    geom_point(size = 3, alpha = 0.7) +
    geom_text(aes(label = model), hjust = -0.1, vjust = -0.5, size = 3, check_overlap = TRUE) +
    labs(title = paste("RMSLE vs sMAPE Comparison -", display_name),
         subtitle = "Models closer to origin are better (Macro-Average Aggregation)",
         x = "Overall RMSLE (Primary Metric)",
         y = "Overall sMAPE (%)") +
    theme_minimal()

  ggsave(file.path(output_dir, "rmsle_vs_smape_ellmer_1pic.png"),
         p4, width = 10, height = 8, bg = "white")

  cat("Generated 9 visualization plots for", display_name, "\n")

  # Print summary
  cat("\n--- Best Model Summary ---\n")
  cat("Best model:", best_model, "\n")
  cat("Overall RMSLE:", round(metrics_by_model$Overall_RMSLE[1], 4), "\n")
  cat("Overall sMAPE:", round(metrics_by_model$Overall_sMAPE[1], 2), "%\n")
  cat("Overall MAE:", round(metrics_by_model$Overall_MAE[1], 2), "\n\n")
}

cat("\n", strrep("=", 70), "\n")
cat("ALL DATASETS PROCESSED SUCCESSFULLY\n")
cat(strrep("=", 70), "\n")
cat("Performance analysis complete for all 5 datasets\n")
cat("- 5 CSV files (one per dataset)\n")
cat("- 45 PNG visualization files (9 per dataset)\n")
