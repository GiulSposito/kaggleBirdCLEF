# BirdCLEF+ 2026 - Spectral Analysis V2
# Author: Claude Code
# Date: 2026-03-12
# Description: Generate spectrograms using av package (supports OGG)

options(repos = c(CRAN = "https://cloud.r-project.org/"))

# Install av if needed
if (!requireNamespace("av", quietly = TRUE)) {
  install.packages("av")
}

library(tidyverse)
library(here)
library(cli)
library(av)

cli_h1("Análise Espectral: Single-Species vs Multi-Species (V2)")

# Configuration ----
DATA_DIR <- here("data", "birdclef-2026")
OUTPUT_DIR <- here("figures", "spectrograms")

# Create output directory
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE)
  cli_alert_success("Created directory: {OUTPUT_DIR}")
}

# Helper function to convert OGG to WAV temporarily ----
convert_to_wav <- function(ogg_path) {
  temp_wav <- tempfile(fileext = ".wav")
  tryCatch({
    av::av_audio_convert(ogg_path, temp_wav, format = "wav", sample_rate = 32000, channels = 1)
    return(temp_wav)
  }, error = function(e) {
    cli_alert_danger("Conversion failed: {e$message}")
    return(NULL)
  })
}

# Helper function using R base plotting ----
generate_spectrogram_base <- function(ogg_path, output_path, title,
                                       freq_range = c(0, 16000)) {

  cli_alert_info("Processing: {basename(ogg_path)}")

  # Convert to WAV first
  wav_path <- convert_to_wav(ogg_path)
  if (is.null(wav_path)) return(FALSE)

  # Load with tuneR
  library(tuneR)
  library(seewave)

  audio <- tryCatch({
    readWave(wav_path)
  }, error = function(e) {
    cli_alert_warning("Failed to read {wav_path}: {e$message}")
    return(NULL)
  })

  # Clean up temp file
  unlink(wav_path)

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
    wl = 512,
    ovlp = 50,
    osc = FALSE,
    scale = FALSE,
    grid = FALSE,
    flim = freq_range / 1000,
    tlim = NULL,
    palette = reverse.gray.colors.2,
    collevels = seq(-40, 0, 1),
    main = title,
    xlab = "Time (seconds)",
    ylab = "Frequency (kHz)",
    cex.lab = 1.2,
    cex.main = 1.4
  )

  mtext(
    paste0("Duration: ", round(duration, 2), "s | SR: ", sr/1000, "kHz | File: ", basename(ogg_path)),
    side = 1, line = 4, cex = 0.8, col = "gray30"
  )

  dev.off()

  cli_alert_success("Saved: {basename(output_path)}")
  return(TRUE)
}

# Section 1: Single-Species Spectrograms ----
cli_h2("Section 1: Single-Species Audio (Train Audio)")

single_species_files <- list(
  list(
    path = here(DATA_DIR, "train_audio", "ashgre1", "iNat1005716.ogg"),
    title = "Aves: Ashy-headed Greenlet (Hylophilus pectoralis)",
    output = "spec_01_bird_greenlet.png",
    freq_range = c(1000, 10000)
  ),
  list(
    path = here(DATA_DIR, "train_audio", "22956", "iNat1245289.ogg"),
    title = "Amphibia: Mustached Frog (Leptodactylus mystacinus)",
    output = "spec_02_frog_mustached.png",
    freq_range = c(500, 5000)
  ),
  list(
    path = here(DATA_DIR, "train_audio", "41970", "iNat1015847.ogg"),
    title = "Mammalia: Jaguar (Panthera onca)",
    output = "spec_03_mammal_jaguar.png",
    freq_range = c(200, 4000)
  ),
  list(
    path = here(DATA_DIR, "train_audio", "brnowl", "iNat1013681.ogg"),
    title = "Aves: American Barn Owl (Tyto furcata)",
    output = "spec_04_bird_owl.png",
    freq_range = c(1000, 8000)
  )
)

success_count <- 0
for (spec in single_species_files) {
  if (file.exists(spec$path)) {
    if (generate_spectrogram_base(spec$path, file.path(OUTPUT_DIR, spec$output),
                                   spec$title, spec$freq_range)) {
      success_count <- success_count + 1
    }
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

cli_alert_info("Single-species: {success_count}/{length(single_species_files)} successful")

# Section 2: Multi-Species Soundscapes ----
cli_h2("Section 2: Multi-Species Audio (Soundscapes)")

multi_species_files <- list(
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0039_S22_20211231_201500.ogg"),
    title = "Multi-Species: Frog Chorus (5 Amphibia species)",
    output = "spec_05_multi_frog_chorus.png",
    freq_range = c(500, 6000)
  ),
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0019_S22_20211104_200000.ogg"),
    title = "Multi-Species: Mixed Classes (Amphibia + Aves + Mammalia)",
    output = "spec_06_multi_mixed_classes.png",
    freq_range = c(500, 10000)
  ),
  list(
    path = here(DATA_DIR, "train_soundscapes", "BC2026_Train_0001_S08_20250606_030007.ogg"),
    title = "Multi-Species: Reptilia + Insecta sonotypes",
    output = "spec_07_multi_reptile_insects.png",
    freq_range = c(1000, 16000)
  )
)

for (spec in multi_species_files) {
  if (file.exists(spec$path)) {
    if (generate_spectrogram_base(spec$path, file.path(OUTPUT_DIR, spec$output),
                                   spec$title, spec$freq_range)) {
      success_count <- success_count + 1
    }
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

cli_alert_info("Multi-species: {success_count - length(single_species_files)}/{length(multi_species_files)} successful")

# Section 3: Comparative ----
cli_h2("Section 3: Comparative Spectrograms")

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

for (spec in comparative_files) {
  if (file.exists(spec$path)) {
    if (generate_spectrogram_base(spec$path, file.path(OUTPUT_DIR, spec$output),
                                   spec$title, spec$freq_range)) {
      success_count <- success_count + 1
    }
  } else {
    cli_alert_warning("File not found: {spec$path}")
  }
}

cli_alert_info("Comparative: {success_count - length(single_species_files) - length(multi_species_files)}/{length(comparative_files)} successful")

# Summary ----
cli_h1("Analysis Complete!")
cli_alert_success("Total spectrograms generated: {success_count}/9")
cli_alert_success("Saved to: {OUTPUT_DIR}")
cli_alert_info("Next: Review docs/spectral_analysis_report.md")
