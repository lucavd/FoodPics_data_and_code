# Seed × Temperature Effects on Food Nutrition Estimation

**Report Generated:** 2025-10-12 22:37:34.859123

---

## Executive Summary

This analysis investigates how two experimental factors affect the accuracy of vision-language models (VLMs) in automated nutritional estimation from food images:

1. **Dataset Seed (123, 321, 995)**: Controls which specific food images are in the test set, representing natural variation in food composition and presentation
2. **Temperature (0.0, 0.1, 0.3)**: Controls model randomness/creativity, with 0.0 being deterministic and higher values allowing more variation

**Total configurations tested:** 5
**Total models evaluated:** ~37 per configuration
**Primary metric:** RMSLE (Root Mean Squared Log Error) - robust to scale differences

### Key Findings

#### 1. Temperature Effect (within Seed 123)

- **Best temperature:** 0.1 (Mean RMSLE = 0.6873)
- **Worst temperature:** 0.3 (Mean RMSLE = 0.6922)
- **Performance degradation:** 0.7% from best to worst

| Temperature | Mean RMSLE | Median RMSLE | Mean IQR (Consistency) |
|-------------|------------|--------------|------------------------|
| 0.0 | 0.6901 | 0.6934 | 1.0188 |
| 0.1 | 0.6873 | 0.6878 | 1.0169 |
| 0.3 | 0.6922 | 0.6935 | 1.0107 |

**Statistical Significance:**

| Comparison | p-value (adjusted) | Effect Size (Cliff's δ) | Magnitude |
|------------|-------------------|-------------------------|-----------|
| Temp_0.0 vs Temp_0.1 | 0.9265 | 0.024 | negligible |
| Temp_0.0 vs Temp_0.3 | 1.0000 | -0.009 | negligible |
| Temp_0.1 vs Temp_0.3 | 0.0792 | -0.036 | negligible |

#### 2. Seed Effect (at Temperature 0.1)

- **Best seed:** Seed_321 (Mean RMSLE = 0.6804)
- **Worst seed:** Seed_995 (Mean RMSLE = 0.6897)
- **Performance variation:** 1.4% between seeds

| Seed | Mean RMSLE | Median RMSLE | Mean IQR (Consistency) |
|------|------------|--------------|------------------------|
| Seed_123 | 0.6873 | 0.6878 | 1.0169 |
| Seed_321 | 0.6804 | 0.6833 | 0.9154 |
| Seed_995 | 0.6897 | 0.7076 | 0.9692 |

**Statistical Significance:**

| Comparison | p-value (adjusted) | Effect Size (Cliff's δ) | Magnitude |
|------------|-------------------|-------------------------|-----------|
| Seed_123 vs Seed_321 | 1.0000 | 0.043 | negligible |
| Seed_123 vs Seed_995 | 1.0000 | -0.040 | negligible |
| Seed_321 vs Seed_995 | 1.0000 | -0.100 | negligible |

---

## Variance Decomposition

Understanding which factors contribute most to performance variability:

| Source | Variance | Percentage of Total |
|--------|----------|---------------------|
| **Dataset Seed** | 0.0000 | 0.3% |
| **Temperature** | 0.0000 | 0.1% |
| **Model Choice** | 0.0070 | 102.0% |
| **Residual** | - | -2.4% |
| **Total** | 0.0069 | 100.0% |

### Interpretation

The largest contributor to performance variation is **Model choice** (102.0% of total variance).

- **Seed variability (0.3%)**: Indicates that food composition in the test set matters. Different seeds may contain systematically easier or harder dishes.
- **Temperature variability (0.1%)**: Shows how much model randomness affects results. Higher values suggest predictions are sensitive to temperature.
- **Model variability (102.0%)**: The dominant factor - different models have fundamentally different capabilities.
- **Residual (-2.4%)**: Unexplained variance from other sources (sample-level noise, interactions, etc.).

---

## Best Configurations

Optimal Seed × Temperature combinations for each dataset:

| Rank | Configuration | Model | RMSLE | sMAPE | IQR |
|------|---------------|-------|-------|-------|-----|
| 1 | Seed_995 @ Temp_0.1 | openai/gpt-5-chat | 0.5321 | 43.04% | 0.698 |
| 2 | Seed_123 @ Temp_0.0 | openai/gpt-5-chat | 0.5382 | 44.74% | 0.656 |
| 3 | Seed_123 @ Temp_0.1 | openai/gpt-5-chat | 0.5453 | 45.62% | 0.742 |
| 4 | Seed_123 @ Temp_0.3 | openai/gpt-4.1 | 0.5470 | 46.87% | 0.574 |
| 5 | Seed_321 @ Temp_0.1 | google/gemini-2.0-flash-001 | 0.5713 | 45.91% | 0.732 |

**Overall best configuration:** Seed_995 @ Temp_0.1 with openai/gpt-5-chat

---

## Recommendations

### For Optimal Performance

1. **Temperature Setting:** Use **temperature 0.1** (default) as it balances accuracy and controlled randomness.
2. **Dataset Selection:** Seed_321 typically produces better results. However, test on multiple seeds to ensure robustness.
3. **Model Selection:** openai/gpt-5-chat consistently performs well across configurations.

### For Robustness Testing

When evaluating new models or approaches:

1. **Always test multiple seeds** - performance can vary by up to 
1.4%
 depending on dataset composition
2. **Use temperature 0.1 as baseline** - it's the most common default and allows fair comparisons
3. **Consider consistency (IQR)** - models with low IQR (< 0.68) are more reliable

### For Research Design

- **Prioritize model selection** (102.0% of variance) over hyperparameter tuning
- **Account for seed effects** (0.3% of variance) by testing on multiple random splits
- **Temperature has modest impact** - focus efforts elsewhere unless building temperature-sensitive applications

---

## Technical Details

### Metrics Used

- **RMSLE (Root Mean Squared Log Error)**: Primary metric, robust to different scales (kcal vs grams)
- **sMAPE (Symmetric Mean Absolute Percentage Error)**: Bounded metric for relative errors
- **MAE (Mean Absolute Error)**: Interpretable in real units
- **IQR (Interquartile Range)**: Measures consistency of predictions

### Statistical Tests

- **Friedman Test**: Non-parametric repeated measures test for temperature effect
- **Kruskal-Wallis Test**: Non-parametric independent groups test for seed effect
- **Wilcoxon Tests**: Pairwise comparisons with Bonferroni correction
- **Cliff's Delta**: Effect size measure (small: <0.33, medium: 0.33-0.47, large: >0.47)

### Visualizations Generated

1. `temperature_effect_lineplot.png` - How temperature affects RMSLE
2. `seed_effect_barplot.png` - How seed affects RMSLE
3. `seed_temp_interaction_heatmap.png` - Interaction heatmap
4. `rmsle_distributions_boxplots.png` - Distribution analysis
5. `model_ranking_stability_top10.png` - Ranking changes across configs
6. `temperature_effect_by_nutrient.png` - Nutrient-specific analysis
7. `iqr_consistency_analysis.png` - Prediction consistency
8. `best_model_per_configuration.png` - Best performers

### Data Files Generated

- `seed_temp_metrics_detailed.csv` - All metrics for all models × configurations
- `seed_temp_aggregate_stats.csv` - Summary statistics per configuration
- `temperature_main_effect.csv` - Temperature effect analysis
- `seed_main_effect.csv` - Seed effect analysis
- `variance_decomposition.csv` - Variance component analysis
- `best_models_per_configuration.csv` - Top performers
- `temperature_pairwise_tests.csv` - Statistical comparisons (temperature)
- `seed_pairwise_tests.csv` - Statistical comparisons (seed)

---

## Conclusion

This comprehensive analysis of 5 experimental configurations reveals that:

1. **model architecture is the dominant factor** determining performance.
2. Temperature 0.1 appears optimal within Seed 123, improving performance by 0.7% vs worst setting.
3. Seed_321 dataset produces the most accurate results among seeds tested.
4. openai/gpt-5-chat is the most robust model across configurations.

These findings should inform both model selection and experimental design for future nutritional estimation research.

---

*Analysis completed: 2025-10-12 22:37:34.907009*
*Script: analyze_seed_temperature_effects.R*
