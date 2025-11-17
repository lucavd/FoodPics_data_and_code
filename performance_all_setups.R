# Performance analysis for ALL Ellmer setups (1pic, 2pics, 3pics, 5pics)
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

# Read true values from nutrition5k dataset
true_values <- read.csv("nutrition5k_rgb/truth_nutritional_content.csv", stringsAsFactors = FALSE)

# Define all CSV files to process
csv_files <- list(
  "1pic" = "results/different_pics_number/nutrition_results_ellmer_1pic.csv",
  "stereo_2pics" = "results/different_pics_number/nutrition_results_ellmer_stereo_2pics.csv",
  "3pics" = "results/different_pics_number/nutrition_results_ellmer_3pics.csv",
  "5pics" = "results/different_pics_number/nutrition_results_ellmer_5pics.csv"
)

# Check all files exist
missing_files <- csv_files[!sapply(csv_files, file.exists)]
if (length(missing_files) > 0) {
  stop("Missing files: ", paste(names(missing_files), collapse=", "))
}

# Load and combine all predictions
all_predictions <- list()
for (setup_name in names(csv_files)) {
  cat("\nLoading", setup_name, "data...\n")
  predictions <- read.csv(csv_files[[setup_name]], stringsAsFactors = FALSE)
  predictions$setup <- setup_name  # Add setup identifier
  all_predictions[[setup_name]] <- predictions
}

# Combine all datasets
predictions_combined <- bind_rows(all_predictions)

# Rename columns in predictions to avoid confusion
names(predictions_combined)[names(predictions_combined) %in% c("kcal", "carbs", "proteins", "fat", "fibres")] <-
  paste0(names(predictions_combined)[names(predictions_combined) %in% c("kcal", "carbs", "proteins", "fat", "fibres")], "_pred")

# Clean picture names - remove camera suffixes (e.g., _camera_A) for stereo setup
predictions_combined <- predictions_combined %>%
  mutate(picture = gsub("_camera_[A-Z]$", "", picture))

# Prepare truth data - Fix naming mismatch
# predictions have "dish_XXX", truth has "dish_XXX_rgb"
truth_nutrients <- true_values %>% 
  select(picture, kcal, carbs, proteins, fat) %>%
  mutate(picture = gsub("_rgb$", "", picture)) %>%  # Remove _rgb suffix
  distinct()

# Merge predictions with true values
comparison <- predictions_combined %>%
  left_join(truth_nutrients, by = "picture")

# Debug: Check join results
cat("\nTotal predictions:", nrow(comparison))
cat("\nRows with valid kcal values:", sum(!is.na(comparison$kcal)), "\n")

# Calculate errors for each nutrient (MAE, RMSLE, sMAPE) - excluding fibres (NA in dataset)
comparison <- comparison %>%
  mutate(
    # MAE (Mean Absolute Error) - for interpretable units
    kcal_error = abs(kcal_pred - kcal),
    carbs_error = abs(carbs_pred - carbs),
    proteins_error = abs(proteins_pred - proteins),
    fat_error = abs(fat_pred - fat)
  )

# Calculate metrics per model AND setup with macro-average aggregation
metrics_by_model_setup <- comparison %>%
  group_by(model, setup) %>%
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
  arrange(setup, Overall_RMSLE)  # Sort by setup and RMSLE

# Save comprehensive performance metrics
write.csv(metrics_by_model_setup, "results/different_pics_number/model_performance_all_setups.csv", row.names = FALSE)

# Calculate summary statistics by setup (averaging across models)
metrics_by_setup <- metrics_by_model_setup %>%
  group_by(setup) %>%
  summarise(
    n_models = n(),
    Mean_RMSLE = mean(Overall_RMSLE, na.rm = TRUE),
    Median_RMSLE = median(Overall_RMSLE, na.rm = TRUE),
    Min_RMSLE = min(Overall_RMSLE, na.rm = TRUE),
    Mean_sMAPE = mean(Overall_sMAPE, na.rm = TRUE),
    Median_sMAPE = median(Overall_sMAPE, na.rm = TRUE),
    Min_sMAPE = min(Overall_sMAPE, na.rm = TRUE),
    Mean_MAE = mean(Overall_MAE, na.rm = TRUE),
    Median_MAE = median(Overall_MAE, na.rm = TRUE),
    Min_MAE = min(Overall_MAE, na.rm = TRUE),
    .groups = 'drop'
  )

write.csv(metrics_by_setup, "results/different_pics_number/setup_comparison_summary.csv", row.names = FALSE)

# Print summary
cat("\n=== Setup Comparison Summary ===\n")
print(metrics_by_setup)

# ============================================
# VISUALIZATIONS
# ============================================

# 1. Bar plot: Overall RMSLE by setup (median across models)
p1 <- ggplot(metrics_by_setup, aes(x = reorder(setup, Median_RMSLE), y = Median_RMSLE)) +
  geom_bar(stat = "identity", fill = "steelblue") +
  geom_errorbar(aes(ymin = Min_RMSLE, ymax = Mean_RMSLE), width = 0.2) +
  coord_flip() +
  labs(title = "Setup Performance Comparison (RMSLE)",
       subtitle = "Bars show median RMSLE across all models (error bars: min to mean)",
       x = "Setup",
       y = "Median RMSLE") +
  theme_minimal() +
  theme(axis.text.y = element_text(size = 12))

ggsave("results/different_pics_number/setup_comparison_rmsle.png", p1, width = 10, height = 6, bg = "white")

# 2. Bar plot: Overall sMAPE by setup
p2 <- ggplot(metrics_by_setup, aes(x = reorder(setup, Median_sMAPE), y = Median_sMAPE)) +
  geom_bar(stat = "identity", fill = "darkgreen") +
  geom_errorbar(aes(ymin = Min_sMAPE, ymax = Mean_sMAPE), width = 0.2) +
  coord_flip() +
  labs(title = "Setup Performance Comparison (sMAPE)",
       subtitle = "Bars show median sMAPE across all models (error bars: min to mean)",
       x = "Setup",
       y = "Median sMAPE (%)") +
  theme_minimal() +
  theme(axis.text.y = element_text(size = 12))

ggsave("results/different_pics_number/setup_comparison_smape.png", p2, width = 10, height = 6, bg = "white")

# 3. Bar plot: Overall MAE by setup
p3 <- ggplot(metrics_by_setup, aes(x = reorder(setup, Median_MAE), y = Median_MAE)) +
  geom_bar(stat = "identity", fill = "darkorange") +
  geom_errorbar(aes(ymin = Min_MAE, ymax = Mean_MAE), width = 0.2) +
  coord_flip() +
  labs(title = "Setup Performance Comparison (MAE)",
       subtitle = "Bars show median MAE across all models (error bars: min to mean)",
       x = "Setup",
       y = "Median MAE (mixed units)") +
  theme_minimal() +
  theme(axis.text.y = element_text(size = 12))

ggsave("results/different_pics_number/setup_comparison_mae.png", p3, width = 10, height = 6, bg = "white")

# 4. Boxplot: Distribution of RMSLE by setup
p4 <- ggplot(metrics_by_model_setup, aes(x = setup, y = Overall_RMSLE, fill = setup)) +
  geom_boxplot(alpha = 0.7) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 2) +
  labs(title = "RMSLE Distribution Across Setups",
       subtitle = "Each point represents a model's performance",
       x = "Setup",
       y = "Overall RMSLE") +
  theme_minimal() +
  theme(legend.position = "none",
        axis.text.x = element_text(angle = 45, hjust = 1))

ggsave("results/different_pics_number/setup_rmsle_distribution.png", p4, width = 10, height = 8, bg = "white")

# 5. Boxplot: Distribution of sMAPE by setup
p5 <- ggplot(metrics_by_model_setup, aes(x = setup, y = Overall_sMAPE, fill = setup)) +
  geom_boxplot(alpha = 0.7) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 2) +
  labs(title = "sMAPE Distribution Across Setups",
       subtitle = "Each point represents a model's performance",
       x = "Setup",
       y = "Overall sMAPE (%)") +
  theme_minimal() +
  theme(legend.position = "none",
        axis.text.x = element_text(angle = 45, hjust = 1))

ggsave("results/different_pics_number/setup_smape_distribution.png", p5, width = 10, height = 8, bg = "white")

# 6. Scatter plot: RMSLE vs sMAPE colored by setup
p6 <- ggplot(metrics_by_model_setup, aes(x = Overall_RMSLE, y = Overall_sMAPE, color = setup)) +
  geom_point(size = 3, alpha = 0.7) +
  labs(title = "RMSLE vs sMAPE Comparison Across Setups",
       subtitle = "Models closer to origin are better",
       x = "Overall RMSLE (Primary Metric)",
       y = "Overall sMAPE (%)",
       color = "Setup") +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave("results/different_pics_number/rmsle_vs_smape_all_setups.png", p6, width = 10, height = 8, bg = "white")

# 7. Nutrient-specific performance across setups (top model per setup)
top_models_per_setup <- metrics_by_model_setup %>%
  group_by(setup) %>%
  slice_min(Overall_RMSLE, n = 1) %>%
  ungroup()

# Reshape for nutrient-specific plotting
nutrients_long <- top_models_per_setup %>%
  select(model, setup, RMSLE_kcal, RMSLE_carbs, RMSLE_proteins, RMSLE_fat) %>%
  pivot_longer(cols = starts_with("RMSLE_"),
               names_to = "nutrient",
               values_to = "rmsle") %>%
  mutate(nutrient = gsub("RMSLE_", "", nutrient))

p7 <- ggplot(nutrients_long, aes(x = nutrient, y = rmsle, fill = setup)) +
  geom_bar(stat = "identity", position = "dodge") +
  labs(title = "Best Model per Setup: RMSLE by Nutrient",
       subtitle = "Comparing top-performing model from each setup",
       x = "Nutrient",
       y = "RMSLE",
       fill = "Setup") +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave("results/different_pics_number/best_models_by_nutrient.png", p7, width = 12, height = 8, bg = "white")

# 8. Model ranking comparison across setups (for models present in multiple setups)
# Identify common models
model_counts <- metrics_by_model_setup %>%
  group_by(model) %>%
  summarise(n_setups = n(), .groups = 'drop') %>%
  filter(n_setups > 1)

if (nrow(model_counts) > 0) {
  common_models <- model_counts$model
  
  p8 <- metrics_by_model_setup %>%
    filter(model %in% common_models) %>%
    ggplot(aes(x = setup, y = Overall_RMSLE, color = model, group = model)) +
    geom_line(size = 1) +
    geom_point(size = 3) +
    labs(title = "Model Performance Across Different Setups",
         subtitle = "Tracking models tested in multiple configurations",
         x = "Setup",
         y = "Overall RMSLE",
         color = "Model") +
    theme_minimal() +
    theme(legend.position = "right",
          axis.text.x = element_text(angle = 45, hjust = 1))
  
  ggsave("results/different_pics_number/model_tracking_across_setups.png", p8, width = 12, height = 8, bg = "white")
}

# 9. Create detailed report for best model in each setup
cat("\n=== Best Model per Setup ===\n")
for (s in names(csv_files)) {
  setup_data <- metrics_by_model_setup %>% filter(setup == s)
  best <- setup_data %>% slice_min(Overall_RMSLE, n = 1)
  
  cat("\n", toupper(s), "\n")
  cat("  Best model:", best$model, "\n")
  cat("  Overall RMSLE:", round(best$Overall_RMSLE, 4), "\n")
  cat("  Overall sMAPE:", round(best$Overall_sMAPE, 2), "%\n")
  cat("  Overall MAE:", round(best$Overall_MAE, 2), "\n")
}

cat("\n=== Analysis Complete ===\n")
cat("Results saved to: results/different_pics_number/\n")
cat("- model_performance_all_setups.csv (detailed metrics)\n")
cat("- setup_comparison_summary.csv (summary statistics)\n")
cat("- Multiple visualization PNG files\n")
