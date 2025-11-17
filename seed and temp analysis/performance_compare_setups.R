# Multi-Setup Performance Comparison
# Compares model performance across 1, 2, 3, and 5 image setups
# Author: Cascade AI
# Date: 2025-10-01

library(tidyverse)
library(ggtext)
library(patchwork)
library(effsize)  # For Cohen's d and Cliff's delta

# Configuration
setups <- list(
  list(name = "1pic", file = "results/different_pics_number/nutrition_results_ellmer_1pic.csv", n_images = 1),
  list(name = "stereo_2pics", file = "results/different_pics_number/nutrition_results_ellmer_stereo_2pics.csv", n_images = 2),
  list(name = "3pics", file = "results/different_pics_number/nutrition_results_ellmer_3pics.csv", n_images = 3),
  list(name = "5pics", file = "results/different_pics_number/nutrition_results_ellmer_5pics.csv", n_images = 5)
)

nutrients <- c("kcal", "carbs", "proteins", "fat")

# ============================================================================
# FUNCTIONS
# ============================================================================

# Calculate RMSLE (same as performance.R)
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

# Calculate sMAPE (same as performance.R)
calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

# Calculate Coefficient of Variation
calculate_cv <- function(errors) {
  sd(errors, na.rm = TRUE) / mean(abs(errors), na.rm = TRUE)
}

# Calculate accuracy within threshold
calculate_accuracy <- function(normalized_errors, threshold = 0.30) {
  sum(abs(normalized_errors) < threshold, na.rm = TRUE) / sum(!is.na(normalized_errors)) * 100
}

# Calculate percentage of severe errors
calculate_severe_errors <- function(normalized_errors, threshold = 0.50) {
  sum(abs(normalized_errors) > threshold, na.rm = TRUE) / sum(!is.na(normalized_errors)) * 100
}

# ============================================================================
# DATA LOADING AND PREPARATION
# ============================================================================

cat("Loading data from all setups...\n")

# Load ground truth
truth <- read_csv("nutrition5k_rgb/truth_nutritional_content.csv", show_col_types = FALSE) %>%
  mutate(dish_id = str_extract(picture, "dish_\\d+")) %>%
  select(dish_id, kcal_true = kcal, carbs_true = carbs, 
         proteins_true = proteins, fat_true = fat)

# Load all predictions
all_data <- map_df(setups, function(s) {
  if (!file.exists(s[["file"]])) {
    warning(paste("File not found:", s[["file"]]))
    return(NULL)
  }
  
  cat(paste("  Loading:", s[["name"]], "\n"))
  
  read_csv(s[["file"]], show_col_types = FALSE) %>%
    mutate(
      dish_id = str_extract(picture, "dish_\\d+"),
      setup = s[["name"]],
      n_images = s[["n_images"]]
    ) %>%
    select(model, dish_id, setup, n_images, 
           kcal_pred = kcal, carbs_pred = carbs, 
           proteins_pred = proteins, fat_pred = fat)
})

if (is.null(all_data) || nrow(all_data) == 0) {
  stop("No data loaded. Check file paths.")
}

# Join with ground truth
all_data <- all_data %>%
  left_join(truth, by = "dish_id") %>%
  filter(!is.na(kcal_true))  # Remove rows without ground truth

cat(paste("Loaded", nrow(all_data), "predictions from", 
          length(unique(all_data$setup)), "setups\n\n"))

# ============================================================================
# CALCULATE ERRORS
# ============================================================================

cat("Calculating errors...\n")

# Calculate errors for each nutrient
errors_long <- all_data %>%
  pivot_longer(
    cols = all_of(paste0(nutrients, c("_pred"))),
    names_to = "nutrient",
    values_to = "pred",
    names_pattern = "(.+)_pred"
  ) %>%
  pivot_longer(
    cols = all_of(paste0(nutrients, c("_true"))),
    names_to = "nutrient_true",
    values_to = "true",
    names_pattern = "(.+)_true"
  ) %>%
  filter(nutrient == nutrient_true) %>%
  select(-nutrient_true) %>%
  mutate(
    abs_error = abs(pred - true),
    normalized_error = (pred - true) / true,
    abs_norm_error = abs(normalized_error)
  )

# ============================================================================
# METRICS CALCULATION
# ============================================================================

cat("Computing comprehensive metrics...\n\n")

# 1. BASIC METRICS (per setup, per nutrient)
basic_metrics <- errors_long %>%
  group_by(setup, n_images, nutrient) %>%
  summarise(
    # Traditional metrics
    MAE = mean(abs_error, na.rm = TRUE),
    RMSLE = calculate_rmsle(pred, true),
    sMAPE = calculate_smape(pred, true),
    
    # Robust metrics
    Median_Error = median(abs_error, na.rm = TRUE),
    Trimmed_Mean = mean(abs_error, trim = 0.10, na.rm = TRUE),
    
    # Consistency metrics
    SD = sd(abs_error, na.rm = TRUE),
    CV = calculate_cv(abs_error),
    IQR = IQR(abs_norm_error, na.rm = TRUE),
    
    # Reliability metrics
    Accuracy_30pct = calculate_accuracy(normalized_error, 0.30),
    P90_error = quantile(abs_norm_error, 0.90, na.rm = TRUE),
    Severe_errors_pct = calculate_severe_errors(normalized_error, 0.50),
    
    .groups = "drop"
  )

# 2. AGGREGATE METRICS (per setup, across all nutrients)
aggregate_metrics <- basic_metrics %>%
  group_by(setup, n_images) %>%
  summarise(
    # Macro-average across nutrients
    Overall_RMSLE = mean(RMSLE),
    Overall_sMAPE = mean(sMAPE),
    Overall_MAE = mean(MAE),
    Overall_Median = mean(Median_Error),
    Overall_CV = mean(CV),
    Overall_IQR = mean(IQR),
    Overall_Accuracy = mean(Accuracy_30pct),
    Overall_P90 = mean(P90_error),
    Overall_Severe_pct = mean(Severe_errors_pct),
    .groups = "drop"
  ) %>%
  arrange(Overall_RMSLE)

# 3. MODEL-LEVEL METRICS (per setup, per model)
model_metrics <- errors_long %>%
  group_by(setup, n_images, model) %>%
  summarise(
    # Aggregate across all nutrients for this model
    RMSLE = mean(c(
      calculate_rmsle(pred[nutrient == "kcal"], true[nutrient == "kcal"]),
      calculate_rmsle(pred[nutrient == "carbs"], true[nutrient == "carbs"]),
      calculate_rmsle(pred[nutrient == "proteins"], true[nutrient == "proteins"]),
      calculate_rmsle(pred[nutrient == "fat"], true[nutrient == "fat"])
    )),
    MAE = mean(abs_error, na.rm = TRUE),
    CV = calculate_cv(abs_error),
    IQR = IQR(abs_norm_error, na.rm = TRUE),
    Accuracy_30pct = calculate_accuracy(normalized_error, 0.30),
    .groups = "drop"
  )

# ============================================================================
# IMPROVEMENT ANALYSIS
# ============================================================================

cat("Analyzing improvements across setups...\n")

# Calculate improvement rates (comparing to 1pic baseline)
baseline <- errors_long %>% filter(setup == "1pic")

improvement_analysis <- errors_long %>%
  filter(setup != "1pic") %>%
  inner_join(
    baseline %>% select(model, dish_id, nutrient, abs_error_baseline = abs_error),
    by = c("model", "dish_id", "nutrient")
  ) %>%
  group_by(setup, n_images, nutrient) %>%
  summarise(
    Improvement_rate = sum(abs_error < abs_error_baseline, na.rm = TRUE) / n() * 100,
    Degradation_rate = sum(abs_error > abs_error_baseline, na.rm = TRUE) / n() * 100,
    Avg_improvement_pct = mean((abs_error_baseline - abs_error) / abs_error_baseline * 100, na.rm = TRUE),
    .groups = "drop"
  )

# Per-nutrient improvement
nutrient_improvement <- basic_metrics %>%
  select(setup, n_images, nutrient, RMSLE, MAE, CV, IQR) %>%
  pivot_wider(names_from = setup, values_from = c(RMSLE, MAE, CV, IQR)) %>%
  mutate(
    RMSLE_improvement_vs_1pic = (RMSLE_1pic - RMSLE_5pics) / RMSLE_1pic * 100,
    MAE_improvement_vs_1pic = (MAE_1pic - MAE_5pics) / MAE_1pic * 100,
    CV_improvement_vs_1pic = (CV_1pic - CV_5pics) / CV_1pic * 100,
    IQR_improvement_vs_1pic = (IQR_1pic - IQR_5pics) / IQR_1pic * 100
  )

# ============================================================================
# STATISTICAL TESTS
# ============================================================================

cat("Running statistical significance tests...\n")

# Wilcoxon paired tests (comparing each setup to 1pic baseline)
wilcox_results <- tibble()

for (setup_name in c("stereo_2pics", "3pics", "5pics")) {
  # Get paired data
  baseline_errors <- errors_long %>%
    filter(setup == "1pic") %>%
    select(model, dish_id, nutrient, error_baseline = abs_error)
  
  comparison_errors <- errors_long %>%
    filter(setup == setup_name) %>%
    select(model, dish_id, nutrient, error_comparison = abs_error) %>%
    inner_join(baseline_errors, by = c("model", "dish_id", "nutrient"))
  
  if (nrow(comparison_errors) > 0) {
    test_result <- wilcox.test(
      comparison_errors$error_comparison,
      comparison_errors$error_baseline,
      paired = TRUE,
      alternative = "less"  # Testing if comparison < baseline (improvement)
    )
    
    # Calculate Cliff's Delta (effect size)
    cliff_result <- tryCatch({
      cd <- cliff.delta(
        comparison_errors$error_comparison,
        comparison_errors$error_baseline
      )
      list(
        estimate = if (is.list(cd)) cd$estimate else as.numeric(cd),
        magnitude = if (is.list(cd)) cd$magnitude else "unknown"
      )
    }, error = function(e) {
      list(estimate = NA, magnitude = "error")
    })
    
    wilcox_results <- bind_rows(wilcox_results, tibble(
      comparison = paste(setup_name, "vs 1pic"),
      p_value = test_result$p.value,
      significant = test_result$p.value < 0.05,
      cliff_delta = as.numeric(cliff_result$estimate),
      effect_size = as.character(cliff_result$magnitude)
    ))
  }
}

# Friedman test (comparing all 4 setups together)
# Aggregate by model, dish_id, nutrient, setup (taking mean for duplicates like stereo cameras)
friedman_data <- errors_long %>%
  group_by(model, dish_id, nutrient, setup) %>%
  summarise(abs_error = mean(abs_error, na.rm = TRUE), .groups = "drop") %>%
  pivot_wider(names_from = setup, values_from = abs_error)

if (all(c("1pic", "stereo_2pics", "3pics", "5pics") %in% names(friedman_data))) {
  friedman_result <- friedman.test(
    as.matrix(friedman_data[, c("1pic", "stereo_2pics", "3pics", "5pics")])
  )
  
  friedman_summary <- tibble(
    test = "Friedman",
    chi_squared = friedman_result$statistic,
    df = friedman_result$parameter,
    p_value = friedman_result$p.value,
    significant = friedman_result$p.value < 0.05
  )
} else {
  friedman_summary <- tibble(
    test = "Friedman",
    chi_squared = NA,
    df = NA,
    p_value = NA,
    significant = NA
  )
  warning("Not all setups available for Friedman test")
}

# ============================================================================
# SAVE RESULTS
# ============================================================================

cat("Saving results...\n")

# Create output directory if needed
dir.create("results/different_pics_number/comparison seed and temp", showWarnings = FALSE, recursive = TRUE)

# Save all metrics
write_csv(basic_metrics, "results/different_pics_number/comparison seed and temp/metrics_by_nutrient.csv")
write_csv(aggregate_metrics, "results/different_pics_number/comparison seed and temp/metrics_aggregate.csv")
write_csv(model_metrics, "results/different_pics_number/comparison seed and temp/metrics_by_model.csv")
write_csv(improvement_analysis, "results/different_pics_number/comparison seed and temp/improvement_analysis.csv")
write_csv(nutrient_improvement, "results/different_pics_number/comparison seed and temp/nutrient_improvement.csv")
write_csv(wilcox_results, "results/different_pics_number/comparison seed and temp/wilcoxon_tests.csv")
write_csv(friedman_summary, "results/different_pics_number/comparison seed and temp/friedman_test.csv")

# ============================================================================
# VISUALIZATIONS
# ============================================================================

cat("Creating visualizations...\n\n")

# Set theme
theme_set(theme_minimal(base_size = 12))

# Color palette for setups
setup_colors <- c("1pic" = "#D11919", "stereo_2pics" = "#FFA500", 
                  "3pics" = "#FFC107", "5pics" = "#0070C0")

# 1. Overall RMSLE by setup
p1 <- ggplot(aggregate_metrics, aes(x = factor(n_images), y = Overall_RMSLE, fill = setup)) +
  geom_bar(stat = "identity") +
  scale_fill_manual(values = setup_colors) +
  labs(
    title = "Overall Performance by Number of Images",
    subtitle = "Lower RMSLE is better (macro-average across 4 nutrients)",
    x = "Number of Images",
    y = "Overall RMSLE"
  ) +
  theme(legend.position = "none")

ggsave("results/different_pics_number/comparison seed and temp/overall_rmsle_by_setup.png", 
       p1, width = 8, height = 6, bg = "white")

# 2. Multiple metrics comparison
metrics_comparison <- aggregate_metrics %>%
  select(setup, n_images, Overall_RMSLE, Overall_CV, Overall_IQR, Overall_Accuracy) %>%
  pivot_longer(cols = starts_with("Overall_"), names_to = "metric", values_to = "value") %>%
  mutate(metric = str_remove(metric, "Overall_"))

p2 <- ggplot(metrics_comparison, aes(x = factor(n_images), y = value, color = setup, group = setup)) +
  geom_line(linewidth = 1) +
  geom_point(size = 3) +
  facet_wrap(~metric, scales = "free_y", ncol = 2) +
  scale_color_manual(values = setup_colors) +
  labs(
    title = "Multi-Metric Comparison Across Setups",
    subtitle = "Tracking RMSLE (↓), CV (↓), IQR (↓), and Accuracy@30% (↑)",
    x = "Number of Images",
    y = "Metric Value"
  ) +
  theme(legend.position = "bottom")

ggsave("results/different_pics_number/comparison seed and temp/multi_metric_comparison.png", 
       p2, width = 10, height = 8, bg = "white")

# 3. Per-nutrient RMSLE trends
p3 <- ggplot(basic_metrics, aes(x = factor(n_images), y = RMSLE, color = nutrient, group = nutrient)) +
  geom_line(linewidth = 1) +
  geom_point(size = 3) +
  scale_color_brewer(palette = "Set1") +
  labs(
    title = "RMSLE by Nutrient and Number of Images",
    subtitle = "Does each nutrient benefit differently from more images?",
    x = "Number of Images",
    y = "RMSLE",
    color = "Nutrient"
  ) +
  theme(legend.position = "bottom")

ggsave("results/different_pics_number/comparison seed and temp/rmsle_by_nutrient_trend.png", 
       p3, width = 10, height = 6, bg = "white")

# 4. Boxplot of error distributions by setup
p4 <- errors_long %>%
  ggplot(aes(x = factor(n_images), y = abs_norm_error, fill = setup)) +
  geom_boxplot(outlier.alpha = 0.3) +
  scale_fill_manual(values = setup_colors) +
  coord_cartesian(ylim = c(0, 2)) +
  labs(
    title = "Distribution of Absolute Normalized Errors",
    subtitle = "Lower and tighter distributions indicate better and more consistent performance",
    x = "Number of Images",
    y = "Absolute Normalized Error"
  ) +
  theme(legend.position = "none")

ggsave("results/different_pics_number/comparison seed and temp/error_distributions.png", 
       p4, width = 10, height = 6, bg = "white")

# 5. Improvement heatmap
p5 <- improvement_analysis %>%
  ggplot(aes(x = nutrient, y = setup, fill = Improvement_rate)) +
  geom_tile(color = "white", linewidth = 1) +
  geom_text(aes(label = sprintf("%.1f%%", Improvement_rate)), color = "white", fontface = "bold") +
  scale_fill_gradient2(low = "#D11919", mid = "#FFC107", high = "#0070C0", 
                       midpoint = 50, limits = c(0, 100)) +
  labs(
    title = "Improvement Rate vs 1-Image Baseline",
    subtitle = "% of predictions that improved with more images",
    x = "Nutrient",
    y = "Setup",
    fill = "Improvement\nRate (%)"
  ) +
  theme(panel.grid = element_blank())

ggsave("results/different_pics_number/comparison seed and temp/improvement_heatmap.png", 
       p5, width = 8, height = 6, bg = "white")

# 6. Accuracy@30% trend
p6 <- ggplot(aggregate_metrics, aes(x = factor(n_images), y = Overall_Accuracy, fill = setup)) +
  geom_bar(stat = "identity") +
  geom_text(aes(label = sprintf("%.1f%%", Overall_Accuracy)), vjust = -0.5) +
  scale_fill_manual(values = setup_colors) +
  ylim(0, 100) +
  labs(
    title = "Percentage of Acceptable Predictions (±30%)",
    subtitle = "Higher is better - measures reliability in practice",
    x = "Number of Images",
    y = "Accuracy within ±30% (%)"
  ) +
  theme(legend.position = "none")

ggsave("results/different_pics_number/comparison seed and temp/accuracy_trend.png", 
       p6, width = 8, height = 6, bg = "white")

# 7. Model ranking consistency
top_n_models <- 10
model_ranks <- model_metrics %>%
  group_by(setup) %>%
  arrange(RMSLE) %>%
  mutate(rank = row_number()) %>%
  filter(rank <= top_n_models) %>%
  ungroup()

p7 <- ggplot(model_ranks, aes(x = factor(n_images), y = rank, group = model)) +
  geom_line(alpha = 0.3) +
  geom_point(aes(color = model), size = 2) +
  scale_y_reverse() +
  labs(
    title = paste("Top", top_n_models, "Model Ranking Stability"),
    subtitle = "Do the same models perform best across different setups?",
    x = "Number of Images",
    y = "Rank (1 = best)",
    color = "Model"
  ) +
  theme(legend.position = "right", legend.text = element_text(size = 8))

ggsave("results/different_pics_number/comparison seed and temp/model_ranking_stability.png", 
       p7, width = 12, height = 8, bg = "white")

# 8. Violin plot with quartiles
p8 <- errors_long %>%
  filter(abs_norm_error < 3) %>%  # Remove extreme outliers for visualization
  ggplot(aes(x = factor(n_images), y = abs_norm_error, fill = setup)) +
  geom_violin(alpha = 0.7) +
  geom_boxplot(width = 0.1, outlier.shape = NA, alpha = 0.5) +
  scale_fill_manual(values = setup_colors) +
  facet_wrap(~nutrient, ncol = 4) +
  labs(
    title = "Error Distribution by Nutrient and Setup",
    subtitle = "Violin plots show full distribution; boxplots show quartiles",
    x = "Number of Images",
    y = "Absolute Normalized Error"
  ) +
  theme(legend.position = "none", strip.text = element_text(face = "bold"))

ggsave("results/different_pics_number/comparison seed and temp/violin_by_nutrient.png", 
       p8, width = 14, height = 6, bg = "white")

# ============================================================================
# SUMMARY REPORT
# ============================================================================

cat("\n")
cat("================================================================================\n")
cat("                    MULTI-SETUP COMPARISON SUMMARY\n")
cat("================================================================================\n\n")

cat("OVERALL PERFORMANCE (RMSLE - lower is better):\n")
cat("----------------------------------------------\n")
print(aggregate_metrics %>% 
        select(Setup = setup, N_Images = n_images, RMSLE = Overall_RMSLE, 
               CV = Overall_CV, Accuracy = Overall_Accuracy) %>%
        mutate(across(where(is.numeric), ~round(., 3))))
cat("\n")

cat("IMPROVEMENT vs 1-IMAGE BASELINE:\n")
cat("--------------------------------\n")
baseline_rmsle <- aggregate_metrics$Overall_RMSLE[aggregate_metrics$setup == "1pic"]
improvement_table <- aggregate_metrics %>%
  filter(setup != "1pic") %>%
  mutate(
    RMSLE_improvement_pct = (baseline_rmsle - Overall_RMSLE) / baseline_rmsle * 100,
    CV_baseline = aggregate_metrics$Overall_CV[aggregate_metrics$setup == "1pic"],
    CV_improvement_pct = (CV_baseline - Overall_CV) / CV_baseline * 100
  ) %>%
  select(Setup = setup, N_Images = n_images, 
         RMSLE_improvement = RMSLE_improvement_pct, 
         CV_improvement = CV_improvement_pct)

print(improvement_table %>% mutate(across(where(is.numeric), ~round(., 2))))
cat("\n")

cat("STATISTICAL SIGNIFICANCE (Wilcoxon paired tests):\n")
cat("--------------------------------------------------\n")
print(wilcox_results %>% 
        mutate(across(where(is.numeric), ~round(., 4))) %>%
        select(Comparison = comparison, P_value = p_value, 
               Significant = significant, Effect_Size = effect_size))
cat("\n")

cat("FRIEDMAN TEST (comparing all setups):\n")
cat("--------------------------------------\n")
print(friedman_summary %>% mutate(across(where(is.numeric), ~round(., 4))))
cat("\n")

cat("PER-NUTRIENT BEST SETUP:\n")
cat("------------------------\n")
best_per_nutrient <- basic_metrics %>%
  group_by(nutrient) %>%
  slice_min(RMSLE, n = 1) %>%
  select(Nutrient = nutrient, Best_Setup = setup, N_Images = n_images, RMSLE)
print(best_per_nutrient %>% mutate(RMSLE = round(RMSLE, 3)))
cat("\n")

cat("FILES SAVED:\n")
cat("------------\n")
cat("Metrics:\n")
cat("  - results/different_pics_number/comparison seed and temp/metrics_by_nutrient.csv\n")
cat("  - results/different_pics_number/comparison seed and temp/metrics_aggregate.csv\n")
cat("  - results/different_pics_number/comparison seed and temp/metrics_by_model.csv\n")
cat("  - results/different_pics_number/comparison seed and temp/improvement_analysis.csv\n")
cat("\nStatistical Tests:\n")
cat("  - results/different_pics_number/comparison seed and temp/wilcoxon_tests.csv\n")
cat("  - results/different_pics_number/comparison seed and temp/friedman_test.csv\n")
cat("\nVisualizations:\n")
cat("  - results/different_pics_number/comparison seed and temp/overall_rmsle_by_setup.png\n")
cat("  - results/different_pics_number/comparison seed and temp/multi_metric_comparison.png\n")
cat("  - results/different_pics_number/comparison seed and temp/rmsle_by_nutrient_trend.png\n")
cat("  - results/different_pics_number/comparison seed and temp/error_distributions.png\n")
cat("  - results/different_pics_number/comparison seed and temp/improvement_heatmap.png\n")
cat("  - results/different_pics_number/comparison seed and temp/accuracy_trend.png\n")
cat("  - results/different_pics_number/comparison seed and temp/model_ranking_stability.png\n")
cat("  - results/different_pics_number/comparison seed and temp/violin_by_nutrient.png\n")
cat("\n")

cat("================================================================================\n")
cat("Analysis complete!\n")
cat("================================================================================\n")
