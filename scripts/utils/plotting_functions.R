# Plotting Functions
# Author: Claude Code
# Date: 2026-03-12
# Description: Reusable visualization functions for BirdCLEF+ EDA

#' Custom ggplot2 theme for BirdCLEF reports
#'
#' @return ggplot2 theme object
theme_birdclef <- function() {
  ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", size = 14, hjust = 0),
      plot.subtitle = ggplot2::element_text(size = 11, color = "gray30"),
      plot.caption = ggplot2::element_text(size = 9, color = "gray50", hjust = 1),
      axis.title = ggplot2::element_text(face = "bold", size = 11),
      legend.position = "top",
      legend.title = ggplot2::element_text(face = "bold"),
      panel.grid.minor = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(face = "bold", size = 11)
    )
}

#' Save plot with consistent settings
#'
#' @param plot ggplot object
#' @param filename Filename (without path)
#' @param width Width in inches (default: 10)
#' @param height Height in inches (default: 6)
#' @param dpi Resolution (default: 300)
save_plot <- function(plot, filename, width = 10, height = 6, dpi = 300) {
  output_path <- here::here("figures", filename)

  ggplot2::ggsave(
    filename = output_path,
    plot = plot,
    width = width,
    height = height,
    dpi = dpi,
    bg = "white"
  )

  cli::cli_alert_success("Saved plot: {.file {filename}}")

  invisible(output_path)
}

#' Create barplot for top N categories with "Other" group
#'
#' @param data Data frame
#' @param category_col Column name for categories
#' @param count_col Column name for counts (optional)
#' @param top_n Number of top categories to show (default: 20)
#' @param title Plot title
#' @param xlab X-axis label
#' @param ylab Y-axis label
#' @param fill_color Fill color (default: viridis)
#' @return ggplot object
plot_top_categories <- function(data, category_col, count_col = NULL,
                                 top_n = 20, title = NULL,
                                 xlab = NULL, ylab = "Count",
                                 fill_color = "#440154FF") {

  # Count if no count column provided
  if (is.null(count_col)) {
    data <- data |>
      dplyr::count({{ category_col }}, name = "n")
    count_col <- "n"
  }

  # Get top N and group rest as "Other"
  plot_data <- data |>
    dplyr::arrange(dplyr::desc(.data[[count_col]])) |>
    dplyr::mutate(
      rank = dplyr::row_number(),
      category_label = dplyr::if_else(
        rank <= top_n,
        as.character(.data[[category_col]]),
        "Other"
      )
    ) |>
    dplyr::group_by(category_label) |>
    dplyr::summarize(
      total = sum(.data[[count_col]]),
      .groups = "drop"
    ) |>
    dplyr::arrange(dplyr::desc(total)) |>
    dplyr::mutate(
      category_label = forcats::fct_reorder(category_label, total)
    )

  p <- ggplot2::ggplot(plot_data, ggplot2::aes(x = total, y = category_label)) +
    ggplot2::geom_col(fill = fill_color) +
    ggplot2::scale_x_continuous(labels = scales::comma) +
    ggplot2::labs(
      title = title,
      x = ylab,
      y = xlab
    ) +
    theme_birdclef()

  return(p)
}

#' Create histogram with density overlay
#'
#' @param data Data frame
#' @param value_col Column name for values
#' @param title Plot title
#' @param xlab X-axis label
#' @param bins Number of bins (default: 30)
#' @return ggplot object
plot_histogram_density <- function(data, value_col, title = NULL,
                                    xlab = NULL, bins = 30) {

  p <- ggplot2::ggplot(data, ggplot2::aes(x = .data[[value_col]])) +
    ggplot2::geom_histogram(
      bins = bins,
      fill = "#440154FF",
      alpha = 0.7,
      color = "white"
    ) +
    ggplot2::geom_density(
      ggplot2::aes(y = ggplot2::after_stat(count)),
      color = "#FDE725FF",
      linewidth = 1.2
    ) +
    ggplot2::scale_y_continuous(labels = scales::comma) +
    ggplot2::labs(
      title = title,
      x = xlab,
      y = "Count"
    ) +
    theme_birdclef()

  return(p)
}

#' Create boxplot by group
#'
#' @param data Data frame
#' @param group_col Column name for groups
#' @param value_col Column name for values
#' @param title Plot title
#' @param xlab X-axis label
#' @param ylab Y-axis label
#' @param fill_palette Color palette (default: viridis)
#' @return ggplot object
plot_boxplot_by_group <- function(data, group_col, value_col,
                                   title = NULL, xlab = NULL, ylab = NULL,
                                   fill_palette = "viridis") {

  p <- ggplot2::ggplot(
    data,
    ggplot2::aes(x = .data[[group_col]], y = .data[[value_col]], fill = .data[[group_col]])
  ) +
    ggplot2::geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
    ggplot2::scale_fill_viridis_d(option = fill_palette) +
    ggplot2::scale_y_continuous(labels = scales::comma) +
    ggplot2::labs(
      title = title,
      x = xlab,
      y = ylab
    ) +
    ggplot2::theme(legend.position = "none") +
    theme_birdclef()

  return(p)
}

#' Create scatter plot with hex binning for large datasets
#'
#' @param data Data frame
#' @param x_col Column name for x-axis
#' @param y_col Column name for y-axis
#' @param title Plot title
#' @param xlab X-axis label
#' @param ylab Y-axis label
#' @param bins Number of hex bins (default: 50)
#' @return ggplot object
plot_hex_scatter <- function(data, x_col, y_col, title = NULL,
                              xlab = NULL, ylab = NULL, bins = 50) {

  p <- ggplot2::ggplot(data, ggplot2::aes(x = .data[[x_col]], y = .data[[y_col]])) +
    ggplot2::geom_hex(bins = bins) +
    ggplot2::scale_fill_viridis_c(option = "plasma", labels = scales::comma) +
    ggplot2::labs(
      title = title,
      x = xlab,
      y = ylab,
      fill = "Count"
    ) +
    theme_birdclef()

  return(p)
}

#' Create geographical map plot
#'
#' @param data Data frame with latitude and longitude
#' @param lat_col Column name for latitude
#' @param lon_col Column name for longitude
#' @param title Plot title
#' @param pantanal_box Whether to add Pantanal test region box (default: TRUE)
#' @return ggplot object
plot_geo_map <- function(data, lat_col = "latitude", lon_col = "longitude",
                         title = NULL, pantanal_box = TRUE) {

  p <- ggplot2::ggplot(data, ggplot2::aes(x = .data[[lon_col]], y = .data[[lat_col]])) +
    ggplot2::geom_hex(bins = 50) +
    ggplot2::scale_fill_viridis_c(
      option = "plasma",
      trans = "log10",
      labels = scales::comma
    ) +
    ggplot2::labs(
      title = title,
      x = "Longitude",
      y = "Latitude",
      fill = "Count (log10)"
    ) +
    theme_birdclef()

  # Add Pantanal region box if requested
  if (pantanal_box) {
    p <- p +
      ggplot2::annotate(
        "rect",
        xmin = -57.6, xmax = -55.9,
        ymin = -21.6, ymax = -16.5,
        color = "red", fill = NA, linewidth = 1.2, linetype = "dashed"
      ) +
      ggplot2::annotate(
        "text",
        x = -56.75, y = -16,
        label = "Pantanal\n(Test Region)",
        color = "red", size = 3.5, fontface = "bold"
      )
  }

  return(p)
}

#' Create faceted barplot
#'
#' @param data Data frame
#' @param x_col Column for x-axis
#' @param facet_col Column for faceting
#' @param title Plot title
#' @param xlab X-axis label
#' @param ylab Y-axis label
#' @return ggplot object
plot_faceted_bar <- function(data, x_col, facet_col, title = NULL,
                              xlab = NULL, ylab = "Count") {

  p <- ggplot2::ggplot(data, ggplot2::aes(x = .data[[x_col]])) +
    ggplot2::geom_bar(fill = "#440154FF") +
    ggplot2::facet_wrap(ggplot2::vars(.data[[facet_col]]), scales = "free_y") +
    ggplot2::scale_y_continuous(labels = scales::comma) +
    ggplot2::labs(
      title = title,
      x = xlab,
      y = ylab
    ) +
    ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 45, hjust = 1)) +
    theme_birdclef()

  return(p)
}
