# Food nutrition analyzer using ellmer package with single RGB image
# Install packages if needed: install.packages(c("ellmer", "magick"))
#
# Prima di creare il chat (o all’inizio dello script)
options(ellmer_timeout_s = 600)      # es. 10 minuti
options(ellmer_max_tries = 3)        # retry di default; aumenta se serve

# Verifica cosa è attivo
getOption("ellmer_timeout_s")
getOption("ellmer_max_tries")

library(ellmer)
library(magick)  # Required for image processing in content_image_file()
library(jsonlite)  # Required for JSON parsing fallback
library(dplyr)  # Required for data manipulation (select, mutate, distinct, etc.)

# Note: ellmer functions like chat_openrouter, params, content_image_file,
# type_object, type_string, type_number are loaded from the ellmer package

# Configuration
OPENROUTER_API_KEY <- Sys.getenv("OPENROUTER_API_KEY")
if (OPENROUTER_API_KEY == "") {
  stop("Please set OPENROUTER_API_KEY environment variable")
}

# List of models to test (vision-capable models on OpenRouter - Updated Sept 2025)
models <- c(
 #  # OpenAI GPT-5 series (use reasoning tokens, need special handling)
 #  "openai/gpt-5",
 #  "openai/gpt-5-mini",
 #  "openai/gpt-5-nano",
 #  "openai/gpt-5-chat",
 "openai/gpt-5-pro",
 "anthropic/claude-haiku-4.5",
 #
 #  # OpenAI GPT-4 series (proven to work)
 #  "openai/gpt-4o",
 #  "openai/gpt-4o-mini",
 #  "openai/gpt-4.1",
 #  "openai/gpt-4.1-mini",
 #  "openai/gpt-4.1-nano",
 #
 #  # Anthropic Claude 4 series (newest)
 #  "anthropic/claude-opus-4",
 #  "anthropic/claude-opus-4.1",
 #  "anthropic/claude-sonnet-4",
 #  "anthropic/claude-sonnet-4.5",
 #
 #  # Anthropic Claude 3.5 (proven to work)
 #  "anthropic/claude-3.7-sonnet",
 #  "anthropic/claude-3.7-sonnet:thinking",
 #  "anthropic/claude-3-opus",
 #  "anthropic/claude-3-haiku",
 #
 #  # Google Gemini 2.5 series (newest)
 #  "google/gemini-2.5-flash",
 #  "google/gemini-2.5-flash-lite",
 #  "google/gemini-2.5-pro",
 #
 #  # Google Gemini 2.0 (proven to work)
 #  "google/gemini-2.0-flash-001",
 #
 #  # Google Gemma
 #  "google/gemma-3-27b-it",
 #  "google/gemma-3-12b-it",
 #
 #  # X.AI Grok (newest)
 #  "x-ai/grok-4-fast",
 #  "x-ai/grok-4",
 #
 #  # Mistral/Pixtral (proven to work)
 #  "mistralai/pixtral-12b",
 #  "mistralai/pixtral-large-2411",
 #  "mistralai/mistral-small-3.2-24b-instruct:free",
 #  "mistralai/mistral-medium-3.1",
 #
 #  # Qwen Vision (newest)
 #  "qwen/qwen3-vl-235b-a22b-instruct",
 #  "qwen/qwen3-vl-235b-a22b-thinking",
 #  "qwen/qwen2.5-vl-32b-instruct:free",
 #  "qwen/qwen-2-vl-72b-instruct",
 #
 #  # Meta Llama Vision
 #  "meta-llama/llama-3.2-90b-vision-instruct",
 #  "meta-llama/llama-4-maverick:free",
 #  "meta-llama/llama-4-scout",
 #
 #  # ByteDance
 #  "bytedance/ui-tars-1.5-7b",

 # New Models
 #"openai/gpt-5-image",
 #"openai/gpt-5-image-mini",
 "openrouter/andromeda-alpha"

)

# Define the structured output type for nutritional data
nutrition_type <- type_object(
  "Nutritional analysis of food dish from single RGB image",
  picture = type_string("Dish identifier"),
  kcal = type_number("Total calories for the entire portion"),
  carbs = type_number("Carbohydrates in grams"),
  proteins = type_number("Proteins in grams"),
  fat = type_number("Fat in grams", required = FALSE),
  fibres = type_number("Dietary fiber in grams", required = FALSE),
  description = type_string("Brief description of the food items observed")
)

# Models that support structured output reliably
structured_models <- c(
  "openai/gpt-4o", "openai/gpt-4o-mini",
  "openai/gpt-4.1", "openai/gpt-4.1-mini", "openai/gpt-4.1-nano",
  "openai/gpt-5", "openai/gpt-5-mini", "openai/gpt-5-nano",
  "openai/gpt-5-chat", "openai/gpt-5-pro","openai/gpt-5-image", "openai/gpt-5-image-mini",
  "google/gemini-2.0-flash-001", "google/gemini-2.5-flash",
  "google/gemini-2.5-flash-lite", "google/gemini-2.5-pro"
)

# Function to call ellmer with hybrid approach (structured + JSON fallback)
call_ellmer_single_hybrid <- function(model, image_path, dish_id) {

  # Create chat object with ellmer using the specified model and parameters
  chat <- chat_openrouter(
    model = model,
    api_key = OPENROUTER_API_KEY,
    params = params(
      temperature = 0.1,
      max_tokens = 5000
    ),
    echo = "none"  # Don't echo to console, we'll handle output
  )

  # Try structured output first if model supports it
  if (model %in% structured_models) {

    prompt_structured <- sprintf("Analyze this RGB food image (%s) and provide nutritional estimates for the ENTIRE PORTION shown.

Use the RGB image to provide the most accurate nutritional estimates for the complete dish.

Be precise with numbers, no ranges. Estimate for the full portion visible.", dish_id)

    tryCatch({
      response <- chat$chat_structured(
        prompt_structured,
        content_image_file(image_path, resize = "high"),
        type = nutrition_type
      )

      if (!is.null(response)) {
        # Ensure picture field matches dish_id
        if (is.null(response$picture) || response$picture == "") {
          response$picture <- dish_id
        }

        # Provide defaults for optional fields if missing
        if (is.null(response$fat)) response$fat <- NA
        if (is.null(response$fibres)) response$fibres <- NA
        if (is.null(response$description) || response$description == "") {
          response$description <- "Food items in RGB image"
        }

        return(data.frame(
          model = model,
          picture = as.character(response$picture),
          kcal = as.numeric(response$kcal),
          carbs = as.numeric(response$carbs),
          proteins = as.numeric(response$proteins),
          fat = as.numeric(response$fat),
          fibres = as.numeric(response$fibres),
          description = as.character(response$description),
          stringsAsFactors = FALSE
        ))
      }
    }, error = function(e) {
      # If structured output fails, continue to JSON fallback
      message(sprintf("Structured output failed for %s, trying JSON fallback", model))
    })
  }

  # JSON fallback approach for models that don't support structured output
  prompt_json <- sprintf("Analyze this RGB food image (%s) and provide nutritional estimates for the ENTIRE PORTION shown.

Return ONLY a JSON object with these exact fields:
{
  \"picture\": \"%s\",
  \"kcal\": <number>,
  \"carbs\": <grams>,
  \"proteins\": <grams>,
  \"fat\": <grams>,
  \"fibres\": <grams>,
  \"description\": \"<brief description of the food items seen>\"
}
Be precise with numbers, no ranges. Estimate for the full portion visible.", dish_id, dish_id)

  tryCatch({
    response <- chat$chat(
      prompt_json,
      content_image_file(image_path, resize = "high")
    )

    response_text <- as.character(response)

    if (!is.null(response_text) && nchar(response_text) > 0) {

      # Clean the response (remove markdown code blocks if present)
      clean_text <- gsub("```json\\s*|```\\s*", "", response_text)

      # Remove thinking tokens (for models like Kimi and GLM)
      clean_text <- gsub("◁think▷.*?◁/think▷", "", clean_text)
      clean_text <- gsub("<\\|think\\|>.*?<\\|/think\\|>", "", clean_text)
      clean_text <- gsub("<\\|begin_of_box\\|>", "", clean_text)
      clean_text <- gsub("<\\|end_of_box\\|>", "", clean_text)
      clean_text <- gsub("<\\|.*?\\|>", "", clean_text)

      # Remove any text before the first { and after the last }
      clean_text <- sub("^[^\\{]*", "", clean_text)
      clean_text <- sub("\\}[^\\}]*$", "}", clean_text)

      # Remove trailing commas before }
      clean_text <- gsub(",\\s*\\}", "}", clean_text)
      clean_text <- gsub(",\\s*$", "", clean_text)
      clean_text <- trimws(clean_text)

      # Sometimes the response might be incomplete, try to fix it
      if (!grepl("\\}\\s*$", clean_text)) {
        clean_text <- paste0(clean_text, "}")
      }

      # Parse JSON
      parsed <- jsonlite::fromJSON(clean_text)

      # Handle incomplete JSON
      if (is.null(parsed$fat)) parsed$fat <- NA
      if (is.null(parsed$fibres)) parsed$fibres <- NA
      if (is.null(parsed$description)) {
        parsed$description <- "Food items in RGB image"
      }

      # Return as data frame row
      return(data.frame(
        model = model,
        picture = as.character(parsed$picture),
        kcal = as.numeric(parsed$kcal),
        carbs = as.numeric(parsed$carbs),
        proteins = as.numeric(parsed$proteins),
        fat = as.numeric(parsed$fat),
        fibres = as.numeric(parsed$fibres),
        description = as.character(parsed$description),
        stringsAsFactors = FALSE
      ))

    } else {
      warning(sprintf("No content in response from %s", model))
      return(NULL)
    }

  }, error = function(e) {
    warning(sprintf("Failed to call ellmer with %s: %s", model, e$message))
    return(NULL)
  })
}

# Main processing
results <- data.frame()

# Get directories
rgb_dir <- "nutrition5k_rgb"

# Get all RGB images
rgb_images <- list.files(rgb_dir, pattern = "_rgb\\.png$", full.names = FALSE)

if (length(rgb_images) == 0) {
  stop("No RGB images found in nutrition5k_rgb/")
}

# Extract dish IDs from RGB images
dish_ids <- gsub("_rgb\\.png$", "", rgb_images)

cat(sprintf("Found %d dishes with RGB images in %s\n", length(dish_ids), rgb_dir))

# Process each dish with single RGB image
for (i in seq_along(dish_ids)) {
  dish_id <- dish_ids[i]

  # Define RGB image path
  rgb_path <- file.path(rgb_dir, paste0(dish_id, "_rgb.png"))

  cat(sprintf("\nProcessing dish %s (%d/%d) with single RGB image...\n", dish_id, i, length(dish_ids)))

  # Check that image exists
  if (!file.exists(rgb_path)) {
    cat(sprintf("  WARNING: Missing RGB image for %s\n", dish_id))
    next
  }

  # Test with each model using ellmer
  for (model in models) {
    cat(sprintf("  Testing %s...", model))

    result <- call_ellmer_single_hybrid(model, rgb_path, dish_id)

    if (!is.null(result)) {
      results <- rbind(results, result)
      cat(" OK\n")
    } else {
      cat(" FAILED\n")
    }

    # Delay to avoid rate limiting (increased from 1 to 3 seconds)
    Sys.sleep(3)
  }
}

# Create output directory if it doesn't exist
if (!dir.exists("results/new_models")) {
  dir.create("results/new_models", recursive = TRUE)
}

# Save results
write.csv(results, "results/new_models/nutrition_results_ellmer_1pic_NEW.csv", row.names = FALSE)
cat("\nResults saved to results/new_models/nutrition_results_ellmer_1pic_NEW.csv\n")
cat(sprintf("Successfully processed %d entries\n", nrow(results)))

# ========================================================================
# COMPARISON WITH GROUND TRUTH (Seed 123)
# ========================================================================
cat("\n", strrep("=", 70), "\n")
cat("PERFORMANCE ANALYSIS - Comparing predictions with ground truth\n")
cat(strrep("=", 70), "\n")

# Function to calculate RMSLE (Root Mean Squared Log Error)
calculate_rmsle <- function(predicted, actual) {
  sqrt(mean((log1p(pmax(predicted, 0)) - log1p(pmax(actual, 0)))^2, na.rm = TRUE))
}

# Function to calculate sMAPE (symmetric Mean Absolute Percentage Error)
calculate_smape <- function(predicted, actual) {
  mean(ifelse((abs(actual) + abs(predicted)) > 0,
              2 * abs(actual - predicted) / (abs(actual) + abs(predicted)), 0), na.rm = TRUE) * 100
}

# Load ground truth for seed 123
truth_file <- "nutrition5k_rgb/set 1 (seed 123) - temp 01/truth_nutritional_content.csv"
if (file.exists(truth_file)) {
  cat("\nLoading ground truth from:", truth_file, "\n")
  
  truth <- read.csv(truth_file, stringsAsFactors = FALSE)
  
  # Prepare truth data (remove _rgb suffix if present)
  truth_clean <- truth %>%
    select(picture, kcal_true = kcal, carbs_true = carbs, 
           proteins_true = proteins, fat_true = fat) %>%
    mutate(picture = gsub("_rgb$", "", picture)) %>%
    distinct()
  
  # Prepare predictions (rename nutrient columns)
  predictions <- results %>%
    select(model, picture, kcal_pred = kcal, carbs_pred = carbs, 
           proteins_pred = proteins, fat_pred = fat) %>%
    mutate(picture = gsub("_rgb$", "", picture))
  
  # Merge predictions with truth
  comparison <- predictions %>%
    left_join(truth_clean, by = "picture")
  
  cat(sprintf("Merged %d predictions with ground truth\n", nrow(comparison)))
  cat(sprintf("Valid comparisons: %d (with non-NA kcal_true)\n", sum(!is.na(comparison$kcal_true))))
  
  # Calculate metrics per model
  performance <- comparison %>%
    filter(!is.na(kcal_true)) %>%  # Only valid comparisons
    group_by(model) %>%
    summarise(
      n_dishes = n(),
      # MAE (Mean Absolute Error) - interpretable units
      mae_kcal = mean(abs(kcal_pred - kcal_true), na.rm = TRUE),
      mae_carbs = mean(abs(carbs_pred - carbs_true), na.rm = TRUE),
      mae_proteins = mean(abs(proteins_pred - proteins_true), na.rm = TRUE),
      mae_fat = mean(abs(fat_pred - fat_true), na.rm = TRUE),
      mae_avg = (mae_kcal + mae_carbs + mae_proteins + mae_fat) / 4,
      
      # RMSLE (Root Mean Squared Log Error) - robust to scale differences
      rmsle_kcal = calculate_rmsle(kcal_pred, kcal_true),
      rmsle_carbs = calculate_rmsle(carbs_pred, carbs_true),
      rmsle_proteins = calculate_rmsle(proteins_pred, proteins_true),
      rmsle_fat = calculate_rmsle(fat_pred, fat_true),
      rmsle_avg = (rmsle_kcal + rmsle_carbs + rmsle_proteins + rmsle_fat) / 4,
      
      # sMAPE (symmetric Mean Absolute Percentage Error) - % error
      smape_kcal = calculate_smape(kcal_pred, kcal_true),
      smape_carbs = calculate_smape(carbs_pred, carbs_true),
      smape_proteins = calculate_smape(proteins_pred, proteins_true),
      smape_fat = calculate_smape(fat_pred, fat_true),
      smape_avg = (smape_kcal + smape_carbs + smape_proteins + smape_fat) / 4,
      .groups = "drop"
    ) %>%
    arrange(rmsle_avg)  # Sort by RMSLE (primary metric)
  
  # Save comparison results
  write.csv(comparison, "results/new_models/comparison_with_truth_NEW.csv", row.names = FALSE)
  cat("\nDetailed comparison saved to: results/new_models/comparison_with_truth_NEW.csv\n")
  
  # Save performance metrics
  write.csv(performance, "results/new_models/performance_metrics_NEW.csv", row.names = FALSE)
  cat("Performance metrics saved to: results/new_models/performance_metrics_NEW.csv\n")
  
  # Display top performers
  cat("\n", strrep("-", 70), "\n")
  cat("TOP 5 MODELS (by RMSLE - lower is better):\n")
  cat(strrep("-", 70), "\n")
  print(performance %>% head(5) %>% select(model, n_dishes, rmsle_avg, smape_avg, mae_avg))
  
  cat("\n", strrep("=", 70), "\n")
  cat("ANALYSIS COMPLETE\n")
  cat(strrep("=", 70), "\n")
  
} else {
  cat("\nWARNING: Ground truth file not found:", truth_file, "\n")
  cat("Skipping performance analysis.\n")
}
