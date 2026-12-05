# Carrefour Lobby Québec (lobbying register) data flow diagram → clq.png
# Run: Rscript docs/architecture/clq.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,       ~title,                     ~subtitle,                               ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "src",     "Lobbyisme Québec",         "source externe",                         0.2,   3.2,   1.3,   6.1,   "#f1f5f9", "#94a3b8", FALSE,
  "local",   "Poste local",              "simulation",                             0.2,   3.2,   6.35,  8.4,   "#fefce8", "#ca8a04", FALSE,
  "gha",     "GitHub Actions",           "chaque jour · désactivé",                3.6,   7.0,   1.3,  10.1,   "#f5f3ff", "#8b5cf6", TRUE,
  "sf",      "Snowflake · VEILLE_GOUV",  NA,                                       7.4,  19.5,  -0.25, 10.5,   NA,        "#0ea5e9", FALSE,
  "raw",     "RAW",                      "tel que reçu · 1 snapshot par jour",     7.7,  11.5,   0.4,   7.6,   "#dcfce7", "#16a34a", FALSE,
  "staging", "STAGING",                  "nettoyé, typé · dbt · étape 2",          12.1,  15.9,  0.4,   7.6,   "#eff6ff", "#3b82f6", TRUE,
  "mon",     "Surveillance",             "MARTS · vue SQL",                        12.1,  15.9,  8.0,  10.2,   "#fdf2f8", "#db2777", FALSE,
  "marts",   "MARTS",                    "prêt à consulter · étape 2+",            16.4,  19.2,  1.2,   6.8,   "#fff7ed", "#ea580c", TRUE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes.
nodes <- tribble(
  ~id,       ~x,   ~y,   ~w,  ~h,   ~title,                     ~body,                                          ~fill,     ~col,      ~planned,
  "clq",     1.7,  2.9,  2.6, 1.1,  "Carrefour Lobby",          "mandats de lobbying\npubliés en continu",      "white",   "#334155", FALSE,
  "access",  1.7,  4.9,  2.6, 1.1,  "Accès autorisé",           "API ou export\n(autorisation à venir)",       "white",   "#334155", TRUE,
  "samples", 1.7,  7.75, 2.6, 0.9,  "Échantillons JSON",        "data/samples/lobby",                           "white",   "#334155", FALSE,
  "sync",    5.3,  3.2,  3.0, 1.1,  "clq_sync.py",              "mandats + institutions\n1 snapshot daté",      "white",   "#334155", FALSE,
  "checks",  5.3,  9.1,  3.0, 1.1,  "ingestion_checks.py",      "+ CLQ, CLQ_SIM",                               "white",   "#334155", FALSE,
  "issue",   1.7,  9.1,  2.6, 1.1,  "Issue « pipeline »",       "ouverte sur GitHub\nsi un contrôle échoue",    "#fee2e2", "#dc2626", FALSE,
  "stage",   9.6,  2.0,  3.4, 1.1,  "CLQ_FILES  (stage)",       "clq/<date>/*.ndjson.gz\nsimulation : clq_sim/",    "#fefce8", "#a16207", FALSE,
  "tables",  9.6,  4.3,  3.4, 1.3,  "CLQ_MANDATES",             "1 ligne = 1 mandat (JSON)\n+ CLQ_INSTITUTIONS\n+ snapshot_date", "white", "#334155", FALSE,
  "log",     9.6,  6.5,  3.4, 1.1,  "INGESTION_LOG  (table)",   "1 ligne par fichier\nsource CLQ ou CLQ_SIM",          "white",   "#334155", FALSE,
  "mandats", 14.0, 2.0,  3.4, 1.1,  "stg_clq__mandats",         "1 ligne = 1 mandat\nclient, objet, période",   "white",   "#334155", TRUE,
  "inst",    14.0, 3.9,  3.4, 1.1,  "stg_clq__institutions",    "ministères, villes,\norganismes visés",        "white",   "#334155", TRUE,
  "noms",    14.0, 5.8,  3.4, 1.1,  "stg_req__noms",            "noms et autres noms\ndes entreprises (REQ)",  "white",   muted,     TRUE,
  "health",  14.0, 9.3,  3.4, 1.1,  "SOURCE_HEALTH  (vue)",     "CLQ : 1 jour (ligne\ncommentée, à activer)", "white",   "#334155", FALSE,
  "fct",     17.8, 2.6,  2.7, 1.3,  "fct_mandat",               "qui fait du lobbying,\npour qui, auprès de\nquelle institution", "white", "#334155", TRUE,
  "dim",     17.8, 5.2,  2.7, 1.1,  "dim_organisation",         "1 ligne = 1 organisation\nSEAO, REQ, lobby",   "white",   "#334155", TRUE,
  "app",     21.9, 7.6,  2.4, 1.1,  "app/health.py",            "Streamlit local\n+ carte CLQ",                 "white",   "#334155", FALSE
)

# Edges -----------------------------------------------------------------------
# Data flows in the arrow direction. `from`/`to` are node ids (style is derived from them).
# `path` lists the points, built with the anchors R/L/T/B(id, offset) and elbow() from draw.R.
edges <- list(
  list(from = "clq",     to = "access",  path = list(B("clq"), T("access"))),
  list(from = "access",  to = "sync",    path = elbow(R("access"), L("sync", -0.25), 3.4), label = "--api", lx = 3.4, ly = 4.0),
  list(from = "samples", to = "sync",    path = elbow(R("samples"), L("sync", 0.25), 3.5), label = "--from-files", lx = 3.5, ly = 6.23),
  list(from = "sync",    to = "stage",   path = elbow(R("sync", -0.25), L("stage"), 7.2), label = "PUT", lx = 7.2, ly = 2.6),
  list(from = "stage",   to = "tables",  path = list(B("stage"), T("tables")), label = "COPY INTO", lx = 9.6, ly = 3.1),
  list(from = "sync",    to = "log",     path = elbow(R("sync", 0.25), L("log"), 7.2), label = "même transaction", lx = 7.2, ly = 5.5),
  list(from = "tables",  to = "mandats", path = elbow(R("tables", -0.3), L("mandats"), 11.8)),
  list(from = "tables",  to = "inst",    path = elbow(R("tables", 0.3), L("inst"), 11.8)),
  list(from = "mandats", to = "fct",     path = elbow(R("mandats"), L("fct", -0.3), 16.1)),
  list(from = "inst",    to = "fct",     path = elbow(R("inst"), L("fct", 0.3), 16.25)),
  list(from = "mandats", to = "dim",     path = list(R("mandats", 0.3), c(15.95, 2.3), c(15.95, 5.0), L("dim", -0.2)), label = "client : NEQ,\nsinon nom", lx = 15.95, ly = 4.75),
  list(from = "noms",    to = "dim",     path = elbow(R("noms"), L("dim", 0.3), 16.1), label = "noms", lx = 16.1, ly = 5.8, col = muted),
  list(from = "log",     to = "checks",  path = list(B("log", -0.6), c(9.0, 8.85), R("checks", -0.25)), label = "lu par", lx = 7.9, ly = 8.85),
  list(from = "health",  to = "checks",  path = list(L("health", 0.3), R("checks", 0.5)), label = "seuils", lx = 8.4, ly = 9.6),
  list(from = "checks",  to = "issue",   path = list(L("checks"), R("issue")), label = "si échec", lx = 3.4, ly = 8.8, col = "#dc2626"),
  list(from = "log",     to = "health",  path = list(B("log", 0.6), c(10.2, 9.0), L("health", -0.3)), label = "lu par", lx = 11.2, ly = 9.0),
  list(from = "health",  to = "app",     path = list(R("health"), c(21.9, 9.3), B("app")))
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "clq.png"), xlim = c(0, 23.2), ylim = c(-0.45, 10.7))
