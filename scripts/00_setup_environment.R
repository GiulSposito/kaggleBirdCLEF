# BirdCLEF+ 2026 - Setup Environment
# Author: Claude Code
# Date: 2026-03-12
# Description: Check and install required packages for EDA

# Set CRAN mirror ----
options(repos = c(CRAN = "https://cloud.r-project.org/"))

# Check for required base packages ----
if (!requireNamespace("cli", quietly = TRUE)) {
  install.packages("cli")
}
library(cli)

# Define required packages ----
required_packages <- c(
  # Core data science
  "tidyverse",    # Meta-package for data manipulation
  "here",         # Path management
  "fs",           # File system operations
  "glue",         # String interpolation
  "janitor",      # Data cleaning
  "cli",          # Progress bars and messages

  # Visualization
  "ggplot2",      # Grammar of graphics
  "patchwork",    # Combine plots
  "scales",       # Scale functions
  "RColorBrewer", # Color palettes
  "viridis",      # Viridis color scales
  "ggrepel",      # Avoid overlapping text

  # Audio (basic - for exploratory sampling)
  "tuneR",        # Audio I/O
  "seewave",      # Sound analysis

  # Tables and reporting
  "gt",           # Grammar of tables
  "knitr",        # Dynamic reports
  "DT",           # Interactive tables

  # Utilities
  "readr",        # Fast CSV reading
  "lubridate",    # Date-time manipulation
  "stringr"       # String manipulation
)

# Check and install packages ----
cli::cli_h1("BirdCLEF+ 2026 - Environment Setup")

cli::cli_alert_info("Checking {length(required_packages)} required packages...")

missing_packages <- required_packages[!sapply(required_packages, requireNamespace, quietly = TRUE)]

if (length(missing_packages) > 0) {
  cli::cli_alert_warning("{length(missing_packages)} package{?s} need{?s/} to be installed:")
  cli::cli_ul(missing_packages)

  cli::cli_alert_info("Installing missing packages...")

  for (pkg in missing_packages) {
    cli::cli_alert_info("Installing {.pkg {pkg}}...")
    tryCatch({
      install.packages(pkg, repos = "https://cloud.r-project.org/")
      cli::cli_alert_success("{.pkg {pkg}} installed successfully")
    }, error = function(e) {
      cli::cli_alert_danger("Failed to install {.pkg {pkg}}: {e$message}")
    })
  }
} else {
  cli::cli_alert_success("All required packages are already installed!")
}

# Verify installation ----
cli::cli_h2("Verifying package installation")

verification_results <- sapply(required_packages, function(pkg) {
  tryCatch({
    library(pkg, character.only = TRUE, quietly = TRUE)
    TRUE
  }, error = function(e) {
    FALSE
  })
})

if (all(verification_results)) {
  cli::cli_alert_success("All {length(required_packages)} packages loaded successfully!")
} else {
  failed <- names(verification_results)[!verification_results]
  cli::cli_alert_danger("Failed to load {length(failed)} package{?s}:")
  cli::cli_ul(failed)
}

# Create directory structure ----
cli::cli_h2("Setting up directory structure")

required_dirs <- c(
  here::here("scripts", "utils"),
  here::here("figures"),
  here::here("docs"),
  here::here("data", "birdclef-2026")
)

for (dir_path in required_dirs) {
  if (!fs::dir_exists(dir_path)) {
    fs::dir_create(dir_path, recurse = TRUE)
    cli::cli_alert_success("Created directory: {.path {dir_path}}")
  } else {
    cli::cli_alert_info("Directory already exists: {.path {dir_path}}")
  }
}

# Check data availability ----
cli::cli_h2("Checking data files")

data_dir <- here::here("data", "birdclef-2026")
required_data <- c(
  "train.csv",
  "taxonomy.csv",
  "train_soundscapes_labels.csv",
  "sample_submission.csv"
)

data_status <- sapply(required_data, function(file) {
  file_path <- fs::path(data_dir, file)
  if (fs::file_exists(file_path)) {
    size <- fs::file_info(file_path)$size
    cli::cli_alert_success("{.file {file}} found ({scales::number_bytes(size)})")
    TRUE
  } else {
    cli::cli_alert_danger("{.file {file}} NOT FOUND")
    FALSE
  }
})

if (all(data_status)) {
  cli::cli_alert_success("All required data files are present!")
} else {
  cli::cli_alert_warning("Some data files are missing. Please ensure all competition data is downloaded to {.path {data_dir}}")
}

# System information ----
cli::cli_h2("System Information")

cli::cli_alert_info("R version: {R.version.string}")
cli::cli_alert_info("Platform: {R.version$platform}")
cli::cli_alert_info("Working directory: {.path {here::here()}}")
cli::cli_alert_info("Number of CPU cores: {parallel::detectCores()}")

# Summary ----
cli::cli_h1("Setup Complete!")
cli::cli_alert_success("Environment is ready for EDA analysis")
cli::cli_alert_info("Next step: Run {.file scripts/01_eda_train_metadata.R}")
