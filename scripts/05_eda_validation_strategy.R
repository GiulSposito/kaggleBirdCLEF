# BirdCLEF+ 2026 - EDA Part 5: Validation Strategy
# Author: Claude Code
# Date: 2026-03-12
# Description: Data leakage analysis and validation strategy planning

# Setup ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)
library(cli)

source(here("scripts", "utils", "data_loading_functions.R"))
source(here("scripts", "utils", "plotting_functions.R"))

cli_h1("EDA Part 5: Validation Strategy")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")

# Load data ----
cli_h2("Loading data")
train <- load_train_data(DATA_DIR)

# Load and parse soundscapes
soundscapes_labels_raw <- read_csv(
  here(DATA_DIR, "train_soundscapes_labels.csv"),
  col_types = cols(filename = col_character(), start = col_time(), end = col_time(), primary_label = col_character()),
  show_col_types = FALSE
)

soundscapes_parsed <- soundscapes_labels_raw |>
  mutate(parsed = map(filename, parse_soundscape_filename)) |>
  select(-filename) |>
  unnest(parsed)

# Section 1: Temporal Leakage Analysis ----
cli_h2("Section 1: Temporal Leakage Analysis")

# Soundscape dates
soundscape_dates <- soundscapes_parsed |>
  distinct(filename, date, site) |>
  mutate(
    year = lubridate::year(date),
    month = lubridate::month(date)
  )

cli_alert_info("Soundscape recording dates:")
cli_alert_info("  Earliest: {min(soundscape_dates$date)}")
cli_alert_info("  Latest: {max(soundscape_dates$date)}")
cli_alert_info("  Years: {paste(unique(soundscape_dates$year), collapse = ', ')}")

cli_alert_warning("Test data is from February 2025")
cli_alert_warning("Training soundscapes are from 2021-2022")
cli_alert_warning("⚠ No temporal overlap - safe from temporal leakage")

# Temporal split recommendation
soundscape_dates_summary <- soundscape_dates |>
  count(year, month) |>
  arrange(year, month)

p1 <- soundscape_dates_summary |>
  mutate(date_label = paste(year, month, sep = "-")) |>
  ggplot(aes(x = date_label, y = n)) +
  geom_col(fill = "#440154FF") +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Distribuição temporal de soundscapes",
    subtitle = "Pode ser usado para temporal validation split",
    x = "Ano-Mês",
    y = "Número de arquivos"
  ) +
  theme_birdclef() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))

save_plot(p1, "05_temporal_distribution.png", width = 10, height = 6)

# Section 2: Spatial Leakage Analysis ----
cli_h2("Section 2: Spatial Leakage Analysis")

# Site distribution
site_species_diversity <- soundscapes_parsed |>
  mutate(species_list = str_split(primary_label, ";")) |>
  unnest(species_list) |>
  group_by(site) |>
  summarize(
    n_recordings = n_distinct(filename),
    n_species = n_distinct(species_list),
    .groups = "drop"
  ) |>
  arrange(site)

cli_alert_info("Species diversity by site:")
pwalk(site_species_diversity, function(site, n_recordings, n_species) {
  cli_alert_info("  {site}: {n_species} species in {n_recordings} recordings")
})

p2 <- site_species_diversity |>
  ggplot(aes(x = n_recordings, y = n_species)) +
  geom_point(size = 3, color = "#440154FF") +
  geom_text(aes(label = site), vjust = -0.5, hjust = 0.5) +
  scale_x_continuous(labels = comma) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Diversidade de espécies por site",
    subtitle = "Para avaliar viabilidade de leave-one-site-out CV",
    x = "Número de gravações",
    y = "Número de espécies únicas"
  ) +
  theme_birdclef()

save_plot(p2, "05_site_diversity.png", width = 10, height = 6)

cli_alert_info("Leave-one-site-out CV:")
cli_alert_info("  • {nrow(site_species_diversity)} sites available")
cli_alert_info("  • Could create {nrow(site_species_diversity)}-fold spatial CV")
cli_alert_info("  • Ensures model generalizes across locations")

# Section 3: Author and Equipment Leakage ----
cli_h2("Section 3: Author and Equipment Leakage")

# Author distribution
author_stats <- train |>
  group_by(author) |>
  summarize(
    n_recordings = n(),
    n_species = n_distinct(primary_label),
    .groups = "drop"
  ) |>
  arrange(desc(n_recordings))

cli_alert_info("Author statistics:")
cli_alert_info("  Unique authors: {comma(nrow(author_stats))}")
cli_alert_info("  Top author: {author_stats$author[1]} with {comma(author_stats$n_recordings[1])} recordings")
cli_alert_info("  Authors with 100+ recordings: {sum(author_stats$n_recordings >= 100)}")

# Check for potential equipment bias
multi_author_species <- train |>
  group_by(primary_label) |>
  summarize(
    n_authors = n_distinct(author),
    n_recordings = n(),
    .groups = "drop"
  ) |>
  mutate(
    author_diversity = case_when(
      n_authors == 1 ~ "Single author",
      n_authors <= 3 ~ "2-3 authors",
      n_authors <= 10 ~ "4-10 authors",
      TRUE ~ "10+ authors"
    )
  )

diversity_summary <- multi_author_species |>
  count(author_diversity) |>
  mutate(author_diversity = factor(author_diversity, levels = c("Single author", "2-3 authors", "4-10 authors", "10+ authors")))

cli_alert_warning("Species recorded by single author: {sum(multi_author_species$n_authors == 1)} ({percent(sum(multi_author_species$n_authors == 1)/nrow(multi_author_species))})")
cli_alert_warning("⚠ Risk of equipment/recording technique bias for these species")

p3 <- diversity_summary |>
  ggplot(aes(x = author_diversity, y = n, fill = author_diversity)) +
  geom_col() +
  geom_text(aes(label = n), vjust = -0.5) +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.1))) +
  scale_fill_viridis_d(option = "turbo") +
  labs(
    title = "Diversidade de autores por espécie",
    subtitle = "Potencial viés de equipamento/técnica",
    x = "Categoria de diversidade",
    y = "Número de espécies"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p3, "05_author_diversity_risk.png", width = 10, height = 6)

# Section 4: Recommended Validation Strategy ----
cli_h2("Section 4: Recommended Validation Strategy")

cli_alert_success("Proposed validation strategy:")
cli_alert_info("1. PRIMARY VALIDATION: Spatial split (leave-one-site-out)")
cli_alert_info("   • Use soundscapes for validation")
cli_alert_info("   • Hold out 1-2 sites as validation set")
cli_alert_info("   • Ensures geographic generalization")

cli_alert_info("2. SECONDARY VALIDATION: Temporal split (if using soundscapes)")
cli_alert_info("   • Train on 2021 data, validate on 2022")
cli_alert_info("   • Checks for seasonal/temporal robustness")

cli_alert_info("3. AVOID: Random split within soundscapes")
cli_alert_info("   • Would leak spatial/temporal information")
cli_alert_info("   • Segments from same file would be in train AND val")

cli_alert_info("4. FOR TRAIN_AUDIO: Stratified split by species")
cli_alert_info("   • Ensure rare species represented in validation")
cli_alert_info("   • Consider author-based grouping to prevent equipment leakage")

cli_alert_warning("Critical leakage prevention:")
cli_alert_warning("  ✓ No temporal leakage (train 2021-2022, test 2025)")
cli_alert_warning("  ⚠ Watch for spatial leakage (keep sites together)")
cli_alert_warning("  ⚠ Watch for author/equipment leakage (group by author)")
cli_alert_warning("  ✓ Apply augmentation AFTER splitting (not before)")

# Create proposed split
proposed_val_sites <- c("S01", "S02", "S03")

split_summary <- soundscapes_parsed |>
  mutate(
    split_type = if_else(site %in% proposed_val_sites, "Validation", "Train")
  ) |>
  distinct(filename, site, split_type) |>
  count(split_type)

cli_alert_info("Proposed spatial split (example):")
cli_alert_info("  Validation sites: {paste(proposed_val_sites, collapse = ', ')}")
pwalk(split_summary, ~cli_alert_info("  {(.x)}: {comma(.y)} soundscape files"))

# Save proposed split
validation_split <- soundscapes_parsed |>
  distinct(filename, site, date) |>
  mutate(
    proposed_split = if_else(site %in% proposed_val_sites, "validation", "train")
  )

write_csv(validation_split, here(DATA_DIR, "validation_splits.csv"))
cli_alert_success("Saved proposed validation splits to {.file validation_splits.csv}")

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Generated 3 visualizations in {.path figures/}")
cli_alert_info("Key findings:")
cli_alert_info("  • No temporal leakage risk (train 2021-2022, test 2025)")
cli_alert_info("  • Spatial split (leave-site-out) recommended")
cli_alert_info("  • {sum(multi_author_species$n_authors == 1)} species at risk of author/equipment bias")
cli_alert_info("  • Proposed validation split saved")
cli_alert_info("  • Augmentation should be applied AFTER splitting")
