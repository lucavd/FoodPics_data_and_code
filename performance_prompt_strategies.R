# Evaluation of Prompt Engineering Strategies
# Compares different prompts against ground truth using multiple metrics

library(dplyr)
library(tidyr)
library(ggplot2)

# ============================================================================
# LOAD DATA
# ============================================================================

# Load predictions from different prompt strategies
predictions <- read.csv("results/prompt_engineering/prompt_strategies_comparison.csv", 
                       stringsAsFactors = FALSE)

# Load ground truth
ground_truth <- read.csv("nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv", 
                        stringsAsFactors = FALSE)

# Ensure consistent dish IDs (ground truth uses 'picture' column, not 'dish_id')
predictions$picture <- gsub("_rgb$", "", predictions$picture)

# Prepare ground truth: select only needed columns and remove _rgb suffix
truth_nutrients <- ground_truth %>%
  select(picture, kcal, carbs, proteins, fat) %>%
  mutate(picture = gsub("_rgb$", "", picture)) %>%
  distinct()

cat(sprintf("Loaded %d predictions from %d strategies across %d models\n", 
            nrow(predictions), length(unique(predictions$strategy)), length(unique(predictions$model))))
cat(sprintf("Loaded %d ground truth entries\n", nrow(ground_truth)))
cat(sprintf("Models: %s\n", paste(unique(predictions$model), collapse = ", ")))

# ============================================================================
# MERGE AND PREPARE DATA
# ============================================================================

# Merge predictions with ground truth
merged <- predictions %>%
  left_join(truth_nutrients, by = "picture", suffix = c("_pred", "_true"))

# Check merge success
cat(sprintf("Successfully merged: %d rows\n", nrow(merged)))

# Reshape data for easier calculation
nutrients <- c("kcal", "carbs", "proteins", "fat")

results_list <- list()

for (nutrient in nutrients) {
  pred_col <- paste0(nutrient, "_pred")
  true_col <- paste0(nutrient, "_true")
  
  # Filter out rows with missing values
  temp <- merged %>%
    filter(!is.na(.data[[pred_col]]) & !is.na(.data[[true_col]])) %>%
    select(strategy, model, picture, pred = all_of(pred_col), true = all_of(true_col)) %>%
    mutate(nutrient = nutrient)
  
  results_list[[nutrient]] <- temp
}

# Combine all nutrients
eval_data <- bind_rows(results_list)

cat(sprintf("Total evaluation points: %d\n\n", nrow(eval_data)))

# ============================================================================
# CALCULATE METRICS
# ============================================================================

calculate_rmsle <- function(pred, true) {
  # Root Mean Squared Logarithmic Error
  # Handles zeros by adding small epsilon
  epsilon <- 1
  sqrt(mean((log(pred + epsilon) - log(true + epsilon))^2))
}

calculate_smape <- function(pred, true) {
  # Symmetric Mean Absolute Percentage Error
  200 * mean(abs(pred - true) / (abs(pred) + abs(true)))
}

calculate_accuracy_30pct <- function(pred, true) {
  # Percentage within ±30%
  within_range <- abs(pred - true) / true <= 0.30
  100 * mean(within_range, na.rm = TRUE)
}

calculate_mae <- function(pred, true) {
  # Mean Absolute Error
  mean(abs(pred - true))
}

calculate_severe_errors <- function(pred, true) {
  # Percentage of errors > 100%
  severe <- abs(pred - true) / true > 1.0
  100 * mean(severe, na.rm = TRUE)
}

# Calculate metrics by model, strategy and nutrient
metrics_by_model_strategy_nutrient <- eval_data %>%
  group_by(model, strategy, nutrient) %>%
  summarise(
    n = n(),
    RMSLE = calculate_rmsle(pred, true),
    sMAPE = calculate_smape(pred, true),
    MAE = calculate_mae(pred, true),
    Accuracy_30pct = calculate_accuracy_30pct(pred, true),
    Severe_errors_pct = calculate_severe_errors(pred, true),
    Median_error = median(abs(pred - true)),
    .groups = "drop"
  )

# Calculate metrics by strategy and nutrient (averaged across models)
metrics_by_strategy_nutrient <- metrics_by_model_strategy_nutrient %>%
  group_by(strategy, nutrient) %>%
  summarise(
    n = sum(n),
    RMSLE = mean(RMSLE),
    sMAPE = mean(sMAPE),
    MAE = mean(MAE),
    Accuracy_30pct = mean(Accuracy_30pct),
    Severe_errors_pct = mean(Severe_errors_pct),
    Median_error = mean(Median_error),
    .groups = "drop"
  )

# Calculate overall metrics by model and strategy
metrics_by_model_strategy <- metrics_by_model_strategy_nutrient %>%
  group_by(model, strategy) %>%
  summarise(
    Overall_RMSLE = mean(RMSLE),
    Overall_sMAPE = mean(sMAPE),
    Overall_MAE = mean(MAE),
    Overall_Accuracy = mean(Accuracy_30pct),
    Overall_Severe = mean(Severe_errors_pct),
    Overall_Median = mean(Median_error),
    .groups = "drop"
  )

# Calculate overall metrics by strategy (macro-average across nutrients and models)
metrics_overall <- metrics_by_strategy_nutrient %>%
  group_by(strategy) %>%
  summarise(
    Overall_RMSLE = mean(RMSLE),
    Overall_sMAPE = mean(sMAPE),
    Overall_MAE = mean(MAE),
    Overall_Accuracy = mean(Accuracy_30pct),
    Overall_Severe = mean(Severe_errors_pct),
    Overall_Median = mean(Median_error),
    .groups = "drop"
  ) %>%
  arrange(Overall_RMSLE)

# ============================================================================
# PRINT RESULTS
# ============================================================================

cat("=================================================================\n")
cat("OVERALL PERFORMANCE BY STRATEGY (macro-average across nutrients)\n")
cat("=================================================================\n\n")
print(metrics_overall, n = Inf)

cat("\n=================================================================\n")
cat("PERFORMANCE BY STRATEGY AND NUTRIENT\n")
cat("=================================================================\n\n")

for (strat in unique(metrics_by_strategy_nutrient$strategy)) {
  cat(sprintf("\n--- %s ---\n", toupper(strat)))
  temp <- metrics_by_strategy_nutrient %>%
    filter(strategy == strat) %>%
    select(nutrient, RMSLE, Accuracy_30pct, Severe_errors_pct, MAE)
  print(temp, n = Inf)
}

# ============================================================================
# STATISTICAL COMPARISON WITH P-VALUES
# ============================================================================

cat("\n=================================================================\n")
cat("STATISTICAL COMPARISON: WILCOXON SIGNED-RANK TESTS vs BASELINE\n")
cat("=================================================================\n\n")

# Prepare data for statistical tests: get RMSLE values by model for each strategy
rmsle_by_model <- metrics_by_model_strategy %>%
  select(model, strategy, Overall_RMSLE) %>%
  pivot_wider(names_from = strategy, values_from = Overall_RMSLE)

# Get baseline values
baseline_rmsle <- rmsle_by_model$baseline

# Calculate Wilcoxon signed-rank tests for each strategy vs baseline
strategies_to_test <- setdiff(names(rmsle_by_model), c("model", "baseline"))
n_tests <- length(strategies_to_test)

# Perform tests
wilcoxon_results <- data.frame()
for (strat in strategies_to_test) {
  test_result <- wilcox.test(
    rmsle_by_model[[strat]], 
    baseline_rmsle, 
    paired = TRUE,
    alternative = "two.sided"
  )
  
  wilcoxon_results <- rbind(wilcoxon_results, data.frame(
    strategy = strat,
    p_value_raw = test_result$p.value,
    statistic = test_result$statistic
  ))
}

# Apply Bonferroni correction
wilcoxon_results$p_value_bonferroni <- p.adjust(wilcoxon_results$p_value_raw, method = "bonferroni")

# Add mean RMSLE and delta vs baseline
wilcoxon_results <- wilcoxon_results %>%
  left_join(metrics_overall %>% select(strategy, Overall_RMSLE), by = "strategy") %>%
  mutate(
    baseline_RMSLE = metrics_overall %>% filter(strategy == "baseline") %>% pull(Overall_RMSLE),
    delta_vs_baseline = Overall_RMSLE - baseline_RMSLE,
    delta_pct = 100 * delta_vs_baseline / baseline_RMSLE
  ) %>%
  arrange(Overall_RMSLE)

# Add baseline row
baseline_row <- data.frame(
  strategy = "baseline",
  p_value_raw = NA,
  statistic = NA,
  p_value_bonferroni = NA,
  Overall_RMSLE = metrics_overall %>% filter(strategy == "baseline") %>% pull(Overall_RMSLE),
  baseline_RMSLE = metrics_overall %>% filter(strategy == "baseline") %>% pull(Overall_RMSLE),
  delta_vs_baseline = 0,
  delta_pct = 0
)

# Combine with baseline at top
wilcoxon_full <- bind_rows(baseline_row, wilcoxon_results) %>%
  arrange(Overall_RMSLE)

# Create publication-ready table
table_for_article <- wilcoxon_full %>%
  mutate(
    Rank = row_number(),
    Strategy = case_when(
      strategy == "baseline" ~ "Baseline (simple)",
      strategy == "uncertainty_aware" ~ "Uncertainty-Aware",
      strategy == "expert_role" ~ "Expert Role",
      strategy == "comparative_anchoring" ~ "Comparative Anchoring",
      strategy == "few_shot" ~ "Few-Shot Learning",
      strategy == "chain_of_thought" ~ "Chain-of-Thought",
      strategy == "multi_step" ~ "Multi-Step Reasoning",
      TRUE ~ strategy
    ),
    Mean_RMSLE = round(Overall_RMSLE, 3),
    Delta_vs_Baseline = ifelse(is.na(delta_pct), "-", sprintf("%.1f%%", delta_pct)),
    pvalue = ifelse(is.na(p_value_bonferroni), "-", 
                       ifelse(p_value_bonferroni < 0.001, "<0.001", 
                              sprintf("%.3f", p_value_bonferroni)))
  ) %>%
  select(Rank, Strategy, Mean_RMSLE, Delta_vs_Baseline, pvalue)

cat("\n=== Table 2: Performance by Prompt Engineering Strategy ===\n\n")
cat(sprintf("%-5s %-25s %-12s %-15s %-10s\n", "Rank", "Strategy", "Mean RMSLE", "Delta vs Base", "p-value"))
cat(sprintf("%-5s %-25s %-12s %-15s %-10s\n", "-----", "-------------------------", "------------", "---------------", "----------"))
for (i in 1:nrow(table_for_article)) {
  cat(sprintf("%-5d %-25s %-12.3f %-15s %-10s\n", 
              table_for_article$Rank[i],
              table_for_article$Strategy[i],
              table_for_article$Mean_RMSLE[i],
              table_for_article$Delta_vs_Baseline[i],
              table_for_article$pvalue[i]))
}

cat("\n\nNotes:")
cat("\n- p-values from Wilcoxon signed-rank tests vs. baseline")
cat("\n- Bonferroni correction applied for multiple comparisons")
cat(sprintf("\n- Number of comparisons: %d\n", n_tests))

# ============================================================================
# RELATIVE IMPROVEMENT vs BASELINE
# ============================================================================

cat("\n=================================================================\n")
cat("RELATIVE IMPROVEMENT vs BASELINE\n")
cat("=================================================================\n\n")

baseline_metrics <- metrics_overall %>% filter(strategy == "baseline")

improvements <- metrics_overall %>%
  filter(strategy != "baseline") %>%
  mutate(
    RMSLE_improvement_pct = 100 * (baseline_metrics$Overall_RMSLE - Overall_RMSLE) / baseline_metrics$Overall_RMSLE,
    Accuracy_improvement_pp = Overall_Accuracy - baseline_metrics$Overall_Accuracy,
    Severe_reduction_pp = baseline_metrics$Overall_Severe - Overall_Severe
  ) %>%
  select(strategy, RMSLE_improvement_pct, Accuracy_improvement_pp, Severe_reduction_pp) %>%
  arrange(desc(RMSLE_improvement_pct))

print(improvements, n = Inf)

# Identify best strategy
best_strategy <- improvements$strategy[which.max(improvements$RMSLE_improvement_pct)]
best_improvement <- max(improvements$RMSLE_improvement_pct)

cat(sprintf("\n*** BEST STRATEGY: %s (%.2f%% RMSLE improvement) ***\n", 
            toupper(best_strategy), best_improvement))

# ============================================================================
# VISUALIZATIONS
# ============================================================================

output_dir <- "results/prompt_engineering/comparison_prompts"
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# 1. Overall RMSLE comparison
p1 <- ggplot(metrics_overall, aes(x = reorder(strategy, Overall_RMSLE), y = Overall_RMSLE)) +
  geom_col(aes(fill = strategy), show.legend = FALSE) +
  geom_text(aes(label = sprintf("%.3f", Overall_RMSLE)), hjust = -0.2, size = 3) +
  coord_flip() +
  labs(
    title = "Overall RMSLE by Prompt Strategy",
    subtitle = "Lower is better (macro-average across 4 nutrients)",
    x = "Prompt Strategy",
    y = "RMSLE"
  ) +
  theme_minimal() +
  theme(plot.title = element_text(face = "bold"))

ggsave(file.path(output_dir, "rmsle_by_strategy.png"), p1, width = 10, height = 6, dpi = 300)

# 2. Accuracy comparison
p2 <- ggplot(metrics_overall, aes(x = reorder(strategy, -Overall_Accuracy), y = Overall_Accuracy)) +
  geom_col(aes(fill = strategy), show.legend = FALSE) +
  geom_text(aes(label = sprintf("%.1f%%", Overall_Accuracy)), vjust = -0.5, size = 3) +
  labs(
    title = "Accuracy (±30%) by Prompt Strategy",
    subtitle = "Higher is better - percentage of predictions within ±30% of true value",
    x = "Prompt Strategy",
    y = "Accuracy (%)"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold"),
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

ggsave(file.path(output_dir, "accuracy_by_strategy.png"), p2, width = 10, height = 6, dpi = 300)

# 3. Multi-metric comparison
metrics_long <- metrics_overall %>%
  select(strategy, Overall_RMSLE, Overall_Accuracy, Overall_Severe) %>%
  pivot_longer(cols = -strategy, names_to = "metric", values_to = "value")

p3 <- ggplot(metrics_long, aes(x = strategy, y = value, fill = strategy)) +
  geom_col(show.legend = FALSE) +
  facet_wrap(~ metric, scales = "free_y", ncol = 1) +
  labs(
    title = "Multi-Metric Comparison Across Prompt Strategies",
    x = "Prompt Strategy",
    y = "Metric Value"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold"),
    axis.text.x = element_text(angle = 45, hjust = 1),
    strip.text = element_text(face = "bold")
  )

ggsave(file.path(output_dir, "multi_metric_comparison.png"), p3, width = 12, height = 10, dpi = 300)

# 4. Nutrient-specific heatmap
p4 <- ggplot(metrics_by_strategy_nutrient, 
             aes(x = nutrient, y = reorder(strategy, -RMSLE), fill = RMSLE)) +
  geom_tile(color = "white") +
  geom_text(aes(label = sprintf("%.2f", RMSLE)), color = "white", fontface = "bold") +
  scale_fill_gradient2(low = "darkgreen", mid = "orange", high = "darkred", 
                       midpoint = median(metrics_by_strategy_nutrient$RMSLE)) +
  labs(
    title = "RMSLE Heatmap: Strategies vs Nutrients",
    subtitle = "Darker green = better performance",
    x = "Nutrient",
    y = "Prompt Strategy"
  ) +
  theme_minimal() +
  theme(plot.title = element_text(face = "bold"))

ggsave(file.path(output_dir, "rmsle_heatmap.png"), p4, width = 10, height = 6, dpi = 300)

# 5. Model-specific performance by strategy
p5 <- ggplot(metrics_by_model_strategy, 
             aes(x = strategy, y = Overall_RMSLE, fill = model)) +
  geom_col(position = "dodge") +
  labs(
    title = "RMSLE by Strategy and Model",
    subtitle = "Comparing prompt effectiveness across different VLMs",
    x = "Prompt Strategy",
    y = "Overall RMSLE",
    fill = "Model"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold"),
    axis.text.x = element_text(angle = 45, hjust = 1),
    legend.position = "bottom"
  ) +
  guides(fill = guide_legend(nrow = 3))

ggsave(file.path(output_dir, "rmsle_by_strategy_and_model.png"), p5, width = 14, height = 8, dpi = 300)

# 6. Best strategy per model
best_per_model <- metrics_by_model_strategy %>%
  group_by(model) %>%
  slice_min(Overall_RMSLE, n = 1) %>%
  ungroup()

p6 <- ggplot(best_per_model, 
             aes(x = reorder(model, Overall_RMSLE), y = Overall_RMSLE, fill = strategy)) +
  geom_col() +
  geom_text(aes(label = strategy), angle = 90, hjust = 1.1, vjust = 0.5, size = 3, color = "white") +
  coord_flip() +
  labs(
    title = "Best Prompt Strategy per Model",
    subtitle = "Each model may respond differently to prompt engineering",
    x = "Model",
    y = "Best Overall RMSLE Achieved",
    fill = "Best Strategy"
  ) +
  theme_minimal() +
  theme(plot.title = element_text(face = "bold"))

ggsave(file.path(output_dir, "best_strategy_per_model.png"), p6, width = 12, height = 8, dpi = 300)

# ============================================================================
# STATISTICAL TESTS: BEST STRATEGY VS BASELINE PER MODEL
# ============================================================================

cat("\n=================================================================\n")
cat("STATISTICAL TESTS: BEST STRATEGY VS BASELINE PER MODEL\n")
cat("=================================================================\n\n")

# Function to calculate Cliff's delta
calculate_cliffs_delta <- function(x, y) {
  n1 <- length(x)
  n2 <- length(y)
  comparisons <- outer(x, y, "-")
  delta <- (sum(comparisons > 0) - sum(comparisons < 0)) / (n1 * n2)
  return(delta)
}

# Function to interpret Cliff's delta
interpret_cliffs_delta <- function(delta) {
  abs_delta <- abs(delta)
  if (abs_delta < 0.147) return("negligible")
  if (abs_delta < 0.33) return("small")
  if (abs_delta < 0.474) return("medium")
  return("large")
}

# Prepare data: get RMSLE per dish for each model-strategy combination
# Extract dish_id from picture name and calculate per-dish RMSLE
merged_with_dish <- merged %>%
  mutate(dish_id = gsub("_.*$", "", picture))  # Extract dish_XXX from picture name

rmsle_per_dish <- merged_with_dish %>%
  group_by(model, strategy, dish_id) %>%
  summarise(
    dish_RMSLE = calculate_rmsle(
      c(kcal_pred, carbs_pred, proteins_pred, fat_pred),
      c(kcal_true, carbs_true, proteins_true, fat_true)
    ),
    .groups = 'drop'
  )

# Calculate tests for each model
best_per_model_stats <- best_per_model %>%
  select(model, best_strategy = strategy, best_RMSLE = Overall_RMSLE)

# Get baseline RMSLE for each model
baseline_per_model <- metrics_by_model_strategy %>%
  filter(strategy == "baseline") %>%
  select(model, baseline_RMSLE = Overall_RMSLE)

# Merge
best_per_model_stats <- best_per_model_stats %>%
  left_join(baseline_per_model, by = "model") %>%
  mutate(
    delta_pct = 100 * (best_RMSLE - baseline_RMSLE) / baseline_RMSLE
  )

# Perform statistical tests for models where best strategy != baseline
statistical_results <- list()

for (i in 1:nrow(best_per_model_stats)) {
  model_name <- best_per_model_stats$model[i]
  best_strat <- best_per_model_stats$best_strategy[i]
  
  if (best_strat == "baseline") {
    # No test needed
    statistical_results[[i]] <- tibble(
      model = model_name,
      p_value = NA,
      cliffs_delta = NA,
      effect_size = "baseline",
      significant = "N/A"
    )
  } else {
    # Get RMSLE per dish for best strategy and baseline
    best_rmsle <- rmsle_per_dish %>%
      filter(model == model_name, strategy == best_strat) %>%
      pull(dish_RMSLE)
    
    baseline_rmsle <- rmsle_per_dish %>%
      filter(model == model_name, strategy == "baseline") %>%
      pull(dish_RMSLE)
    
    # Wilcoxon signed-rank test (paired)
    if (length(best_rmsle) > 0 && length(baseline_rmsle) > 0) {
      test_result <- wilcox.test(best_rmsle, baseline_rmsle, 
                                 paired = TRUE, 
                                 alternative = "two.sided")
      
      # Cliff's delta
      delta <- calculate_cliffs_delta(best_rmsle, baseline_rmsle)
      effect <- interpret_cliffs_delta(delta)
      
      statistical_results[[i]] <- tibble(
        model = model_name,
        p_value = test_result$p.value,
        cliffs_delta = delta,
        effect_size = effect,
        significant = ifelse(test_result$p.value < 0.05, "Yes", "No")
      )
    } else {
      statistical_results[[i]] <- tibble(
        model = model_name,
        p_value = NA,
        cliffs_delta = NA,
        effect_size = "insufficient_data",
        significant = "N/A"
      )
    }
  }
}

# Combine results
stats_df <- bind_rows(statistical_results)

# Merge with best_per_model_stats
best_per_model_with_stats <- best_per_model_stats %>%
  left_join(stats_df, by = "model") %>%
  arrange(best_RMSLE)

# Create formatted table for article
best_per_model_article <- best_per_model_with_stats %>%
  mutate(
    Model_short = case_when(
      grepl("gpt-5", model) ~ "GPT-5-chat",
      grepl("gpt-4.1", model) ~ "GPT-4.1",
      grepl("gpt-4o", model) ~ "GPT-4o",
      grepl("claude-3.7", model) ~ "Claude 3.7 Sonnet",
      grepl("opus-4", model) ~ "Claude Opus-4",
      grepl("gemini-2.5", model) ~ "Gemini 2.5 Flash",
      grepl("gemini-2.0", model) ~ "Gemini 2.0 Flash",
      grepl("qwen", model) ~ "Qwen 2.5-VL-32B",
      grepl("pixtral", model) ~ "Pixtral-12B",
      TRUE ~ model
    ),
    Strategy_label = case_when(
      best_strategy == "baseline" ~ "Baseline",
      best_strategy == "uncertainty_aware" ~ "Uncertainty-Aware",
      best_strategy == "expert_role" ~ "Expert Role",
      best_strategy == "comparative_anchoring" ~ "Comparative Anchoring",
      best_strategy == "few_shot" ~ "Few-Shot",
      best_strategy == "chain_of_thought" ~ "Chain-of-Thought",
      best_strategy == "multi_step" ~ "Multi-Step",
      TRUE ~ best_strategy
    ),
    Delta_formatted = sprintf("%.1f%%", delta_pct),
    p_value_formatted = ifelse(is.na(p_value), "—",
                               ifelse(p_value < 0.001, "<0.001",
                                     sprintf("%.3f", p_value))),
    Effect_size_formatted = ifelse(is.na(effect_size) | effect_size == "baseline", "—", effect_size)
  ) %>%
  select(Model = Model_short, 
         Best_Strategy = Strategy_label,
         RMSLE = best_RMSLE,
         Delta_vs_Baseline = Delta_formatted,
         Baseline_RMSLE = baseline_RMSLE,
         p_value = p_value_formatted,
         Effect_Size = Effect_size_formatted)

# Print table
cat("\n=== Table: Best Strategy per Model with Statistical Tests ===\n\n")
print(best_per_model_article, n = Inf)

cat("\n\nNotes:")
cat("\n- p-values from Wilcoxon signed-rank tests (paired, per-dish comparison)")
cat("\n- Effect size = Cliff's delta (negligible: |δ| < 0.147, small: 0.147-0.330, medium: 0.330-0.474, large: ≥0.474)")
cat("\n- '—' indicates baseline is the best strategy (no test needed)\n\n")

# Save
write.csv(best_per_model_with_stats, 
          file.path(output_dir, "best_strategy_per_model_with_stats.csv"), 
          row.names = FALSE)

write.csv(best_per_model_article, 
          file.path(output_dir, "table3_best_strategy_per_model.csv"), 
          row.names = FALSE)

# ============================================================================
# SAVE DETAILED RESULTS
# ============================================================================

write.csv(metrics_overall, 
          file.path(output_dir, "metrics_overall.csv"), 
          row.names = FALSE)

write.csv(metrics_by_strategy_nutrient, 
          file.path(output_dir, "metrics_by_strategy_nutrient.csv"), 
          row.names = FALSE)

write.csv(metrics_by_model_strategy, 
          file.path(output_dir, "metrics_by_model_strategy.csv"), 
          row.names = FALSE)

write.csv(metrics_by_model_strategy_nutrient, 
          file.path(output_dir, "metrics_by_model_strategy_nutrient.csv"), 
          row.names = FALSE)

write.csv(improvements, 
          file.path(output_dir, "improvements_vs_baseline.csv"), 
          row.names = FALSE)

write.csv(best_per_model, 
          file.path(output_dir, "best_strategy_per_model.csv"), 
          row.names = FALSE)

# Save statistical test results
write.csv(wilcoxon_full, 
          file.path(output_dir, "wilcoxon_tests_full.csv"), 
          row.names = FALSE)

write.csv(table_for_article, 
          file.path(output_dir, "table2_for_article.csv"), 
          row.names = FALSE)

cat("\n=================================================================\n")
cat("OUTPUTS SAVED\n")
cat("=================================================================\n")
cat("\nCSV Files:\n")
cat(sprintf("  - %s\n", file.path(output_dir, "metrics_overall.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "metrics_by_strategy_nutrient.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "metrics_by_model_strategy.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "metrics_by_model_strategy_nutrient.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "improvements_vs_baseline.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "best_strategy_per_model.csv")))
cat(sprintf("  - %s\n", file.path(output_dir, "wilcoxon_tests_full.csv")))
cat(sprintf("  - %s (READY FOR PUBLICATION)\n", file.path(output_dir, "table2_for_article.csv")))
cat("\nVisualizations:\n")
cat(sprintf("  - %s\n", file.path(output_dir, "rmsle_by_strategy.png")))
cat(sprintf("  - %s\n", file.path(output_dir, "accuracy_by_strategy.png")))
cat(sprintf("  - %s\n", file.path(output_dir, "multi_metric_comparison.png")))
cat(sprintf("  - %s\n", file.path(output_dir, "rmsle_heatmap.png")))
cat(sprintf("  - %s\n", file.path(output_dir, "rmsle_by_strategy_and_model.png")))
cat(sprintf("  - %s\n", file.path(output_dir, "best_strategy_per_model.png")))

cat("\n=================================================================\n")
cat("RECOMMENDATION\n")
cat("=================================================================\n")
cat(sprintf("\nImplement '%s' strategy in production pipeline.\n", best_strategy))
cat(sprintf("Expected improvement: %.2f%% reduction in RMSLE\n", best_improvement))
cat(sprintf("Baseline accuracy: %.1f%% → New accuracy: %.1f%%\n", 
            baseline_metrics$Overall_Accuracy,
            metrics_overall %>% filter(strategy == best_strategy) %>% pull(Overall_Accuracy)))
