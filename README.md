# Food Nutrition Analysis with Multi-Image Vision AI

Repository for automated nutritional analysis of food dishes using advanced vision AI models. The project compares different image configurations (single, stereo, multi-angle) to determine the optimal approach for estimating nutritional values.

## 📋 Table of Contents

- [Overview](#overview)
- [Requirements](#requirements)
- [Initial Setup](#initial-setup)
- [Complete Workflow](#complete-workflow)
- [Project Structure](#project-structure)
- [Evaluation Metrics](#evaluation-metrics)
- [Quick Start](#quick-start)

---

## 🎯 Overview

The project uses the **Nutrition5k** dataset (Google Research) to evaluate the accuracy of vision AI models in estimating nutritional values of food dishes.

### Tested Configurations

1. **1pic**: Single RGB overhead image
2. **stereo_2pics**: 2 stereo images from side angles  
3. **3pics**: 1 RGB overhead + 2 stereo side views
4. **5pics**: 1 RGB overhead + 4 stereo (2 angles × 2 cameras)

**Goal**: Determine whether using multiple images improves nutritional estimation accuracy compared to a single photo.

---

## 💻 Requirements

### Required Software

- **R** (version >= 4.0.0)
- **FFmpeg** for extracting frames from videos
  - Download: https://ffmpeg.org/download.html
  - Must be available in system PATH

### R Packages

```r
install.packages(c(
  "tidyverse", "glue", "fs", "curl",      # Data handling
  "ellmer", "magick", "jsonlite",         # AI models
  "ggplot2", "dplyr", "tidyr"             # Analysis
))
```

### OpenRouter API Key

1. Register at https://openrouter.ai/
2. Get your API key
3. Configure `.Renviron`:

```bash
OPENROUTER_API_KEY=your_api_key_here
```

---

## 🔄 Complete Workflow

## Phase 1: Data Download and Preparation

### 1.1 Script: `nutrition5k_download.R`

**Purpose**: Download RGB images and metadata from the Nutrition5k dataset.

**Features**:
- Selects 10 dishes per calorie range (49-100, 101-299, 300-499, 500-699, 700-999)
- Verifies remote availability of RGB and stereo videos
- Generates `truth_nutritional_content.csv` with ground truth values

**Configuration**:
```r
set.seed(123)  # Change to generate different sets
```

**Execution**:
```r
source("nutrition5k_download.R")
```

**Output**:
- `nutrition5k_rgb/*.png` - 50 RGB images
- `nutrition5k_rgb/truth_nutritional_content.csv` - Ground truth

---

### 1.2 Script: `nutrition5k_video_down_extract.R`

**Purpose**: Download stereo videos and extract frames for multi-angle analysis.

**Features**:
1. Downloads `camera_A.h264` and `camera_B.h264` videos
2. Extracts first and last usable frames with FFmpeg
3. Saves to `nutrition5k_stereo/stereo_images/`

**Naming convention**:
```
dish_1558375833_camera_A_1st.png   # Camera A, first frame
dish_1558375833_camera_A_last.png  # Camera A, last frame
dish_1558375833_camera_B_1st.png   # Camera B, first frame
dish_1558375833_camera_B_last.png  # Camera B, last frame
```

**Execution**:
```r
source("nutrition5k_video_down_extract.R")
```

**Requirements**: FFmpeg in PATH.

---

## Phase 2: AI Nutritional Analysis

### 2.1 Script: `analyze_food_ellmer_1pic.R`

**Setup**: 1 RGB overhead image

**Tested models** (37 total) among them:
- OpenAI: GPT-5, GPT-4.1, GPT-4o series
- Anthropic: Claude Opus 4.1, Claude Sonnet 4.5, Claude 3.7 Sonnet
- Google: Gemini 2.5, Gemini 2.0
- Others: Qwen, Mistral Pixtral, Llama, Grok, Gemma

**Experimental design**:
- **3 different seeds** (123, 321, 995): 3 independent image sets (50 dishes each)
- **3 temperature settings** (0.0, 0.1, 0.3): Testing determinism vs variability

**Configuration example**:
```r
set.seed(123)        # Image set selection
temperature = 0.1    # Model temperature
max_tokens = 3600
```

**Hybrid approach**:
1. **Structured output** (preferred): Native JSON
2. **JSON fallback**: Manual parsing

**Execution**:
```r
source("analyze_food_ellmer_1pic.R")
```

**Output**: `results/different_pics_number/nutrition_results_ellmer_1pic_temp03.csv`

**Time per run (all models)**: ~ 5h (10s × 37 models × 50 dishes)

---

### 2.2 Script: `analyze_food_ellmer_stereo_2pics.R`

**Setup**: 2 stereo images (Camera A first + Camera B first)

**Tested models**: Subset of best-performing models from 1pic analysis (9 models)

**Execution**:
```r
source("analyze_food_ellmer_stereo_2pics.R")
```

**Output**: `nutrition_results_ellmer_stereo_2pics.csv`

---

### 2.3 Script: `analyze_food_ellmer_stereo_plus_rgb_3pics.R`

**Setup**: 3 images (RGB overhead + 2 stereo)

**Tested models**: Same subset as 2pics (9 models)

**Combination**:
- RGB overhead (top view, accurate colors)
- Camera A + Camera B (side angles)

**Execution**:
```r
source("analyze_food_ellmer_stereo_plus_rgb_3pics.R")
```

**Output**: `nutrition_results_ellmer_3pics.csv`

---

### 2.4 Script: `analyze_food_ellmer_5pics.R`

**Setup**: 5 images (RGB + 4 stereo from 2 cameras × 2 times)

**Tested models**: Same subset as 2pics/3pics (9 models)

**Maximum information**:
1. RGB overhead
2-3. Camera A first/last (temporal depth)
4-5. Camera B first/last (spatial triangulation)

**Execution**:
```r
source("analyze_food_ellmer_5pics.R")
```

**Output**: `nutrition_results_ellmer_5pics.csv`

---

## Phase 3: Performance Evaluation

### 3.1 Script: `performance_individual_setups.R`

**Purpose**: Analyze performance of each setup separately.

**Metrics**:
- **RMSLE** (primary): Root Mean Squared Log Error
- **sMAPE**: Symmetric Mean Absolute Percentage Error
- **MAE**: Mean Absolute Error

**Aggregation**: Macro-average over 4 nutrients (kcal, carbs, proteins, fat)

**Execution**:
```r
source("performance_individual_setups.R")
```

**Output per setup**:
- CSV: `model_performance_ellmer_*.csv`
- 9 PNG visualizations

**Total**: 4 CSV + 36 plots (9 per setup)

---

### 3.2 Script: `performance_all_setups.R`

**Purpose**: Compare performance ACROSS setups.

**Analysis**:
- Aggregate statistics per setup (mean, median, min)
- Track models in multiple setups
- Identify optimal setup

**Execution**:
```r
source("performance_all_setups.R")
```

**Output**:
- `model_performance_all_setups.csv` - Complete details
- `setup_comparison_summary.csv` - Statistical summary
- 8 comparative visualizations

---

### 3.3 Script: `performance_compare_iqrs.R`

**Purpose**: Analyze variability and robustness of predictions.

**Additional metrics**:
- IQR (Interquartile Range)
- Normalized IQR
- Coefficient of Variation

**Execution**:
```r
source("performance_compare_iqrs.R")
```

---

### 3.4 Script: `run_performance_analysis_multi.R` ⭐

**Master script** that executes the entire evaluation pipeline.

**Pipeline**:
1. `performance_individual_setups.R`
2. `performance_all_setups.R`
3. `performance_compare_iqrs.R`
4. Final report

**Execution**:
```r
source("run_performance_analysis_multi.R")
```

**Total output**: 7 CSV + 44+ plots + console report

---

## Evaluation Metrics

### RMSLE (Primary Metric)

```r
RMSLE = sqrt(mean((log(pred+1) - log(actual+1))^2))
```

**Advantages**:
- Robust to different scales
- Penalizes relative errors
- Standard for nutritional problems

**Interpretation**:
- < 0.20: Excellent
- 0.20-0.30: Good
- 0.30-0.40: Acceptable
- > 0.40: Poor

### sMAPE (Secondary)

```r
sMAPE = mean(2 * |actual - pred| / (|actual| + |pred|)) * 100
```

**Interpretation**:
- < 20%: Excellent
- 20-30%: Good
- 30-40%: Acceptable

### Macro-Average Aggregation

```r
Overall_RMSLE = (RMSLE_kcal + RMSLE_carbs + RMSLE_proteins + RMSLE_fat) / 4
```

Each nutrient has equal weight.

---

## Quick Start

### Complete New Experiment

```r
# STEP 1: Download data (once)
source("nutrition5k_download.R")           # ~5 min
source("nutrition5k_video_down_extract.R") # ~10 min

# STEP 2: AI analysis (choose setup)
source("analyze_food_ellmer_1pic.R")       # ~300 min
source("analyze_food_ellmer_5pics.R")      

# STEP 3: Evaluation (master script)
source("run_performance_analysis_multi.R") # ~3 min

# Results in: results/different_pics_number/
```

### Evaluation Only (existing data)

```r
# If you already have nutrition_results_*.csv files
source("run_performance_analysis_multi.R")
```

---

## 📁 Repository Structure

```
2025.foodpicsapp/
├── README.md                                # This file
│
├── ── PHASE 1: DOWNLOAD ──
├── nutrition5k_download.R
├── nutrition5k_video_down_extract.R
├── nutrition5k_rgb/                        # Images + ground truth
├── nutrition5k_stereo/stereo_images/       # Extracted frames
│
├── ── PHASE 2: AI ANALYSIS ──
├── analyze_food_ellmer_1pic.R              # 1 RGB
├── analyze_food_ellmer_stereo_2pics.R      # 2 stereo
├── analyze_food_ellmer_stereo_plus_rgb_3pics.R  # 1 RGB + 2 stereo
├── analyze_food_ellmer_5pics.R             # 1 RGB + 4 stereo
│
├── ── PHASE 3: PERFORMANCE ──
├── performance_individual_setups.R         # Per setup
├── performance_all_setups.R                # Cross-setup
├── performance_compare_iqrs.R              # Variability
├── run_performance_analysis_multi.R        # Master script ⭐
│
├── ── RESULTS ──
├── results/
│   └── different_pics_number/
│       ├── nutrition_results_*.csv         # Raw predictions
│       ├── model_performance_*.csv         # Metrics
│       └── *.png                           # Visualizations
│
├── ── EXTRAS ──
├── analyze_prompt_strategies.R             # Prompt engineering
├── analyze_dish_errors.R                   # Error analysis
├── different pics number analysis/         # Detailed analysis
├── seed and temp analysis/                 # Seed/temp experiments
└── old_scripts/                            # Deprecated
```

---

## 📖 Additional Documentation

- **README_compare_setups.md**: Detailed setup comparison guide
- **PROMPT_ENGINEERING_PLAN.md**: Prompt strategy plan
- **different pics number analysis/**: Multi-image reports
  - `MODEL_SELECTION_MULTIIMAGE.md`
  - `MULTIIMAGE_RESULTS_SUMMARY.md`
  - `IQR_NORMALIZATION_FIX.md`

---

## 🔬 Technical Notes

### Rate Limiting
3-second sleep between API calls to avoid throttling.

### Supported Models
- Structured output: GPT-4/5, Gemini
- JSON fallback: Claude, Mistral, Qwen, Llama

### Ground Truth
Nutritional values are measured with 3D scanners and chemical analysis (Nutrition5k paper).

### Reproducibility
- **3 seeds** (123, 321, 995) for dish selection: Tests robustness across different image samples
- **3 temperatures** (0.0, 0.1, 0.3): Tests model stability from deterministic to slightly stochastic
- **40 vision models** tested on 1pic setup, subset of 9 best models on multi-image setups
- OpenRouter model versioning for consistent API endpoints

---

## 📝 License

Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International

Copyright (c) 2025 Luca Vedovelli

This work is licensed under the Creative Commons Attribution-NonCommercial-ShareAlike 4.0 
International License. To view a copy of this license, visit 
http://creativecommons.org/licenses/by-nc-sa/4.0/

You are free to:
- Share: copy and redistribute the material
- Adapt: remix, transform, and build upon the material

Under the following terms:
- Attribution: You must give appropriate credit
- NonCommercial: You may not use the material for commercial purposes
- ShareAlike: If you remix or build upon the material, you must distribute 
  your contributions under the same license

For commercial use, please contact luca.vedovelli [the anfora symbol] ubep.unipd.it

---

## 👥 Contact

For questions or issues, open a issue on GitHub.

---

**Last updated**: October 2025
