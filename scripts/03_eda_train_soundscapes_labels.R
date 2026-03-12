# BirdCLEF+ 2026 - EDA Part 3: Train Soundscapes Labels Analysis
# Author: Claude Code
# Date: 2026-03-12
# Description: Analysis of annotated soundscapes

# Setup ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)
library(cli)
library(patchwork)
library(igraph)

source(here("scripts", "utils", "data_loading_functions.R"))
source(here("scripts", "utils", "plotting_functions.R"))

cli_h1("EDA Part 3: Train Soundscapes Labels Analysis")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")

# Load data ----
cli_h2("Loading data")
soundscapes_labels_raw <- read_csv(
  here(DATA_DIR, "train_soundscapes_labels.csv"),
  col_types = cols(
    filename = col_character(),
    start = col_time(),
    end = col_time(),
    primary_label = col_character()
  )
)
soundscapes_labels <- load_soundscapes_labels(DATA_DIR)
train <- load_train_data(DATA_DIR)
taxonomy <- load_taxonomy_data(DATA_DIR)

# Parse filenames
soundscapes_parsed <- soundscapes_labels_raw |>
  mutate(
    parsed = map(filename, parse_soundscape_filename)
  ) |>
  select(-filename) |>
  unnest(parsed)

# Section 1: Annotation Coverage ----
cli_h2("Section 1: Annotation Coverage")

n_unique_soundscapes <- n_distinct(soundscapes_labels$filename)
n_segments <- nrow(soundscapes_labels_raw)

cli_alert_info("Unique soundscapes annotated: {comma(n_unique_soundscapes)}")
cli_alert_info("Total annotated segments: {comma(n_segments)}")
cli_alert_info("Total species annotations: {comma(nrow(soundscapes_labels))}")

# Segments per file
segments_per_file <- soundscapes_labels_raw |>
  count(filename, name = "n_segments")

p1 <- ggplot(segments_per_file, aes(x = n_segments)) +
  geom_histogram(binwidth = 1, fill = "#440154FF", color = "white") +
  scale_x_continuous(breaks = seq(0, max(segments_per_file$n_segments), by = 2)) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Distribuição de segmentos anotados por arquivo",
    subtitle = "Arquivos de soundscape (1 minuto cada)",
    x = "Número de segmentos de 5 segundos anotados",
    y = "Número de arquivos"
  ) +
  theme_birdclef()

save_plot(p1, "03_segments_per_file.png", width = 10, height = 6)

# Section 2: Multi-label Statistics ----
cli_h2("Section 2: Multi-label Statistics")

# Species per segment
species_per_segment <- soundscapes_labels_raw |>
  mutate(
    species_list = str_split(primary_label, ";"),
    n_species = map_int(species_list, length)
  )

cli_alert_info("Mean species per segment: {round(mean(species_per_segment$n_species), 1)}")
cli_alert_info("Median species per segment: {median(species_per_segment$n_species)}")
cli_alert_info("Max species in a segment: {max(species_per_segment$n_species)}")

p2 <- ggplot(species_per_segment, aes(x = n_species)) +
  geom_histogram(binwidth = 1, fill = "#440154FF", color = "white") +
  geom_vline(xintercept = mean(species_per_segment$n_species),
             color = "red", linetype = "dashed", linewidth = 1) +
  annotate("text", x = mean(species_per_segment$n_species) + 0.5,
           y = max(table(species_per_segment$n_species)) * 0.9,
           label = paste0("Mean = ", round(mean(species_per_segment$n_species), 1)),
           color = "red", hjust = 0) +
  scale_x_continuous(breaks = seq(0, max(species_per_segment$n_species), by = 1)) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Distribuição do número de espécies por segmento",
    subtitle = "Segmentos de 5 segundos em soundscapes",
    x = "Número de espécies co-ocorrentes",
    y = "Número de segmentos"
  ) +
  theme_birdclef()

save_plot(p2, "03_species_per_segment.png", width = 10, height = 6)

# Section 3: Species in Soundscapes ----
cli_h2("Section 3: Species in Soundscapes")

soundscape_species_counts <- soundscapes_labels |>
  count(species, name = "n_occurrences") |>
  arrange(desc(n_occurrences))

cli_alert_info("Unique species in soundscapes: {nrow(soundscape_species_counts)}")
cli_alert_info("Most common: {soundscape_species_counts$species[1]} ({comma(soundscape_species_counts$n_occurrences[1])} occurrences)")

# Top 30 species in soundscapes
p3 <- soundscape_species_counts |>
  slice_head(n = 30) |>
  mutate(species = fct_reorder(species, n_occurrences)) |>
  ggplot(aes(x = n_occurrences, y = species)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(labels = comma) +
  labs(
    title = "Top 30 espécies em soundscapes",
    subtitle = "Número de ocorrências em segmentos anotados",
    x = "Número de ocorrências",
    y = "Espécie (iNat Taxon ID)"
  ) +
  theme_birdclef()

save_plot(p3, "03_top30_soundscape_species.png", width = 10, height = 8)

# Compare with train_audio
train_species_counts <- train |>
  count(primary_label, name = "n_train")

comparison <- soundscape_species_counts |>
  rename(primary_label = species, n_soundscapes = n_occurrences) |>
  full_join(train_species_counts, by = "primary_label") |>
  mutate(
    n_soundscapes = replace_na(n_soundscapes, 0),
    n_train = replace_na(n_train, 0),
    dataset = case_when(
      n_soundscapes > 0 & n_train > 0 ~ "Both",
      n_soundscapes > 0 ~ "Soundscapes only",
      TRUE ~ "Train audio only"
    )
  )

cli_alert_info("Species appearing ONLY in soundscapes: {sum(comparison$dataset == 'Soundscapes only')}")

soundscapes_only <- comparison |>
  filter(dataset == "Soundscapes only") |>
  arrange(desc(n_soundscapes))

if (nrow(soundscapes_only) > 0) {
  cli_alert_warning("Species appearing ONLY in soundscapes (critical for validation!):")
  soundscapes_only |>
    slice_head(n = 10) |>
    pwalk(~cli_alert_warning("  {(.x)}: {comma(.y)} occurrences"))
}

# Section 4: Co-occurrence Analysis ----
cli_h2("Section 4: Co-occurrence Analysis")

# Extract pairs of co-occurring species
cooccurrence_pairs <- species_per_segment |>
  select(filename, start, end, species_list) |>
  mutate(row_id = row_number()) |>
  unnest(species_list) |>
  inner_join(
    species_per_segment |>
      select(filename, start, end, species_list) |>
      mutate(row_id = row_number()) |>
      unnest(species_list),
    by = c("filename", "start", "end", "row_id"),
    suffix = c("_1", "_2")
  ) |>
  filter(species_list_1 < species_list_2) |>
  count(species_list_1, species_list_2, name = "co_occurrences") |>
  arrange(desc(co_occurrences))

cli_alert_info("Unique species pairs co-occurring: {comma(nrow(cooccurrence_pairs))}")
cli_alert_info("Most common pair: {cooccurrence_pairs$species_list_1[1]} + {cooccurrence_pairs$species_list_2[1]} ({comma(cooccurrence_pairs$co_occurrences[1])} times)")

# Top 20 pairs
p4 <- cooccurrence_pairs |>
  slice_head(n = 20) |>
  mutate(
    pair = paste(species_list_1, species_list_2, sep = " + "),
    pair = fct_reorder(pair, co_occurrences)
  ) |>
  ggplot(aes(x = co_occurrences, y = pair)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(labels = comma) +
  labs(
    title = "Top 20 pares de espécies co-ocorrentes",
    subtitle = "Em segmentos de soundscapes",
    x = "Número de co-ocorrências",
    y = NULL
  ) +
  theme_birdclef()

save_plot(p4, "03_top_cooccurrence_pairs.png", width = 10, height = 8)

# Section 5: Temporal Analysis ----
cli_h2("Section 5: Temporal Analysis")

# Site distribution
site_summary <- soundscapes_parsed |>
  distinct(filename, site) |>
  count(site, name = "n_files")

p5 <- site_summary |>
  mutate(site = fct_reorder(site, n_files)) |>
  ggplot(aes(x = n_files, y = site)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(labels = comma) +
  labs(
    title = "Distribuição de arquivos por site",
    subtitle = "Sites de gravação no Pantanal",
    x = "Número de arquivos",
    y = "Site"
  ) +
  theme_birdclef()

save_plot(p5, "03_files_by_site.png", width = 10, height = 8)

# Date distribution
date_summary <- soundscapes_parsed |>
  distinct(filename, date) |>
  mutate(
    year = lubridate::year(date),
    month = lubridate::month(date, label = TRUE, abbr = FALSE)
  ) |>
  count(year, month)

p6 <- ggplot(date_summary, aes(x = month, y = n, fill = factor(year))) +
  geom_col(position = "dodge") +
  scale_y_continuous(labels = comma) +
  scale_fill_viridis_d(option = "plasma") +
  labs(
    title = "Distribuição temporal de soundscapes",
    subtitle = "Por mês e ano",
    x = "Mês",
    y = "Número de arquivos",
    fill = "Ano"
  ) +
  theme_birdclef() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))

save_plot(p6, "03_temporal_distribution.png", width = 12, height = 6)

# Time of day analysis
time_summary <- soundscapes_parsed |>
  distinct(filename, time) |>
  mutate(hour = lubridate::hour(time)) |>
  count(hour)

p7 <- ggplot(time_summary, aes(x = hour, y = n)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(breaks = seq(0, 23, by = 2)) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Distribuição circadiana de soundscapes",
    subtitle = "Hora do dia das gravações",
    x = "Hora do dia",
    y = "Número de arquivos"
  ) +
  theme_birdclef()

save_plot(p7, "03_circadian_distribution.png", width = 10, height = 6)

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Generated 7 visualizations in {.path figures/}")
cli_alert_info("Key findings:")
cli_alert_info("  • {comma(n_unique_soundscapes)} unique soundscapes annotated")
cli_alert_info("  • Mean {round(mean(species_per_segment$n_species), 1)} species per segment")
cli_alert_info("  • {nrow(soundscape_species_counts)} unique species in soundscapes")
cli_alert_info("  • {sum(comparison$dataset == 'Soundscapes only')} species appear ONLY in soundscapes")
cli_alert_info("  • {comma(nrow(cooccurrence_pairs))} unique species pairs co-occur")
