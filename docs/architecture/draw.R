# Shared drawing code for the flow diagrams (seao.R, req.R, …).
# A diagram script defines three tables in the global environment, then calls draw_flow():
#   zones (frames), nodes (boxes), edges (arrows). See README.md for the rules.
# Coordinates: x to the right, y downwards, in "units" (1 unit ≈ 0.72 in on the image).

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tibble)
  library(purrr)
})

font <- "Noto Sans"
muted <- "#94a3b8"  # node border colour for context boxes (other sources): text is greyed too
inch_per_unit <- 0.724

# Box anchors, read from the global `nodes` table: right, left, top, bottom side (+ offset)
n <- function(id) nodes[nodes$id == id, ]
R <- function(id, dy = 0) with(n(id), c(x + w / 2, y + dy))
L <- function(id, dy = 0) with(n(id), c(x - w / 2, y + dy))
T <- function(id, dx = 0) with(n(id), c(x + dx, y - h / 2))
B <- function(id, dx = 0) with(n(id), c(x + dx, y + h / 2))
# Elbow: horizontal, vertical at x = ex, horizontal
elbow <- function(a, b, ex) list(a, c(ex, a[2]), c(ex, b[2]), b)

draw_flow <- function(zones, nodes, edges, file, xlim, ylim) {
  # Line style means built vs planned only: an edge is dashed as soon as one end is planned
  edge_df <- imap_dfr(edges, function(e, i) {
    stopifnot(all(c(e$from, e$to) %in% nodes$id))
    pts <- do.call(rbind, e$path)
    planned <- any(nodes$planned[nodes$id %in% c(e$from, e$to)])
    tibble(edge = i, x = pts[, 1], y = pts[, 2], lty = if (planned) "dashed" else "solid", col = e$col %||% "#475569")
  })
  label_df <- map_dfr(edges, function(e) {
    if (is.null(e$label)) return(NULL)
    tibble(x = e$lx, y = e$ly, label = e$label, col = e$col %||% "#334155")
  })
  zones <- zones |> mutate(lty = if_else(planned, "dashed", "solid"))
  nodes <- nodes |> mutate(lty = if_else(planned, "dashed", "solid"), is_muted = col == muted)

  p <- ggplot() +
    geom_rect(data = zones, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, linetype = lty),
              fill = zones$fill, colour = zones$col, linewidth = 0.6) +
    geom_text(data = zones, aes(x = (xmin + xmax) / 2, y = ymin + 0.28, label = title),
              family = font, fontface = "bold", size = 5.6, colour = "#0f172a") +
    geom_text(data = filter(zones, !is.na(subtitle)), aes(x = (xmin + xmax) / 2, y = ymin + 0.62, label = subtitle),
              family = font, size = 4.0, colour = "#475569") +
    geom_path(data = edge_df, aes(x, y, group = edge, linetype = lty), colour = edge_df$col, linewidth = 0.55,
              arrow = arrow(length = unit(2.2, "mm"), type = "closed")) +
    geom_rect(data = nodes, aes(xmin = x - w / 2, xmax = x + w / 2, ymin = y - h / 2, ymax = y + h / 2, linetype = lty),
              fill = nodes$fill, colour = nodes$col, linewidth = 0.6) +
    geom_text(data = nodes, aes(x, y - h / 2 + 0.33, label = title), family = font, fontface = "bold", size = 4.6,
              colour = if_else(nodes$is_muted, "#64748b", "#0f172a")) +
    geom_text(data = nodes, aes(x, y - h / 2 + 0.5, label = body), family = font, size = 3.9, lineheight = 0.95, vjust = 1,
              colour = if_else(nodes$is_muted, muted, "#334155")) +
    geom_label(data = label_df, aes(x, y, label = label), family = font, size = 3.5, lineheight = 0.9,
               colour = label_df$col, fill = "white", label.size = 0, label.padding = unit(1.2, "pt")) +
    scale_linetype_identity() +
    scale_y_reverse() +
    coord_fixed(expand = FALSE, xlim = xlim, ylim = rev(ylim)) +
    theme_void() +
    theme(plot.background = element_rect(fill = "white", colour = NA))

  ggsave(file, p, width = diff(xlim) * inch_per_unit, height = diff(ylim) * inch_per_unit,
         units = "in", dpi = 140, device = ragg::agg_png)
}

# Directory of the calling script, to write the PNG next to it
script_dir <- function() {
  arg <- grep("--file=", commandArgs(FALSE), value = TRUE)
  if (length(arg)) dirname(sub("--file=", "", arg)) else "docs/architecture"
}
