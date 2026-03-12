# BirdCLEF+ 2026 - EDA Part 1: Train Metadata Analysis
# Author: Claude Code
# Date: 2026-03-12
# Description: Exploratory analysis of train.csv metadata

# Setup ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)
library(cli)
library(patchwork)

source(here("scripts", "utils", "data_loading_functions.R"))
source(here("scripts", "utils", "plotting_functions.R"))

cli_h1("EDA Part 1: Train Metadata Analysis")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")
OUTPUT_DIR <- here("figures")

# Load data ----
cli_h2("Loading data")
train <- load_train_data(DATA_DIR)
taxonomy <- load_taxonomy_data(DATA_DIR)

# Data overview ----
cli_h2("Data Overview")
cli_alert_info("Total recordings: {comma(nrow(train))}")
cli_alert_info("Unique species (primary_label): {comma(n_distinct(train$primary_label))}")
cli_alert_info("Collections: {paste(unique(train$collection), collapse = ', ')}")
cli_alert_info("Taxonomic classes: {paste(unique(train$class_name), collapse = ', ')}")

# Section 1: Species Distribution ----
cli_h2("Section 1: Species Distribution")

# 1.1 Count by species
species_counts <- train |>
  count(primary_label, class_name, name = "n_recordings") |>
  arrange(desc(n_recordings))

cli_alert_info("Most common species: {species_counts$primary_label[1]} with {comma(species_counts$n_recordings[1])} recordings")
cli_alert_info("Rarest species: {sum(species_counts$n_recordings == 1)} species with only 1 recording")

# Plot: Top 30 species
p1 <- species_counts |>
  slice_head(n = 30) |>
  mutate(primary_label = fct_reorder(primary_label, n_recordings)) |>
  ggplot(aes(x = n_recordings, y = primary_label, fill = class_name)) +
  geom_col() +
  scale_x_continuous(labels = comma) +
  scale_fill_viridis_d(option = "plasma") +
  labs(
    title = "Top 30 espécies por número de gravações",
    subtitle = "Colorido por classe taxonômica",
    x = "Número de gravações",
    y = "Espécie",
    fill = "Classe"
  ) +
  theme_birdclef()

save_plot(p1, "01_top30_species.png", width = 10, height = 8)

# 1.2 Distribution by taxonomic class
class_summary <- train |>
  count(class_name, name = "n_recordings") |>
  arrange(desc(n_recordings))

cli_alert_info("Distribution by class:")
walk2(class_summary$class_name, class_summary$n_recordings,
      ~cli_alert_info("  {(.x)}: {comma(.y)} recordings"))

p2 <- class_summary |>
  mutate(class_name = fct_reorder(class_name, n_recordings)) |>
  ggplot(aes(x = n_recordings, y = class_name, fill = class_name)) +
  geom_col() +
  scale_x_continuous(labels = comma) +
  scale_fill_viridis_d(option = "mako") +
  labs(
    title = "Distribuição de gravações por classe taxonômica",
    x = "Número de gravações",
    y = "Classe"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p2, "01_class_distribution.png", width = 10, height = 6)

# 1.3 Species abundance categories
species_counts <- species_counts |>
  mutate(
    abundance_category = case_when(
      n_recordings < 10 ~ "Rare (< 10)",
      n_recordings < 50 ~ "Uncommon (10-49)",
      n_recordings < 200 ~ "Common (50-199)",
      TRUE ~ "Abundant (≥ 200)"
    ),
    abundance_category = factor(
      abundance_category,
      levels = c("Rare (< 10)", "Uncommon (10-49)", "Common (50-199)", "Abundant (≥ 200)")
    )
  )

abundance_summary <- species_counts |>
  count(abundance_category, name = "n_species") |>
  mutate(
    total_recordings = map_dbl(abundance_category, ~{
      species_counts |>
        filter(abundance_category == .x) |>
        pull(n_recordings) |>
        sum()
    })
  )

cli_alert_info("Species by abundance:")
pwalk(abundance_summary, ~cli_alert_info("  {(.x)}: {(.y)} species ({comma(..3)} recordings)"))

p3 <- abundance_summary |>
  ggplot(aes(x = abundance_category, y = n_species, fill = abundance_category)) +
  geom_col() +
  geom_text(aes(label = comma(n_species)), vjust = -0.5, fontface = "bold") +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.1))) +
  scale_fill_viridis_d(option = "turbo") +
  labs(
    title = "Distribuição de espécies por categoria de abundância",
    subtitle = "Número de espécies em cada faixa de gravações",
    x = "Categoria de abundância",
    y = "Número de espécies"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p3, "01_abundance_categories.png", width = 10, height = 6)

# 1.4 Gini coefficient (imbalance)
gini <- gini_coefficient(species_counts$n_recordings)
cli_alert_warning("Gini coefficient: {round(gini, 3)} (0 = perfect balance, 1 = extreme imbalance)")

# Lorenz curve
species_counts_cumulative <- species_counts |>
  arrange(n_recordings) |>
  mutate(
    cumulative_species = row_number() / n(),
    cumulative_recordings = cumsum(n_recordings) / sum(n_recordings)
  )

p4 <- ggplot(species_counts_cumulative, aes(x = cumulative_species, y = cumulative_recordings)) +
  geom_line(linewidth = 1.2, color = "#440154FF") +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "red", linewidth = 1) +
  annotate("text", x = 0.75, y = 0.25, label = paste0("Gini = ", round(gini, 3)),
           size = 5, color = "red", fontface = "bold") +
  scale_x_continuous(labels = percent) +
  scale_y_continuous(labels = percent) +
  labs(
    title = "Curva de Lorenz: Desbalanceamento de Espécies",
    subtitle = "Linha pontilhada = perfeita igualdade",
    x = "Proporção cumulativa de espécies",
    y = "Proporção cumulativa de gravações"
  ) +
  theme_birdclef()

save_plot(p4, "01_lorenz_curve.png", width = 8, height = 6)

# Section 2: Recording Quality ----
cli_h2("Section 2: Recording Quality")

# 2.1 Rating distribution (XC only)
xc_ratings <- train |>
  filter(collection == "xc", rating > 0)

cli_alert_info("XC recordings with ratings: {comma(nrow(xc_ratings))} of {comma(sum(train$collection == 'xc'))}")

if (nrow(xc_ratings) > 0) {
  rating_summary <- xc_ratings |>
    count(rating) |>
    mutate(prop = n / sum(n))

  p5 <- rating_summary |>
    ggplot(aes(x = factor(rating), y = n, fill = factor(rating))) +
    geom_col() +
    geom_text(aes(label = paste0(comma(n), "\n(", percent(prop, 0.1), ")")),
              vjust = -0.5, size = 3.5) +
    scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.15))) +
    scale_fill_viridis_d(option = "plasma") +
    labs(
      title = "Distribuição de ratings (coleção Xeno-Canto)",
      subtitle = "Escala de 1 (baixa qualidade) a 5 (alta qualidade)",
      x = "Rating",
      y = "Número de gravações"
    ) +
    theme_birdclef() +
    theme(legend.position = "none")

  save_plot(p5, "01_xc_ratings.png", width = 10, height = 6)
}

# 2.2 Rating by taxonomic class
if (nrow(xc_ratings) > 0) {
  p6 <- xc_ratings |>
    ggplot(aes(x = class_name, y = rating, fill = class_name)) +
    geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
    scale_fill_viridis_d(option = "mako") +
    labs(
      title = "Distribuição de ratings por classe taxonômica",
      subtitle = "Apenas gravações Xeno-Canto",
      x = "Classe",
      y = "Rating"
    ) +
    theme_birdclef() +
    theme(legend.position = "none")

  save_plot(p6, "01_rating_by_class.png", width = 10, height = 6)
}

# 2.3 Proportion without rating
rating_status <- train |>
  mutate(
    has_rating = case_when(
      collection == "inat" ~ "iNaturalist (no rating)",
      rating == 0 ~ "XC without rating",
      TRUE ~ "XC with rating"
    )
  ) |>
  count(has_rating) |>
  mutate(prop = n / sum(n))

cli_alert_info("Rating status:")
pwalk(rating_status, ~cli_alert_info("  {(.x)}: {comma(.y)} ({percent(..3)})"))

# Section 3: Geographic Distribution ----
cli_h2("Section 3: Geographic Distribution")

# 3.1 Remove missing coordinates
train_geo <- train |>
  filter(!is.na(latitude), !is.na(longitude))

cli_alert_info("Recordings with coordinates: {comma(nrow(train_geo))} of {comma(nrow(train))}")

# 3.2 Geographic heatmap
p7 <- plot_geo_map(
  train_geo,
  title = "Distribuição geográfica das gravações",
  pantanal_box = TRUE
)

save_plot(p7, "01_geographic_distribution.png", width = 12, height = 8)

# 3.3 Geographic distribution by class
p8 <- train_geo |>
  ggplot(aes(x = longitude, y = latitude)) +
  geom_hex(bins = 40) +
  scale_fill_viridis_c(option = "plasma", trans = "log10", labels = comma) +
  facet_wrap(~class_name, ncol = 2) +
  labs(
    title = "Distribuição geográfica por classe taxonômica",
    x = "Longitude",
    y = "Latitude",
    fill = "Count (log10)"
  ) +
  theme_birdclef()

save_plot(p8, "01_geographic_by_class.png", width = 12, height = 10)

# 3.4 Pantanal region analysis
pantanal_recordings <- train_geo |>
  filter(
    latitude >= -21.6, latitude <= -16.5,
    longitude >= -57.6, longitude <= -55.9
  )

cli_alert_info("Recordings in Pantanal test region: {comma(nrow(pantanal_recordings))} ({percent(nrow(pantanal_recordings)/nrow(train_geo))})")
cli_alert_info("Unique species in Pantanal region: {n_distinct(pantanal_recordings$primary_label)}")

# Section 4: Collection and Authorship ----
cli_h2("Section 4: Collection and Authorship")

# 4.1 Collection distribution
collection_summary <- train |>
  count(collection, name = "n_recordings") |>
  mutate(prop = n_recordings / sum(n_recordings))

cli_alert_info("Collection distribution:")
pwalk(collection_summary, ~cli_alert_info("  {(.x)}: {comma(.y)} ({percent(..3)})"))

# 4.2 Top authors
top_authors <- train |>
  count(author, sort = TRUE) |>
  slice_head(n = 20)

p9 <- top_authors |>
  mutate(author = fct_reorder(author, n)) |>
  ggplot(aes(x = n, y = author)) +
  geom_col(fill = "#440154FF") +
  scale_x_continuous(labels = comma) +
  labs(
    title = "Top 20 autores por número de contribuições",
    x = "Número de gravações",
    y = "Autor"
  ) +
  theme_birdclef()

save_plot(p9, "01_top_authors.png", width = 10, height = 8)

# 4.3 Author diversity per species
author_diversity <- train |>
  group_by(primary_label) |>
  summarize(
    n_recordings = n(),
    n_authors = n_distinct(author),
    .groups = "drop"
  ) |>
  mutate(
    diversity_category = case_when(
      n_authors == 1 ~ "1 author",
      n_authors <= 3 ~ "2-3 authors",
      n_authors <= 10 ~ "4-10 authors",
      TRUE ~ "10+ authors"
    )
  )

diversity_summary <- author_diversity |>
  count(diversity_category) |>
  mutate(diversity_category = factor(diversity_category, levels = c("1 author", "2-3 authors", "4-10 authors", "10+ authors")))

p10 <- diversity_summary |>
  ggplot(aes(x = diversity_category, y = n, fill = diversity_category)) +
  geom_col() +
  geom_text(aes(label = comma(n)), vjust = -0.5, fontface = "bold") +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0, 0.1))) +
  scale_fill_viridis_d(option = "turbo") +
  labs(
    title = "Diversidade de autores por espécie",
    subtitle = "Número de espécies por categoria de diversidade de autores",
    x = "Número de autores",
    y = "Número de espécies"
  ) +
  theme_birdclef() +
  theme(legend.position = "none")

save_plot(p10, "01_author_diversity.png", width = 10, height = 6)

# Section 5: Secondary Labels ----
cli_h2("Section 5: Secondary Labels Analysis")

# 5.1 Proportion with secondary labels
train_parsed <- parse_secondary_labels(train)

with_secondary <- train_parsed |>
  mutate(has_secondary = !is.na(secondary_labels)) |>
  count(has_secondary) |>
  mutate(prop = n / sum(n))

cli_alert_info("Recordings with secondary labels: {comma(with_secondary$n[with_secondary$has_secondary])} ({percent(with_secondary$prop[with_secondary$has_secondary])})")

# 5.2 Secondary labels distribution
secondary_dist <- train_parsed |>
  filter(!is.na(secondary_labels)) |>
  mutate(n_secondary = map_int(secondary_labels_list, length))

p11 <- secondary_dist |>
  ggplot(aes(x = n_secondary)) +
  geom_histogram(binwidth = 1, fill = "#440154FF", color = "white") +
  scale_x_continuous(breaks = seq(0, max(secondary_dist$n_secondary), by = 1)) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "Distribuição do número de labels secundários",
    subtitle = "Para gravações que contêm múltiplas espécies",
    x = "Número de espécies secundárias",
    y = "Número de gravações"
  ) +
  theme_birdclef()

save_plot(p11, "01_secondary_labels_dist.png", width = 10, height = 6)

# 5.3 Most common co-occurrences (top 20 pairs)
if (nrow(secondary_dist) > 0) {
  secondary_pairs <- train_parsed |>
    filter(!is.na(secondary_labels)) |>
    select(primary_label, secondary_labels_list) |>
    unnest(secondary_labels_list) |>
    count(primary_label, secondary_labels_list, name = "co_occurrence") |>
    arrange(desc(co_occurrence)) |>
    slice_head(n = 20) |>
    mutate(pair = paste(primary_label, secondary_labels_list, sep = " + "))

  p12 <- secondary_pairs |>
    mutate(pair = fct_reorder(pair, co_occurrence)) |>
    ggplot(aes(x = co_occurrence, y = pair)) +
    geom_col(fill = "#440154FF") +
    scale_x_continuous(labels = comma) +
    labs(
      title = "Top 20 pares de espécies co-ocorrentes",
      subtitle = "Espécie primária + espécie secundária",
      x = "Número de co-ocorrências",
      y = NULL
    ) +
    theme_birdclef()

  save_plot(p12, "01_species_cooccurrence.png", width = 10, height = 8)
}

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Generated 12 visualizations in {.path figures/}")
cli_alert_info("Key findings:")
cli_alert_info("  • {comma(nrow(train))} recordings of {n_distinct(train$primary_label)} species")
cli_alert_info("  • Gini coefficient: {round(gini, 3)} (high imbalance)")
cli_alert_info("  • {sum(species_counts$n_recordings < 10)} rare species with < 10 recordings")
cli_alert_info("  • {comma(nrow(pantanal_recordings))} recordings in Pantanal test region")
cli_alert_info("  • {percent(with_secondary$prop[with_secondary$has_secondary])} recordings have multiple species")
