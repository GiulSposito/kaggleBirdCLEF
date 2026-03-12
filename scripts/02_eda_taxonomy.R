# BirdCLEF+ 2026 - EDA Part 2: Taxonomy Analysis
# Author: Claude Code
# Date: 2026-03-12
# Description: Analysis of taxonomic structure and species characteristics

# Setup ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)
library(cli)
library(patchwork)

source(here("scripts", "utils", "data_loading_functions.R"))
source(here("scripts", "utils", "plotting_functions.R"))

cli_h1("EDA Part 2: Taxonomy Analysis")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")
OUTPUT_DIR <- here("figures")

# Load data ----
cli_h2("Loading data")
taxonomy <- load_taxonomy_data(DATA_DIR)
train <- load_train_data(DATA_DIR)
soundscapes_labels <- load_soundscapes_labels(DATA_DIR)

# Section 1: Taxonomic Composition ----
cli_h2("Section 1: Taxonomic Composition")

# 1.1 Breakdown by class
class_breakdown <- taxonomy |>
  count(class_name, name = "n_species") |>
  arrange(desc(n_species))

cli_alert_info("Total species in taxonomy: {comma(nrow(taxonomy))}")
cli_alert_info("Breakdown by class:")
walk2(class_breakdown$class_name, class_breakdown$n_species,
      ~cli_alert_info("  {(.x)}: {(.y)} species"))

p1 <- class_breakdown |>
  mutate(
    class_name = fct_reorder(class_name, n_species),
    percentage = n_species / sum(n_species)
  ) |>
  ggplot(aes(x = n_species, y = class_name, fill = class_name)) +
  geom_col() +
  geom_text(
    aes(label = paste0(n_species, " (", percent(percentage, 0.1), ")")),
    hjust = -0.1, fontface = "bold"
  ) +
  scale_x_continuous(labels = comma, expand = expansion(mult = c(0, 0.15))) +
  scale_fill_viridis_d(option = "mako") +
  labs(
    title = "Composição taxonômica: 234 espécies",
    subtitle = "Número de espécies por classe taxonômica",
    x = "Número de espécies",
    y = "Classe"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p1, "02_taxonomic_composition.png", width = 10, height = 6)

# 1.2 Insect sonotypes
insect_species <- taxonomy |>
  filter(class_name == "Insecta")

sonotype_pattern <- insect_species |>
  mutate(is_sonotype = str_detect(primary_label, "son\\d+"))

cli_alert_info("Insect species with sonotype notation: {sum(sonotype_pattern$is_sonotype)} of {nrow(insect_species)}")

# 1.3 Species with Portuguese common names
species_with_pt_names <- taxonomy |>
  filter(!is.na(common_name), common_name != "")

cli_alert_info("Species with common name (Portuguese): {nrow(species_with_pt_names)} of {nrow(taxonomy)} ({percent(nrow(species_with_pt_names)/nrow(taxonomy))})")

name_summary <- taxonomy |>
  mutate(
    has_common_name = !is.na(common_name) & common_name != ""
  ) |>
  count(class_name, has_common_name) |>
  pivot_wider(names_from = has_common_name, values_from = n, values_fill = 0)

# Check if we have both TRUE and FALSE columns
if ("TRUE" %in% names(name_summary)) {
  name_summary <- name_summary |>
    rename(with_common = `TRUE`)
}
if ("FALSE" %in% names(name_summary)) {
  name_summary <- name_summary |>
    rename(without_common = `FALSE`)
} else {
  # All species have common names
  name_summary <- name_summary |>
    mutate(without_common = 0)
}

name_summary <- name_summary |>
  mutate(prop_with_common = with_common / (with_common + without_common))

p2 <- name_summary |>
  pivot_longer(cols = c(with_common, without_common), names_to = "name_type", values_to = "count") |>
  mutate(
    name_type = if_else(name_type == "with_common", "Com nome comum", "Sem nome comum"),
    class_name = fct_reorder(class_name, count, .fun = sum)
  ) |>
  ggplot(aes(x = count, y = class_name, fill = name_type)) +
  geom_col(position = "stack") +
  scale_x_continuous(labels = comma) +
  scale_fill_manual(values = c("Com nome comum" = "#440154FF", "Sem nome comum" = "#FDE725FF")) +
  labs(
    title = "Disponibilidade de nomes comuns por classe",
    subtitle = "Todas as espécies possuem nome comum em português",
    x = "Número de espécies",
    y = "Classe",
    fill = NULL
  ) +
  theme_birdclef()

save_plot(p2, "02_common_names_availability.png", width = 10, height = 6)

# Section 2: Cross-reference with Training Data ----
cli_h2("Section 2: Cross-reference with Training Data")

# 2.1 Species in train_audio
species_in_train <- train |>
  distinct(primary_label) |>
  pull(primary_label)

taxonomy_coverage <- taxonomy |>
  mutate(
    in_train_audio = primary_label %in% species_in_train
  )

cli_alert_info("Species with examples in train_audio: {sum(taxonomy_coverage$in_train_audio)} of {nrow(taxonomy)} ({percent(sum(taxonomy_coverage$in_train_audio)/nrow(taxonomy))})")

# 2.2 Species only in soundscapes
species_in_soundscapes <- soundscapes_labels |>
  distinct(species) |>
  pull(species)

taxonomy_coverage <- taxonomy_coverage |>
  mutate(
    in_soundscapes = primary_label %in% species_in_soundscapes,
    coverage_type = case_when(
      in_train_audio & in_soundscapes ~ "Both",
      in_train_audio ~ "Train audio only",
      in_soundscapes ~ "Soundscapes only",
      TRUE ~ "No examples (zero-shot)"
    )
  )

coverage_summary <- taxonomy_coverage |>
  count(coverage_type, class_name) |>
  arrange(coverage_type, desc(n))

cli_alert_info("Coverage by dataset:")
coverage_totals <- taxonomy_coverage |> count(coverage_type)
walk2(coverage_totals$coverage_type, coverage_totals$n,
      ~cli_alert_info("  {(.x)}: {(.y)} species"))

p3 <- taxonomy_coverage |>
  count(coverage_type, class_name) |>
  mutate(coverage_type = factor(coverage_type, levels = c("Both", "Train audio only", "Soundscapes only", "No examples (zero-shot)"))) |>
  ggplot(aes(x = n, y = coverage_type, fill = class_name)) +
  geom_col(position = "stack") +
  scale_x_continuous(labels = comma) +
  scale_fill_viridis_d(option = "plasma") +
  labs(
    title = "Cobertura de espécies por dataset",
    subtitle = "Onde cada espécie aparece nos dados de treino",
    x = "Número de espécies",
    y = "Tipo de cobertura",
    fill = "Classe"
  ) +
  theme_birdclef()

save_plot(p3, "02_species_coverage.png", width = 10, height = 6)

# 2.3 Number of examples per species
species_example_counts <- train |>
  count(primary_label, name = "n_examples") |>
  right_join(taxonomy, by = "primary_label") |>
  mutate(n_examples = replace_na(n_examples, 0))

p4 <- species_example_counts |>
  filter(n_examples > 0) |>
  ggplot(aes(x = class_name, y = n_examples, fill = class_name)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
  scale_y_log10(labels = comma) +
  scale_fill_viridis_d(option = "mako") +
  labs(
    title = "Distribuição do número de exemplos por espécie",
    subtitle = "Apenas espécies com ao menos 1 exemplo (escala log)",
    x = "Classe",
    y = "Número de exemplos (log10)"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p4, "02_examples_per_species_boxplot.png", width = 10, height = 6)

# Summary statistics
species_stats <- species_example_counts |>
  group_by(class_name) |>
  summarize(
    n_species = n(),
    n_with_examples = sum(n_examples > 0),
    mean_examples = mean(n_examples[n_examples > 0], na.rm = TRUE),
    median_examples = median(n_examples[n_examples > 0], na.rm = TRUE),
    min_examples = min(n_examples[n_examples > 0], na.rm = TRUE),
    max_examples = max(n_examples[n_examples > 0], na.rm = TRUE),
    .groups = "drop"
  )

cli_alert_info("Example statistics by class:")
pwalk(species_stats, function(class_name, n_species, n_with_examples, mean_examples, median_examples, min_examples, max_examples) {
  cli_alert_info("  {class_name}: {n_with_examples}/{n_species} species with examples (mean={comma(round(mean_examples))}, median={comma(median_examples)}, range={min_examples}-{comma(max_examples)})")
})

# 2.4 Top species by examples
top_species_with_taxonomy <- species_example_counts |>
  filter(n_examples > 0) |>
  arrange(desc(n_examples)) |>
  slice_head(n = 20)

p5 <- top_species_with_taxonomy |>
  mutate(
    label = if_else(!is.na(common_name) & common_name != "",
                    paste0(common_name, " (", primary_label, ")"),
                    primary_label),
    label = fct_reorder(label, n_examples)
  ) |>
  ggplot(aes(x = n_examples, y = label, fill = class_name)) +
  geom_col() +
  scale_x_continuous(labels = comma) +
  scale_fill_viridis_d(option = "plasma") +
  labs(
    title = "Top 20 espécies por número de exemplos",
    subtitle = "Nome comum e código da espécie",
    x = "Número de exemplos",
    y = NULL,
    fill = "Classe"
  ) +
  theme_birdclef()

save_plot(p5, "02_top20_species_with_names.png", width = 10, height = 8)

# Section 3: Taxonomic ID Analysis ----
cli_h2("Section 3: Taxonomic ID Analysis")

# 3.1 iNat taxon ID format
inat_format <- taxonomy |>
  filter(!is.na(inat_taxon_id), inat_taxon_id != "") |>
  mutate(
    id_type = case_when(
      str_detect(inat_taxon_id, "^\\d+$") ~ "Numeric ID",
      str_detect(inat_taxon_id, "son") ~ "Sonotype",
      TRUE ~ "Other"
    )
  )

cli_alert_info("iNat taxon ID formats:")
inat_format |>
  count(id_type) |>
  pwalk(~cli_alert_info("  {(.x)}: {(.y)} species"))

# 3.2 Species with ambiguous names (check for duplicates in common names)
if (any(!is.na(taxonomy$common_name))) {
  duplicate_common_names <- taxonomy |>
    filter(!is.na(common_name), common_name != "") |>
    count(common_name, name = "n_species") |>
    filter(n_species > 1)

  if (nrow(duplicate_common_names) > 0) {
    cli_alert_warning("{nrow(duplicate_common_names)} common names shared by multiple species:")
    duplicate_common_names |>
      slice_head(n = 5) |>
      pwalk(~cli_alert_warning("  '{(.x)}' used by {(.y)} species"))
  } else {
    cli_alert_success("No duplicate common names found - all unique!")
  }
}

# 3.3 Scientific name analysis
sci_name_summary <- taxonomy |>
  mutate(
    has_species_epithet = str_detect(scientific_name, " "),
    genus = str_extract(scientific_name, "^\\S+")
  )

# Count genera
genera_counts <- sci_name_summary |>
  count(genus, name = "n_species") |>
  arrange(desc(n_species))

cli_alert_info("Number of unique genera: {nrow(genera_counts)}")
cli_alert_info("Top genera:")
genera_counts |>
  slice_head(n = 10) |>
  pwalk(~cli_alert_info("  {(.x)}: {(.y)} species"))

p6 <- genera_counts |>
  slice_head(n = 15) |>
  mutate(genus = fct_reorder(genus, n_species)) |>
  ggplot(aes(x = n_species, y = genus)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(labels = comma) +
  labs(
    title = "Top 15 gêneros por número de espécies",
    x = "Número de espécies",
    y = "Gênero"
  ) +
  theme_birdclef()

save_plot(p6, "02_top_genera.png", width = 10, height = 7)

# Section 4: Zero-shot Species Analysis ----
cli_h2("Section 4: Zero-shot Species")

zero_shot_species <- taxonomy_coverage |>
  filter(coverage_type == "No examples (zero-shot)")

if (nrow(zero_shot_species) > 0) {
  cli_alert_warning("{nrow(zero_shot_species)} species have NO training examples (potential zero-shot in test):")

  zero_shot_by_class <- zero_shot_species |>
    count(class_name)

  pwalk(zero_shot_by_class, ~cli_alert_warning("  {(.x)}: {(.y)} species"))

  # List them
  cli_alert_info("Zero-shot species:")
  zero_shot_species |>
    select(primary_label, scientific_name, common_name, class_name) |>
    slice_head(n = 10) |>
    pwalk(function(primary_label, scientific_name, common_name, class_name) {
      name_str <- if_else(!is.na(common_name) & common_name != "",
                          paste0(common_name, " (", scientific_name, ")"),
                          scientific_name)
      cli_alert_info("  [{class_name}] {primary_label}: {name_str}")
    })

  if (nrow(zero_shot_species) > 10) {
    cli_alert_info("  ... and {nrow(zero_shot_species) - 10} more")
  }
} else {
  cli_alert_success("All species have at least one example in training data!")
}

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Generated 6 visualizations in {.path figures/}")
cli_alert_info("Key findings:")
cli_alert_info("  • {nrow(taxonomy)} species: {class_breakdown$n_species[1]} {class_breakdown$class_name[1]}, {class_breakdown$n_species[2]} {class_breakdown$class_name[2]}, {class_breakdown$n_species[3]} {class_breakdown$class_name[3]}")
cli_alert_info("  • {sum(taxonomy_coverage$in_train_audio)} species ({percent(sum(taxonomy_coverage$in_train_audio)/nrow(taxonomy))}) have examples in train_audio")
cli_alert_info("  • {sum(taxonomy_coverage$coverage_type == 'No examples (zero-shot)')} species have NO training examples")
cli_alert_info("  • {nrow(species_with_pt_names)} species ({percent(nrow(species_with_pt_names)/nrow(taxonomy))}) have Portuguese common names")
cli_alert_info("  • {nrow(genera_counts)} unique genera represented")
