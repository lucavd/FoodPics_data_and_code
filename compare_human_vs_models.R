# Comparison: Human Nutritionist vs. Best AI Models
# Compares human performance baseline with top-performing AI models

library(dplyr)
library(tidyr)
library(ggplot2)
library(readxl)
library(tibble)

# === LOAD DATA ===

# 1. Human performance data
cat("Loading human performance data...\n")
human_data_raw <- read_excel("sofia_food/human_performace.xlsx")

truth_rows <- human_data_raw %>% 
  filter(grepl("truth", eval, ignore.case = TRUE)) %>%
  select(picture, kcal_truth = kcal, carbs_truth = carbs, 
         proteins_truth = proteins, fat_truth = fat)

estimate_rows <- human_data_raw %>% 
  filter(grepl("estimate", eval, ignore.case = TRUE)) %>%
  select(picture, kcal_estimate = kcal, carbs_estimate = carbs, 
         proteins_estimate = proteins, fat_estimate = fat)

human_comparison <- estimate_rows %>%
  inner_join(truth_rows, by = "picture")

# Calculate metrics for human
nutrients <- c("kcal", "carbs", "proteins", "fat")

# Functions for metrics
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

calculate_smape <- function(predicted, actual) {
  mean(if_else((abs(actual) + abs(predicted)) > 0,
               2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

human_metrics <- data.frame(
  source = "Human Nutritionist",
  n_dishes = nrow(human_comparison),
  mae_kcal = NA, mae_carbs = NA, mae_proteins = NA, mae_fat = NA,
  rmsle_kcal = NA, rmsle_carbs = NA, rmsle_proteins = NA, rmsle_fat = NA,
  smape_kcal = NA, smape_carbs = NA, smape_proteins = NA, smape_fat = NA
)

for (nutrient in nutrients) {
  est_col <- paste0(nutrient, "_estimate")
  truth_col <- paste0(nutrient, "_truth")
  
  pred <- human_comparison[[est_col]]
  actual <- human_comparison[[truth_col]]
  
  valid_idx <- !is.na(pred) & !is.na(actual)
  pred <- pred[valid_idx]
  actual <- actual[valid_idx]
  
  if (length(pred) > 0) {
    human_metrics[[paste0("mae_", nutrient)]] <- mean(abs(pred - actual))
    human_metrics[[paste0("rmsle_", nutrient)]] <- calculate_rmsle(pred, actual)
    human_metrics[[paste0("smape_", nutrient)]] <- calculate_smape(pred, actual)
  }
}

# Calculate macro-averages
human_metrics$mae_avg <- rowMeans(human_metrics[, c("mae_kcal", "mae_carbs", "mae_proteins", "mae_fat")], na.rm = TRUE)
human_metrics$rmsle_avg <- rowMeans(human_metrics[, c("rmsle_kcal", "rmsle_carbs", "rmsle_proteins", "rmsle_fat")], na.rm = TRUE)
human_metrics$smape_avg <- rowMeans(human_metrics[, c("smape_kcal", "smape_carbs", "smape_proteins", "smape_fat")], na.rm = TRUE)

# 2. AI models performance data - from prompt engineering experiments
cat("Loading AI models performance data...\n")

# From prompt engineering - best performing model+strategy combinations
prompt_eng_data <- read.csv("results/prompt_engineering/comparison_prompts/metrics_by_model_strategy.csv", stringsAsFactors = FALSE)

# Select best strategy for each model (lowest RMSLE)
best_models <- prompt_eng_data %>%
  group_by(model) %>%
  arrange(Overall_RMSLE) %>%
  slice(1) %>%
  ungroup() %>%
  mutate(
    model_label = paste0(gsub("/", "_", model), " (", strategy, ")"),
    n_dishes = 50  # prompt engineering dataset size
  ) %>%
  select(
    model = model_label,
    n_dishes,
    mae_avg = Overall_MAE,
    rmsle_avg = Overall_RMSLE,
    smape_avg = Overall_sMAPE
  )

# For detailed nutrient-level comparison, load full data
prompt_nutrients <- read.csv("results/prompt_engineering/comparison_prompts/metrics_by_model_strategy_nutrient.csv", stringsAsFactors = FALSE)

# Get best configuration for each model with nutrient details
best_models_detailed <- prompt_eng_data %>%
  group_by(model) %>%
  arrange(Overall_RMSLE) %>%
  slice(1) %>%
  ungroup() %>%
  select(model, strategy, Overall_RMSLE)

# Join with nutrient data
best_with_nutrients <- prompt_nutrients %>%
  inner_join(best_models_detailed, by = c("model", "strategy")) %>%
  select(model, strategy, nutrient, MAE, RMSLE, sMAPE) %>%
  pivot_wider(
    names_from = nutrient,
    values_from = c(MAE, RMSLE, sMAPE),
    names_glue = "{.value}_{nutrient}"
  ) %>%
  mutate(
    model_label = paste0(gsub("/", "_", model), " (", strategy, ")"),
    n_dishes = 50,
    mae_avg = rowMeans(select(., starts_with("MAE_")), na.rm = TRUE),
    rmsle_avg = rowMeans(select(., starts_with("RMSLE_")), na.rm = TRUE),
    smape_avg = rowMeans(select(., starts_with("sMAPE_")), na.rm = TRUE)
  ) %>%
  select(
    model = model_label, n_dishes,
    mae_kcal = MAE_kcal, mae_carbs = MAE_carbs, mae_proteins = MAE_proteins, mae_fat = MAE_fat,
    rmsle_kcal = RMSLE_kcal, rmsle_carbs = RMSLE_carbs, rmsle_proteins = RMSLE_proteins, rmsle_fat = RMSLE_fat,
    smape_kcal = sMAPE_kcal, smape_carbs = sMAPE_carbs, smape_proteins = sMAPE_proteins, smape_fat = sMAPE_fat,
    mae_avg, rmsle_avg, smape_avg
  )

# Load also NEW models for separate comparison
new_models_data <- read.csv("results/new_models/performance_metrics_NEW.csv", stringsAsFactors = FALSE)
new_models <- new_models_data %>%
  mutate(
    model = paste0(model, " [NEW MODEL]"),
    n_dishes = n_dishes
  ) %>%
  select(model, n_dishes, mae_avg, rmsle_avg, smape_avg)

# Combine all data
all_data <- bind_rows(
  human_metrics %>% mutate(model = "Human Nutritionist") %>% select(model, n_dishes, mae_avg, rmsle_avg, smape_avg),
  best_models
) %>%
  arrange(rmsle_avg)

# Separate comparison with new models
all_data_with_new <- bind_rows(
  human_metrics %>% mutate(model = "Human Nutritionist") %>% select(model, n_dishes, mae_avg, rmsle_avg, smape_avg),
  best_models,
  new_models
) %>%
  arrange(rmsle_avg)

# === ANALYSIS ===

cat("\n=== TOP 10 PERFORMERS (including Human) ===\n\n")
top10 <- all_data %>%
  arrange(rmsle_avg) %>%
  head(10) %>%
  select(model, n_dishes, mae_avg, rmsle_avg, smape_avg)

print(top10, row.names = FALSE)

# Find human rank
human_rank <- which(all_data$model == "Human Nutritionist")
cat(sprintf("\nHuman Nutritionist ranks #%d out of %d\n", human_rank, nrow(all_data)))

# Also show comparison including NEW models
cat("\n=== COMPARISON INCLUDING NEW MODELS ===\n\n")
top10_with_new <- all_data_with_new %>%
  arrange(rmsle_avg) %>%
  head(10) %>%
  select(model, n_dishes, mae_avg, rmsle_avg, smape_avg)
print(top10_with_new, row.names = FALSE)

human_rank_with_new <- which(all_data_with_new$model == "Human Nutritionist")
cat(sprintf("\nHuman Nutritionist ranks #%d out of %d (including new models)\n", human_rank_with_new, nrow(all_data_with_new)))

# === DETAILED COMPARISON: Human vs Top 5 AI Models ===

top5_models <- best_with_nutrients %>%
  arrange(rmsle_avg) %>%
  head(5)

comparison_detailed <- bind_rows(
  human_metrics %>% mutate(model = "Human Nutritionist"),
  top5_models
) %>%
  select(model, mae_kcal, mae_carbs, mae_proteins, mae_fat, 
         rmsle_kcal, rmsle_carbs, rmsle_proteins, rmsle_fat,
         smape_kcal, smape_carbs, smape_proteins, smape_fat,
         mae_avg, rmsle_avg, smape_avg)

cat("\n=== DETAILED COMPARISON: Human vs Top 5 AI Models ===\n\n")
print(comparison_detailed, row.names = FALSE)

# Save results
write.csv(all_data, "results/human_performance/comparison_all_models.csv", row.names = FALSE)
write.csv(all_data_with_new, "results/human_performance/comparison_all_models_with_new.csv", row.names = FALSE)
write.csv(comparison_detailed, "results/human_performance/comparison_human_vs_top5.csv", row.names = FALSE)

cat("\n✓ Comparison data saved to results/human_performance/\n")

# === VISUALIZATIONS ===

cat("\nGenerating visualizations...\n")

# 1. Bar plot: RMSLE comparison (Human vs Top 10 Models)
top10_plot_data <- all_data %>%
  arrange(rmsle_avg) %>%
  head(10) %>%
  mutate(
    is_human = model == "Human Nutritionist",
    model_short = gsub("(.*?)\\s*\\(.*", "\\1", model),
    model_short = ifelse(nchar(model_short) > 30, paste0(substr(model_short, 1, 27), "..."), model_short)
  )

p1 <- ggplot(top10_plot_data, aes(x = reorder(model_short, rmsle_avg), y = rmsle_avg, fill = is_human)) +
  geom_bar(stat = "identity", alpha = 0.8) +
  scale_fill_manual(values = c("FALSE" = "steelblue", "TRUE" = "#E74C3C"), 
                    labels = c("AI Model", "Human"), name = "") +
  geom_text(aes(label = sprintf("%.3f", rmsle_avg)), hjust = -0.1, size = 3) +
  coord_flip() +
  labs(title = "Human Nutritionist vs. Top AI Models",
       subtitle = "RMSLE (Root Mean Squared Log Error) - Lower is better",
       x = "", y = "RMSLE") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(face = "bold", size = 14),
        legend.position = "top",
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/comparison_rmsle_top10.png", p1, width = 10, height = 7, dpi = 300, bg = "white")

# 1b. Bar plot including NEW models
top10_with_new_plot_data <- all_data_with_new %>%
  arrange(rmsle_avg) %>%
  head(10) %>%
  mutate(
    is_human = model == "Human Nutritionist",
    is_new = grepl("NEW MODEL", model),
    model_short = gsub("\\s*\\[NEW MODEL\\]", "", model),
    model_short = gsub("(.*?)\\s*\\(.*", "\\1", model_short),
    model_short = ifelse(nchar(model_short) > 30, paste0(substr(model_short, 1, 27), "..."), model_short)
  )

p1b <- ggplot(top10_with_new_plot_data, aes(x = reorder(model_short, rmsle_avg), y = rmsle_avg, fill = interaction(is_human, is_new))) +
  geom_bar(stat = "identity", alpha = 0.8) +
  scale_fill_manual(values = c("FALSE.FALSE" = "steelblue", "TRUE.FALSE" = "#E74C3C", "FALSE.TRUE" = "#9B59B6"), 
                    labels = c("AI Model (Prompt Eng.)", "Human", "AI Model (NEW)"), name = "") +
  geom_text(aes(label = sprintf("%.3f", rmsle_avg)), hjust = -0.1, size = 3) +
  coord_flip() +
  labs(title = "Human Nutritionist vs. AI Models (Including New Models)",
       subtitle = "RMSLE (Root Mean Squared Log Error) - Lower is better",
       x = "", y = "RMSLE") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(face = "bold", size = 14),
        legend.position = "top",
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/comparison_rmsle_top10_with_new.png", p1b, width = 10, height = 7, dpi = 300, bg = "white")

# 2. Radar/Spider chart comparison for nutrients
library(fmsb)

# Prepare data for radar chart: Human vs Best AI
radar_data_df <- comparison_detailed %>%
  head(2) %>%
  select(model, mae_kcal, mae_carbs, mae_proteins, mae_fat)

model_names <- radar_data_df$model
radar_data <- as.data.frame(radar_data_df[, -1])
rownames(radar_data) <- model_names

# Normalize to 0-100 scale (inverted: lower error = higher score)
max_vals <- apply(radar_data, 2, max)
radar_normalized <- 100 * (1 - sweep(radar_data, 2, max_vals, "/"))

# Add max and min rows for fmsb
radar_plot_data <- rbind(
  rep(100, ncol(radar_normalized)),  # max
  rep(0, ncol(radar_normalized)),    # min
  radar_normalized
)

# Create radar chart
png("results/human_performance/comparison_radar_nutrients.png", width = 800, height = 800, res = 150, bg = "white")
par(mar = c(1, 1, 3, 1))
radarchart(radar_plot_data,
           axistype = 1,
           pcol = c("#E74C3C", "#3498DB"),
           pfcol = c(rgb(0.9, 0.3, 0.24, 0.3), rgb(0.2, 0.6, 0.86, 0.3)),
           plwd = 2,
           plty = 1,
           cglcol = "grey", cglwd = 0.8,
           axislabcol = "grey20",
           vlcex = 0.9,
           title = "Human vs. Best AI Model: Nutrient Estimation Accuracy\n(Higher score = Better performance)")
legend("topright", 
       legend = model_names,
       col = c("#E74C3C", "#3498DB"),
       lty = 1, lwd = 2, cex = 0.9, bty = "n")
dev.off()

# 3. Grouped bar chart: MAE by nutrient
mae_long <- comparison_detailed %>%
  head(6) %>%
  select(model, mae_kcal, mae_carbs, mae_proteins, mae_fat) %>%
  pivot_longer(cols = starts_with("mae_"), names_to = "nutrient", values_to = "mae") %>%
  mutate(
    nutrient = gsub("mae_", "", nutrient),
    is_human = model == "Human Nutritionist",
    model_short = gsub("(.*?)\\s*\\(.*", "\\1", model),
    model_short = ifelse(nchar(model_short) > 25, paste0(substr(model_short, 1, 22), "..."), model_short)
  )

p3 <- ggplot(mae_long, aes(x = nutrient, y = mae, fill = model_short)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.8) +
  scale_fill_brewer(palette = "Set2", name = "Model") +
  labs(title = "MAE Comparison by Nutrient: Human vs Top 5 AI Models",
       subtitle = "Mean Absolute Error - Lower is better",
       x = "Nutrient", y = "MAE") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(face = "bold", size = 13),
        legend.position = "bottom",
        legend.text = element_text(size = 8),
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/comparison_mae_by_nutrient.png", p3, width = 12, height = 7, dpi = 300, bg = "white")

# 4. All metrics comparison: Human vs Best AI
metrics_comparison <- comparison_detailed %>%
  head(2) %>%
  select(model, MAE = mae_avg, RMSLE = rmsle_avg, sMAPE = smape_avg) %>%
  pivot_longer(cols = c(MAE, RMSLE, sMAPE), names_to = "metric", values_to = "value")

p4 <- ggplot(metrics_comparison, aes(x = metric, y = value, fill = model)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.8, width = 0.7) +
  scale_fill_manual(values = c("Human Nutritionist" = "#E74C3C", 
                                setNames("steelblue", comparison_detailed$model[2])),
                    name = "") +
  geom_text(aes(label = sprintf("%.2f", value)), 
            position = position_dodge(width = 0.7), vjust = -0.5, size = 3.5) +
  labs(title = "Human Nutritionist vs. Best AI Model: All Metrics",
       subtitle = "Macro-averaged performance across all nutrients",
       x = "Metric", y = "Value") +
  theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold", size = 14),
        legend.position = "top",
        plot.background = element_rect(fill = "white", color = NA),
        panel.background = element_rect(fill = "white", color = NA))

ggsave("results/human_performance/comparison_all_metrics.png", p4, width = 9, height = 7, dpi = 300, bg = "white")

cat("\n✓ All visualizations saved!\n")
cat("\n=== SUMMARY ===\n")
cat(sprintf("Human RMSLE: %.4f\n", human_metrics$rmsle_avg))
cat(sprintf("Best AI RMSLE: %.4f (%s)\n", top5_models$rmsle_avg[1], top5_models$model[1]))
cat(sprintf("Human ranks #%d out of %d evaluated systems\n", human_rank, nrow(all_data)))
