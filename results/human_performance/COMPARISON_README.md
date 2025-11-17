# Human Nutritionist vs. AI Models Comparison

## Executive Summary

**Human nutritionist outperforms all AI models tested**, achieving the best overall performance in food nutrition estimation.

### Key Results

- **Human Nutritionist RMSLE**: 0.176 (best)
- **Best AI Model RMSLE**: 0.528 (openai/gpt-5-chat with comparative_anchoring prompt)
- **Performance Gap**: Human is **3x more accurate** than the best AI model (66% lower RMSLE)

### Rankings

1. **Human Nutritionist** - RMSLE: 0.176, MAE: 13.7, sMAPE: 13.0%
2. **openai/gpt-5-chat (comparative_anchoring)** - RMSLE: 0.528, MAE: 35.6, sMAPE: 46.8%
3. **openai/gpt-4.1 (expert_role)** - RMSLE: 0.533, MAE: 36.3, sMAPE: 45.0%
4. **google/gemini-2.5-flash (uncertainty_aware)** - RMSLE: 0.573, MAE: 38.7, sMAPE: 48.3%
5. **openai/gpt-4o (uncertainty_aware)** - RMSLE: 0.592, MAE: 37.5, sMAPE: 50.3%

## Dataset Comparison

- **Human**: 7 food dishes evaluated
- **AI Models (Prompt Engineering)**: 50 food dishes evaluated
- **AI Models (New Models)**: 50 food dishes evaluated

## Methodology

### Human Performance
- Professional nutritionist estimates from images
- Compared against ground truth (INRAN database)
- Evaluated on 4 nutrients: kcal, carbs, proteins, fat

### AI Performance
- **Prompt Engineering Experiments**: Best strategy per model selected from 7 prompt strategies:
  - baseline, chain_of_thought, expert_role, comparative_anchoring
  - uncertainty_aware, multi_step, few_shot
- **New Models**: Latest releases (GPT-5-pro, Claude-Haiku-4.5, Andromeda-alpha)
- Same evaluation metrics as human

### Metrics Used

1. **RMSLE** (Root Mean Squared Log Error) - Primary metric
   - Robust to scale differences
   - Handles heterogeneous nutrients (kcal vs. grams)
   - Lower is better

2. **MAE** (Mean Absolute Error)
   - Interpretable in real units
   - Average absolute error

3. **sMAPE** (symmetric Mean Absolute Percentage Error)
   - Percentage error bounded 0-200%
   - Symmetric treatment of over/under-estimation

## Detailed Nutrient-Level Comparison

### Human vs. Best AI Model (GPT-5-chat)

| Nutrient  | Human MAE | AI MAE | Human RMSLE | AI RMSLE |
|-----------|-----------|--------|-------------|----------|
| kcal      | 46.2      | 110.7  | 0.119       | 0.447    |
| carbs     | 4.8       | 9.9    | 0.362       | 0.462    |
| proteins  | 1.6       | 14.6   | 0.098       | 0.498    |
| fat       | 2.3       | 7.2    | 0.125       | 0.705    |

**Human superiority is consistent across all nutrients.**

## New Models Performance

The latest AI models (GPT-5-pro, Claude-Haiku-4.5, Andromeda-alpha) were tested separately:

- **GPT-5-pro** ranks 8th overall with RMSLE: 0.637
- **Claude-Haiku-4.5** ranks 11th with RMSLE: 0.690
- **Andromeda-alpha** ranks 13th with RMSLE: 0.929

**None of the new models outperform the best prompt-engineered models.**

## Files Generated

### CSV Files
- `comparison_all_models.csv` - All models from prompt engineering
- `comparison_all_models_with_new.csv` - Including new models
- `comparison_human_vs_top5.csv` - Detailed comparison with top 5 AI models

### Visualizations
- `comparison_rmsle_top10.png` - Top 10 models ranked by RMSLE
- `comparison_rmsle_top10_with_new.png` - Including new models
- `comparison_radar_nutrients.png` - Nutrient-level accuracy comparison
- `comparison_mae_by_nutrient.png` - MAE breakdown by nutrient
- `comparison_all_metrics.png` - All metrics side-by-side

## Conclusions

1. **Human expertise remains superior** to current AI vision-language models for food nutrition estimation
2. **Prompt engineering matters**: Best prompts (comparative_anchoring, uncertainty_aware) improve performance
3. **Latest models don't guarantee best performance**: GPT-4.1 and Gemini-2.5 with good prompts outperform newer GPT-5-pro
4. **Consistent human advantage**: Across all nutrients and all error metrics

## Future Directions

- Test human performance on larger dataset (50 dishes)
- Ensemble methods combining multiple AI models
- Fine-tuning AI models on nutrition-specific data
- Hybrid approach: AI pre-screening + human validation

---

**Generated**: 2025-10-28  
**Script**: `compare_human_vs_models.R`  
**Author**: Luca van der Burg
