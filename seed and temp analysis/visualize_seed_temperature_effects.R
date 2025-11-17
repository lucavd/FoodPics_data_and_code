# Visualization Script for Seed × Temperature Analysis
# Generates comprehensive plots for understanding main effects and interactions
# Run after analyze_seed_temperature_effects.R

library(tidyverse)
library(ggplot2)
library(patchwork)
library(viridis)
library(RColorBrewer)

# ============================================
# LOAD PRE-COMPUTED METRICS
# ============================================

cat("\n", strrep("=", 80), "\n")
cat("GENERATING VISUALIZATIONS\n")
cat(strrep("=", 80), "\n\n")

metrics_detailed <- read_csv("results/different_pics_number/comparison seed and temp/seed_temp_metrics_detailed.csv", 
                             show_col_types = FALSE)
metrics_aggregate <- read_csv("results/different_pics_number/comparison seed and temp/seed_temp_aggregate_stats.csv",
                              show_col_types = FALSE)
temp_effect <- read_csv("results/different_pics_number/comparison seed and temp/temperature_main_effect.csv",
                        show_col_types = FALSE)
seed_effect <- read_csv("results/different_pics_number/comparison seed and temp/seed_main_effect.csv",
                        show_col_types = FALSE)

output_dir <- "results/different_pics_number/comparison seed and temp"

# ============================================
# VISUALIZATION 1: Temperature Effect (Line Plot)
# ============================================

cat("Creating Plot 1: Temperature Effect...\n")

p1 <- temp_effect |>
  ggplot(aes(x = temperature, y = Mean_RMSLE)) +
  geom_line(size = 1.2, color = "#0070C0") +
  geom_point(size = 4, color = "#0070C0") +
  geom_errorbar(aes(ymin = Mean_RMSLE - SE_RMSLE, 
                    ymax = Mean_RMSLE + SE_RMSLE),
                width = 0.02, size = 0.8, color = "#0070C0") +
  geom_text(aes(label = sprintf("%.3f", Mean_RMSLE)),
            vjust = -1.5, size = 4, fontface = "bold") +
  labs(
    title = "Effect of Temperature on Model Performance",
    subtitle = "Dataset: Seed 123 (fixed), Temperature varied\nError bars show ±1 SE across all models",
    x = "Temperature",
    y = "Mean RMSLE (across models)"
  ) +
  scale_x_continuous(breaks = c(0.0, 0.1, 0.3)) +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", size = 16),
    panel.grid.minor = element_blank()
  )

ggsave(file.path(output_dir, "temperature_effect_lineplot.png"),
       p1, width = 10, height = 7, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 2: Seed Effect (Bar Plot)
# ============================================

cat("Creating Plot 2: Seed Effect...\n")

p2 <- seed_effect |>
  ggplot(aes(x = reorder(seed, Mean_RMSLE), y = Mean_RMSLE, fill = seed)) +
  geom_bar(stat = "identity", alpha = 0.8) +
  geom_errorbar(aes(ymin = Mean_RMSLE - SE_RMSLE, 
                    ymax = Mean_RMSLE + SE_RMSLE),
                width = 0.2, size = 0.8) +
  geom_text(aes(label = sprintf("%.3f", Mean_RMSLE)),
            vjust = -1, size = 4.5, fontface = "bold") +
  labs(
    title = "Effect of Dataset Seed on Model Performance",
    subtitle = "Temperature: 0.1 (fixed), Seed varied\nError bars show ±1 SE across all models",
    x = "Seed (Dataset)",
    y = "Mean RMSLE (across models)"
  ) +
  scale_fill_brewer(palette = "Set2") +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", size = 16),
    legend.position = "none",
    panel.grid.minor = element_blank()
  )

ggsave(file.path(output_dir, "seed_effect_barplot.png"),
       p2, width = 10, height = 7, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 3: Heatmap (Seed × Temperature)
# ============================================

cat("Creating Plot 3: Interaction Heatmap...\n")

# Create heatmap data
heatmap_data <- metrics_aggregate |>
  select(seed, temp_label, Median_RMSLE) |>
  mutate(
    seed = factor(seed, levels = c("Seed_123", "Seed_321", "Seed_995")),
    temp_label = factor(temp_label, levels = c("Temp_0.0", "Temp_0.1", "Temp_0.3"))
  )

p3 <- heatmap_data |>
  ggplot(aes(x = temp_label, y = seed, fill = Median_RMSLE)) +
  geom_tile(color = "white", size = 1.5) +
  geom_text(aes(label = sprintf("%.3f", Median_RMSLE)),
            size = 6, fontface = "bold", color = "white") +
  scale_fill_viridis(option = "plasma", direction = -1, name = "Median\nRMSLE") +
  labs(
    title = "Seed × Temperature Interaction Heatmap",
    subtitle = "Median RMSLE across all models for each configuration",
    x = "Temperature",
    y = "Dataset Seed"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", size = 16),
    axis.text = element_text(size = 12),
    panel.grid = element_blank()
  )

ggsave(file.path(output_dir, "seed_temp_interaction_heatmap.png"),
       p3, width = 10, height = 7, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 4: Distribution Boxplots
# ============================================

cat("Creating Plot 4: Distribution Boxplots...\n")

# Temperature distributions (Seed 123 only)
p4a <- metrics_detailed |>
  filter(seed == "Seed_123") |>
  ggplot(aes(x = factor(temperature), y = Overall_RMSLE, fill = temp_label)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.5) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 1.5) +
  stat_summary(fun = mean, geom = "point", shape = 23, size = 4, 
               fill = "red", color = "darkred") +
  labs(
    title = "Temperature Effect Distribution",
    subtitle = "Red diamond = mean, Each point = one model",
    x = "Temperature",
    y = "Overall RMSLE"
  ) +
  scale_fill_brewer(palette = "Blues", name = "Temperature") +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none")

# Seed distributions (Temp 0.1 only)
p4b <- metrics_detailed |>
  filter(temperature == 0.1) |>
  ggplot(aes(x = seed, y = Overall_RMSLE, fill = seed)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.5) +
  geom_jitter(width = 0.2, alpha = 0.3, size = 1.5) +
  stat_summary(fun = mean, geom = "point", shape = 23, size = 4, 
               fill = "red", color = "darkred") +
  labs(
    title = "Seed Effect Distribution",
    subtitle = "Red diamond = mean, Each point = one model",
    x = "Dataset Seed",
    y = "Overall RMSLE"
  ) +
  scale_fill_brewer(palette = "Set2", name = "Seed") +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none",
        axis.text.x = element_text(angle = 15, hjust = 1))

# Combine
p4 <- p4a + p4b +
  plot_annotation(
    title = "RMSLE Distributions by Factor",
    theme = theme(plot.title = element_text(face = "bold", size = 16, hjust = 0.5))
  )

ggsave(file.path(output_dir, "rmsle_distributions_boxplots.png"),
       p4, width = 14, height = 7, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 5: Model Ranking Stability
# ============================================

cat("Creating Plot 5: Model Ranking Stability...\n")

# Get top 10 models overall
top_models <- metrics_detailed |>
  group_by(model) |>
  summarise(mean_rmsle = mean(Overall_RMSLE, na.rm = TRUE)) |>
  arrange(mean_rmsle) |>
  slice_head(n = 10) |>
  pull(model)

# Track their rankings across configurations
ranking_data <- metrics_detailed |>
  filter(model %in% top_models) |>
  group_by(config_id, seed, temp_label) |>
  mutate(rank = rank(Overall_RMSLE)) |>
  ungroup() |>
  mutate(config_label = paste0(seed, "\n", temp_label))

p5 <- ranking_data |>
  ggplot(aes(x = config_label, y = rank, group = model, color = model)) +
  geom_line(size = 1, alpha = 0.7) +
  geom_point(size = 3, alpha = 0.8) +
  scale_y_reverse(breaks = 1:10) +
  labs(
    title = "Top 10 Models: Ranking Stability Across Configurations",
    subtitle = "Lower rank = better performance. Lines show how each model's rank changes",
    x = "Configuration (Seed × Temperature)",
    y = "Rank (1 = best)",
    color = "Model"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    axis.text.x = element_text(angle = 45, hjust = 1),
    legend.position = "right",
    legend.text = element_text(size = 8)
  )

ggsave(file.path(output_dir, "model_ranking_stability_top10.png"),
       p5, width = 14, height = 8, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 6: Nutrient-Specific Effects
# ============================================

cat("Creating Plot 6: Nutrient-Specific Effects...\n")

# Temperature effect by nutrient
nutrient_temp_data <- metrics_detailed |>
  filter(seed == "Seed_123") |>
  select(temp_label, temperature, model, 
         RMSLE_kcal, RMSLE_carbs, RMSLE_proteins, RMSLE_fat) |>
  pivot_longer(cols = starts_with("RMSLE_"),
               names_to = "nutrient",
               values_to = "rmsle") |>
  mutate(nutrient = str_remove(nutrient, "RMSLE_")) |>
  group_by(temp_label, temperature, nutrient) |>
  summarise(mean_rmsle = mean(rmsle, na.rm = TRUE),
            se_rmsle = sd(rmsle, na.rm = TRUE) / sqrt(n()),
            .groups = 'drop')

p6 <- nutrient_temp_data |>
  ggplot(aes(x = temperature, y = mean_rmsle, color = nutrient, group = nutrient)) +
  geom_line(size = 1.2) +
  geom_point(size = 3) +
  geom_errorbar(aes(ymin = mean_rmsle - se_rmsle, ymax = mean_rmsle + se_rmsle),
                width = 0.02, alpha = 0.7) +
  facet_wrap(~ nutrient, scales = "free_y", ncol = 2) +
  labs(
    title = "Temperature Effect by Nutrient (Seed 123)",
    subtitle = "Different nutrients show different sensitivity to temperature changes",
    x = "Temperature",
    y = "Mean RMSLE"
  ) +
  scale_color_brewer(palette = "Set1", name = "Nutrient") +
  scale_x_continuous(breaks = c(0.0, 0.1, 0.3)) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    strip.text = element_text(face = "bold", size = 12),
    legend.position = "bottom"
  )

ggsave(file.path(output_dir, "temperature_effect_by_nutrient.png"),
       p6, width = 12, height = 10, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 7: IQR Analysis
# ============================================

cat("Creating Plot 7: IQR (Consistency) Analysis...\n")

# Temperature effect on consistency
iqr_temp_data <- metrics_detailed |>
  filter(seed == "Seed_123") |>
  group_by(temp_label, temperature) |>
  summarise(
    mean_iqr = mean(IQR, na.rm = TRUE),
    se_iqr = sd(IQR, na.rm = TRUE) / sqrt(n()),
    .groups = 'drop'
  )

p7a <- iqr_temp_data |>
  ggplot(aes(x = temperature, y = mean_iqr)) +
  geom_line(size = 1.2, color = "#D11919") +
  geom_point(size = 4, color = "#D11919") +
  geom_errorbar(aes(ymin = mean_iqr - se_iqr, ymax = mean_iqr + se_iqr),
                width = 0.02, size = 0.8, color = "#D11919") +
  labs(
    title = "Temperature Effect on Prediction Consistency",
    subtitle = "IQR = Interquartile Range of normalized errors (lower = more consistent)",
    x = "Temperature",
    y = "Mean IQR"
  ) +
  scale_x_continuous(breaks = c(0.0, 0.1, 0.3)) +
  theme_minimal(base_size = 12)

# Seed effect on consistency
iqr_seed_data <- metrics_detailed |>
  filter(temperature == 0.1) |>
  group_by(seed) |>
  summarise(
    mean_iqr = mean(IQR, na.rm = TRUE),
    se_iqr = sd(IQR, na.rm = TRUE) / sqrt(n()),
    .groups = 'drop'
  )

p7b <- iqr_seed_data |>
  ggplot(aes(x = reorder(seed, mean_iqr), y = mean_iqr, fill = seed)) +
  geom_bar(stat = "identity", alpha = 0.8) +
  geom_errorbar(aes(ymin = mean_iqr - se_iqr, ymax = mean_iqr + se_iqr),
                width = 0.2, size = 0.8) +
  labs(
    title = "Seed Effect on Prediction Consistency",
    subtitle = "IQR = Interquartile Range of normalized errors (lower = more consistent)",
    x = "Dataset Seed",
    y = "Mean IQR"
  ) +
  scale_fill_brewer(palette = "Set2") +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none")

p7 <- p7a + p7b +
  plot_annotation(
    title = "Prediction Consistency Analysis",
    theme = theme(plot.title = element_text(face = "bold", size = 16, hjust = 0.5))
  )

ggsave(file.path(output_dir, "iqr_consistency_analysis.png"),
       p7, width = 14, height = 7, dpi = 300, bg = "white")

# ============================================
# VISUALIZATION 8: Best Configuration Summary
# ============================================

cat("Creating Plot 8: Best Configuration Summary...\n")

# Find best model for each configuration
best_per_config <- metrics_detailed |>
  group_by(config_id, seed, temp_label) |>
  slice_min(Overall_RMSLE, n = 1) |>
  ungroup() |>
  mutate(config_label = paste0(seed, "\n", temp_label))

p8 <- best_per_config |>
  ggplot(aes(x = reorder(config_label, Overall_RMSLE), y = Overall_RMSLE, 
             fill = seed)) +
  geom_bar(stat = "identity", alpha = 0.8) +
  geom_text(aes(label = sprintf("%.3f\n%s", Overall_RMSLE, 
                                str_trunc(model, 25))),
            hjust = -0.1, size = 3, fontface = "bold") +
  coord_flip() +
  labs(
    title = "Best Model Performance by Configuration",
    subtitle = "Showing the single best-performing model for each Seed × Temperature combination",
    x = "Configuration (Seed × Temperature)",
    y = "Overall RMSLE (lower is better)",
    fill = "Seed"
  ) +
  scale_fill_brewer(palette = "Set2") +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    legend.position = "bottom"
  ) +
  ylim(0, max(best_per_config$Overall_RMSLE) * 1.3)

ggsave(file.path(output_dir, "best_model_per_configuration.png"),
       p8, width = 12, height = 8, dpi = 300, bg = "white")

# Save best models table
write_csv(best_per_config |> 
            select(config_id, seed, temp_label, model, Overall_RMSLE, Overall_sMAPE, Overall_MAE, IQR),
          file.path(output_dir, "best_models_per_configuration.csv"))

cat("\n", strrep("=", 80), "\n")
cat("VISUALIZATION COMPLETE\n")
cat(strrep("=", 80), "\n")
cat("\nGenerated 8 comprehensive visualizations in:\n")
cat("  results/different_pics_number/comparison seed and temp/\n\n")
