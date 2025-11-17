# Evaluation of Nutritionist Performance
# Analyzes how well a nutritionist estimates food nutritional content
# Compares estimates vs. ground truth using RMSLE, sMAPE, and MAE

library(readxl)
library(dplyr)
library(tidyr)
library(ggplot2)

# Function to calculate RMSLE (Root Mean Squared Log Error)
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

# Function to calculate sMAPE (symmetric Mean Absolute Percentage Error)
calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

# Read nutritionist's performance data
cat("Reading human performance data...\n")
human_data <- read_excel("sofia_food/human_performace.xlsx")

# Display data structure
cat("\nData structure:\n")
cat("Total rows:", nrow(human_data), "\n")
cat("Eval types:", paste(unique(human_data$eval), collapse=", "), "\n")
cat("Pictures evaluated:", paste(sort(unique(human_data$picture)), collapse=", "), "\n\n")

# Split data into truth and estimates based on "eval" column
truth_rows <- human_data %>% 
  filter(grepl("truth", eval, ignore.case = TRUE)) %>%
  select(picture, kcal_truth = kcal, carbs_truth = carbs, 
         proteins_truth = proteins, fat_truth = fat, fibres_truth = fibres)

estimate_rows <- human_data %>% 
  filter(grepl("estimate", eval, ignore.case = TRUE)) %>%
  select(picture, kcal_estimate = kcal, carbs_estimate = carbs, 
         proteins_estimate = proteins, fat_estimate = fat, fibres_estimate = fibres)

# Merge estimates and truth by picture number
comparison <- estimate_rows %>%
  inner_join(truth_rows, by = "picture")

cat("Comparison dataset created with", nrow(comparison), "observations\n\n")

# Define nutrients to analyze
nutrients <- c("kcal", "carbs", "proteins", "fat", "fibres")

# Calculate individual errors for each nutrient
for (nutrient in nutrients) {
  estimate_col <- paste0(nutrient, "_estimate")
  truth_col <- paste0(nutrient, "_truth")
  error_col <- paste0(nutrient, "_error")
  
  comparison[[error_col]] <- abs(comparison[[estimate_col]] - comparison[[truth_col]])
}

# Calculate overall metrics
cat("\n=== NUTRITIONIST PERFORMANCE METRICS ===\n\n")

metrics_summary <- data.frame(
  Nutrient = character(),
  MAE = numeric(),
  RMSLE = numeric(),
  sMAPE = numeric(),
  stringsAsFactors = FALSE
)

for (nutrient in nutrients) {
  estimate_col <- paste0(nutrient, "_estimate")
  truth_col <- paste0(nutrient, "_truth")
  
  predicted <- comparison[[estimate_col]]
  actual <- comparison[[truth_col]]
  
  # Remove NA values
  valid_idx <- !is.na(predicted) & !is.na(actual)
  predicted <- predicted[valid_idx]
  actual <- actual[valid_idx]
  
  if (length(predicted) > 0) {
    mae <- mean(abs(predicted - actual), na.rm = TRUE)
    rmsle <- calculate_rmsle(predicted, actual)
    smape <- calculate_smape(predicted, actual)
    
    metrics_summary <- rbind(metrics_summary, data.frame(
      Nutrient = nutrient,
      MAE = mae,
      RMSLE = rmsle,
      sMAPE = smape
    ))
    
    cat(sprintf("%s:\n", toupper(nutrient)))
    cat(sprintf("  MAE: %.2f\n", mae))
    cat(sprintf("  RMSLE: %.4f\n", rmsle))
    cat(sprintf("  sMAPE: %.2f%%\n\n", smape))
  }
}

# Calculate macro-averaged metrics (equal weight for each nutrient)
cat("=== MACRO-AVERAGED METRICS ===\n")
cat(sprintf("Average MAE: %.2f\n", mean(metrics_summary$MAE, na.rm = TRUE)))
cat(sprintf("Average RMSLE: %.4f\n", mean(metrics_summary$RMSLE, na.rm = TRUE)))
cat(sprintf("Average sMAPE: %.2f%%\n\n", mean(metrics_summary$sMAPE, na.rm = TRUE)))

# Save metrics summary
write.csv(metrics_summary, "results/human_performance/metrics_summary.csv", row.names = FALSE)
cat("Metrics summary saved to: results/human_performance/metrics_summary.csv\n")

# Create visualizations
cat("\nGenerating visualizations...\n")

# 1. Bar plot of errors by nutrient
p1 <- ggplot(metrics_summary, aes(x = reorder(Nutrient, MAE), y = MAE)) +
  geom_bar(stat = "identity", fill = "steelblue", alpha = 0.8) +
  geom_text(aes(label = sprintf("%.1f", MAE)), vjust = -0.5, size = 3.5) +
  labs(title = "Nutritionist Performance: Mean Absolute Error by Nutrient",
       subtitle = "Lower values indicate better estimation accuracy",
       x = "Nutrient", y = "MAE (Mean Absolute Error)") +
  theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold", size = 14),
        axis.text.x = element_text(angle = 0),
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/mae_by_nutrient.png", p1, width = 8, height = 6, dpi = 300, bg = "white")

# 2. Comparison of all metrics
metrics_long <- metrics_summary %>%
  pivot_longer(cols = c(MAE, RMSLE, sMAPE), names_to = "Metric", values_to = "Value")

p2 <- ggplot(metrics_long, aes(x = Nutrient, y = Value, fill = Metric)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.8) +
  facet_wrap(~Metric, scales = "free_y", ncol = 1) +
  labs(title = "Nutritionist Performance: Multiple Metrics Comparison",
       subtitle = "RMSLE = Primary metric | sMAPE = % error | MAE = Absolute error",
       x = "Nutrient", y = "Error Value") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(face = "bold", size = 14),
        legend.position = "none",
        axis.text.x = element_text(angle = 45, hjust = 1),
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/all_metrics_comparison.png", p2, width = 10, height = 8, dpi = 300, bg = "white")

# 3. Scatter plots: Predicted vs Actual for each nutrient
scatter_plots <- list()
for (i in seq_along(nutrients)) {
  nutrient <- nutrients[i]
  estimate_col <- paste0(nutrient, "_estimate")
  truth_col <- paste0(nutrient, "_truth")
  
  plot_data <- comparison %>%
    select(predicted = all_of(estimate_col), actual = all_of(truth_col)) %>%
    filter(!is.na(predicted) & !is.na(actual))
  
  if (nrow(plot_data) > 0) {
    # Calculate correlation
    corr <- cor(plot_data$predicted, plot_data$actual, use = "complete.obs")
    
    scatter_plots[[nutrient]] <- ggplot(plot_data, aes(x = actual, y = predicted)) +
      geom_point(size = 3, alpha = 0.6, color = "steelblue") +
      geom_abline(intercept = 0, slope = 1, color = "red", linetype = "dashed", size = 1) +
      geom_smooth(method = "lm", se = TRUE, color = "darkgreen", alpha = 0.2) +
      labs(title = paste(toupper(nutrient)),
           subtitle = sprintf("r = %.3f", corr),
           x = "Actual Value", y = "Estimated Value") +
      theme_minimal(base_size = 11) +
      theme(plot.title = element_text(face = "bold"),
            plot.background = element_rect(fill = "white", color = NA),
            panel.background = element_rect(fill = "white", color = NA))
  }
}

# Combine scatter plots
if (length(scatter_plots) > 0) {
  library(gridExtra)
  p3 <- do.call(grid.arrange, c(scatter_plots, ncol = 2))
  ggsave("results/human_performance/predicted_vs_actual.png", p3, width = 12, height = 10, dpi = 300, bg = "white")
}

# 4. Error distribution box plots
error_data <- comparison %>%
  select(ends_with("_error")) %>%
  pivot_longer(everything(), names_to = "Nutrient", values_to = "Error") %>%
  mutate(Nutrient = gsub("_error", "", Nutrient)) %>%
  filter(!is.na(Error))

if (nrow(error_data) > 0) {
  p4 <- ggplot(error_data, aes(x = Nutrient, y = Error, fill = Nutrient)) +
    geom_boxplot(alpha = 0.7, outlier.shape = 16, outlier.size = 2) +
    geom_jitter(width = 0.2, alpha = 0.3, size = 2) +
    labs(title = "Distribution of Absolute Errors by Nutrient",
         subtitle = "Box plots show median, quartiles, and outliers",
         x = "Nutrient", y = "Absolute Error") +
    theme_minimal(base_size = 12) +
    theme(plot.title = element_text(face = "bold", size = 14),
          legend.position = "none",
          axis.text.x = element_text(angle = 0),
          plot.background = element_rect(fill = "white", color = NA),
          panel.background = element_rect(fill = "white", color = NA))
  
  ggsave("results/human_performance/error_distribution.png", p4, width = 10, height = 6, dpi = 300, bg = "white")
}

cat("\nAll visualizations saved to: results/human_performance/\n")
cat("\n✓ Analysis complete!\n")
