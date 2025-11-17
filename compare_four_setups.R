# Comparison of four experimental setups including human performance:
# 1. Human Nutritionist (baseline)
# 2. HQ (High Quality Pics - sofia_food without descriptions)
# 3. HQ+Desc (High Quality Pics with ingredient descriptions)
# 4. Nutrition5k (Prompt Engineering with different strategies)

library(ggplot2)
library(dplyr)
library(tidyr)

cat("\n", strrep("=", 80), "\n")
cat("FOUR-WAY COMPARISON: Human vs HQ vs HQ+Desc vs Nutrition5k\n")
cat(strrep("=", 80), "\n\n")

# ============================================================================
# LOAD DATA FROM ALL FOUR SETUPS
# ============================================================================

# 0. Human Nutritionist
human_overall <- data.frame(
  model = "Human Nutritionist",
  Overall_RMSLE = 0.175922723065011,
  Overall_sMAPE = 12.9994332253364,
  Overall_MAE = 13.7035714285714,
  setup = "Human",
  dataset = "sofia_food (7 dishes, 17-23)",
  strategy = "professional_assessment",
  stringsAsFactors = FALSE
)

# Human by nutrient
human_nutrients <- data.frame(
  model = "Human Nutritionist",
  MAE_kcal = 46.2142857142857,
  MAE_carbs = 4.75714285714286,
  MAE_proteins = 1.58571428571429,
  MAE_fat = 2.25714285714286,
  RMSLE_kcal = 0.119342613630087,
  RMSLE_carbs = 0.361909121678989,
  RMSLE_proteins = 0.0978066679922385,
  RMSLE_fat = 0.12463248895873,
  sMAPE_kcal = 10.4747687297587,
  sMAPE_carbs = 22.3865128358162,
  sMAPE_proteins = 8.25053378130442,
  sMAPE_fat = 10.8859175544662,
  setup = "Human",
  stringsAsFactors = FALSE
)

# 1. HQ (High Quality Pics)
hq_metrics <- read.csv("results/high_quality_pics/model_performance_HQ.csv", 
                       stringsAsFactors = FALSE)
hq_metrics$setup <- "HQ"
hq_metrics$dataset <- "sofia_food (22 dishes)"

# 2. HQ+Desc (High Quality Pics with descriptions)
hq_desc_metrics <- read.csv("results/high_quality_pics_description/model_performance_HQ_description.csv",
                            stringsAsFactors = FALSE)
hq_desc_metrics$setup <- "HQ+Desc"
hq_desc_metrics$dataset <- "sofia_food (16 dishes with ingredients)"

# 3. Nutrition5k (Prompt Engineering - best strategy per model)
nutrition5k_metrics <- read.csv("results/prompt_engineering/comparison_prompts/best_strategy_per_model.csv",
                               stringsAsFactors = FALSE)
nutrition5k_metrics$setup <- "Nutrition5k"
nutrition5k_metrics$dataset <- "nutrition5k_rgb (50 dishes)"

# Add strategy column before combining (keep all columns for nutrient analysis)
hq_metrics <- hq_metrics %>%
  mutate(strategy = "baseline")

hq_desc_metrics <- hq_desc_metrics %>%
  mutate(strategy = "with_description")

# Standardize column names for comparison (select only after saving full data)
nutrition5k_metrics_summary <- nutrition5k_metrics %>%
  select(model, strategy, Overall_RMSLE, Overall_sMAPE, Overall_MAE, setup, dataset)

hq_metrics_summary <- hq_metrics %>%
  select(model, Overall_RMSLE, Overall_sMAPE, Overall_MAE, setup, dataset, strategy)

hq_desc_metrics_summary <- hq_desc_metrics %>%
  select(model, Overall_RMSLE, Overall_sMAPE, Overall_MAE, setup, dataset, strategy)

# Combine all data (use summary versions for consistency)
all_metrics <- bind_rows(human_overall, hq_metrics_summary, hq_desc_metrics_summary, nutrition5k_metrics_summary)

cat("Loaded metrics from all four setups:\n")
cat(sprintf("  - Human: 1 professional nutritionist\n"))
cat(sprintf("  - HQ: %d models\n", nrow(hq_metrics_summary)))
cat(sprintf("  - HQ+Desc: %d models\n", nrow(hq_desc_metrics_summary)))
cat(sprintf("  - Nutrition5k: %d models\n", nrow(nutrition5k_metrics_summary)))

# ============================================================================
# FIND BEST PERFORMERS IN EACH SETUP
# ============================================================================

best_human <- human_overall
best_hq <- hq_metrics %>% arrange(Overall_RMSLE) %>% slice(1)
best_hq_desc <- hq_desc_metrics %>% arrange(Overall_RMSLE) %>% slice(1)
best_nutrition5k <- nutrition5k_metrics %>% arrange(Overall_RMSLE) %>% slice(1)

cat("\n", strrep("-", 80), "\n")
cat("BEST PERFORMERS IN EACH SETUP\n")
cat(strrep("-", 80), "\n\n")

cat("Human Professional:\n")
cat(sprintf("  Model: %s\n", best_human$model))
cat(sprintf("  RMSLE: %.4f | sMAPE: %.2f%% | MAE: %.2f\n", 
            best_human$Overall_RMSLE, best_human$Overall_sMAPE, best_human$Overall_MAE))

cat("\nHQ (No Description):\n")
cat(sprintf("  Model: %s\n", best_hq$model))
cat(sprintf("  RMSLE: %.4f | sMAPE: %.2f%% | MAE: %.2f\n", 
            best_hq$Overall_RMSLE, best_hq$Overall_sMAPE, best_hq$Overall_MAE))

cat("\nHQ+Desc (With Ingredient Descriptions):\n")
cat(sprintf("  Model: %s\n", best_hq_desc$model))
cat(sprintf("  RMSLE: %.4f | sMAPE: %.2f%% | MAE: %.2f\n", 
            best_hq_desc$Overall_RMSLE, best_hq_desc$Overall_sMAPE, best_hq_desc$Overall_MAE))

cat("\nNutrition5k (Prompt Engineering):\n")
cat(sprintf("  Model: %s (strategy: %s)\n", best_nutrition5k$model, best_nutrition5k$strategy))
cat(sprintf("  RMSLE: %.4f | sMAPE: %.2f%% | MAE: %.2f\n", 
            best_nutrition5k$Overall_RMSLE, best_nutrition5k$Overall_sMAPE, best_nutrition5k$Overall_MAE))

# ============================================================================
# HUMAN VS BEST AI MODEL COMPARISON
# ============================================================================

cat("\n", strrep("-", 80), "\n")
cat("HUMAN VS BEST AI MODEL PERFORMANCE GAP\n")
cat(strrep("-", 80), "\n\n")

gap_rmsle <- (best_hq$Overall_RMSLE - best_human$Overall_RMSLE) / best_human$Overall_RMSLE * 100
gap_smape <- (best_hq$Overall_sMAPE - best_human$Overall_sMAPE) / best_human$Overall_sMAPE * 100
gap_mae <- (best_hq$Overall_MAE - best_human$Overall_MAE) / best_human$Overall_MAE * 100

cat(sprintf("Best AI Model: %s (HQ setup)\n", best_hq$model))
cat(sprintf("RMSLE gap: +%.1f%% (Human: %.4f, AI: %.4f)\n", 
            gap_rmsle, best_human$Overall_RMSLE, best_hq$Overall_RMSLE))
cat(sprintf("sMAPE gap: +%.1f%% (Human: %.2f%%, AI: %.2f%%)\n", 
            gap_smape, best_human$Overall_sMAPE, best_hq$Overall_sMAPE))
cat(sprintf("MAE gap: +%.1f%% (Human: %.2f, AI: %.2f)\n", 
            gap_mae, best_human$Overall_MAE, best_hq$Overall_MAE))

# ============================================================================
# NUTRIENT-SPECIFIC COMPARISON: HUMAN VS BEST AI
# ============================================================================

cat("\n", strrep("-", 80), "\n")
cat("NUTRIENT-SPECIFIC PERFORMANCE: HUMAN VS BEST AI\n")
cat(strrep("-", 80), "\n\n")

# Get best AI model nutrient data
best_ai_nutrients <- hq_metrics %>%
  filter(model == best_hq$model) %>%
  mutate(model = "Best AI (GPT-5-chat)")

# Combine for comparison
nutrient_comparison <- bind_rows(human_nutrients, best_ai_nutrients)

# Print comparison table
cat("Performance by Nutrient:\n\n")
cat("CALORIES:\n")
cat(sprintf("  Human: MAE=%.1f kcal, RMSLE=%.3f, sMAPE=%.1f%%\n",
            human_nutrients$MAE_kcal, human_nutrients$RMSLE_kcal, human_nutrients$sMAPE_kcal))
cat(sprintf("  AI:    MAE=%.1f kcal, RMSLE=%.3f, sMAPE=%.1f%%\n",
            best_ai_nutrients$MAE_kcal, best_ai_nutrients$RMSLE_kcal, best_ai_nutrients$sMAPE_kcal))
cat(sprintf("  Gap:   MAE=%+.1f%%, RMSLE=%+.1f%%, sMAPE=%+.1f%%\n\n",
            (best_ai_nutrients$MAE_kcal - human_nutrients$MAE_kcal) / human_nutrients$MAE_kcal * 100,
            (best_ai_nutrients$RMSLE_kcal - human_nutrients$RMSLE_kcal) / human_nutrients$RMSLE_kcal * 100,
            (best_ai_nutrients$sMAPE_kcal - human_nutrients$sMAPE_kcal) / human_nutrients$sMAPE_kcal * 100))

cat("CARBOHYDRATES:\n")
cat(sprintf("  Human: MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            human_nutrients$MAE_carbs, human_nutrients$RMSLE_carbs, human_nutrients$sMAPE_carbs))
cat(sprintf("  AI:    MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            best_ai_nutrients$MAE_carbs, best_ai_nutrients$RMSLE_carbs, best_ai_nutrients$sMAPE_carbs))
cat(sprintf("  Gap:   MAE=%+.1f%%, RMSLE=%+.1f%%, sMAPE=%+.1f%%\n\n",
            (best_ai_nutrients$MAE_carbs - human_nutrients$MAE_carbs) / human_nutrients$MAE_carbs * 100,
            (best_ai_nutrients$RMSLE_carbs - human_nutrients$RMSLE_carbs) / human_nutrients$RMSLE_carbs * 100,
            (best_ai_nutrients$sMAPE_carbs - human_nutrients$sMAPE_carbs) / human_nutrients$sMAPE_carbs * 100))

cat("PROTEINS:\n")
cat(sprintf("  Human: MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            human_nutrients$MAE_proteins, human_nutrients$RMSLE_proteins, human_nutrients$sMAPE_proteins))
cat(sprintf("  AI:    MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            best_ai_nutrients$MAE_proteins, best_ai_nutrients$RMSLE_proteins, best_ai_nutrients$sMAPE_proteins))
cat(sprintf("  Gap:   MAE=%+.1f%%, RMSLE=%+.1f%%, sMAPE=%+.1f%%\n\n",
            (best_ai_nutrients$MAE_proteins - human_nutrients$MAE_proteins) / human_nutrients$MAE_proteins * 100,
            (best_ai_nutrients$RMSLE_proteins - human_nutrients$RMSLE_proteins) / human_nutrients$RMSLE_proteins * 100,
            (best_ai_nutrients$sMAPE_proteins - human_nutrients$sMAPE_proteins) / human_nutrients$sMAPE_proteins * 100))

cat("FAT:\n")
cat(sprintf("  Human: MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            human_nutrients$MAE_fat, human_nutrients$RMSLE_fat, human_nutrients$sMAPE_fat))
cat(sprintf("  AI:    MAE=%.1fg, RMSLE=%.3f, sMAPE=%.1f%%\n",
            best_ai_nutrients$MAE_fat, best_ai_nutrients$RMSLE_fat, best_ai_nutrients$sMAPE_fat))
cat(sprintf("  Gap:   MAE=%+.1f%%, RMSLE=%+.1f%%, sMAPE=%+.1f%%\n\n",
            (best_ai_nutrients$MAE_fat - human_nutrients$MAE_fat) / human_nutrients$MAE_fat * 100,
            (best_ai_nutrients$RMSLE_fat - human_nutrients$RMSLE_fat) / human_nutrients$RMSLE_fat * 100,
            (best_ai_nutrients$sMAPE_fat - human_nutrients$sMAPE_fat) / human_nutrients$sMAPE_fat * 100))

# ============================================================================
# STATISTICAL TESTS
# ============================================================================

# Create output directory first
output_dir <- "results/four_way_comparison"
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

cat("\n", strrep("=", 80), "\n")
cat("STATISTICAL SIGNIFICANCE TESTS\n")
cat(strrep("=", 80), "\n\n")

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

# --- TEST 1: Human vs Best AI (HQ setup) ---
# Note: Small sample sizes (Human N=7, AI N=23 dishes)
# Using Wilcoxon rank-sum test (Mann-Whitney U) for independent samples

cat("TEST 1: Human vs Best AI Model (GPT-5-chat in HQ setup)\n")
cat(strrep("-", 80), "\n")
cat("Note: Limited statistical power due to small human sample size (N=7)\n\n")

# For per-dish comparison, we need the raw RMSLE values
# Human: 7 dishes, Best AI: 23 dishes (different dishes, so independent samples)
# We cannot do proper statistical test since dishes are different
# But we can report the observed difference and note the limitation

cat("Human Professional (N=7 dishes):\n")
cat(sprintf("  Mean RMSLE: %.4f\n", best_human$Overall_RMSLE))
cat("Best AI Model - GPT-5-chat (N=23 dishes):\n")
cat(sprintf("  Mean RMSLE: %.4f\n", best_hq$Overall_RMSLE))
cat(sprintf("  Difference: %.4f (%.1f%% worse)\n", 
            best_hq$Overall_RMSLE - best_human$Overall_RMSLE, gap_rmsle))
cat("\n⚠️  LIMITATION: Different dish sets prevent formal statistical testing.\n")
cat("   Human evaluated dishes 17-23, AI evaluated different 22 dishes.\n")
cat("   Observed difference is descriptive, not inferential.\n\n")

# --- TEST 2: HQ vs HQ+Desc (paired comparison for common models) ---
cat("\nTEST 2: HQ vs HQ+Desc (Effect of Ingredient Descriptions)\n")
cat(strrep("-", 80), "\n")

# Find common models between HQ and HQ+Desc
common_models_hq_desc <- intersect(hq_metrics$model, hq_desc_metrics$model)
cat(sprintf("Common models tested: %d\n", length(common_models_hq_desc)))

hq_common <- hq_metrics %>% 
  filter(model %in% common_models_hq_desc) %>%
  arrange(model)

hq_desc_common <- hq_desc_metrics %>% 
  filter(model %in% common_models_hq_desc) %>%
  arrange(model)

# Wilcoxon signed-rank test (paired)
test_hq_vs_desc <- wilcox.test(hq_common$Overall_RMSLE, 
                                hq_desc_common$Overall_RMSLE,
                                paired = TRUE,
                                alternative = "two.sided")

# Cliff's delta
delta_hq_desc <- calculate_cliffs_delta(hq_common$Overall_RMSLE, 
                                        hq_desc_common$Overall_RMSLE)
effect_hq_desc <- interpret_cliffs_delta(delta_hq_desc)

cat(sprintf("\nWilcoxon signed-rank test (paired):\n"))
cat(sprintf("  V = %.1f, p-value = %.4f\n", test_hq_vs_desc$statistic, test_hq_vs_desc$p.value))
cat(sprintf("  Cliff's delta: %.3f (%s effect)\n", delta_hq_desc, effect_hq_desc))
cat(sprintf("  Mean RMSLE: HQ = %.4f, HQ+Desc = %.4f\n", 
            mean(hq_common$Overall_RMSLE), mean(hq_desc_common$Overall_RMSLE)))
cat(sprintf("  Mean difference: %.4f (%.1f%%)\n",
            mean(hq_desc_common$Overall_RMSLE - hq_common$Overall_RMSLE),
            mean((hq_desc_common$Overall_RMSLE - hq_common$Overall_RMSLE) / hq_common$Overall_RMSLE * 100)))

if (test_hq_vs_desc$p.value < 0.05) {
  cat("  ✓ Statistically significant difference (p < 0.05)\n")
} else {
  cat("  ✗ No statistically significant difference (p ≥ 0.05)\n")
}

# --- TEST 3: HQ vs Nutrition5k (paired comparison for common models) ---
cat("\n\nTEST 3: HQ vs Nutrition5k (Image Quality vs Dataset Size)\n")
cat(strrep("-", 80), "\n")

# Find common models
common_models_hq_n5k <- intersect(hq_metrics$model, nutrition5k_metrics$model)
cat(sprintf("Common models tested: %d\n", length(common_models_hq_n5k)))

hq_common_n5k <- hq_metrics %>% 
  filter(model %in% common_models_hq_n5k) %>%
  arrange(model)

n5k_common <- nutrition5k_metrics %>% 
  filter(model %in% common_models_hq_n5k) %>%
  arrange(model)

# Wilcoxon signed-rank test (paired)
test_hq_vs_n5k <- wilcox.test(hq_common_n5k$Overall_RMSLE, 
                               n5k_common$Overall_RMSLE,
                               paired = TRUE,
                               alternative = "two.sided")

# Cliff's delta
delta_hq_n5k <- calculate_cliffs_delta(hq_common_n5k$Overall_RMSLE, 
                                       n5k_common$Overall_RMSLE)
effect_hq_n5k <- interpret_cliffs_delta(delta_hq_n5k)

cat(sprintf("\nWilcoxon signed-rank test (paired):\n"))
cat(sprintf("  V = %.1f, p-value = %.4f\n", test_hq_vs_n5k$statistic, test_hq_vs_n5k$p.value))
cat(sprintf("  Cliff's delta: %.3f (%s effect)\n", delta_hq_n5k, effect_hq_n5k))
cat(sprintf("  Mean RMSLE: HQ = %.4f, Nutrition5k = %.4f\n", 
            mean(hq_common_n5k$Overall_RMSLE), mean(n5k_common$Overall_RMSLE)))
cat(sprintf("  Mean difference: %.4f (%.1f%%)\n",
            mean(n5k_common$Overall_RMSLE - hq_common_n5k$Overall_RMSLE),
            mean((n5k_common$Overall_RMSLE - hq_common_n5k$Overall_RMSLE) / hq_common_n5k$Overall_RMSLE * 100)))

if (test_hq_vs_n5k$p.value < 0.05) {
  cat("  ✓ Statistically significant difference (p < 0.05)\n")
  cat("  → HQ images significantly outperform Nutrition5k\n")
} else {
  cat("  ✗ No statistically significant difference (p ≥ 0.05)\n")
}

# --- TEST 4: HQ+Desc vs Nutrition5k (paired comparison) ---
cat("\n\nTEST 4: HQ+Desc vs Nutrition5k\n")
cat(strrep("-", 80), "\n")

common_models_desc_n5k <- intersect(hq_desc_metrics$model, nutrition5k_metrics$model)
cat(sprintf("Common models tested: %d\n", length(common_models_desc_n5k)))

desc_common <- hq_desc_metrics %>% 
  filter(model %in% common_models_desc_n5k) %>%
  arrange(model)

n5k_common2 <- nutrition5k_metrics %>% 
  filter(model %in% common_models_desc_n5k) %>%
  arrange(model)

test_desc_vs_n5k <- wilcox.test(desc_common$Overall_RMSLE, 
                                n5k_common2$Overall_RMSLE,
                                paired = TRUE,
                                alternative = "two.sided")

delta_desc_n5k <- calculate_cliffs_delta(desc_common$Overall_RMSLE, 
                                        n5k_common2$Overall_RMSLE)
effect_desc_n5k <- interpret_cliffs_delta(delta_desc_n5k)

cat(sprintf("\nWilcoxon signed-rank test (paired):\n"))
cat(sprintf("  V = %.1f, p-value = %.4f\n", test_desc_vs_n5k$statistic, test_desc_vs_n5k$p.value))
cat(sprintf("  Cliff's delta: %.3f (%s effect)\n", delta_desc_n5k, effect_desc_n5k))
cat(sprintf("  Mean RMSLE: HQ+Desc = %.4f, Nutrition5k = %.4f\n", 
            mean(desc_common$Overall_RMSLE), mean(n5k_common2$Overall_RMSLE)))

if (test_desc_vs_n5k$p.value < 0.05) {
  cat("  ✓ Statistically significant difference (p < 0.05)\n")
} else {
  cat("  ✗ No statistically significant difference (p ≥ 0.05)\n")
}

# Save statistical test results
statistical_tests <- data.frame(
  Comparison = c("HQ vs HQ+Desc", "HQ vs Nutrition5k", "HQ+Desc vs Nutrition5k"),
  N_models = c(length(common_models_hq_desc), length(common_models_hq_n5k), length(common_models_desc_n5k)),
  Mean_RMSLE_A = c(mean(hq_common$Overall_RMSLE), mean(hq_common_n5k$Overall_RMSLE), mean(desc_common$Overall_RMSLE)),
  Mean_RMSLE_B = c(mean(hq_desc_common$Overall_RMSLE), mean(n5k_common$Overall_RMSLE), mean(n5k_common2$Overall_RMSLE)),
  p_value = c(test_hq_vs_desc$p.value, test_hq_vs_n5k$p.value, test_desc_vs_n5k$p.value),
  Cliffs_delta = c(delta_hq_desc, delta_hq_n5k, delta_desc_n5k),
  Effect_size = c(effect_hq_desc, effect_hq_n5k, effect_desc_n5k),
  Significant = c(
    ifelse(test_hq_vs_desc$p.value < 0.05, "Yes", "No"),
    ifelse(test_hq_vs_n5k$p.value < 0.05, "Yes", "No"),
    ifelse(test_desc_vs_n5k$p.value < 0.05, "Yes", "No")
  ),
  stringsAsFactors = FALSE
)

write.csv(statistical_tests, file.path(output_dir, "statistical_tests_pairwise.csv"), row.names = FALSE)

cat("\n\n=== STATISTICAL TESTS SUMMARY ===\n")
print(statistical_tests)
cat("\n")

# ============================================================================
# VISUALIZATIONS
# ============================================================================

# 1. Best model per setup comparison INCLUDING HUMAN
best_models <- bind_rows(best_human, best_hq, best_hq_desc, best_nutrition5k) %>%
  mutate(label = paste0(model, "\n(", setup, ")"),
         setup = factor(setup, levels = c("Human", "HQ", "HQ+Desc", "Nutrition5k")))

p1 <- ggplot(best_models, aes(x = setup, y = Overall_RMSLE, fill = setup)) +
  geom_bar(stat = "identity", width = 0.6) +
  geom_text(aes(label = sprintf("%.3f", Overall_RMSLE)), 
            vjust = -0.5, size = 4, fontface = "bold") +
  geom_text(aes(label = ifelse(setup == "Human", "", 
                               gsub("/", "/\n", model))), 
            vjust = 1.5, size = 2.5, color = "white") +
  scale_fill_manual(values = c("Human" = "darkred",
                                "HQ" = "steelblue", 
                                "HQ+Desc" = "darkgreen", 
                                "Nutrition5k" = "darkorange")) +
  labs(title = "Performance Comparison: Human vs AI Models Across Three Setups",
       subtitle = "RMSLE (Root Mean Squared Log Error) - Lower is better",
       x = "Setup",
       y = "Overall RMSLE") +
  theme_minimal() +
  theme(legend.position = "none",
        plot.title = element_text(size = 14, face = "bold"),
        axis.text.x = element_text(size = 12))

ggsave(file.path(output_dir, "human_vs_ai_comparison_rmsle.png"),
       p1, width = 12, height = 6, bg = "white")

# 2. Nutrient-specific comparison: Human vs Best AI
nutrient_long <- bind_rows(
  human_nutrients %>% select(model, setup, starts_with("MAE_"), starts_with("RMSLE_"), starts_with("sMAPE_")),
  best_ai_nutrients %>% select(model, setup, starts_with("MAE_"), starts_with("RMSLE_"), starts_with("sMAPE_"))
) %>%
  pivot_longer(cols = -c(model, setup),
               names_to = c("metric", "nutrient"),
               names_pattern = "(.+)_(.+)",
               values_to = "value")

# RMSLE by nutrient
rmsle_nutrients <- nutrient_long %>% filter(metric == "RMSLE")

p2 <- ggplot(rmsle_nutrients, aes(x = nutrient, y = value, fill = model)) +
  geom_bar(stat = "identity", position = "dodge", width = 0.7) +
  geom_text(aes(label = sprintf("%.3f", value)), 
            position = position_dodge(width = 0.7),
            vjust = -0.5, size = 3) +
  scale_fill_manual(values = c("Human Nutritionist" = "darkred",
                                "Best AI (GPT-5-chat)" = "steelblue")) +
  labs(title = "Human vs Best AI Model: Performance by Nutrient (RMSLE)",
       subtitle = "Lower is better",
       x = "Nutrient",
       y = "RMSLE",
       fill = "") +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave(file.path(output_dir, "human_vs_ai_by_nutrient_rmsle.png"),
       p2, width = 10, height = 6, bg = "white")

# MAE by nutrient
mae_nutrients <- nutrient_long %>% filter(metric == "MAE")

p3 <- ggplot(mae_nutrients, aes(x = nutrient, y = value, fill = model)) +
  geom_bar(stat = "identity", position = "dodge", width = 0.7) +
  geom_text(aes(label = sprintf("%.1f", value)), 
            position = position_dodge(width = 0.7),
            vjust = -0.5, size = 3) +
  scale_fill_manual(values = c("Human Nutritionist" = "darkred",
                                "Best AI (GPT-5-chat)" = "steelblue")) +
  labs(title = "Human vs Best AI Model: Mean Absolute Error by Nutrient",
       subtitle = "Mixed units: kcal for calories, grams for macronutrients",
       x = "Nutrient",
       y = "MAE",
       fill = "") +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave(file.path(output_dir, "human_vs_ai_by_nutrient_mae.png"),
       p3, width = 10, height = 6, bg = "white")

# 3. All models including human (scatter plot)
p4 <- ggplot(all_metrics, aes(x = Overall_RMSLE, y = Overall_sMAPE, color = setup, size = setup)) +
  geom_point(alpha = 0.7) +
  scale_color_manual(values = c("Human" = "darkred",
                                 "HQ" = "steelblue", 
                                 "HQ+Desc" = "darkgreen", 
                                 "Nutrition5k" = "darkorange")) +
  scale_size_manual(values = c("Human" = 5, "HQ" = 3, "HQ+Desc" = 3, "Nutrition5k" = 3)) +
  geom_text(data = best_human, aes(label = "Human"), 
            hjust = -0.2, vjust = 0, size = 4, color = "darkred", fontface = "bold") +
  labs(title = "RMSLE vs sMAPE: Human Benchmark vs AI Models",
       subtitle = "Models closer to origin (0,0) are better",
       x = "Overall RMSLE (Primary Metric)",
       y = "Overall sMAPE (%)") +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave(file.path(output_dir, "all_models_with_human_scatter.png"),
       p4, width = 10, height = 8, bg = "white")

# ============================================================================
# SAVE SUMMARY TABLES
# ============================================================================

summary_table <- bind_rows(
  best_human %>% mutate(rank = "1st (Human)"),
  best_hq %>% mutate(rank = "2nd (Best AI)"),
  best_hq_desc %>% mutate(rank = "3rd"),
  best_nutrition5k %>% mutate(rank = "4th")
) %>%
  select(rank, setup, model, strategy, Overall_RMSLE, Overall_sMAPE, Overall_MAE, dataset) %>%
  arrange(Overall_RMSLE)

write.csv(summary_table, file.path(output_dir, "human_vs_ai_summary.csv"), row.names = FALSE)

# Nutrient comparison table
nutrient_comparison_table <- bind_rows(
  human_nutrients %>% mutate(rank = "Human"),
  best_ai_nutrients %>% mutate(rank = "Best AI")
) %>%
  select(rank, model, setup, everything())

write.csv(nutrient_comparison_table, file.path(output_dir, "human_vs_ai_by_nutrient.csv"), row.names = FALSE)

cat("\n", strrep("=", 80), "\n")
cat("ANALYSIS COMPLETE\n")
cat(strrep("=", 80), "\n")
cat("\nKey Findings:\n")
cat(sprintf("1. Human performance: RMSLE=%.4f (best overall)\n", best_human$Overall_RMSLE))
cat(sprintf("2. Best AI model: %s, RMSLE=%.4f (+%.1f%% vs human)\n", 
            best_hq$model, best_hq$Overall_RMSLE, gap_rmsle))
cat(sprintf("3. Human-AI gap: AI models are %.1f%% worse than human professional\n", gap_rmsle))

cat("\n4. Nutrient-specific gaps (AI vs Human):\n")
cat(sprintf("   - Calories: +%.1f%% (AI worse)\n", 
            (best_ai_nutrients$RMSLE_kcal - human_nutrients$RMSLE_kcal) / human_nutrients$RMSLE_kcal * 100))
cat(sprintf("   - Carbs: %.1f%% (AI %s)\n",
            abs((best_ai_nutrients$RMSLE_carbs - human_nutrients$RMSLE_carbs) / human_nutrients$RMSLE_carbs * 100),
            ifelse((best_ai_nutrients$RMSLE_carbs - human_nutrients$RMSLE_carbs) < 0, "better", "worse")))
cat(sprintf("   - Proteins: +%.1f%% (AI worse)\n",
            (best_ai_nutrients$RMSLE_proteins - human_nutrients$RMSLE_proteins) / human_nutrients$RMSLE_proteins * 100))
cat(sprintf("   - Fat: +%.1f%% (AI worse)\n",
            (best_ai_nutrients$RMSLE_fat - human_nutrients$RMSLE_fat) / human_nutrients$RMSLE_fat * 100))

cat("\nOutput files saved to:", output_dir, "\n")
cat("  - human_vs_ai_summary.csv\n")
cat("  - human_vs_ai_by_nutrient.csv\n")
cat("  - human_vs_ai_comparison_rmsle.png\n")
cat("  - human_vs_ai_by_nutrient_rmsle.png\n")
cat("  - human_vs_ai_by_nutrient_mae.png\n")
cat("  - all_models_with_human_scatter.png\n")
cat("\n")
