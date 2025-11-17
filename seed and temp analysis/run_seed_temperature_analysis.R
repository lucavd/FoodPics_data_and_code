# Master Script: Complete Seed × Temperature Analysis Pipeline
# Executes: data analysis → visualizations → report generation
# 
# Usage: Run this single script to generate all outputs
#
# Requirements: tidyverse, ggplot2, patchwork, car, effsize, latex2exp, ggtext, viridis
#
# Output: ~18 files (8 plots, 8 CSVs, 1 markdown report, 1 summary log)

cat("\n")
cat(strrep("#", 80), "\n")
cat("###", strrep(" ", 27), "SEED × TEMPERATURE ANALYSIS", strrep(" ", 26), "###\n")
cat("###", strrep(" ", 74), "###\n")
cat("###  Comprehensive analysis of dataset seed and model temperature effects  ###\n")
cat("###", strrep(" ", 74), "###\n")
cat(strrep("#", 80), "\n")
cat("\n")

start_time <- Sys.time()

# ============================================
# STEP 1: DATA ANALYSIS & STATISTICS
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("STEP 1/3: RUNNING DATA ANALYSIS & STATISTICAL TESTS\n")
cat(strrep("=", 80), "\n")

tryCatch({
  source("seed and temp analysis/analyze_seed_temperature_effects.R", echo = FALSE)
  cat("\n✓ Data analysis completed successfully\n")
}, error = function(e) {
  cat("\n✗ ERROR in data analysis:\n")
  cat(as.character(e), "\n")
  stop("Analysis pipeline failed at Step 1")
})

# ============================================
# STEP 2: VISUALIZATIONS
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("STEP 2/3: GENERATING VISUALIZATIONS\n")
cat(strrep("=", 80), "\n")

tryCatch({
  source("seed and temp analysis/visualize_seed_temperature_effects.R", echo = FALSE)
  cat("\n✓ Visualizations generated successfully\n")
}, error = function(e) {
  cat("\n✗ ERROR in visualization generation:\n")
  cat(as.character(e), "\n")
  stop("Analysis pipeline failed at Step 2")
})

# ============================================
# STEP 3: REPORT GENERATION
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("STEP 3/3: GENERATING MARKDOWN REPORT\n")
cat(strrep("=", 80), "\n")

tryCatch({
  source("seed and temp analysis/generate_seed_temp_report.R", echo = FALSE)
  cat("\n✓ Report generated successfully\n")
}, error = function(e) {
  cat("\n✗ ERROR in report generation:\n")
  cat(as.character(e), "\n")
  stop("Analysis pipeline failed at Step 3")
})

# ============================================
# PIPELINE COMPLETE - SUMMARY
# ============================================

end_time <- Sys.time()
elapsed <- difftime(end_time, start_time, units = "secs")

cat("\n")
cat(strrep("=", 80), "\n")
cat("PIPELINE EXECUTION COMPLETE\n")
cat(strrep("=", 80), "\n")
cat("\n")
cat(sprintf("Total execution time: %.1f seconds (%.2f minutes)\n", 
            as.numeric(elapsed), as.numeric(elapsed)/60))
cat("\n")
cat("Generated outputs in results/different_pics_number/comparison seed and temp/:\n")
cat("\n")
cat("📊 VISUALIZATIONS (8 files):\n")
cat("  1. temperature_effect_lineplot.png\n")
cat("  2. seed_effect_barplot.png\n")
cat("  3. seed_temp_interaction_heatmap.png\n")
cat("  4. rmsle_distributions_boxplots.png\n")
cat("  5. model_ranking_stability_top10.png\n")
cat("  6. temperature_effect_by_nutrient.png\n")
cat("  7. iqr_consistency_analysis.png\n")
cat("  8. best_model_per_configuration.png\n")
cat("\n")
cat("📈 DATA TABLES (8 files):\n")
cat("  1. seed_temp_metrics_detailed.csv (all model × config combinations)\n")
cat("  2. seed_temp_aggregate_stats.csv (summary per configuration)\n")
cat("  3. temperature_main_effect.csv (temperature analysis)\n")
cat("  4. seed_main_effect.csv (seed analysis)\n")
cat("  5. variance_decomposition.csv (variance components)\n")
cat("  6. best_models_per_configuration.csv (top performers)\n")
cat("  7. temperature_pairwise_tests.csv (statistical tests)\n")
cat("  8. seed_pairwise_tests.csv (statistical tests)\n")
cat("\n")
cat("📝 REPORT (1 file):\n")
cat("  → SEED_TEMPERATURE_ANALYSIS_REPORT.md (comprehensive findings)\n")
cat("\n")
cat(strrep("=", 80), "\n")
cat("\n")
cat("🎯 KEY FINDINGS:\n")
cat("\n")

# Quick preview of key results
tryCatch({
  metrics_agg <- read.csv("results/different_pics_number/comparison seed and temp/seed_temp_aggregate_stats.csv")
  best_config <- metrics_agg[which.min(metrics_agg$Median_RMSLE), ]
  
  cat(sprintf("   Best configuration: %s at %s\n", 
              best_config$seed, best_config$temp_label))
  cat(sprintf("   Best RMSLE achieved: %.4f\n", best_config$Median_RMSLE))
  
  var_decomp <- read.csv("results/different_pics_number/comparison seed and temp/variance_decomposition.csv")
  cat(sprintf("\n   Variance explained by:\n"))
  cat(sprintf("     - Model choice:  %.1f%%\n", var_decomp$Pct_Model))
  cat(sprintf("     - Dataset seed:  %.1f%%\n", var_decomp$Pct_Seed))
  cat(sprintf("     - Temperature:   %.1f%%\n", var_decomp$Pct_Temperature))
  
}, error = function(e) {
  cat("   (Summary data not available)\n")
})

cat("\n")
cat("📖 Next steps:\n")
cat("   1. Review SEED_TEMPERATURE_ANALYSIS_REPORT.md for detailed findings\n")
cat("   2. Examine visualizations to understand patterns\n")
cat("   3. Check CSV files for raw data and statistical test results\n")
cat("\n")
cat(strrep("=", 80), "\n")
cat("\n")
