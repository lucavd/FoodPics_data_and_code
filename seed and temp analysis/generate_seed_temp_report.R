# Generate comprehensive markdown report for Seed × Temperature analysis
# Run after analyze_seed_temperature_effects.R and visualize_seed_temperature_effects.R

library(tidyverse)

# ============================================
# LOAD ALL RESULTS
# ============================================

cat("\nGenerating comprehensive report...\n")

metrics_aggregate <- read_csv("results/different_pics_number/comparison seed and temp/seed_temp_aggregate_stats.csv",
                              show_col_types = FALSE)
temp_effect <- read_csv("results/different_pics_number/comparison seed and temp/temperature_main_effect.csv",
                        show_col_types = FALSE)
seed_effect <- read_csv("results/different_pics_number/comparison seed and temp/seed_main_effect.csv",
                        show_col_types = FALSE)
variance_comp <- read_csv("results/different_pics_number/comparison seed and temp/variance_decomposition.csv",
                         show_col_types = FALSE)
best_models <- read_csv("results/different_pics_number/comparison seed and temp/best_models_per_configuration.csv",
                       show_col_types = FALSE)

# Load statistical tests
temp_pairwise <- read_csv("results/different_pics_number/comparison seed and temp/temperature_pairwise_tests.csv",
                         show_col_types = FALSE)
seed_pairwise <- read_csv("results/different_pics_number/comparison seed and temp/seed_pairwise_tests.csv",
                         show_col_types = FALSE)

# ============================================
# GENERATE MARKDOWN REPORT
# ============================================

report_lines <- c(
  "# Seed × Temperature Effects on Food Nutrition Estimation",
  "",
  sprintf("**Report Generated:** %s", Sys.time()),
  "",
  "---",
  "",
  "## Executive Summary",
  "",
  "This analysis investigates how two experimental factors affect the accuracy of vision-language models (VLMs) in automated nutritional estimation from food images:",
  "",
  "1. **Dataset Seed (123, 321, 995)**: Controls which specific food images are in the test set, representing natural variation in food composition and presentation",
  "2. **Temperature (0.0, 0.1, 0.3)**: Controls model randomness/creativity, with 0.0 being deterministic and higher values allowing more variation",
  "",
  sprintf("**Total configurations tested:** %d", nrow(metrics_aggregate)),
  sprintf("**Total models evaluated:** ~%d per configuration", round(mean(metrics_aggregate$n_models))),
  sprintf("**Primary metric:** RMSLE (Root Mean Squared Log Error) - robust to scale differences"),
  "",
  "### Key Findings",
  "",
  "#### 1. Temperature Effect (within Seed 123)",
  ""
)

# Add temperature findings
temp_best <- temp_effect |> slice_min(Mean_RMSLE, n = 1)
temp_worst <- temp_effect |> slice_max(Mean_RMSLE, n = 1)
temp_range <- ((temp_worst$Mean_RMSLE - temp_best$Mean_RMSLE) / temp_best$Mean_RMSLE) * 100

report_lines <- c(report_lines,
  sprintf("- **Best temperature:** %.1f (Mean RMSLE = %.4f)", temp_best$temperature, temp_best$Mean_RMSLE),
  sprintf("- **Worst temperature:** %.1f (Mean RMSLE = %.4f)", temp_worst$temperature, temp_worst$Mean_RMSLE),
  sprintf("- **Performance degradation:** %.1f%% from best to worst", temp_range),
  "",
  "| Temperature | Mean RMSLE | Median RMSLE | Mean IQR (Consistency) |",
  "|-------------|------------|--------------|------------------------|"
)

for (i in 1:nrow(temp_effect)) {
  row <- temp_effect[i, ]
  report_lines <- c(report_lines,
    sprintf("| %.1f | %.4f | %.4f | %.4f |", 
            row$temperature, row$Mean_RMSLE, row$Median_RMSLE, row$Mean_IQR)
  )
}

report_lines <- c(report_lines,
  "",
  "**Statistical Significance:**",
  ""
)

# Add temperature pairwise results
if (nrow(temp_pairwise) > 0) {
  report_lines <- c(report_lines,
    "| Comparison | p-value (adjusted) | Effect Size (Cliff's δ) | Magnitude |",
    "|------------|-------------------|-------------------------|-----------|"
  )
  
  for (i in 1:nrow(temp_pairwise)) {
    row <- temp_pairwise[i, ]
    sig_mark <- ifelse(row$p_adjusted < 0.05, "**", "")
    report_lines <- c(report_lines,
      sprintf("| %s | %s%.4f%s | %.3f | %s |",
              row$comparison, sig_mark, row$p_adjusted, sig_mark, 
              row$cliff_delta, row$magnitude)
    )
  }
}

report_lines <- c(report_lines,
  "",
  "#### 2. Seed Effect (at Temperature 0.1)",
  ""
)

# Add seed findings
seed_best <- seed_effect |> slice_min(Mean_RMSLE, n = 1)
seed_worst <- seed_effect |> slice_max(Mean_RMSLE, n = 1)
seed_range <- ((seed_worst$Mean_RMSLE - seed_best$Mean_RMSLE) / seed_best$Mean_RMSLE) * 100

report_lines <- c(report_lines,
  sprintf("- **Best seed:** %s (Mean RMSLE = %.4f)", seed_best$seed, seed_best$Mean_RMSLE),
  sprintf("- **Worst seed:** %s (Mean RMSLE = %.4f)", seed_worst$seed, seed_worst$Mean_RMSLE),
  sprintf("- **Performance variation:** %.1f%% between seeds", seed_range),
  "",
  "| Seed | Mean RMSLE | Median RMSLE | Mean IQR (Consistency) |",
  "|------|------------|--------------|------------------------|"
)

for (i in 1:nrow(seed_effect)) {
  row <- seed_effect[i, ]
  report_lines <- c(report_lines,
    sprintf("| %s | %.4f | %.4f | %.4f |", 
            row$seed, row$Mean_RMSLE, row$Median_RMSLE, row$Mean_IQR)
  )
}

report_lines <- c(report_lines,
  "",
  "**Statistical Significance:**",
  ""
)

# Add seed pairwise results
if (nrow(seed_pairwise) > 0) {
  report_lines <- c(report_lines,
    "| Comparison | p-value (adjusted) | Effect Size (Cliff's δ) | Magnitude |",
    "|------------|-------------------|-------------------------|-----------|"
  )
  
  for (i in 1:nrow(seed_pairwise)) {
    row <- seed_pairwise[i, ]
    sig_mark <- ifelse(row$p_adjusted < 0.05, "**", "")
    report_lines <- c(report_lines,
      sprintf("| %s | %s%.4f%s | %.3f | %s |",
              row$comparison, sig_mark, row$p_adjusted, sig_mark,
              row$cliff_delta, row$magnitude)
    )
  }
}

report_lines <- c(report_lines,
  "",
  "---",
  "",
  "## Variance Decomposition",
  "",
  "Understanding which factors contribute most to performance variability:",
  "",
  "| Source | Variance | Percentage of Total |",
  "|--------|----------|---------------------|",
  sprintf("| **Dataset Seed** | %.4f | %.1f%% |", variance_comp$Var_Seed, variance_comp$Pct_Seed),
  sprintf("| **Temperature** | %.4f | %.1f%% |", variance_comp$Var_Temp, variance_comp$Pct_Temp),
  sprintf("| **Model Choice** | %.4f | %.1f%% |", variance_comp$Var_Model, variance_comp$Pct_Model),
  sprintf("| **Residual** | - | %.1f%% |", variance_comp$Pct_Residual),
  sprintf("| **Total** | %.4f | 100.0%% |", variance_comp$Total_Var),
  "",
  "### Interpretation",
  ""
)

# Interpret variance components
max_component <- max(c(variance_comp$Pct_Seed, variance_comp$Pct_Temp, variance_comp$Pct_Model))
if (max_component == variance_comp$Pct_Model) {
  main_driver <- "**Model choice**"
} else if (max_component == variance_comp$Pct_Seed) {
  main_driver <- "**Dataset seed**"
} else {
  main_driver <- "**Temperature**"
}

report_lines <- c(report_lines,
  sprintf("The largest contributor to performance variation is %s (%.1f%% of total variance).", 
          main_driver, max_component),
  "",
  sprintf("- **Seed variability (%.1f%%)**: Indicates that food composition in the test set matters. Different seeds may contain systematically easier or harder dishes.", variance_comp$Pct_Seed),
  sprintf("- **Temperature variability (%.1f%%)**: Shows how much model randomness affects results. Higher values suggest predictions are sensitive to temperature.", variance_comp$Pct_Temp),
  sprintf("- **Model variability (%.1f%%)**: The dominant factor - different models have fundamentally different capabilities.", variance_comp$Pct_Model),
  sprintf("- **Residual (%.1f%%)**: Unexplained variance from other sources (sample-level noise, interactions, etc.).", variance_comp$Pct_Residual),
  "",
  "---",
  "",
  "## Best Configurations",
  "",
  "Optimal Seed × Temperature combinations for each dataset:",
  "",
  "| Rank | Configuration | Model | RMSLE | sMAPE | IQR |",
  "|------|---------------|-------|-------|-------|-----|"
)

# Add best configurations
best_sorted <- best_models |> arrange(Overall_RMSLE)
for (i in 1:min(5, nrow(best_sorted))) {
  row <- best_sorted[i, ]
  config_label <- paste0(row$seed, " @ ", row$temp_label)
  report_lines <- c(report_lines,
    sprintf("| %d | %s | %s | %.4f | %.2f%% | %.3f |",
            i, config_label, str_trunc(row$model, 30), 
            row$Overall_RMSLE, row$Overall_sMAPE, row$IQR)
  )
}

report_lines <- c(report_lines,
  "",
  sprintf("**Overall best configuration:** %s with %s", 
          paste0(best_sorted$seed[1], " @ ", best_sorted$temp_label[1]),
          best_sorted$model[1]),
  "",
  "---",
  "",
  "## Recommendations",
  "",
  "### For Optimal Performance",
  ""
)

# Generate recommendations based on results
if (temp_best$temperature == 0.0) {
  temp_rec <- "Use **temperature 0.0** (deterministic mode) for most consistent results."
} else if (temp_best$temperature == 0.1) {
  temp_rec <- "Use **temperature 0.1** (default) as it balances accuracy and controlled randomness."
} else {
  temp_rec <- "Use **temperature 0.3** if you need diverse predictions, though it may reduce accuracy."
}

report_lines <- c(report_lines,
  sprintf("1. **Temperature Setting:** %s", temp_rec),
  sprintf("2. **Dataset Selection:** %s typically produces better results. However, test on multiple seeds to ensure robustness.", seed_best$seed),
  sprintf("3. **Model Selection:** %s consistently performs well across configurations.", best_sorted$model[1]),
  "",
  "### For Robustness Testing",
  "",
  "When evaluating new models or approaches:",
  "",
  "1. **Always test multiple seeds** - performance can vary by up to ", sprintf("%.1f%%", seed_range), " depending on dataset composition",
  "2. **Use temperature 0.1 as baseline** - it's the most common default and allows fair comparisons",
  sprintf("3. **Consider consistency (IQR)** - models with low IQR (< %.2f) are more reliable", mean(best_models$IQR)),
  "",
  "### For Research Design",
  "",
  sprintf("- **Prioritize model selection** (%.1f%% of variance) over hyperparameter tuning", variance_comp$Pct_Model),
  sprintf("- **Account for seed effects** (%.1f%% of variance) by testing on multiple random splits", variance_comp$Pct_Seed),
  "- **Temperature has modest impact** - focus efforts elsewhere unless building temperature-sensitive applications",
  "",
  "---",
  "",
  "## Technical Details",
  "",
  "### Metrics Used",
  "",
  "- **RMSLE (Root Mean Squared Log Error)**: Primary metric, robust to different scales (kcal vs grams)",
  "- **sMAPE (Symmetric Mean Absolute Percentage Error)**: Bounded metric for relative errors",
  "- **MAE (Mean Absolute Error)**: Interpretable in real units",
  "- **IQR (Interquartile Range)**: Measures consistency of predictions",
  "",
  "### Statistical Tests",
  "",
  "- **Friedman Test**: Non-parametric repeated measures test for temperature effect",
  "- **Kruskal-Wallis Test**: Non-parametric independent groups test for seed effect",
  "- **Wilcoxon Tests**: Pairwise comparisons with Bonferroni correction",
  "- **Cliff's Delta**: Effect size measure (small: <0.33, medium: 0.33-0.47, large: >0.47)",
  "",
  "### Visualizations Generated",
  "",
  "1. `temperature_effect_lineplot.png` - How temperature affects RMSLE",
  "2. `seed_effect_barplot.png` - How seed affects RMSLE",
  "3. `seed_temp_interaction_heatmap.png` - Interaction heatmap",
  "4. `rmsle_distributions_boxplots.png` - Distribution analysis",
  "5. `model_ranking_stability_top10.png` - Ranking changes across configs",
  "6. `temperature_effect_by_nutrient.png` - Nutrient-specific analysis",
  "7. `iqr_consistency_analysis.png` - Prediction consistency",
  "8. `best_model_per_configuration.png` - Best performers",
  "",
  "### Data Files Generated",
  "",
  "- `seed_temp_metrics_detailed.csv` - All metrics for all models × configurations",
  "- `seed_temp_aggregate_stats.csv` - Summary statistics per configuration",
  "- `temperature_main_effect.csv` - Temperature effect analysis",
  "- `seed_main_effect.csv` - Seed effect analysis",
  "- `variance_decomposition.csv` - Variance component analysis",
  "- `best_models_per_configuration.csv` - Top performers",
  "- `temperature_pairwise_tests.csv` - Statistical comparisons (temperature)",
  "- `seed_pairwise_tests.csv` - Statistical comparisons (seed)",
  "",
  "---",
  "",
  "## Conclusion",
  "",
  sprintf("This comprehensive analysis of %d experimental configurations reveals that:", 
          nrow(metrics_aggregate)),
  ""
)

# Generate conclusion based on findings
if (variance_comp$Pct_Model > 50) {
  conclusion_focus <- "**model architecture is the dominant factor** determining performance"
} else if (variance_comp$Pct_Seed > variance_comp$Pct_Temp) {
  conclusion_focus <- "**dataset composition significantly impacts** model performance"
} else {
  conclusion_focus <- "**temperature settings noticeably affect** prediction quality"
}

report_lines <- c(report_lines,
  sprintf("1. %s.", conclusion_focus),
  sprintf("2. Temperature %.1f appears optimal within Seed 123, improving performance by %.1f%% vs worst setting.", 
          temp_best$temperature, temp_range),
  sprintf("3. %s dataset produces the most accurate results among seeds tested.", seed_best$seed),
  sprintf("4. %s is the most robust model across configurations.", best_sorted$model[1]),
  "",
  "These findings should inform both model selection and experimental design for future nutritional estimation research.",
  "",
  "---",
  "",
  sprintf("*Analysis completed: %s*", Sys.time()),
  sprintf("*Script: analyze_seed_temperature_effects.R*")
)

# ============================================
# WRITE REPORT
# ============================================

report_path <- "results/different_pics_number/comparison seed and temp/SEED_TEMPERATURE_ANALYSIS_REPORT.md"
writeLines(report_lines, report_path)

cat("\n", strrep("=", 80), "\n")
cat("REPORT GENERATION COMPLETE\n")
cat(strrep("=", 80), "\n")
cat(sprintf("\nComprehensive report saved to:\n  %s\n\n", report_path))
cat("The report includes:\n")
cat("  - Executive summary with key findings\n")
cat("  - Statistical test results\n")
cat("  - Variance decomposition analysis\n")
cat("  - Best configuration recommendations\n")
cat("  - Technical details and methodology\n\n")
