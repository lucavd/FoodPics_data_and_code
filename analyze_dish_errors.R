# Analyze dish-level errors across all models
# Find which dishes have the highest and lowest prediction errors
# Dataset: 50 pics - 1 pic - 1st set - temp 01

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

# ============================================================================
# LOAD DATA
# ============================================================================

# Load prediction results from all 3 sets (1-pic setup)
results_set1 <- read.csv("results/different_pics_number/50 pics - 1 pic - 1st set - temp 01/nutrition_results_ellmer_1pic.csv", 
                         stringsAsFactors = FALSE) %>%
  mutate(set = "set1")

results_set2 <- read.csv("results/different_pics_number/50 pics - 1 pic - 2nd set/nutrition_results_ellmer_1pic.csv", 
                         stringsAsFactors = FALSE) %>%
  mutate(set = "set2")

results_set3 <- read.csv("results/different_pics_number/50 pics - 1 pic - 3rd set/nutrition_results_ellmer_1pic.csv", 
                         stringsAsFactors = FALSE) %>%
  mutate(set = "set3")

# Combine all results
results <- bind_rows(results_set1, results_set2, results_set3)

# Load truth values from all 3 sets
truth_set1 <- read.csv("nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv",
                       stringsAsFactors = FALSE)
truth_set2 <- read.csv("nutrition5k_rgb/set 2 (seed 321) - temp 01/truth_nutritional_content.csv",
                       stringsAsFactors = FALSE)
truth_set3 <- read.csv("nutrition5k_rgb/set 3 (seed 995) - temp 01/truth_nutritional_content.csv",
                       stringsAsFactors = FALSE)

# Combine all truth values and remove duplicates
truth <- bind_rows(truth_set1, truth_set2, truth_set3) %>%
  mutate(picture = gsub("_rgb$", "", picture)) %>%
  select(picture, kcal_true = kcal, carbs_true = carbs, 
         proteins_true = proteins, fat_true = fat, fibres_true = fibres) %>%
  distinct(picture, .keep_all = TRUE)

cat(sprintf("Loaded %d predictions from 3 sets (%d models per set)\n",
            nrow(results), 
            length(unique(results$model))))
cat(sprintf("Loaded %d ground truth entries\n", nrow(truth)))

# ============================================================================
# MERGE AND CALCULATE ERRORS
# ============================================================================

# Join predictions with truth
data_with_truth <- results %>%
  inner_join(truth, by = "picture")

cat(sprintf("Successfully merged: %d rows\n", nrow(data_with_truth)))
cat(sprintf("Unique dishes: %d\n\n", length(unique(data_with_truth$picture))))

# Calculate RMSLE for each prediction (following memory about evaluation metrics)
calculate_rmsle <- function(pred, actual) {
  epsilon <- 1
  sqrt((log(pred + epsilon) - log(actual + epsilon))^2)
}

# Calculate errors per prediction
dish_errors <- data_with_truth %>%
  mutate(
    # Calculate RMSLE for each nutrient
    rmsle_kcal = calculate_rmsle(kcal, kcal_true),
    rmsle_carbs = calculate_rmsle(carbs, carbs_true),
    rmsle_proteins = calculate_rmsle(proteins, proteins_true),
    rmsle_fat = calculate_rmsle(fat, fat_true),
    # Average RMSLE across all nutrients (macro-average)
    avg_rmsle = (rmsle_kcal + rmsle_carbs + rmsle_proteins + rmsle_fat) / 4
  )

# Calculate average error per dish across ALL models and strategies
avg_dish_errors <- dish_errors %>%
  group_by(picture) %>%
  summarise(
    n_predictions = n(),
    mean_rmsle = mean(avg_rmsle, na.rm = TRUE),
    sd_rmsle = sd(avg_rmsle, na.rm = TRUE),
    min_rmsle = min(avg_rmsle, na.rm = TRUE),
    max_rmsle = max(avg_rmsle, na.rm = TRUE),
    median_rmsle = median(avg_rmsle, na.rm = TRUE),
    # Also calculate nutrient-specific averages
    mean_rmsle_kcal = mean(rmsle_kcal, na.rm = TRUE),
    mean_rmsle_carbs = mean(rmsle_carbs, na.rm = TRUE),
    mean_rmsle_proteins = mean(rmsle_proteins, na.rm = TRUE),
    mean_rmsle_fat = mean(rmsle_fat, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(mean_rmsle))

# ============================================================================
# IDENTIFY TOP 5 WORST AND BEST DISHES
# ============================================================================

# Get top 5 worst dishes (highest errors)
top5_worst <- avg_dish_errors %>%
  slice_head(n = 5)

# Get top 5 best dishes (lowest errors)
top5_best <- avg_dish_errors %>%
  slice_tail(n = 5) %>%
  arrange(mean_rmsle)

# ============================================================================
# PRINT RESULTS
# ============================================================================

cat("\n=================================================================\n")
cat("TOP 5 DISHES WITH HIGHEST ERRORS (Highest average RMSLE)\n")
cat("=================================================================\n\n")

for (i in 1:nrow(top5_worst)) {
  dish <- top5_worst$picture[i]
  cat(sprintf("%d. %s\n", i, dish))
  cat(sprintf("   Average RMSLE: %.3f (SD: %.3f, Range: %.3f - %.3f)\n", 
              top5_worst$mean_rmsle[i], 
              top5_worst$sd_rmsle[i],
              top5_worst$min_rmsle[i], 
              top5_worst$max_rmsle[i]))
  cat(sprintf("   By nutrient - kcal: %.3f, carbs: %.3f, proteins: %.3f, fat: %.3f\n",
              top5_worst$mean_rmsle_kcal[i],
              top5_worst$mean_rmsle_carbs[i],
              top5_worst$mean_rmsle_proteins[i],
              top5_worst$mean_rmsle_fat[i]))
  
  # Show true values
  true_vals <- truth %>% filter(picture == dish)
  if(nrow(true_vals) > 0) {
    cat(sprintf("   True values: kcal=%.1f, carbs=%.1f, proteins=%.1f, fat=%.1f\n",
                true_vals$kcal_true, true_vals$carbs_true, 
                true_vals$proteins_true, true_vals$fat_true))
  }
  cat("\n")
}

cat("\n=================================================================\n")
cat("TOP 5 DISHES WITH LOWEST ERRORS (Lowest average RMSLE)\n")
cat("=================================================================\n\n")

for (i in 1:nrow(top5_best)) {
  dish <- top5_best$picture[i]
  cat(sprintf("%d. %s\n", i, dish))
  cat(sprintf("   Average RMSLE: %.3f (SD: %.3f, Range: %.3f - %.3f)\n", 
              top5_best$mean_rmsle[i], 
              top5_best$sd_rmsle[i],
              top5_best$min_rmsle[i], 
              top5_best$max_rmsle[i]))
  cat(sprintf("   By nutrient - kcal: %.3f, carbs: %.3f, proteins: %.3f, fat: %.3f\n",
              top5_best$mean_rmsle_kcal[i],
              top5_best$mean_rmsle_carbs[i],
              top5_best$mean_rmsle_proteins[i],
              top5_best$mean_rmsle_fat[i]))
  
  # Show true values
  true_vals <- truth %>% filter(picture == dish)
  if(nrow(true_vals) > 0) {
    cat(sprintf("   True values: kcal=%.1f, carbs=%.1f, proteins=%.1f, fat=%.1f\n",
                true_vals$kcal_true, true_vals$carbs_true, 
                true_vals$proteins_true, true_vals$fat_true))
  }
  cat("\n")
}

# ============================================================================
# CREATE VISUALIZATIONS
# ============================================================================

output_dir <- "results/different_pics_number/dish_error_analysis"
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# Prepare data for visualization
top_bottom <- bind_rows(
  top5_worst %>% mutate(category = "Top 5 Highest Error"),
  top5_best %>% mutate(category = "Top 5 Lowest Error")
) %>%
  mutate(
    picture_label = gsub("dish_", "", picture),
    picture_label = factor(picture_label, levels = picture_label[order(mean_rmsle)])
  )

# Create main plot
p1 <- ggplot(top_bottom, aes(x = picture_label, y = mean_rmsle, fill = category)) +
  geom_col() +
  geom_errorbar(aes(ymin = pmax(0, mean_rmsle - sd_rmsle), 
                    ymax = mean_rmsle + sd_rmsle),
                width = 0.2, alpha = 0.7) +
  coord_flip() +
  scale_fill_manual(values = c("Top 5 Highest Error" = "#e74c3c", 
                                "Top 5 Lowest Error" = "#2ecc71")) +
  labs(
    title = "Dishes with Highest and Lowest Prediction Errors",
    subtitle = "Average RMSLE across all models (3 sets combined)",
    x = "Dish ID",
    y = "Average RMSLE",
    fill = "Category",
    caption = "Error bars show ±1 SD"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    legend.position = "top",
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA)
  )

ggsave(file.path(output_dir, "dish_error_analysis.png"), 
       plot = p1, width = 10, height = 6, dpi = 300)

cat("\n✓ Visualization saved to:", 
    file.path(output_dir, "dish_error_analysis.png"), "\n")

# Create nutrient-specific breakdown for worst dishes
worst_long <- top5_worst %>%
  select(picture, mean_rmsle_kcal, mean_rmsle_carbs, 
         mean_rmsle_proteins, mean_rmsle_fat) %>%
  pivot_longer(cols = starts_with("mean_rmsle_"), 
               names_to = "nutrient", 
               values_to = "rmsle") %>%
  mutate(
    nutrient = gsub("mean_rmsle_", "", nutrient),
    picture_label = gsub("dish_", "", picture)
  )

p2 <- ggplot(worst_long, aes(x = picture_label, y = rmsle, fill = nutrient)) +
  geom_col(position = "dodge") +
  coord_flip() +
  scale_fill_brewer(palette = "Set2") +
  labs(
    title = "Errors by Nutrient - Top 5 Worst Dishes",
    subtitle = "Average RMSLE for each nutrient",
    x = "Dish ID",
    y = "RMSLE",
    fill = "Nutrient"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    legend.position = "top",
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA)
  )

ggsave(file.path(output_dir, "worst_dishes_by_nutrient.png"), 
       plot = p2, width = 10, height = 6, dpi = 300)

cat("✓ Nutrient breakdown visualization saved to:", 
    file.path(output_dir, "worst_dishes_by_nutrient.png"), "\n")

# ============================================================================
# SAVE DETAILED RESULTS
# ============================================================================

# Save full ranking
write.csv(avg_dish_errors, 
          file.path(output_dir, "dish_errors_ranking.csv"), 
          row.names = FALSE)

cat("✓ Full ranking saved to:", 
    file.path(output_dir, "dish_errors_ranking.csv"), "\n")

# Save top/bottom lists
write.csv(top5_worst, 
          file.path(output_dir, "top5_worst_dishes.csv"), 
          row.names = FALSE)

write.csv(top5_best, 
          file.path(output_dir, "top5_best_dishes.csv"), 
          row.names = FALSE)

cat("✓ Top 5 worst/best saved\n")

# ============================================================================
# CREATE IMAGE PATCHWORK (TOP 5 WORST + TOP 5 BEST)
# ============================================================================

library(magick)
library(grid)

cat("\n=================================================================\n")
cat("CREATING IMAGE PATCHWORK\n")
cat("=================================================================\n\n")

# Function to find image path across all sets
find_dish_image <- function(dish_name) {
  image_name <- paste0(dish_name, "_rgb.png")
  possible_paths <- c(
    file.path("nutrition5k_rgb/set 1 (seed 123) - temp 01", image_name),
    file.path("nutrition5k_rgb/set 2 (seed 321) - temp 01", image_name),
    file.path("nutrition5k_rgb/set 3 (seed 995) - temp 01", image_name)
  )
  
  for (path in possible_paths) {
    if (file.exists(path)) {
      return(path)
    }
  }
  return(NULL)
}

# Function to create annotated image
create_annotated_image <- function(dish_name, dish_data, truth_data, rank, is_worst = TRUE) {
  img_path <- find_dish_image(dish_name)
  
  if (is.null(img_path)) {
    cat(sprintf("   ! Image not found for %s\n", dish_name))
    return(NULL)
  }
  
  # Load and resize image
  img <- image_read(img_path) %>%
    image_resize("400x300!")
  
  # Get dish description from results (take first available description for this dish)
  dish_description <- results %>%
    filter(picture == dish_name) %>%
    slice(1) %>%
    pull(description)
  
  # Add line breaks every 50 characters
  if (nchar(dish_description) > 50) {
    # Split into chunks of max 50 chars at word boundaries
    words <- strsplit(dish_description, " ")[[1]]
    lines <- character()
    current_line <- ""
    
    for (word in words) {
      if (nchar(current_line) + nchar(word) + 1 <= 50) {
        current_line <- if (current_line == "") word else paste(current_line, word)
      } else {
        lines <- c(lines, current_line)
        current_line <- word
      }
    }
    if (current_line != "") lines <- c(lines, current_line)
    
    dish_description <- paste(lines, collapse = "\n")
  }
  
  # Create annotation text with dish_id
  category_label <- if(is_worst) sprintf("#%d WORST - %s", rank, dish_name) else sprintf("#%d BEST - %s", rank, dish_name)
  category_color <- if(is_worst) "#e74c3c" else "#2ecc71"
  
  annotation <- sprintf(
    "%s\n%s\nRMSLE: %.3f\nTrue: %dkcal, %.1fg carbs\n%.1fg proteins, %.1fg fat",
    category_label,
    dish_description,
    dish_data$mean_rmsle,
    round(truth_data$kcal_true),
    truth_data$carbs_true,
    truth_data$proteins_true,
    truth_data$fat_true
  )
  
  # Add border to image
  img <- img %>%
    image_border(color = category_color, geometry = "5x5")
  
  # Add white space below for text (190 pixels)
  img <- img %>%
    image_extent(geometry = "410x500", gravity = "north", color = "white")
  
  # Add text below the image, aligned to top-left
  # Image is 300+10 (borders) = 310 pixels tall, text starts at 315
  img <- img %>%
    image_annotate(
      text = annotation,
      gravity = "northwest",
      size = 14,
      color = "black",
      weight = 700,
      location = "+10+315"
    )
  
  return(img)
}

# Create images for worst dishes
cat("Creating worst dishes images...\n")
worst_images <- list()
for (i in 1:nrow(top5_worst)) {
  dish <- top5_worst$picture[i]
  dish_data <- top5_worst[i, ]
  truth_data <- truth %>% filter(picture == dish)
  
  img <- create_annotated_image(dish, dish_data, truth_data, i, is_worst = TRUE)
  if (!is.null(img)) {
    worst_images[[i]] <- img
    cat(sprintf("   ✓ %s\n", dish))
  }
}

# Create images for best dishes
cat("\nCreating best dishes images...\n")
best_images <- list()
for (i in 1:nrow(top5_best)) {
  dish <- top5_best$picture[i]
  dish_data <- top5_best[i, ]
  truth_data <- truth %>% filter(picture == dish)
  
  img <- create_annotated_image(dish, dish_data, truth_data, i, is_worst = FALSE)
  if (!is.null(img)) {
    best_images[[i]] <- img
    cat(sprintf("   ✓ %s\n", dish))
  }
}

# Combine all images into patchwork
if (length(worst_images) > 0 && length(best_images) > 0) {
  cat("\nCreating patchwork...\n")
  
  # Append worst images horizontally
  worst_row <- image_append(do.call(c, worst_images))
  
  # Append best images horizontally
  best_row <- image_append(do.call(c, best_images))
  
  # Stack rows vertically
  patchwork <- image_append(c(worst_row, best_row), stack = TRUE)
  
  # Save patchwork
  output_path <- file.path(output_dir, "dish_patchwork_worst_vs_best.png")
  image_write(patchwork, output_path, format = "png")
  
  cat(sprintf("\n✓ Patchwork saved to: %s\n", output_path))
}

cat("\n=================================================================\n")
cat("ANALYSIS COMPLETED\n")
cat("=================================================================\n")
