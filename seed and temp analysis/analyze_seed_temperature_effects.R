# Comprehensive Analysis: Seed × Temperature Effects on Model Performance
# Analyzing how dataset composition (seed) and model randomness (temperature) affect predictions
# Install if needed: install.packages(c("tidyverse", "ggplot2", "patchwork", "car", "effsize", "latex2exp", "ggtext"))

library(tidyverse)
library(ggplot2)
library(patchwork)
library(car)        # For ANOVA tests
library(effsize)    # For effect size calculations
library(latex2exp)
library(ggtext)

# ============================================
# CONFIGURATION & DATA LOADING
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("SEED × TEMPERATURE EFFECTS ANALYSIS\n")
cat(strrep("=", 80), "\n\n")

# Define all experimental configurations
configs <- tribble(
  ~config_id, ~seed_label, ~temp_label, ~temp_value, ~csv_path, ~truth_path,
  
  # Set 1 (seed 123) - 3 temperatures
  "S1_T00", "Seed_123", "Temp_0.0", 0.0,
  "results/different_pics_number/50 pics - 1 pic - 1st set - temp 00/nutrition_results_ellmer_1pic.csv",
  "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
  
  "S1_T01", "Seed_123", "Temp_0.1", 0.1,
  "results/different_pics_number/50 pics - 1 pic - 1st set - temp 01/nutrition_results_ellmer_1pic.csv",
  "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
  
  "S1_T03", "Seed_123", "Temp_0.3", 0.3,
  "results/different_pics_number/50 pics - 1 pic - 1st set - temp 03/nutrition_results_ellmer_1pic_temp03.csv",
  "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
  
  # Set 2 (seed 321) - temp 0.1
  "S2_T01", "Seed_321", "Temp_0.1", 0.1,
  "results/different_pics_number/50 pics - 1 pic - 2nd set/nutrition_results_ellmer_1pic.csv",
  "nutrition5k_rgb/set 2 (seed 321) - temp 01/truth_nutritional_content.csv",
  
  # Set 3 (seed 995) - temp 0.1
  "S3_T01", "Seed_995", "Temp_0.1", 0.1,
  "results/different_pics_number/50 pics - 1 pic - 3rd set/nutrition_results_ellmer_1pic.csv",
  "nutrition5k_rgb/set 3 (seed 995) - temp 01/truth_nutritional_content.csv"
)

# Metric calculation functions
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

calculate_cv <- function(predicted, actual) {
  errors <- predicted - actual
  sd(errors, na.rm = TRUE) / mean(abs(errors), na.rm = TRUE)
}

# Load and process all datasets
all_data <- list()

for (i in 1:nrow(configs)) {
  config <- configs[i, ]
  cat(sprintf("Loading %s (%s, %s)...\n", config$config_id, config$seed_label, config$temp_label))
  
  if (!file.exists(config$csv_path)) {
    cat("  WARNING: CSV not found, skipping\n")
    next
  }
  if (!file.exists(config$truth_path)) {
    cat("  WARNING: Truth file not found, skipping\n")
    next
  }
  
  # Load predictions
  preds <- read_csv(config$csv_path, show_col_types = FALSE)
  
  # Load ground truth
  truth <- read_csv(config$truth_path, show_col_types = FALSE) |>
    mutate(dish_id = str_extract(picture, "dish_\\d+")) |>
    select(dish_id, kcal, carbs, proteins, fat)
  
  # Clean and merge
  merged <- preds |>
    mutate(dish_id = str_extract(picture, "dish_\\d+")) |>
    inner_join(truth, by = "dish_id", suffix = c("_pred", "_true")) |>
    mutate(
      config_id = config$config_id,
      seed = config$seed_label,
      temperature = config$temp_value,
      temp_label = config$temp_label
    )
  
  all_data[[config$config_id]] <- merged
  cat(sprintf("  Loaded %d predictions\n", nrow(merged)))
}

# Combine all data
combined_data <- bind_rows(all_data)

cat(sprintf("\nTotal configurations loaded: %d\n", length(all_data)))
cat(sprintf("Total predictions: %d\n", nrow(combined_data)))

# ============================================
# METRIC CALCULATION
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("CALCULATING METRICS\n")
cat(strrep("=", 80), "\n\n")

nutrients <- c("kcal", "carbs", "proteins", "fat")

# Calculate comprehensive metrics per model × configuration
metrics_detailed <- combined_data |>
  group_by(config_id, seed, temperature, temp_label, model) |>
  summarise(
    n = n(),
    
    # RMSLE per nutrient
    RMSLE_kcal = calculate_rmsle(kcal_pred, kcal_true),
    RMSLE_carbs = calculate_rmsle(carbs_pred, carbs_true),
    RMSLE_proteins = calculate_rmsle(proteins_pred, proteins_true),
    RMSLE_fat = calculate_rmsle(fat_pred, fat_true),
    
    # sMAPE per nutrient
    sMAPE_kcal = calculate_smape(kcal_pred, kcal_true),
    sMAPE_carbs = calculate_smape(carbs_pred, carbs_true),
    sMAPE_proteins = calculate_smape(proteins_pred, proteins_true),
    sMAPE_fat = calculate_smape(fat_pred, fat_true),
    
    # MAE per nutrient
    MAE_kcal = mean(abs(kcal_pred - kcal_true), na.rm = TRUE),
    MAE_carbs = mean(abs(carbs_pred - carbs_true), na.rm = TRUE),
    MAE_proteins = mean(abs(proteins_pred - proteins_true), na.rm = TRUE),
    MAE_fat = mean(abs(fat_pred - fat_true), na.rm = TRUE),
    
    .groups = 'drop'
  ) |>
  mutate(
    # Overall metrics (macro-average)
    Overall_RMSLE = (RMSLE_kcal + RMSLE_carbs + RMSLE_proteins + RMSLE_fat) / 4,
    Overall_sMAPE = (sMAPE_kcal + sMAPE_carbs + sMAPE_proteins + sMAPE_fat) / 4,
    Overall_MAE = (MAE_kcal + MAE_carbs + MAE_proteins + MAE_fat) / 4
  )

# Calculate normalized errors for IQR analysis
errors_normalized <- combined_data |>
  pivot_longer(
    cols = all_of(paste0(rep(nutrients, each = 2), c("_pred", "_true"))),
    names_to = c("nutrient", "type"),
    names_sep = "_",
    values_to = "value"
  ) |>
  pivot_wider(names_from = "type", values_from = "value") |>
  mutate(norm_error = (pred - true) / true)

# Calculate IQR per model × configuration
iqr_metrics <- errors_normalized |>
  group_by(config_id, seed, temperature, temp_label, model) |>
  summarise(
    IQR = IQR(norm_error, na.rm = TRUE),
    .groups = 'drop'
  )

# Merge IQR with other metrics
metrics_detailed <- metrics_detailed |>
  left_join(iqr_metrics, by = c("config_id", "seed", "temperature", "temp_label", "model"))

# Save detailed metrics
write_csv(metrics_detailed, "results/different_pics_number/comparison seed and temp/seed_temp_metrics_detailed.csv")
cat("Saved: seed_temp_metrics_detailed.csv\n")

# ============================================
# AGGREGATE STATISTICS BY CONFIGURATION
# ============================================

metrics_aggregate <- metrics_detailed |>
  group_by(config_id, seed, temperature, temp_label) |>
  summarise(
    n_models = n(),
    
    # RMSLE statistics
    Mean_RMSLE = mean(Overall_RMSLE, na.rm = TRUE),
    Median_RMSLE = median(Overall_RMSLE, na.rm = TRUE),
    SD_RMSLE = sd(Overall_RMSLE, na.rm = TRUE),
    Min_RMSLE = min(Overall_RMSLE, na.rm = TRUE),
    
    # sMAPE statistics
    Mean_sMAPE = mean(Overall_sMAPE, na.rm = TRUE),
    Median_sMAPE = median(Overall_sMAPE, na.rm = TRUE),
    SD_sMAPE = sd(Overall_sMAPE, na.rm = TRUE),
    
    # MAE statistics
    Mean_MAE = mean(Overall_MAE, na.rm = TRUE),
    Median_MAE = median(Overall_MAE, na.rm = TRUE),
    
    # IQR statistics
    Mean_IQR = mean(IQR, na.rm = TRUE),
    Median_IQR = median(IQR, na.rm = TRUE),
    
    .groups = 'drop'
  )

write_csv(metrics_aggregate, "results/different_pics_number/comparison seed and temp/seed_temp_aggregate_stats.csv")
cat("Saved: seed_temp_aggregate_stats.csv\n")

# ============================================
# LEVEL 1: MAIN EFFECTS ANALYSIS
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("LEVEL 1: MAIN EFFECTS ANALYSIS\n")
cat(strrep("=", 80), "\n\n")

# Effect of Temperature (within Seed 123)
temp_effect <- metrics_detailed |>
  filter(seed == "Seed_123") |>
  group_by(temp_label, temperature) |>
  summarise(
    n_models = n(),
    Mean_RMSLE = mean(Overall_RMSLE, na.rm = TRUE),
    SE_RMSLE = sd(Overall_RMSLE, na.rm = TRUE) / sqrt(n()),
    Median_RMSLE = median(Overall_RMSLE, na.rm = TRUE),
    Mean_IQR = mean(IQR, na.rm = TRUE),
    .groups = 'drop'
  )

write_csv(temp_effect, "results/different_pics_number/comparison seed and temp/temperature_main_effect.csv")

cat("Temperature Effect (Seed 123):\n")
print(temp_effect)

# Effect of Seed (at Temperature 0.1)
seed_effect <- metrics_detailed |>
  filter(temperature == 0.1) |>
  group_by(seed) |>
  summarise(
    n_models = n(),
    Mean_RMSLE = mean(Overall_RMSLE, na.rm = TRUE),
    SE_RMSLE = sd(Overall_RMSLE, na.rm = TRUE) / sqrt(n()),
    Median_RMSLE = median(Overall_RMSLE, na.rm = TRUE),
    Mean_IQR = mean(IQR, na.rm = TRUE),
    .groups = 'drop'
  )

write_csv(seed_effect, "results/different_pics_number/comparison seed and temp/seed_main_effect.csv")

cat("\nSeed Effect (Temperature 0.1):\n")
print(seed_effect)

# ============================================
# LEVEL 2: INTERACTION ANALYSIS
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("LEVEL 2: SEED × TEMPERATURE INTERACTION\n")
cat(strrep("=", 80), "\n\n")

# Create interaction table
interaction_table <- metrics_aggregate |>
  select(seed, temp_label, Median_RMSLE, Mean_RMSLE, Median_IQR) |>
  arrange(seed, temp_label)

write_csv(interaction_table, "results/different_pics_number/comparison seed and temp/seed_temp_interaction_table.csv")

cat("Interaction Table (Median RMSLE):\n")
print(interaction_table)

# ============================================
# LEVEL 3: STATISTICAL TESTING
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("LEVEL 3: STATISTICAL ANALYSIS\n")
cat(strrep("=", 80), "\n\n")

# Prepare data for ANOVA (need to handle the fact that not all combinations exist)
# We'll do separate tests for temperature effect and seed effect

# Test 1: Temperature effect within Seed 123
temp_data <- metrics_detailed |>
  filter(seed == "Seed_123") |>
  select(model, temp_label, Overall_RMSLE)

# Friedman test (non-parametric, repeated measures)
temp_wide <- temp_data |>
  pivot_wider(names_from = temp_label, values_from = Overall_RMSLE) |>
  select(-model) |>
  as.matrix()

if (ncol(temp_wide) == 3 && sum(complete.cases(temp_wide)) > 0) {
  temp_friedman <- friedman.test(temp_wide)
  
  cat("Friedman Test - Temperature Effect:\n")
  cat(sprintf("  χ²(%d) = %.4f, p = %.4e\n", 
              temp_friedman$parameter, 
              temp_friedman$statistic, 
              temp_friedman$p.value))
  
  # Pairwise Wilcoxon tests with Bonferroni correction
  temps <- c("Temp_0.0", "Temp_0.1", "Temp_0.3")
  temp_pairwise <- list()
  
  for (i in 1:(length(temps)-1)) {
    for (j in (i+1):length(temps)) {
      t1 <- temps[i]
      t2 <- temps[j]
      
      d1 <- temp_data |> filter(temp_label == t1) |> pull(Overall_RMSLE)
      d2 <- temp_data |> filter(temp_label == t2) |> pull(Overall_RMSLE)
      
      # Match by model for paired test
      paired_data <- temp_data |>
        filter(temp_label %in% c(t1, t2)) |>
        pivot_wider(names_from = temp_label, values_from = Overall_RMSLE) |>
        filter(complete.cases(across(all_of(c(t1, t2)))))
      
      if (nrow(paired_data) > 5) {
        wtest <- wilcox.test(paired_data[[t1]], paired_data[[t2]], paired = TRUE)
        
        # Effect size (Cliff's delta)
        cliff <- cliff.delta(paired_data[[t1]], paired_data[[t2]])
        
        temp_pairwise[[paste(t1, "vs", t2)]] <- tibble(
          comparison = paste(t1, "vs", t2),
          p_value = wtest$p.value,
          p_adjusted = p.adjust(wtest$p.value, method = "bonferroni", n = 3),
          cliff_delta = cliff$estimate,
          magnitude = cliff$magnitude
        )
      }
    }
  }
  
  temp_pairwise_df <- bind_rows(temp_pairwise)
  write_csv(temp_pairwise_df, "results/different_pics_number/comparison seed and temp/temperature_pairwise_tests.csv")
  
  cat("\nPairwise Comparisons (Temperature):\n")
  print(temp_pairwise_df)
}

# Test 2: Seed effect at Temperature 0.1
seed_data <- metrics_detailed |>
  filter(temperature == 0.1) |>
  select(model, seed, Overall_RMSLE)

# Kruskal-Wallis test (non-parametric, independent groups since different seeds have different samples)
seed_kw <- kruskal.test(Overall_RMSLE ~ seed, data = seed_data)

cat("\n\nKruskal-Wallis Test - Seed Effect:\n")
cat(sprintf("  χ²(%d) = %.4f, p = %.4e\n", 
            seed_kw$parameter, 
            seed_kw$statistic, 
            seed_kw$p.value))

# Pairwise Mann-Whitney U tests
seeds <- unique(seed_data$seed)
seed_pairwise <- list()

for (i in 1:(length(seeds)-1)) {
  for (j in (i+1):length(seeds)) {
    s1 <- seeds[i]
    s2 <- seeds[j]
    
    d1 <- seed_data |> filter(seed == s1) |> pull(Overall_RMSLE)
    d2 <- seed_data |> filter(seed == s2) |> pull(Overall_RMSLE)
    
    wtest <- wilcox.test(d1, d2, paired = FALSE)
    cliff <- cliff.delta(d1, d2)
    
    seed_pairwise[[paste(s1, "vs", s2)]] <- tibble(
      comparison = paste(s1, "vs", s2),
      p_value = wtest$p.value,
      p_adjusted = p.adjust(wtest$p.value, method = "bonferroni", n = 3),
      cliff_delta = cliff$estimate,
      magnitude = cliff$magnitude
    )
  }
}

seed_pairwise_df <- bind_rows(seed_pairwise)
write_csv(seed_pairwise_df, "results/different_pics_number/comparison seed and temp/seed_pairwise_tests.csv")

cat("\nPairwise Comparisons (Seed):\n")
print(seed_pairwise_df)

# ============================================
# VARIANCE DECOMPOSITION
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("VARIANCE DECOMPOSITION\n")
cat(strrep("=", 80), "\n\n")

# Calculate variance components
variance_components <- metrics_detailed |>
  summarise(
    Total_Var = var(Overall_RMSLE, na.rm = TRUE),
    
    # Variance between seeds (at temp 0.1)
    Var_Seed = {
      seed_means <- filter(metrics_detailed, temperature == 0.1) |>
        group_by(seed) |>
        summarise(mean_rmsle = mean(Overall_RMSLE, na.rm = TRUE))
      var(seed_means$mean_rmsle)
    },
    
    # Variance between temperatures (seed 123)
    Var_Temp = {
      temp_means <- filter(metrics_detailed, seed == "Seed_123") |>
        group_by(temperature) |>
        summarise(mean_rmsle = mean(Overall_RMSLE, na.rm = TRUE))
      var(temp_means$mean_rmsle)
    },
    
    # Variance between models (within config)
    Var_Model = {
      model_vars <- metrics_detailed |>
        group_by(config_id) |>
        summarise(var_within = var(Overall_RMSLE, na.rm = TRUE))
      mean(model_vars$var_within, na.rm = TRUE)
    }
  ) |>
  mutate(
    Pct_Seed = (Var_Seed / Total_Var) * 100,
    Pct_Temp = (Var_Temp / Total_Var) * 100,
    Pct_Model = (Var_Model / Total_Var) * 100,
    Pct_Residual = 100 - (Pct_Seed + Pct_Temp + Pct_Model)
  )

write_csv(variance_components, "results/different_pics_number/comparison seed and temp/variance_decomposition.csv")

cat("Variance Components:\n")
print(variance_components)

cat("\n", strrep("=", 80), "\n")
cat("STATISTICAL ANALYSIS COMPLETE\n")
cat(strrep("=", 80), "\n\n")

cat("All statistical results saved to results/different_pics_number/comparison seed and temp/\n")
cat("Proceeding to visualizations...\n")
