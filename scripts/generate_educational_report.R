# Generate Educational Report - Code Chunks with Outputs
# This script generates outputs for the educational report

options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(scales)

source(here("scripts", "utils", "data_loading_functions.R"))

# Load data
DATA_DIR <- here("data", "birdclef-2026")
train <- load_train_data(DATA_DIR)
taxonomy <- load_taxonomy_data(DATA_DIR)

# ============================================================================
# CHUNK 1: Overview básico dos dados
# ============================================================================
cat("\n=== CHUNK 1: Overview dos Dados ===\n")
glimpse(train)
cat("\nDimensões:\n")
cat("Linhas:", nrow(train), "\n")
cat("Colunas:", ncol(train), "\n")
cat("Espécies únicas:", n_distinct(train$primary_label), "\n")

# ============================================================================
# CHUNK 2: Contagem de espécies e identificação de desbalanceamento
# ============================================================================
cat("\n\n=== CHUNK 2: Contagem de Espécies ===\n")
species_counts <- train |>
  count(primary_label, sort = TRUE) |>
  mutate(percentage = n / sum(n))

cat("\nTop 10 espécies:\n")
print(species_counts |> slice_head(n = 10), n = 10)

cat("\nBottom 10 espécies:\n")
print(species_counts |> slice_tail(n = 10), n = 10)

cat("\nEstatísticas de distribuição:\n")
cat("Média:", round(mean(species_counts$n), 1), "gravações/espécie\n")
cat("Mediana:", median(species_counts$n), "gravações/espécie\n")
cat("Desvio padrão:", round(sd(species_counts$n), 1), "\n")

# ============================================================================
# CHUNK 3: Cálculo do Coeficiente de Gini
# ============================================================================
cat("\n\n=== CHUNK 3: Coeficiente de Gini ===\n")
gini <- gini_coefficient(species_counts$n)
cat("Coeficiente de Gini:", round(gini, 3), "\n")
cat("Interpretação:\n")
cat("  0.0 = perfeita igualdade (todas espécies com mesma quantidade)\n")
cat("  1.0 = desigualdade máxima (uma espécie tem tudo)\n")
cat("  ", round(gini, 3), "= desbalanceamento",
    if(gini < 0.3) "baixo" else if(gini < 0.5) "moderado" else "alto", "\n")

# ============================================================================
# CHUNK 4: Análise de qualidade por classe
# ============================================================================
cat("\n\n=== CHUNK 4: Qualidade por Classe Taxonômica ===\n")
quality_by_class <- train |>
  filter(collection == "XC", rating > 0) |>
  group_by(class_name) |>
  summarize(
    n = n(),
    mean_rating = mean(rating),
    median_rating = median(rating),
    sd_rating = sd(rating),
    .groups = "drop"
  ) |>
  arrange(desc(mean_rating))

print(quality_by_class, n = Inf)

# ============================================================================
# CHUNK 5: Análise de co-ocorrência em soundscapes
# ============================================================================
cat("\n\n=== CHUNK 5: Multi-label em Soundscapes ===\n")
soundscapes_raw <- read_csv(
  here(DATA_DIR, "train_soundscapes_labels.csv"),
  col_types = cols(
    filename = col_character(),
    start = col_time(),
    end = col_time(),
    primary_label = col_character()
  ),
  show_col_types = FALSE
)

species_per_segment <- soundscapes_raw |>
  mutate(
    species_list = str_split(primary_label, ";"),
    n_species = map_int(species_list, length)
  )

cat("Estatísticas de espécies por segmento:\n")
cat("  Média:", round(mean(species_per_segment$n_species), 2), "\n")
cat("  Mediana:", median(species_per_segment$n_species), "\n")
cat("  Mínimo:", min(species_per_segment$n_species), "\n")
cat("  Máximo:", max(species_per_segment$n_species), "\n")

cat("\nDistribuição:\n")
print(table(species_per_segment$n_species))

# ============================================================================
# CHUNK 6: Análise geográfica
# ============================================================================
cat("\n\n=== CHUNK 6: Análise Geográfica ===\n")
train_geo <- train |>
  filter(!is.na(latitude), !is.na(longitude))

# Definir região do Pantanal (região de teste)
pantanal_recordings <- train_geo |>
  filter(
    latitude >= -21.6, latitude <= -16.5,
    longitude >= -57.6, longitude <= -55.9
  )

cat("Total de gravações com coordenadas:", nrow(train_geo), "\n")
cat("Gravações na região do Pantanal (teste):", nrow(pantanal_recordings), "\n")
cat("Proporção na região de teste:",
    scales::percent(nrow(pantanal_recordings)/nrow(train_geo), 0.1), "\n")
cat("\nEspécies únicas no Pantanal:", n_distinct(pantanal_recordings$primary_label), "\n")
cat("Espécies únicas no total:", n_distinct(train_geo$primary_label), "\n")

# ============================================================================
# CHUNK 7: Cruzamento taxonomia vs dados
# ============================================================================
cat("\n\n=== CHUNK 7: Cobertura Taxonômica ===\n")
species_in_train <- unique(train$primary_label)
species_in_taxonomy <- unique(taxonomy$primary_label)

cat("Espécies na taxonomia:", length(species_in_taxonomy), "\n")
cat("Espécies em train_audio:", length(species_in_train), "\n")
cat("Espécies na taxonomia MAS sem exemplos:",
    length(setdiff(species_in_taxonomy, species_in_train)), "\n")

missing_species <- setdiff(species_in_taxonomy, species_in_train)
if (length(missing_species) > 0) {
  cat("\nEspécies sem exemplos em train_audio:\n")
  taxonomy_missing <- taxonomy |>
    filter(primary_label %in% missing_species) |>
    select(primary_label, scientific_name, class_name)
  print(taxonomy_missing, n = 20)
}

# ============================================================================
# CHUNK 8: Análise de autoria (risco de viés)
# ============================================================================
cat("\n\n=== CHUNK 8: Análise de Autoria ===\n")
author_stats <- train |>
  group_by(primary_label) |>
  summarize(
    n_recordings = n(),
    n_authors = n_distinct(author),
    .groups = "drop"
  ) |>
  mutate(
    author_diversity = case_when(
      n_authors == 1 ~ "1 autor (alto risco)",
      n_authors <= 3 ~ "2-3 autores (médio risco)",
      n_authors <= 10 ~ "4-10 autores (baixo risco)",
      TRUE ~ "10+ autores (risco mínimo)"
    )
  )

cat("Distribuição de diversidade de autores:\n")
print(table(author_stats$author_diversity))

cat("\nEspécies com apenas 1 autor (risco de viés de equipamento):\n")
single_author <- author_stats |>
  filter(n_authors == 1) |>
  arrange(desc(n_recordings))
print(single_author, n = Inf)

cat("\n=== FIM DOS CHUNKS ===\n")
