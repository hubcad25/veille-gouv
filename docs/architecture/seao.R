# SEAO data flow diagram → seao.png
# Run: Rscript docs/architecture/seao.R
# Edit the three tables below (zones, nodes, edges); the drawing code at the bottom stays as is.
# Coordinates: x to the right, y downwards. Solid = built, dashed = planned.

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tibble)
  library(purrr)
})

font <- "Noto Sans"
out_dir <- if (interactive()) "docs/architecture" else dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,         ~title,                      ~subtitle,                                  ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "src",       "Données Québec",            "source externe",                            0.2,   3.2,   1.7,   4.3,   "#f1f5f9", "#94a3b8", FALSE,
  "gha",       "GitHub Actions",            "lundi + mardi 9 h",                         3.6,   7.0,   1.7,  10.1,   "#f5f3ff", "#8b5cf6", FALSE,
  "sf",        "Snowflake · VEILLE_GOUV",   NA,                                          7.4,  19.5,  -0.25,  10.5,   NA,        "#0ea5e9", FALSE,
  "raw",       "RAW",                       "tel que reçu · étape 1 (fait)", 7.7, 11.5, 0.4,   7.6,   "#dcfce7", "#16a34a", FALSE,
  "staging",   "STAGING",                   "nettoyé, typé · dbt · étape 2",             12.1,  15.9,  0.4,   7.95,   "#eff6ff", "#3b82f6", TRUE,
  "mon",       "Surveillance",              "MARTS · vue SQL (dbt à l'étape 2)",        12.1,  15.9,  8.05, 10.2,   "#fdf2f8", "#db2777", FALSE,
  "marts",     "MARTS",                     "prêt à consulter · étape 2+",         16.4,  19.2,  1.55,   6.8,   "#fff7ed", "#ea580c", TRUE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes.
nodes <- tribble(
  ~id,        ~x,   ~y,   ~w,  ~h,   ~title,                     ~body,                                          ~fill,     ~col,      ~planned,
  "hebdo",    1.7,  3.2,  2.6, 1.1,  "hebdo_*.json",             "1 fichier / semaine\n319 depuis 2021",         "white",   "#334155", FALSE,
  "sync",     5.3,  3.2,  3.0, 1.1,  "seao_sync.py",             "télécharge ce qui manque\nJSON → 1 ligne / release", "white", "#334155", FALSE,
  "checks",   5.3,  9.1,  3.0, 1.1,  "ingestion_checks.py",      "fraîcheur, empreinte,\njournal = table, doublons", "white", "#334155", FALSE,
  "issue",    1.7,  9.1,  2.6, 1.1,  "Issue « pipeline »",       "ouverte sur GitHub\nsi un contrôle échoue",   "#fee2e2", "#dc2626", FALSE,
  "stage",    9.6,  2.0,  3.4, 1.1,  "SEAO_FILES  (stage)",      "dossier de fichiers\nseao/<date>/*.ndjson.gz", "#fefce8", "#a16207", FALSE,
  "weekly",   9.6,  4.3,  3.4, 1.1,  "SEAO_WEEKLY  (table)",     "1 ligne = 1 release\nJSON brut + file_name",  "white",   "#334155", FALSE,
  "log",      9.6,  6.5,  3.4, 1.1,  "INGESTION_LOG  (table)",   "1 ligne = 1 chargement\nstatut, lignes, empreinte", "white", "#334155", FALSE,
  "versions", 14.0, 2.0,  3.4, 1.1,  "stg_seao__versions",       "1 ligne = 1 version\n(historique)",           "white",   "#334155", TRUE,
  "contrats", 14.0, 4.3,  3.4, 1.1,  "stg_seao__contrats",       "1 ligne = 1 dossier\n(état actuel)",          "white",   "#334155", TRUE,
  "fourn",    14.0, 5.9,  3.4, 1.0,  "stg_seao__fournisseurs",   "1 ligne = 1 fournisseur\nnom, NEQ, adresse",  "white",   "#334155", TRUE,
  "autres",   14.0, 7.3,  3.4, 0.9,  "stg_req__*, stg_rena__*",  "autres sources (1.5, 1.6)",                  "white",   "#94a3b8", TRUE,
  "health",   14.0, 9.4,  3.4, 1.0,  "SOURCE_HEALTH  (vue)",     "santé de chaque source\ncadence, retard, volumes", "white", "#334155", FALSE,
  "fct",      17.8, 3.2,  2.7, 1.1,  "fct_contrat",              "qui, quoi, combien,\ngré à gré oui/non",      "white",   "#334155", TRUE,
  "dim",      17.8, 5.6,  2.7, 1.1,  "dim_organisation",         "1 ligne = 1 organisation\nSEAO, REQ, RENA, lobby", "white", "#334155", TRUE,
  "app",      21.9, 7.6,  2.4, 1.1,  "app/health.py",            "Streamlit local\n(temporaire)",             "white",   "#334155", FALSE,
  "site",     21.4, 4.4,  2.6, 1.1,  "Site",                     "contrats, organisations\npage /statut",       "#f8fafc", "#64748b", TRUE
)

# Edges -----------------------------------------------------------------------
# Data flows in the arrow direction. `from`/`to` are node ids: an edge is dashed (planned) as soon as
# one end is planned, so line style always means built vs planned and nothing else.
# `path` lists the points; helpers below give box sides:
# R(id, dy) right side, L(id, dy) left side, T(id, dx) top, B(id, dx) bottom.
n <- function(id) nodes[nodes$id == id, ]
R <- function(id, dy = 0) with(n(id), c(x + w / 2, y + dy))
L <- function(id, dy = 0) with(n(id), c(x - w / 2, y + dy))
T <- function(id, dx = 0) with(n(id), c(x + dx, y - h / 2))
B <- function(id, dx = 0) with(n(id), c(x + dx, y + h / 2))
# Elbow: horizontal, vertical at x = ex, horizontal
elbow <- function(a, b, ex) list(a, c(ex, a[2]), c(ex, b[2]), b)

edges <- list(
  list(from = "hebdo",    to = "sync",     path = list(R("hebdo"), L("sync"))),
  list(from = "sync",     to = "stage",    path = elbow(R("sync", -0.25), L("stage"), 7.2), label = "PUT", lx = 7.2, ly = 2.4),
  list(from = "stage",    to = "weekly",   path = list(B("stage"), T("weekly")), label = "COPY INTO", lx = 9.6, ly = 3.15),
  list(from = "sync",     to = "log",      path = elbow(R("sync", 0.25), L("log"), 7.2), label = "1 ligne / fichier\n(même transaction)", lx = 7.2, ly = 5.0),
  list(from = "weekly",   to = "versions", path = elbow(R("weekly", -0.25), L("versions"), 11.8), label = "copies\nidentiques\nretirées", lx = 11.8, ly = 3.0),
  list(from = "weekly",   to = "fourn",    path = elbow(R("weekly", 0.25), L("fourn"), 11.8)),
  list(from = "versions", to = "contrats", path = list(B("versions"), T("contrats")), label = "plus récente / ocid", lx = 14.0, ly = 3.15),
  list(from = "contrats", to = "fct",      path = elbow(R("contrats"), L("fct"), 16.1)),
  list(from = "fourn",    to = "dim",      path = elbow(R("fourn"), L("dim", -0.2), 16.1), label = "NEQ", lx = 16.1, ly = 5.75),
  list(from = "autres",   to = "dim",      path = elbow(R("autres"), L("dim", 0.25), 16.25), label = "NEQ", lx = 16.25, ly = 6.6, col = "#94a3b8"),
  list(from = "fct",      to = "site",     path = elbow(R("fct"), L("site", -0.25), 19.85)),
  list(from = "dim",      to = "site",     path = elbow(R("dim"), L("site", 0.25), 19.85)),
  list(from = "log",      to = "health",   path = list(B("log", 0.6), c(10.2, 9.25), L("health", -0.15)), label = "lu par", lx = 11.2, ly = 9.25),
  list(from = "log",      to = "checks",   path = list(B("log", -0.6), c(9.0, 8.85), R("checks", -0.25)), label = "lu par", lx = 7.9, ly = 8.85),
  list(from = "health",   to = "checks",   path = list(L("health", 0.2), R("checks", 0.5)), label = "seuils (cadence)", lx = 9.0, ly = 9.6),
  list(from = "checks",   to = "issue",    path = list(L("checks"), R("issue")), label = "si échec", lx = 3.4, ly = 8.8, col = "#dc2626"),
  list(from = "health",   to = "site",     path = list(R("health", -0.3), c(20.4, 9.1), B("site", -1.0))),
  list(from = "health",   to = "app",      path = list(R("health", 0.2), c(21.4, 9.6), B("app", -0.5))),
  list(from = "log",      to = "app",      path = list(B("log"), c(9.6, 10.25), c(22.4, 10.25), B("app", 0.5)), label = "historique", lx = 16.5, ly = 10.25)
)

# Drawing ---------------------------------------------------------------------
edge_df <- imap_dfr(edges, function(e, i) {
  pts <- do.call(rbind, e$path)
  planned <- any(nodes$planned[nodes$id %in% c(e$from, e$to)])
  tibble(edge = i, x = pts[, 1], y = pts[, 2], lty = if (planned) "dashed" else "solid", col = e$col %||% "#475569")
})
label_df <- map_dfr(edges, function(e) {
  if (is.null(e$label)) return(NULL)
  tibble(x = e$lx, y = e$ly, label = e$label, col = e$col %||% "#334155")
})
zones <- zones |> mutate(lty = if_else(planned, "dashed", "solid"))
nodes <- nodes |> mutate(lty = if_else(planned, "dashed", "solid"))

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
  geom_text(data = nodes, aes(x, y - 0.22, label = title), family = font, fontface = "bold", size = 4.6,
            colour = if_else(nodes$id == "autres", "#64748b", "#0f172a")) +
  geom_text(data = nodes, aes(x, y + 0.2, label = body), family = font, size = 3.9, lineheight = 0.95,
            colour = if_else(nodes$id == "autres", "#94a3b8", "#334155")) +
  geom_label(data = label_df, aes(x, y, label = label), family = font, size = 3.5, lineheight = 0.9,
             colour = label_df$col, fill = "white", label.size = 0, label.padding = unit(1.2, "pt")) +
  scale_linetype_identity() +
  scale_y_reverse() +
  coord_fixed(expand = FALSE, xlim = c(0, 23.2), ylim = c(10.7, -0.45)) +
  theme_void() +
  theme(plot.background = element_rect(fill = "white", colour = NA))

ggsave(file.path(out_dir, "seao.png"), p, width = 16.8, height = 8.05, units = "in", dpi = 140, device = ragg::agg_png)
