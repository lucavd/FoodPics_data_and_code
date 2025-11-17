library(ggplot2)
library(dplyr)

# Variance components data 
# Showing relative proportions (Model Architecture dominates at ~99.6% of explainable variance)
variance_data <- data.frame(
  Component = c("Model\nArchitecture", "Dataset\nSeed", "Temperature"),
  Variance = c(99.6, 0.3, 0.1),
  Order = c(1, 2, 3)
)

# Reorder for plotting
variance_data$Component <- factor(variance_data$Component, 
                                   levels = variance_data$Component)

# Create bar plot
p <- ggplot(variance_data, aes(x = Component, y = Variance, fill = Component)) +
  geom_bar(stat = "identity", width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%", Variance)), 
            vjust = -0.5,
            size = 5, fontface = "bold") +
  scale_fill_manual(values = c("#2E86AB", "#A23B72", "#F18F01")) +
  labs(
    title = "Variance Decomposition: Performance Attribution by Factor",
    subtitle = "Model architecture accounts for 99.6% of performance variance; seed and temperature effects are negligible",
    x = NULL,
    y = "Variance Explained (%)"
  ) +
  geom_hline(yintercept = 0, linetype = "solid", color = "black", linewidth = 0.5) +
  theme_minimal(base_size = 14) +
  theme(
    legend.position = "none",
    plot.title = element_text(face = "bold", size = 16, hjust = 0.5),
    plot.subtitle = element_text(size = 11, hjust = 0.5, color = "gray30", margin = margin(b = 15)),
    axis.text.x = element_text(size = 12, face = "bold"),
    axis.text.y = element_text(size = 11),
    axis.title.y = element_text(face = "bold", size = 13, margin = margin(r = 10)),
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    plot.margin = margin(20, 20, 20, 20)
  ) +
  scale_y_continuous(
    limits = c(0, 105),
    breaks = seq(0, 100, 20),
    expand = c(0, 0)
  )

# Save high-resolution figure
ggsave("results/figure5_variance_decomposition.png", 
       plot = p, 
       width = 10, 
       height = 7, 
       dpi = 300,
       bg = "white")

# Also save for article folder
ggsave("article/figure5_variance_decomposition.png", 
       plot = p, 
       width = 10, 
       height = 7, 
       dpi = 300,
       bg = "white")

cat("Figure 5 generated successfully!\n")
cat("Saved to:\n")
cat("  - results/figure5_variance_decomposition.png\n")
cat("  - article/figure5_variance_decomposition.png\n")
