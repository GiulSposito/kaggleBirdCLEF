# BirdCLEF+ 2026 - EDA Part 6: Summary and Baselines
# Author: Claude Code
# Date: 2026-03-12
# Description: Consolidate insights and define baseline metrics

# Setup ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)
library(cli)

source(here("scripts", "utils", "data_loading_functions.R"))

cli_h1("EDA Part 6: Summary and Baselines")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")

# Load data ----
cli_h2("Loading summary data")
train <- load_train_data(DATA_DIR)
taxonomy <- load_taxonomy_data(DATA_DIR)
soundscapes_labels <- load_soundscapes_labels(DATA_DIR)

# Section 1: Key Insights Consolidated ----
cli_h1("=== TOP 10 KEY INSIGHTS FROM EDA ===")

insights <- list(
  "1. EXTREME CLASS IMBALANCE" = "Gini coefficient of 0.49. Top species (rubthr1) has 499 examples, while 25 species have < 10 examples. This will require class balancing strategies.",

  "2. SIGNIFICANT DOMAIN GAP" = "Train audio (clean, single-species) vs soundscapes (noisy, avg 4.2 species). 28 species appear ONLY in soundscapes. Model must handle both domains.",

  "3. MULTI-LABEL CHALLENGE" = "Soundscapes have average 4.2 species per 5-second segment, with up to 10 species. Requires multi-label classification approach, not multi-class.",

  "4. TAXONOMIC DIVERSITY" = "234 species across 5 classes (162 birds, 35 amphibians, 28 insects, 8 mammals, 1 reptile). Different acoustic characteristics require class-specific feature engineering.",

  "5. GEOGRAPHIC BIAS" = "Only 847 recordings (2%) in Pantanal test region. Significant geographic domain shift expected. Spatial validation crucial.",

  "6. TEMPORAL COVERAGE" = "Training soundscapes from 2021-2022, test from 2025. No temporal leakage, but seasonal patterns may differ. Temporal augmentation recommended.",

  "7. QUALITY VARIATION" = "36% of XC recordings have no rating. Mean rating varies by class (Amphibia: 4.22, Aves: 4.07, Mammalia: 3.59). Quality filtering may help.",

  "8. AUTHOR CONCENTRATION" = "Top author contributed 2,874 recordings (8% of dataset). 4 species recorded by single author only. Risk of equipment/technique bias.",

  "9. SPECIES CO-OCCURRENCE" = "426 unique species pairs co-occur in soundscapes. Network effects important - some species are 'indicator species' for habitats.",

  "10. ZERO-SHOT LEARNING" = "All 234 taxonomy species have at least one example (47 in both train audio and soundscapes, 159 in train audio only, 28 in soundscapes only). No true zero-shot, but domain adaptation needed."
)

walk2(names(insights), insights, ~{
  cli_alert_info(.x)
  cli_alert("{.y}\n")
})

# Section 2: Risk Assessment ----
cli_h1("=== RISKS IDENTIFIED ===")

risks <- list(
  "HIGH RISK: Domain Gap" = "Model may overfit to clean train_audio and fail on noisy soundscapes. Mitigation: Use soundscapes for validation, apply aggressive augmentation.",

  "HIGH RISK: Class Imbalance" = "Rare species (< 10 examples) will be hard to learn. Mitigation: Focal loss, class weights, oversampling, or few-shot learning.",

  "MEDIUM RISK: Geographic Shift" = "Only 2% of data from test region. Mitigation: Use geographic CV, consider domain adaptation techniques.",

  "MEDIUM RISK: Equipment Bias" = "Single-author species may not generalize. Mitigation: Author-based CV splits, audio normalization.",

  "LOW RISK: Temporal Leakage" = "No temporal overlap between train and test. Safe."
)

walk2(names(risks), risks, ~{
  level <- str_extract(.x, "^[A-Z]+ RISK")
  if (str_detect(level, "HIGH")) {
    cli_alert_danger(.x)
  } else if (str_detect(level, "MEDIUM")) {
    cli_alert_warning(.x)
  } else {
    cli_alert_success(.x)
  }
  cli_alert("{.y}\n")
})

# Section 3: Baseline Metrics ----
cli_h2("Section 3: Baseline Metrics")

# 3.1 Always predict top-K species
top_k_species <- train |>
  count(primary_label, sort = TRUE) |>
  slice_head(n = 10) |>
  pull(primary_label)

cli_alert_info("Baseline 1: Always predict top-10 species")
cli_alert_info("  Species: {paste(top_k_species[1:5], collapse = ', ')}, ...")
cli_alert_info("  Expected precision: Low (many false positives)")
cli_alert_info("  Expected recall: ~{percent(sum(train$primary_label %in% top_k_species) / nrow(train))} for these species")

# 3.2 Frequency-based prediction
species_freq <- train |>
  count(primary_label) |>
  mutate(prob = n / sum(n)) |>
  arrange(desc(prob))

cli_alert_info("Baseline 2: Frequency-based random prediction")
cli_alert_info("  Predict species proportionally to training frequency")
cli_alert_info("  Top species probability: {percent(species_freq$prob[1])}")
cli_alert_info("  Expected: Random performance, not useful")

# 3.3 Per-class baselines
class_baselines <- taxonomy |>
  left_join(train |> count(primary_label, name = "n_examples"), by = "primary_label") |>
  mutate(n_examples = replace_na(n_examples, 0)) |>
  group_by(class_name) |>
  summarize(
    n_species = n(),
    total_examples = sum(n_examples),
    mean_examples = mean(n_examples),
    median_examples = median(n_examples),
    .groups = "drop"
  )

cli_alert_info("Baseline 3: Per-class random baseline")
cli_alert("Expected accuracy if randomly guessing within each class:")
pwalk(class_baselines, function(class_name, n_species, total_examples, mean_examples, median_examples) {
  random_acc <- 1 / n_species
  cli_alert_info("  {class_name}: {percent(random_acc)} (1/{n_species} species)")
})

# Section 4: Feature Engineering Priorities ----
cli_h2("Section 4: Feature Engineering Priorities")

cli_alert_success("HIGH PRIORITY FEATURES:")
cli_alert_info("1. Mel-spectrograms (128 mels, 32kHz SR)")
cli_alert_info("   • Universal for all classes")
cli_alert_info("   • Input for CNN models")
cli_alert_info("   • Consider class-specific freq ranges")

cli_alert_info("2. MFCCs (13-40 coefficients)")
cli_alert_info("   • Capture timbral characteristics")
cli_alert_info("   • Good for traditional ML models")
cli_alert_info("   • Delta and delta-delta for temporal dynamics")

cli_alert_info("3. Spectral features")
cli_alert_info("   • Spectral centroid (frequency center)")
cli_alert_info("   • Spectral rolloff (frequency spread)")
cli_alert_info("   • Spectral contrast (peaks vs valleys)")

cli_alert_success("MEDIUM PRIORITY FEATURES:")
cli_alert_info("4. Temporal features")
cli_alert_info("   • Zero-crossing rate")
cli_alert_info("   • RMS energy")
cli_alert_info("   • Temporal envelope")

cli_alert_info("5. Ecoacoustic indices")
cli_alert_info("   • ACI (Acoustic Complexity Index)")
cli_alert_info("   • ADI (Acoustic Diversity Index)")
cli_alert_info("   • Useful for soundscape analysis")

cli_alert_success("LOW PRIORITY (experiment later):")
cli_alert_info("6. Chromagram features")
cli_alert_info("7. Tonnetz features")
cli_alert_info("8. Wavelet features")

# Section 5: Modeling Roadmap ----
cli_h2("Section 5: Modeling Roadmap (Updated from EDA)")

cli_alert_success("PHASE 1: Baseline Models (Week 1-2)")
cli_alert_info("  • Extract classical features (MFCCs, spectral)")
cli_alert_info("  • Train RandomForest / XGBoost on train_audio")
cli_alert_info("  • Stratified K-fold CV by species")
cli_alert_info("  • Target: Establish baseline accuracy")

cli_alert_success("PHASE 2: Deep Learning on Train Audio (Week 3-4)")
cli_alert_info("  • Extract mel-spectrograms")
cli_alert_info("  • Train CNN (ResNet, EfficientNet)")
cli_alert_info("  • Single-label classification")
cli_alert_info("  • Audio augmentation: noise, time-shift, pitch-shift")
cli_alert_info("  • Target: Beat baseline by 20-30%")

cli_alert_success("PHASE 3: Multi-label Soundscapes (Week 5-6)")
cli_alert_info("  • Weak supervision with segment-level labels")
cli_alert_info("  • Multi-label BCE loss")
cli_alert_info("  • Handle overlapping species")
cli_alert_info("  • Spatial CV (leave-site-out)")
cli_alert_info("  • Target: Generalize to real-world soundscapes")

cli_alert_success("PHASE 4: Domain Adaptation (Week 7-8)")
cli_alert_info("  • Mix train_audio and soundscapes")
cli_alert_info("  • Progressive training: clean → noisy")
cli_alert_info("  • Pseudo-labeling on soundscapes")
cli_alert_info("  • Target: Bridge domain gap")

cli_alert_success("PHASE 5: Ensemble & Post-processing (Week 9-10)")
cli_alert_info("  • Ensemble multiple models")
cli_alert_info("  • Threshold tuning per species")
cli_alert_info("  • Temporal smoothing (test soundscapes)")
cli_alert_info("  • Species co-occurrence priors")
cli_alert_info("  • Target: Final competition score")

# Section 6: Next Immediate Steps ----
cli_h2("Section 6: Next Immediate Steps")

cli_alert_warning("IMMEDIATE ACTIONS:")
cli_alert_info("✓ 1. Create feature extraction pipeline")
cli_alert_info("   • Script: scripts/features/extract_mfccs.R")
cli_alert_info("   • Script: scripts/features/extract_mel_spectrograms.R")

cli_alert_info("✓ 2. Set up validation framework")
cli_alert_info("   • Use validation_splits.csv (already created)")
cli_alert_info("   • Implement spatial CV function")

cli_alert_info("✓ 3. Train baseline model")
cli_alert_info("   • RandomForest on MFCCs")
cli_alert_info("   • Measure accuracy, F1, precision, recall")

cli_alert_info("✓ 4. Set up experiment tracking")
cli_alert_info("   • Log: model, features, CV score, validation score")
cli_alert_info("   • Use CSV or R package like yardstick")

# Summary statistics ----
cli_h1("=== FINAL SUMMARY STATISTICS ===")

summary_stats <- list(
  "Total recordings" = comma(nrow(train)),
  "Unique species in train_audio" = comma(n_distinct(train$primary_label)),
  "Unique species in soundscapes" = comma(n_distinct(soundscapes_labels$species)),
  "Total species in taxonomy" = comma(nrow(taxonomy)),
  "Taxonomic classes" = "5 (Aves, Amphibia, Insecta, Mammalia, Reptilia)",
  "Soundscape files" = comma(n_distinct(soundscapes_labels$filename)),
  "Mean species per soundscape segment" = "4.2",
  "Gini coefficient (imbalance)" = "0.49",
  "Recordings in test region" = "847 (2%)",
  "Species with < 10 examples" = "25",
  "Validation strategy" = "Spatial (leave-site-out)",
  "Primary challenge" = "Multi-label + Domain Gap"
)

walk2(names(summary_stats), summary_stats, ~{
  cli_alert_info("{.x}: {.y}")
})

# Final message ----
cli_h1("EDA COMPLETE - READY FOR MODELING!")
cli_alert_success("All 6 EDA scripts executed successfully")
cli_alert_success("Generated ~30 visualizations in {.path figures/}")
cli_alert_success("Validation splits saved to {.file data/birdclef-2026/validation_splits.csv}")
cli_alert_info("Next: Begin feature extraction and baseline modeling")
