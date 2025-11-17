# Testing Framework for Prompt Engineering Strategies
# Compares multiple prompt optimization techniques on nutritional estimation

library(ellmer)
library(magick)
library(jsonlite)

# Configuration
OPENROUTER_API_KEY <- Sys.getenv("OPENROUTER_API_KEY")
if (OPENROUTER_API_KEY == "") {
  stop("Please set OPENROUTER_API_KEY environment variable")
}

# Test on all 9 top-performing models from multi-image analysis
MODELS <- c(
  "openai/gpt-5-chat",
  "openai/gpt-4o",
  "openai/gpt-4.1",
  "anthropic/claude-opus-4",
  "anthropic/claude-3.7-sonnet",
  "google/gemini-2.5-flash",
  "google/gemini-2.0-flash-001",
  "mistralai/pixtral-12b",
  "qwen/qwen2.5-vl-32b-instruct:free"
)

# Define structured output type
nutrition_type <- type_object(
  "Nutritional analysis of food dish",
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
  "google/gemini-2.0-flash-001", "google/gemini-2.5-flash",
  "google/gemini-2.5-flash-lite", "google/gemini-2.5-pro"
)

# ============================================================================
# PROMPT STRATEGIES TO TEST
# ============================================================================

# Strategy 1: BASELINE (current approach)
prompt_baseline <- function(dish_id) {
  sprintf("Analyze this RGB food image (%s) and provide nutritional estimates for the ENTIRE PORTION shown.

Use the RGB image to provide the most accurate nutritional estimates for the complete dish.

Be precise with numbers, no ranges. Estimate for the full portion visible.", dish_id)
}

# Strategy 2: CHAIN-OF-THOUGHT (CoT) with explicit reasoning steps
prompt_cot <- function(dish_id) {
  sprintf("Analyze this food image (%s) and estimate nutritional content. Follow these steps:

1. IDENTIFY: List all food items visible in the image
2. PORTION SIZE: Estimate the quantity of each item (use visible reference objects like plates, utensils)
3. INGREDIENTS: Consider visible ingredients and likely hidden ones (oils, sauces, etc.)
4. CALCULATE: Estimate calories and macronutrients for each component
5. SUM: Add up totals for the entire portion shown

Provide your final estimates as precise numbers (no ranges) for the complete dish.", dish_id)
}

# Strategy 3: EXPERT ROLE + DETAILED GUIDELINES
prompt_expert <- function(dish_id) {
  sprintf("You are an expert nutritionist with 20 years of experience in dietary assessment and portion size estimation.

Analyze this food image (%s) and provide nutritional estimates following professional guidelines:

PORTION ESTIMATION RULES:
- Use plate size as reference (standard dinner plate ≈ 26cm diameter)
- Account for depth and layering (not just surface area)
- Consider density differences between foods
- Don't forget cooking oils, dressings, and hidden fats

COMMON ERRORS TO AVOID:
- Underestimating portion sizes (people typically underestimate by 25-50%%)
- Ignoring condiments and cooking fats (+20-30%% calories)
- Overlooking high-calorie ingredients (nuts, cheese, dressings)
- Forgetting about food density (rice vs. vegetables have very different calorie density)

Provide precise numerical estimates for the COMPLETE portion visible.", dish_id)
}

# Strategy 4: COMPARATIVE ANCHORING (use common reference portions)
prompt_anchoring <- function(dish_id) {
  sprintf("Analyze this food image (%s) and estimate nutritional content using these reference anchors:

REFERENCE PORTION SIZES:
- 1 cup cooked rice/pasta = 200 kcal, 45g carbs, 4g protein
- 1 palm-sized protein (100g meat) = 150-250 kcal, 0g carbs, 25g protein, 5-15g fat
- 1 tablespoon oil/butter = 120 kcal, 0g carbs, 0g protein, 14g fat
- 1 cup cooked vegetables = 50 kcal, 10g carbs, 2g protein
- 1 slice bread = 80 kcal, 15g carbs, 3g protein, 1g fat

ESTIMATION PROCESS:
1. Compare visible portions to these reference amounts
2. Multiply by the appropriate factor based on size comparison
3. Add up all components including sauces, oils, and toppings
4. Provide final totals as precise numbers for the entire dish.", dish_id)
}

# Strategy 5: UNCERTAINTY-AWARE with confidence ranges → single best estimate
prompt_uncertainty <- function(dish_id) {
  sprintf("Analyze this food image (%s) as a professional nutritionist would.

ASSESSMENT APPROACH:
1. Identify what you CAN see clearly (visible items, approximate portions)
2. Acknowledge what you CANNOT see (hidden ingredients, exact cooking methods)
3. Make reasonable assumptions based on typical preparations
4. Consider both minimum and maximum likely values
5. Provide your BEST SINGLE ESTIMATE (not a range) based on the most probable scenario

CRITICAL FACTORS:
- Visible portion size relative to plate/utensils
- Food density and preparation method
- Likely added fats (oil, butter, dressings)
- Hidden ingredients (sauces, marinades, cheese inside dishes)

Your final answer must be precise numbers representing your best professional judgment for the ENTIRE portion shown.", dish_id)
}

# Strategy 6: MULTI-STEP REASONING with self-correction
prompt_multistep <- function(dish_id) {
  sprintf("Analyze this food image (%s) using a systematic nutritional assessment approach:

STEP 1 - VISUAL INVENTORY:
List each distinct food item visible. Estimate quantity in standard units (cups, pieces, ounces).

STEP 2 - INITIAL CALCULATION:
Calculate base nutritional values for each item assuming minimal added fats.

STEP 3 - CORRECTION FACTORS:
Add correction factors:
- Cooking oil/butter: +10-20%% calories for sautéed/fried foods
- Sauces/dressings: +50-150 kcal typically
- Cheese/cream: +100-200 kcal per visible portion
- Fried foods: double the oil estimate

STEP 4 - SANITY CHECK:
Does your total make sense? Compare to common meals:
- Light meal: 300-500 kcal
- Regular meal: 500-800 kcal
- Large meal: 800-1200 kcal
If your estimate seems off, revise.

STEP 5 - FINAL ESTIMATE:
Provide precise numerical totals for the complete dish.", dish_id)
}

# Strategy 7: FEW-SHOT LEARNING with examples
prompt_fewshot <- function(dish_id) {
  sprintf("You are estimating nutritional content from food images. Here are examples of correct estimations:

EXAMPLE 1: Grilled chicken breast with roasted vegetables
- Visual: ~150g chicken, 2 cups mixed vegetables, drizzle of olive oil
- Estimate: 450 kcal, 35g protein, 25g carbs, 22g fat
- Reasoning: Chicken (250 kcal) + vegetables (100 kcal) + 1.5 tbsp oil (180 kcal)

EXAMPLE 2: Pasta with tomato sauce
- Visual: ~2 cups cooked pasta, 1 cup tomato sauce with visible meat
- Estimate: 650 kcal, 25g protein, 95g carbs, 18g fat
- Reasoning: Pasta (400 kcal, 80g carbs) + meat sauce (250 kcal, 15g carbs, 25g protein, 18g fat)

EXAMPLE 3: Mixed salad with dressing
- Visual: Large bowl of greens, vegetables, nuts, creamy dressing
- Estimate: 380 kcal, 8g protein, 25g carbs, 28g fat
- Reasoning: Vegetables (50 kcal) + nuts (150 kcal) + dressing (180 kcal)

Now analyze THIS image (%s):
1. Identify all components
2. Compare portion sizes to examples above
3. Calculate totals using similar logic
4. Provide precise numbers for the entire portion shown.", dish_id)
}

# ============================================================================
# FUNCTION TO TEST A PROMPT STRATEGY
# ============================================================================

test_prompt_strategy <- function(strategy_name, prompt_function, image_path, dish_id, model) {
  
  cat(sprintf("  Strategy: %s, Model: %s...", strategy_name, model))
  
  # Create chat object
  chat <- chat_openrouter(
    model = model,
    api_key = OPENROUTER_API_KEY,
    params = params(
      temperature = 0.1,
      max_tokens = 4000  # Increased for longer reasoning prompts
    ),
    echo = "none"
  )
  
  # Get prompt
  prompt_text <- prompt_function(dish_id)
  
  # Try structured output first if model supports it
  if (model %in% structured_models) {
    tryCatch({
      response <- chat$chat_structured(
        prompt_text,
        content_image_file(image_path, resize = "high"),
        type = nutrition_type
      )
      
      if (!is.null(response)) {
        # Ensure picture field matches
        if (is.null(response$picture) || response$picture == "") {
          response$picture <- dish_id
        }
        
        # Provide defaults for optional fields
        if (is.null(response$fat)) response$fat <- NA
        if (is.null(response$fibres)) response$fibres <- NA
        if (is.null(response$description)) response$description <- "Food items"
        
        result <- data.frame(
          strategy = strategy_name,
          model = model,
          picture = as.character(response$picture),
          kcal = as.numeric(response$kcal),
          carbs = as.numeric(response$carbs),
          proteins = as.numeric(response$proteins),
          fat = as.numeric(response$fat),
          fibres = as.numeric(response$fibres),
          description = as.character(response$description),
          stringsAsFactors = FALSE
        )
        
        cat(" OK (structured)\n")
        return(result)
      }
    }, error = function(e) {
      # If structured output fails, continue to JSON fallback
      message(sprintf("Structured output failed, trying JSON fallback"))
    })
  }
  
  # JSON fallback approach for models that don't support structured output
  prompt_json <- paste0(prompt_text, "\n\nReturn ONLY a JSON object with these exact fields:
{
  \"picture\": \"", dish_id, "\",
  \"kcal\": <number>,
  \"carbs\": <grams>,
  \"proteins\": <grams>,
  \"fat\": <grams>,
  \"fibres\": <grams>,
  \"description\": \"<brief description>\"
}")
  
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
        parsed$description <- "Food items"
      }
      
      # Return as data frame row
      result <- data.frame(
        strategy = strategy_name,
        model = model,
        picture = as.character(parsed$picture),
        kcal = as.numeric(parsed$kcal),
        carbs = as.numeric(parsed$carbs),
        proteins = as.numeric(parsed$proteins),
        fat = as.numeric(parsed$fat),
        fibres = as.numeric(parsed$fibres),
        description = as.character(parsed$description),
        stringsAsFactors = FALSE
      )
      
      cat(" OK (JSON)\n")
      return(result)
      
    } else {
      cat(" FAILED: No content in response\n")
      return(NULL)
    }
    
  }, error = function(e) {
    cat(sprintf(" FAILED: %s\n", e$message))
    return(NULL)
  })
  
  return(NULL)
}

# ============================================================================
# MAIN EXECUTION
# ============================================================================

# Get sample of dishes to test (use subset for cost efficiency)
rgb_dir <- "nutrition5k_rgb"
rgb_images <- list.files(rgb_dir, pattern = "_rgb\\.png$", full.names = FALSE)

if (length(rgb_images) == 0) {
  stop("No RGB images found in nutrition5k_rgb/")
}

# Extract dish IDs
dish_ids <- gsub("_rgb\\.png$", "", rgb_images)

# Use complete dataset (all 50 dishes)
test_dish_ids <- dish_ids[seq_len(min(50, length(dish_ids)))]

cat(sprintf("\n=== PROMPT ENGINEERING EVALUATION ===\n"))
cat(sprintf("Testing %d prompt strategies on %d dishes across %d models\n", 7, length(test_dish_ids), length(MODELS)))
cat(sprintf("Total API calls: %d\n", 7 * length(test_dish_ids) * length(MODELS)))
cat(sprintf("\nModels: %s\n\n", paste(MODELS, collapse = ", ")))

# Define all strategies
strategies <- list(
  baseline = prompt_baseline,
  chain_of_thought = prompt_cot,
  expert_role = prompt_expert,
  comparative_anchoring = prompt_anchoring,
  uncertainty_aware = prompt_uncertainty,
  multi_step = prompt_multistep,
  few_shot = prompt_fewshot
)

# Collect results
all_results <- data.frame()

# Process each model
for (model_idx in seq_along(MODELS)) {
  model <- MODELS[model_idx]
  
  cat(sprintf("\n========================================\n"))
  cat(sprintf("MODEL %d/%d: %s\n", model_idx, length(MODELS), model))
  cat(sprintf("========================================\n"))
  
  # Process each dish with all strategies for this model
  for (i in seq_along(test_dish_ids)) {
    dish_id <- test_dish_ids[i]
    rgb_path <- file.path(rgb_dir, paste0(dish_id, "_rgb.png"))
    
    cat(sprintf("\nDish %d/%d: %s\n", i, length(test_dish_ids), dish_id))
    
    if (!file.exists(rgb_path)) {
      cat("  WARNING: Image not found, skipping\n")
      next
    }
    
    # Test each strategy
    for (strategy_name in names(strategies)) {
      result <- test_prompt_strategy(
        strategy_name, 
        strategies[[strategy_name]], 
        rgb_path, 
        dish_id,
        model
      )
      
      if (!is.null(result)) {
        all_results <- rbind(all_results, result)
      }
      
      # Rate limiting
      Sys.sleep(2)
    }
  }
  
  # Save intermediate results after each model
  output_dir <- "results/prompt_engineering"
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE)
  }
  
  model_safe_name <- gsub("/", "_", model)
  model_safe_name <- gsub(":", "", model_safe_name)  # Remove colons (Windows incompatible)
  intermediate_file <- file.path(output_dir, sprintf("intermediate_%s.csv", model_safe_name))
  write.csv(all_results, intermediate_file, row.names = FALSE)
  cat(sprintf("\nIntermediate results saved: %s\n", intermediate_file))
}

# Save results
output_dir <- "results/prompt_engineering"
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

output_file <- file.path(output_dir, "prompt_strategies_comparison.csv")
write.csv(all_results, output_file, row.names = FALSE)

cat(sprintf("\n\n========================================\n"))
cat(sprintf("EXPERIMENT COMPLETE\n"))
cat(sprintf("========================================\n"))
cat(sprintf("\nResults saved to: %s\n", output_file))
cat(sprintf("\nStatistics:\n"))
cat(sprintf("  Total predictions: %d\n", nrow(all_results)))
cat(sprintf("  Models tested: %d\n", length(unique(all_results$model))))
cat(sprintf("  Strategies tested: %d\n", length(unique(all_results$strategy))))
cat(sprintf("  Dishes analyzed: %d\n", length(unique(all_results$picture))))
cat(sprintf("  Success rate: %.1f%%\n", 100 * nrow(all_results) / (length(MODELS) * length(strategies) * length(test_dish_ids))))

cat("\n=== Next Steps ===\n")
cat("1. Run performance_prompt_strategies.R to compare performance\n")
cat("2. Identify best performing strategy per model\n")
cat("3. Generate visualizations and statistical comparisons\n")
cat("4. Update main analysis script with winning prompt\n")
