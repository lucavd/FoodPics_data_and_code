# Food nutrition analyzer using ellmer package with single RGB image + description
# Install packages if needed: install.packages(c("ellmer", "magick"))

library(ellmer)
library(magick)  # Required for image processing in content_image_file()
library(jsonlite)  # Required for JSON parsing fallback

# Note: ellmer functions like chat_openrouter, params, content_image_file,
# type_object, type_string, type_number are loaded from the ellmer package

# Configuration
OPENROUTER_API_KEY <- Sys.getenv("OPENROUTER_API_KEY")
if (OPENROUTER_API_KEY == "") {
  stop("Please set OPENROUTER_API_KEY environment variable")
}

# List of models to test (high-quality models from prompt strategies analysis)
models <- c(
  # High-quality models from prompt engineering analysis
  "openai/gpt-5-chat",
  "openai/gpt-4o",
  "openai/gpt-4.1",
  "anthropic/claude-opus-4",
  "anthropic/claude-3.7-sonnet",
  "google/gemini-2.5-flash",
  "google/gemini-2.0-flash-001",
  "mistralai/pixtral-12b",
  "qwen/qwen2.5-vl-32b-instruct:free"

  # Other models (not used in this analysis)
  # # OpenAI GPT-5 series (use reasoning tokens, need special handling)
  # "openai/gpt-5",
  # "openai/gpt-5-mini",
  # "openai/gpt-5-nano",
  # "openai/gpt-5-pro",
  #
  # # OpenAI GPT-4 series (proven to work)
  # "openai/gpt-4o-mini",
  # "openai/gpt-4.1-mini",
  # "openai/gpt-4.1-nano",
  #
  # # Anthropic Claude 4 series (newest)
  # "anthropic/claude-opus-4.1",
  # "anthropic/claude-sonnet-4",
  # "anthropic/claude-sonnet-4.5",
  #
  # # Anthropic Claude 3.5 (proven to work)
  # "anthropic/claude-3.7-sonnet:thinking",
  # "anthropic/claude-3-opus",
  # "anthropic/claude-3-haiku",
  #
  # # Google Gemini 2.5 series (newest)
  # "google/gemini-2.5-flash-lite",
  # "google/gemini-2.5-pro",
  #
  # # Google Gemma
  # "google/gemma-3-27b-it",
  # "google/gemma-3-12b-it",
  #
  # # X.AI Grok (newest)
  # "x-ai/grok-4-fast",
  # "x-ai/grok-4",
  #
  # # Mistral/Pixtral (proven to work)
  # "mistralai/pixtral-large-2411",
  # "mistralai/mistral-small-3.2-24b-instruct:free",
  # "mistralai/mistral-medium-3.1",
  #
  # # Qwen Vision (newest)
  # "qwen/qwen3-vl-235b-a22b-instruct",
  # "qwen/qwen3-vl-235b-a22b-thinking",
  # "qwen/qwen-2-vl-72b-instruct",
  #
  # # Meta Llama Vision
  # "meta-llama/llama-3.2-90b-vision-instruct",
  # "meta-llama/llama-4-maverick:free",
  # "meta-llama/llama-4-scout",
  #
  # # ByteDance
  # "bytedance/ui-tars-1.5-7b"

)

# Define the structured output type for nutritional data
# Note: picture field removed - we already know the dish_id, no need for model to repeat it
nutrition_type <- type_object(
  "Nutritional analysis of food dish from single RGB image",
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
  "openai/gpt-5-chat", "openai/gpt-5-pro",
  "google/gemini-2.0-flash-001", "google/gemini-2.5-flash",
  "google/gemini-2.5-flash-lite", "google/gemini-2.5-pro"
)

# Function to call ellmer with hybrid approach (structured + JSON fallback) with description
call_ellmer_single_hybrid_with_description <- function(model, image_path, dish_id, description) {

  # Create chat object with ellmer using the specified model and parameters
  chat <- chat_openrouter(
    model = model,
    api_key = OPENROUTER_API_KEY,
    params = params(
      temperature = 0.3,
      max_tokens = 3600
    ),
    echo = "none"  # Don't echo to console, we'll handle output
  )

  # Build prompt with description if available
  if (!is.na(description) && nchar(trimws(description)) > 0) {
    prompt_base <- sprintf("Analyze this food image (%s) and provide nutritional estimates for the ENTIRE PORTION shown.

The dish contains these ingredients: %s

Use both the image and this ingredient list to provide the most accurate nutritional estimates for the complete dish. Estimate the quantities based on what you see in the image.

Be precise with numbers, no ranges. Estimate for the full portion visible.", dish_id, description)
  } else {
    # Fallback if no description available
    prompt_base <- sprintf("Analyze this food image (%s) and provide nutritional estimates for the ENTIRE PORTION shown.

Use the image to provide the most accurate nutritional estimates for the complete dish.

Be precise with numbers, no ranges. Estimate for the full portion visible.", dish_id)
  }

  # Try structured output first if model supports it
  if (model %in% structured_models) {

    tryCatch({
      response <- chat$chat_structured(
        prompt_base,
        content_image_file(image_path, resize = "high"),
        type = nutrition_type
      )

      if (!is.null(response)) {
        # Provide defaults for optional fields if missing
        if (is.null(response$fat)) response$fat <- NA
        if (is.null(response$fibres)) response$fibres <- NA
        if (is.null(response$description) || response$description == "") {
          response$description <- "Food items in image"
        }

        # Add dish_id from function parameter (not from model response)
        return(data.frame(
          model = model,
          picture = as.character(dish_id),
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
  prompt_json <- sprintf("%s

Return ONLY a JSON object with these exact fields:
{
  \"kcal\": <number>,
  \"carbs\": <grams>,
  \"proteins\": <grams>,
  \"fat\": <grams>,
  \"fibres\": <grams>,
  \"description\": \"<brief description of the food items seen>\"
}", prompt_base)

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
        parsed$description <- "Food items in image"
      }

      # Return as data frame row, add dish_id from function parameter
      return(data.frame(
        model = model,
        picture = as.character(dish_id),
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
food_dir <- "sofia_food"

# Load ground truth with descriptions (no amounts)
truth_file <- file.path(food_dir, "truth_nutritional_content_no amount.csv")
truth_data <- read.csv(truth_file, stringsAsFactors = FALSE)

# Process only dishes that have descriptions in the CSV
dish_ids <- as.character(truth_data$picture)

cat(sprintf("Loaded %d dishes with descriptions from ground truth file\n", nrow(truth_data)))
cat(sprintf("Processing only dishes with descriptions available\n"))

# Process each dish with single image + description
for (i in seq_along(dish_ids)) {
  dish_id <- dish_ids[i]

  # Define image path
  img_path <- file.path(food_dir, paste0(dish_id, ".jpg"))

  cat(sprintf("\nProcessing dish %s (%d/%d)...\n", dish_id, i, length(dish_ids)))

  # Check that image exists
  if (!file.exists(img_path)) {
    cat(sprintf("  WARNING: Missing image for %s\n", dish_id))
    next
  }

  # Get description from ground truth (all dishes here have descriptions)
  truth_row <- truth_data[truth_data$picture == dish_id, ]
  description <- truth_row$description[1]
  cat(sprintf("  Description: %s\n", trimws(description)))

  # Test with each model using ellmer
  for (model in models) {
    cat(sprintf("  Testing %s...", model))

    # Retry logic: keep trying until success (max 10 attempts to avoid infinite loop)
    max_attempts <- 10
    attempt <- 1
    result <- NULL

    while (is.null(result) && attempt <= max_attempts) {
      if (attempt > 1) {
        cat(sprintf(" retry %d...", attempt))
      }

      result <- call_ellmer_single_hybrid_with_description(model, img_path, dish_id, description)

      if (!is.null(result)) {
        results <- rbind(results, result)
        cat(" OK\n")
      } else if (attempt < max_attempts) {
        # Wait before retry
        Sys.sleep(5)
        attempt <- attempt + 1
      } else {
        cat(" FAILED after", max_attempts, "attempts\n")
      }
    }

    # Delay between dishes to avoid rate limiting
    Sys.sleep(5)
  }
}

# Create output directory if it doesn't exist
if (!dir.exists("results/high_quality_pics_description")) {
  dir.create("results/high_quality_pics_description", recursive = TRUE)
}

# Save results
write.csv(results, "results/high_quality_pics_description/nutrition_results_HQ_with_description.csv", row.names = FALSE)
cat("\nResults saved to results/high_quality_pics_description/nutrition_results_HQ_with_description.csv\n")
cat(sprintf("Successfully processed %d entries\n", nrow(results)))

# Note: Ground truth values are available in sofia_food/
cat("\nGround truth values: Use sofia_food/truth_nutritional_content_no amount.csv\n")
cat("Only dishes with descriptions (no amounts) were processed\n")
