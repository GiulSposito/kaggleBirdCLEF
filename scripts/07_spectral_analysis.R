# BirdCLEF+ 2026 - Spectral Analysis
# Author: Claude Code
# Date: 2026-03-12
# Description: Generate spectrograms comparing single vs multi-species audio

options(repos = c(CRAN = "https://cloud.r-project.org/"))

library(tidyverse)
library(here)
library(tuneR)
library(seewave)
library(cli)

cli_h1("Análise Espectral: Single-Species vs Multi-Species")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")
OUTPUT_DIR <- here("figures", "spectrograms")

# Create output directory
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE)
  cli_alert_success("Created directory: {OUTPUT_DIR}")
}

# Helper function to generate spectrogram ----
generate_spectrogram <- function(audio_path, output_path, title,
                                  freq_range = c(0, 16000)) {

  cli_alert_info("Processing: {basename(audio_path)}")

  # Read audio
  audio <- tryCatch({
    readWave(audio_path)
  }, error = function(e) {
    cli_alert_warning("Failed to read {audio_path}: {e$message}")
    return(NULL)
  })

  if (is.null(audio)) return(FALSE)

  # Get audio info
  duration <- length(audio@left) / audio@samp.rate
  sr <- audio@samp.rate

  cli_alert_info("  Duration: {round(duration, 2)}s, SR: {sr}Hz")

  # Generate spectrogram
  png(output_path, width = 1200, height = 800, res = 100)

  par(mar = c(5, 5, 4, 2))

  spectro(
    audio,
    f = sr,
    wl = 512,  # window length
    ovlp = 50,  # overlap percentage
    osc = FALSE,  # don't show oscillogram
    scale = FALSE,  # don't show scale
    grid = FALSE,
    flim = freq_range / 1000,  # frequency limits in kHz
    tlim = NULL,  # use full duration
    palette = reverse.gray.colors.2,
    collevels = seq(-40, 0, 1),
    main = title,
    xlab = "Time (seconds)",
    ylab = "Frequency (kHz)",
    cex.lab = 1.2,
    cex.main = 1.4
  )

  # Add text with audio info
  mtext(
    paste0("Duration: ", round(duration, 2), "s | SR: ", sr/1000, "kHz | File: ", basename(audio_path)),
    side = 1, line = 4, cex = 0.8, col = "gray30"
  )

  dev.off()

  cli_alert_success("Saved: {basename(output_path)}")
  return(TRUE)
}

# Section 1: Single-Species Spectrograms ----
cli_h2("Section 1: Single-Species Audio (Train Audio)")

single_species_files <- list(
  # Bird (Aves)
  list(
    path = here(DATA_DIR, "train_audio", "ashgre1", "iNat1005716.ogg"),
    title = "Aves: Ashy-headed Greenlet (Hylophilus pectoralis)",
    output = "spec_01_bird_greenlet.png",
    freq_range = c(1000, 10000)  # Birds typically 1-10 kHz
  ),

  # Frog (Amphibia)
  list(
    path = here(DATA_DIR, "train_audio", "22956", "iNat1245289.ogg"),
    title = "Amphibia: Mustached Frog (Leptodactylus mystacinus)",
    output = "spec_02_frog_mustached.png",
    freq_range = c(500, 5000)  # Frogs typically 0.5-5 kHz
  ),

  # Mammal (Mammalia)
  list(
    path = here(DATA_DIR, "train_audio", "41970", "iNat1015847.ogg"),
    title = "Mammalia: Jaguar (Panthera onca)",
    output = "spec_03_mammal_jaguar.png",
    freq_range = c(200, 4000)  # Mammals typically 0.2-4 kHz
  ),

  # Owl (Aves - different pattern)
  list(
    path = here(DATA_DIR, "train_audio", "brnowl", "iNat1013681.ogg"),
    title = "Aves: American Barn Owl (Tyto furcata)",
    output = "spec_04_bird_owl.png",
    freq_range = c(1000, 8000)  # Owls have distinct patterns
  )
)

cli_alert_info("Generating {length(single_species_files)} single-species spectrograms...")

for (spec in single_species_files) {
  if (file.exists(spec$path)) {
    generate_spectrogram(
      spec$path,
      file.path(OUTPUT_DIR, spec$output),
      spec$title,
      spec$freq_range
    )
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

# Section 2: Multi-Species Soundscapes ----
cli_h2("Section 2: Multi-Species Audio (Soundscapes)")

multi_species_files <- list(
  # Frog chorus (5 species)
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0039_S22_20211231_201500.ogg"),
    title = "Multi-Species: Frog Chorus (5 Amphibia species)",
    output = "spec_05_multi_frog_chorus.png",
    freq_range = c(500, 6000)
  ),

  # Mixed classes (Amphibia + Aves + Mammalia)
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0019_S22_20211104_200000.ogg"),
    title = "Multi-Species: Mixed Classes (Amphibia + Aves + Mammalia)",
    output = "spec_06_multi_mixed_classes.png",
    freq_range = c(500, 10000)
  ),

  # Cross-class with insects
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0001_S08_20250606_030007.ogg"),
    title = "Multi-Species: Reptilia + Insecta sonotypes",
    output = "spec_07_multi_reptile_insects.png",
    freq_range = c(1000, 16000)  # Insects go high frequency
  )
)

cli_alert_info("Generating {length(multi_species_files)} multi-species spectrograms...")

for (spec in multi_species_files) {
  if (file.exists(spec$path)) {
    generate_spectrogram(
      spec$path,
      file.path(OUTPUT_DIR, spec$output),
      spec$title,
      spec$freq_range
    )
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

# Section 3: Comparative Analysis ----
cli_h2("Section 3: Comparative Spectrograms (Same Species Type)")

# Compare short vs long bird calls
comparative_files <- list(
  list(
    path = here(DATA_DIR, "train_audio", "ashgre1", "iNat1400791.ogg"),
    title = "Short Bird Call (4.7KB, ~0.5s)",
    output = "spec_08_bird_short.png",
    freq_range = c(1000, 10000)
  ),
  list(
    path = here(DATA_DIR, "train_audio", "ashgre1", "iNat222942.ogg"),
    title = "Long Bird Call (119KB, ~4s)",
    output = "spec_09_bird_long.png",
    freq_range = c(1000, 10000)
  )
)

cli_alert_info("Generating {length(comparative_files)} comparative spectrograms...")

for (spec in comparative_files) {
  if (file.exists(spec$path)) {
    generate_spectrogram(
      spec$path,
      file.path(OUTPUT_DIR, spec$output),
      spec$title,
      spec$freq_range
    )
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Generated spectrograms saved to: {OUTPUT_DIR}")
cli_alert_info("Total spectrograms: {length(single_species_files) + length(multi_species_files) + length(comparative_files)}")
cli_alert_info("Next: Review docs/spectral_analysis_report.md")
