# SEAO data flow diagram → seao.png
# Run: Rscript docs/architecture/seao.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,         ~title,                      ~subtitle,                                  ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "src",       "Données Québec",            "source externe",                            0.2,   3.2,   1.7,   4.3,   "#f1f5f9", "#94a3b8", FALSE,
  "gha",       "GitHub Actions",            "lundi + mardi 9 h",                         3.6,   7.0,   1.7,  10.1,   "#f5f3ff", "#8b5cf6", FALSE,
  "sf",        "Snowflake · VEILLE_GOUV",   NA,                                          7.4,  24.4,  -0.25,  10.5,   NA,        "#0ea5e9", FALSE,
  "raw",       "RAW",                       "tel que reçu · étape 1 (fait)", 7.7, 11.5, 0.4,   7.6,   "#dcfce7", "#16a34a", FALSE,
  "staging",   "STAGING",                   "vues · dbt_build.yml",                12.1,  15.9,  0.4,   7.98,   "#eff6ff", "#3b82f6", FALSE,
  "mon",       "Surveillance",              "MARTS · vue SQL (hors dbt)",        12.1,  15.9,  8.05, 10.2,   "#fdf2f8", "#db2777", FALSE,
  "int",       "Résolution",                NA,                                  16.2,  20.6,  4.8,    7.35,  "#eef2ff", "#6366f1", FALSE,
  "intb",      "Résolution des acheteurs",  NA,                                  16.2,  20.6,  0.4,   2.85,   "#eef2ff", "#6366f1", FALSE,
  "marts",     "MARTS",                     "tables · dbt_build.yml",     21.3,  24.1,  1.15,   7.4,   "#fff7ed", "#ea580c", FALSE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes.
nodes <- tribble(
  ~id,        ~x,   ~y,   ~w,  ~h,   ~title,                     ~body,                                          ~fill,     ~col,      ~planned,
  "hebdo",    1.7,  3.2,  2.6, 1.1,  "hebdo_*.json",             "1 fichier / semaine\n319 depuis 2021",         "white",   "#334155", FALSE,
  "sync",     5.3,  3.2,  3.0, 1.1,  "seao_sync.py",             "télécharge ce qui manque\nJSON → 1 ligne / release", "white", "#334155", FALSE,
  "checks",   5.3,  9.1,  3.0, 1.1,  "ingestion_checks.py",      "fraîcheur, empreinte,\njournal = table, doublons", "white", "#334155", FALSE,
  "issue",    1.7,  9.1,  2.6, 1.1,  "Issue « pipeline »",       "si un contrôle\nou dbt build échoue",   "#fee2e2", "#dc2626", FALSE,
  "stage",    9.6,  2.0,  3.4, 1.1,  "SEAO_FILES  (stage)",      "dossier de fichiers\nseao/<date>/*.ndjson.gz", "#fefce8", "#a16207", FALSE,
  "weekly",   9.6,  4.3,  3.4, 1.1,  "SEAO_WEEKLY  (table)",     "1 ligne = 1 release\nJSON brut + file_name",  "white",   "#334155", FALSE,
  "log",      9.6,  6.5,  3.4, 1.1,  "INGESTION_LOG  (table)",   "1 ligne = 1 chargement\nou 1 dbt build", "white", "#334155", FALSE,
  "versions", 14.15, 1.75, 3.3, 1.0, "stg_seao__versions",       "1 ligne = 1 version\n(historique)",           "white",   "#334155", FALSE,
  "contrats", 14.15, 3.2,  3.3, 1.0, "stg_seao__contrats",       "1 ligne = 1 dossier\n(état actuel)",          "white",   "#334155", FALSE,
  "adj",      14.15, 4.75, 3.3, 1.0, "stg_seao__adjudications",  "1 ligne = 1 adjudication\nfournisseur → NEQ", "white",   "#334155", FALSE,
  "fourn",    14.15, 6.3,  3.3, 1.0, "stg_seao__fournisseurs",   "1 ligne = 1 fournisseur\nparties + adjugés",  "white",   "#334155", FALSE,
  "autres",   14.15, 7.4,  3.3, 0.8, "stg_req__*, int_req__*",   "noms, codes postaux (REQ)",                     "white",   "#94a3b8", FALSE,
  "persons",  18.4, 5.55, 4.2, 0.55, "int_seao__person_names",   NA, "white", "#334155", FALSE,
  "match",    18.4, 6.6,  4.2, 1.0,  "int_organisation__name_matches", "clé SEAO → organisation\nNEQ, nom, code postal", "white", "#334155", FALSE,
  "health",   14.0, 9.4,  3.4, 1.1,  "SOURCE_HEALTH  (vue)",     "santé de chaque source\ncadence, retard, volumes", "white", "#334155", FALSE,
  "fct",      22.7, 3.2,  2.7, 1.1,  "fct_contrat",              "1 ligne = 1 adjudication\nqui, combien, gré à gré", "white", "#334155", FALSE,
  "dim",      22.7, 6.3,  2.7, 1.2,  "dim_organisation",         "1 ligne = 1 organisation\nfournisseur et/ou acheteur", "white", "#334155", FALSE,
  "bmatch",   18.4, 2.2,  4.2, 0.75,  "int_organisation__buyer_matches", "nom d'acheteur → organisation", "white", "#334155", FALSE,
  "seed",     18.4, 1.4,  3.6, 0.45,  "seao_buyer_parents  (seed)", NA,                                           "#fefce8", "#a16207", FALSE,
  "app",      26.8, 7.6,  2.4, 1.1,  "app/health.py",            "Streamlit local\n(temporaire)",             "white",   "#334155", FALSE,
  "site",     26.3, 4.4,  2.6, 1.1,  "Site",                     "contrats, organisations\npage /statut",       "#f8fafc", "#64748b", TRUE
)

# Edges -----------------------------------------------------------------------
# Data flows in the arrow direction. `from`/`to` are node ids (style is derived from them).
# `path` lists the points, built with the anchors R/L/T/B(id, offset) and elbow() from draw.R.
edges <- list(
  list(from = "hebdo",    to = "sync",     path = list(R("hebdo"), L("sync"))),
  list(from = "sync",     to = "stage",    path = elbow(R("sync", -0.25), L("stage"), 7.2), label = "PUT", lx = 7.2, ly = 2.4),
  list(from = "stage",    to = "weekly",   path = list(B("stage"), T("weekly")), label = "COPY INTO", lx = 9.6, ly = 3.15),
  list(from = "sync",     to = "log",      path = elbow(R("sync", 0.25), L("log"), 7.2), label = "1 ligne / fichier\n(même transaction)", lx = 7.2, ly = 5.0),
  list(from = "weekly",   to = "versions", path = elbow(R("weekly"), L("versions"), 11.8), label = "copies\nidentiques\nretirées", lx = 11.8, ly = 3.0),
  list(from = "versions", to = "contrats", path = list(B("versions"), T("contrats")), label = "dernier fichier / ocid", lx = 14.15, ly = 2.48),
  list(from = "contrats", to = "adj",      path = list(B("contrats"), T("adj")), label = "awards", lx = 14.15, ly = 3.98),
  list(from = "contrats", to = "fourn",    path = list(L("contrats", 0.3), c(12.3, 3.5), c(12.3, 6.3), L("fourn"))),
  list(from = "adj",      to = "fourn",    path = list(B("adj"), T("fourn")), label = "fournisseurs adjugés", lx = 14.15, ly = 5.52),
  list(from = "contrats", to = "fct",      path = elbow(R("contrats"), L("fct", -0.35), 20.7)),
  list(from = "adj",      to = "fct",      path = elbow(R("adj"), L("fct", 0.05), 20.85)),
  list(from = "fourn",    to = "match",    path = list(R("fourn"), L("match", -0.3))),
  list(from = "fourn",    to = "persons",  path = elbow(R("fourn", -0.3), L("persons"), 16.1)),
  list(from = "persons",  to = "match",    path = list(B("persons"), T("match"))),
  list(from = "autres",   to = "match",    path = elbow(R("autres", -0.2), L("match", 0.2), 16.0), col = "#94a3b8"),
  list(from = "match",    to = "fct",      path = elbow(R("match", -0.3), L("fct", 0.4), 21.0)),
  list(from = "match",    to = "dim",      path = list(R("match"), L("dim", 0.3))),
  list(from = "fourn",    to = "dim",      path = list(R("fourn", -0.4), L("dim", -0.4))),
  list(from = "autres",   to = "dim",      path = elbow(R("autres", 0.25), L("dim", 0.5), 21.15), label = "NEQ", lx = 18.4, ly = 7.65, col = "#94a3b8"),
  list(from = "contrats", to = "bmatch",   path = elbow(R("contrats", -0.3), L("bmatch"), 16.0)),
  list(from = "seed",     to = "bmatch",   path = list(B("seed"), T("bmatch"))),
  list(from = "bmatch",   to = "fct",      path = list(R("bmatch"), c(22.0, 2.2), T("fct", -0.7))),
  list(from = "fct",      to = "dim",      path = list(B("fct", 0.6), T("dim", 0.6)), label = "rôle acheteur", lx = 23.35, ly = 4.8),
  list(from = "fct",      to = "site",     path = elbow(R("fct"), L("site", -0.25), 24.75)),
  list(from = "dim",      to = "site",     path = elbow(R("dim"), L("site", 0.25), 24.75)),
  list(from = "log",      to = "health",   path = list(B("log", 0.6), c(10.2, 9.25), L("health", -0.15)), label = "lu par", lx = 11.2, ly = 9.25),
  list(from = "log",      to = "checks",   path = list(B("log", -0.6), c(9.0, 8.85), R("checks", -0.25)), label = "lu par", lx = 7.9, ly = 8.85),
  list(from = "health",   to = "checks",   path = list(L("health", 0.2), R("checks", 0.5)), label = "seuils (cadence)", lx = 9.0, ly = 9.6),
  list(from = "checks",   to = "issue",    path = list(L("checks"), R("issue")), label = "si échec", lx = 3.4, ly = 8.8, col = "#dc2626"),
  list(from = "health",   to = "site",     path = list(R("health", -0.3), c(25.3, 9.1), B("site", -1.0))),
  list(from = "health",   to = "app",      path = list(R("health", 0.2), c(26.3, 9.6), B("app", -0.5))),
  list(from = "log",      to = "app",      path = list(B("log"), c(9.6, 10.25), c(27.3, 10.25), B("app", 0.5)), label = "historique", lx = 18.5, ly = 10.25)
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "seao.png"), xlim = c(0, 28.1), ylim = c(-0.45, 10.7))
