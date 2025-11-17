# Food nutrition analyzer using ellmer package with 5 images (4 stereo + 1 RGB)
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

# List of models to test (vision-capable models on OpenRouter - Updated Sept 2025)
models <- c(
  # OpenAI GPT-5 series (use reasoning tokens, need special handling)
  # "openai/gpt-5",
  # "openai/gpt-5-mini",
  # "openai/gpt-5-nano",
   "openai/gpt-5-chat",
  # "openai/gpt-5-pro",

  # OpenAI GPT-4 series (proven to work)
  "openai/gpt-4o",
  # "openai/gpt-4o-mini",
  "openai/gpt-4.1",
  # "openai/gpt-4.1-mini",
  # "openai/gpt-4.1-nano",

  # Anthropic Claude 4 series (newest)
  "anthropic/claude-opus-4",
  # "anthropic/claude-opus-4.1",
  # "anthropic/claude-sonnet-4",
  # "anthropic/claude-sonnet-4.5",

  # Anthropic Claude 3.5 (proven to work)
  "anthropic/claude-3.7-sonnet",
  # "anthropic/claude-3.7-sonnet:thinking",
  # "anthropic/claude-3-opus",
  # "anthropic/claude-3-haiku",

  # Google Gemini 2.5 series (newest)
  "google/gemini-2.5-flash",
  # "google/gemini-2.5-flash-lite",
  # "google/gemini-2.5-pro",

  # Google Gemini 2.0 (proven to work)
  "google/gemini-2.0-flash-001",

  # Google Gemma
  # "google/gemma-3-27b-it",
  # "google/gemma-3-12b-it",

  # X.AI Grok (newest)
  # "x-ai/grok-4-fast",
  # "x-ai/grok-4",

  # Mistral/Pixtral (proven to work)
  "mistralai/pixtral-12b",
  # "mistralai/pixtral-large-2411",
  # "mistralai/mistral-small-3.2-24b-instruct:free",
  # "mistralai/mistral-medium-3.1",

  # Qwen Vision (newest)
  # "qwen/qwen3-vl-235b-a22b-instruct",
  # "qwen/qwen3-vl-235b-a22b-thinking",
  "qwen/qwen2.5-vl-32b-instruct:free"
  # "qwen/qwen-2-vl-72b-instruct",

  # Meta Llama Vision
  # "meta-llama/llama-3.2-90b-vision-instruct",
  # "meta-llama/llama-4-maverick:free",
  # "meta-llama/llama-4-scout",

  # ByteDance
  # "bytedance/ui-tars-1.5-7b"

)

# Define the structured output type for nutritional data
nutrition_type <- type_object(
  "Nutritional analysis of food dish from multiple images",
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
  "openai/gpt-5-chat", "openai/gpt-5-pro",
  "google/gemini-2.0-flash-001", "google/gemini-2.5-flash",
  "google/gemini-2.5-flash-lite", "google/gemini-2.5-pro"
)

# Function to call ellmer with hybrid approach (structured + JSON fallback)
# Takes 5 images: 4 stereo (2 cameras x 2 timepoints) + 1 RGB overhead view
call_ellmer_5pics_hybrid <- function(model, rgb_path, cam_a_1st, cam_a_last, cam_b_1st, cam_b_last, dish_id) {

  # Create chat object with ellmer using the specified model and parameters
  chat <- chat_openrouter(
    model = model,
    api_key = OPENROUTER_API_KEY,
    params = params(
      temperature = 0.1,
      max_tokens = 3600
    ),
    echo = "none"  # Don't echo to console, we'll handle output
  )

  # Try structured output first if model supports it
  if (model %in% structured_models) {

    prompt_structured <- sprintf("Analyze these 5 images of the same food dish (%s) taken from different angles and time points.

Image 1: RGB overhead view (provides best top-down perspective and color accuracy)
Image 2-5: Stereo camera views at different time points (Camera A first and last, Camera B first and last)

The stereo images show the dish from side angles at different times during video recording.
Use ALL 5 images together to provide the most accurate nutritional estimates for the ENTIRE PORTION shown.

Be precise with numbers, no ranges. Consider all images to make the best assessment of the complete dish.", dish_id)

    tryCatch({
      response <- chat$chat_structured(
        prompt_structured,
        content_image_file(rgb_path, resize = "high"),
        content_image_file(cam_a_1st, resize = "high"),
        content_image_file(cam_a_last, resize = "high"),
        content_image_file(cam_b_1st, resize = "high"),
        content_image_file(cam_b_last, resize = "high"),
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
          response$description <- "Food items in multiple images"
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
  prompt_json <- sprintf("Analyze these 5 images of the same food dish (%s) taken from different angles and time points.

Image 1: RGB overhead view (provides best top-down perspective and color accuracy)
Image 2-5: Stereo camera views at different time points (Camera A first and last, Camera B first and last)

The stereo images show the dish from side angles at different times during video recording.
Use ALL 5 images together to provide the most accurate nutritional estimates for the ENTIRE PORTION shown.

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
Be precise with numbers, no ranges. Consider all images to make the best assessment.", dish_id, dish_id)

  tryCatch({
    response <- chat$chat(
      prompt_json,
      content_image_file(rgb_path, resize = "high"),
      content_image_file(cam_a_1st, resize = "high"),
      content_image_file(cam_a_last, resize = "high"),
      content_image_file(cam_b_1st, resize = "high"),
      content_image_file(cam_b_last, resize = "high")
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
        parsed$description <- "Food items in multiple images"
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
stereo_dir <- "nutrition5k_stereo/stereo_images"
rgb_dir <- "nutrition5k_rgb"

# Get all RGB images
rgb_images <- list.files(rgb_dir, pattern = "_rgb\\.png$", full.names = FALSE)

if (length(rgb_images) == 0) {
  stop("No RGB images found in nutrition5k_rgb/")
}

# Extract dish IDs from RGB images
dish_ids <- gsub("_rgb\\.png$", "", rgb_images)

cat(sprintf("Found %d dishes with RGB images in %s\n", length(dish_ids), rgb_dir))

# Process each dish with 5 images (4 stereo + 1 RGB)
for (i in seq_along(dish_ids)) {
  dish_id <- dish_ids[i]

  # Define all 5 image paths
  rgb_path <- file.path(rgb_dir, paste0(dish_id, "_rgb.png"))
  cam_a_1st <- file.path(stereo_dir, paste0(dish_id, "_camera_A_1st.png"))
  cam_a_last <- file.path(stereo_dir, paste0(dish_id, "_camera_A_last.png"))
  cam_b_1st <- file.path(stereo_dir, paste0(dish_id, "_camera_B_1st.png"))
  cam_b_last <- file.path(stereo_dir, paste0(dish_id, "_camera_B_last.png"))

  cat(sprintf("\nProcessing dish %s (%d/%d) with 5 images (1 RGB + 4 stereo)...\n", dish_id, i, length(dish_ids)))

  # Check that all images exist
  missing_images <- c()
  if (!file.exists(rgb_path)) missing_images <- c(missing_images, "RGB")
  if (!file.exists(cam_a_1st)) missing_images <- c(missing_images, "Camera A 1st")
  if (!file.exists(cam_a_last)) missing_images <- c(missing_images, "Camera A last")
  if (!file.exists(cam_b_1st)) missing_images <- c(missing_images, "Camera B 1st")
  if (!file.exists(cam_b_last)) missing_images <- c(missing_images, "Camera B last")

  if (length(missing_images) > 0) {
    cat(sprintf("  WARNING: Missing images for %s: %s\n", dish_id, paste(missing_images, collapse=", ")))
    next
  }

  # Test with each model using ellmer
  for (model in models) {
    cat(sprintf("  Testing %s...", model))

    result <- call_ellmer_5pics_hybrid(model, rgb_path, cam_a_1st, cam_a_last, cam_b_1st, cam_b_last, dish_id)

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
if (!dir.exists("results/different_pics_number")) {
  dir.create("results/different_pics_number", recursive = TRUE)
}

# Save results
write.csv(results, "results/different_pics_number/nutrition_results_ellmer_5pics.csv", row.names = FALSE)
cat("\nResults saved to results/different_pics_number/nutrition_results_ellmer_5pics.csv\n")
cat(sprintf("Successfully processed %d entries\n", nrow(results)))

# Note: Ground truth values are available in nutrition5k_rgb/
cat("\nGround truth values: Use existing nutrition5k_rgb/truth_nutritional_content.csv\n")
cat("(Same dishes = same nutritional values, regardless of imaging method)\n")
