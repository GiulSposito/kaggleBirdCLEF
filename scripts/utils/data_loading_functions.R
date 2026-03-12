# Data Loading Functions
# Author: Claude Code
# Date: 2026-03-12
# Description: Functions to load BirdCLEF+ 2026 data with correct types

#' Load train.csv with correct column types
#'
#' @param data_dir Path to data directory
#' @return tibble with train data
load_train_data <- function(data_dir = here::here("data", "birdclef-2026")) {
  train_path <- fs::path(data_dir, "train.csv")

  cli::cli_alert_info("Loading train.csv...")

  train <- readr::read_csv(
    train_path,
    col_types = readr::cols(
      filename = readr::col_character(),
      primary_label = readr::col_character(),
      secondary_labels = readr::col_character(),
      latitude = readr::col_double(),
      longitude = readr::col_double(),
      rating = readr::col_double(),
      author = readr::col_character(),
      collection = readr::col_character(),
      class_name = readr::col_character()
    ),
    show_col_types = FALSE
  )

  cli::cli_alert_success("Loaded {scales::comma(nrow(train))} training recordings")

  return(train)
}

#' Load taxonomy.csv with correct column types
#'
#' @param data_dir Path to data directory
#' @return tibble with taxonomy data
load_taxonomy_data <- function(data_dir = here::here("data", "birdclef-2026")) {
  taxonomy_path <- fs::path(data_dir, "taxonomy.csv")

  cli::cli_alert_info("Loading taxonomy.csv...")

  taxonomy <- readr::read_csv(
    taxonomy_path,
    col_types = readr::cols(
      primary_label = readr::col_character(),
      scientific_name = readr::col_character(),
      common_name = readr::col_character(),
      class_name = readr::col_character(),
      inat_taxon_id = readr::col_character()
    ),
    show_col_types = FALSE
  )

  cli::cli_alert_success("Loaded {scales::comma(nrow(taxonomy))} species")

  return(taxonomy)
}

#' Load train_soundscapes_labels.csv with correct column types
#'
#' @param data_dir Path to data directory
#' @return tibble with soundscape labels (exploded by species)
load_soundscapes_labels <- function(data_dir = here::here("data", "birdclef-2026")) {
  labels_path <- fs::path(data_dir, "train_soundscapes_labels.csv")

  cli::cli_alert_info("Loading train_soundscapes_labels.csv...")

  soundscapes_labels <- readr::read_csv(
    labels_path,
    col_types = readr::cols(
      filename = readr::col_character(),
      start = readr::col_time(),
      end = readr::col_time(),
      primary_label = readr::col_character()
    ),
    show_col_types = FALSE
  )

  # Split primary_label (which contains semicolon-separated species IDs) into rows
  soundscapes_labels_exploded <- soundscapes_labels |>
    dplyr::mutate(
      species_list = stringr::str_split(primary_label, ";")
    ) |>
    tidyr::unnest(species_list) |>
    dplyr::rename(species = species_list)

  cli::cli_alert_success("Loaded {scales::comma(nrow(soundscapes_labels))} soundscape segments ({scales::comma(nrow(soundscapes_labels_exploded))} species annotations)")

  return(soundscapes_labels_exploded)
}

#' Parse soundscape filename to extract metadata
#'
#' @param filename Soundscape filename (e.g., "BC2026_Train_0039_S22_20211231_201500.ogg")
#' @return tibble with parsed components
parse_soundscape_filename <- function(filename) {
  # Remove .ogg extension
  basename <- tools::file_path_sans_ext(filename)

  # Split by underscore
  parts <- stringr::str_split(basename, "_", simplify = TRUE)

  tibble::tibble(
    filename = filename,
    dataset = parts[, 1],      # BC2026
    split = parts[, 2],         # Train
    recording_id = parts[, 3],  # 0039
    site = parts[, 4],          # S22
    date = lubridate::ymd(parts[, 5]),  # 20211231
    time = lubridate::hms(
      stringr::str_replace_all(parts[, 6], "(.{2})(?=.)", "\\1:")  # 201500 -> 20:15:00
    ),
    datetime = lubridate::ymd_hms(paste(parts[, 5], parts[, 6]), tz = "UTC")
  )
}

#' Calculate Gini coefficient for imbalance measurement
#'
#' @param x Numeric vector of counts or frequencies
#' @return Gini coefficient (0 = perfect equality, 1 = maximum inequality)
gini_coefficient <- function(x) {
  x <- sort(x)
  n <- length(x)
  sum_x <- sum(x)

  if (sum_x == 0) return(0)

  gini <- sum((2 * seq_along(x) - n - 1) * x) / (n * sum_x)

  return(gini)
}

#' Split secondary_labels into list column
#'
#' @param train Train data with secondary_labels column
#' @return Train data with secondary_labels as list column
parse_secondary_labels <- function(train) {
  train |>
    dplyr::mutate(
      secondary_labels_list = stringr::str_split(secondary_labels, " ")
    )
}

#' Count unique species in a dataset
#'
#' @param data Data frame with primary_label or species column
#' @param label_col Name of the column containing species labels
#' @return Integer count of unique species
count_unique_species <- function(data, label_col = "primary_label") {
  data |>
    dplyr::pull({{ label_col }}) |>
    unique() |>
    length()
}
