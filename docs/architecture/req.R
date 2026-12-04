# REQ (Registraire des entreprises) data flow diagram → req.png
# Run: Rscript docs/architecture/req.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,       ~title,                       ~subtitle,                              ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "src",     "Sources REQ",                "externes",                              0.2,   3.2,   1.3,   7.3,   "#f1f5f9", "#94a3b8", FALSE,
  "local",   "Ton ordinateur",             "à chaque publication (2×/mois)",        3.6,   7.0,   0.6,   7.6,   "#fefce8", "#ca8a04", TRUE,
  "gha",     "GitHub Actions",             "chaque jour",                           3.6,   7.0,   8.0,  10.3,   "#f5f3ff", "#8b5cf6", TRUE,
  "sf",      "Snowflake · VEILLE_GOUV",    NA,                                      7.4,  19.5,  -0.25, 10.5,   NA,        "#0ea5e9", FALSE,
  "raw",     "RAW",                        "tel que reçu · 1 snapshot par publication", 7.7, 11.5,  0.4,   8.0,   "#dcfce7", "#16a34a", FALSE,
  "staging", "STAGING",                    "nettoyé, typé · dbt · étape 2",         12.1,  15.9,  0.4,   7.6,   "#eff6ff", "#3b82f6", TRUE,
  "mon",     "Surveillance",               "MARTS · vue SQL",                       12.1,  15.9,  8.0,  10.2,   "#fdf2f8", "#db2777", FALSE,
  "marts",   "MARTS",                      "prêt à consulter · étape 2+",           16.4,  19.2,  1.55,  6.8,   "#fff7ed", "#ea580c", TRUE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes.
nodes <- tribble(
  ~id,       ~x,   ~y,   ~w,  ~h,   ~title,                     ~body,                                            ~fill,     ~col,      ~planned,
  "zip",     1.7,  3.0,  2.6, 1.3,  "ZIP du REQ",               "6 CSV · ~225 Mo\n2×/mois, sans archives",        "white",   "#334155", FALSE,
  "ckan",    1.7,  5.8,  2.6, 1.1,  "Données Québec",           "date de la dernière\npublication (API)",         "white",   "#334155", FALSE,
  "chrome",  5.3,  2.0,  3.0, 1.1,  "Chrome",                   "manuel (Cloudflare\nbloque les scripts)", "white", "#334155", TRUE,
  "load",    5.3,  4.3,  3.0, 1.1,  "req_load.py  (1.5a)",      "ZIP → 6 CSV compressés\n1 snapshot daté",       "white",   "#334155", TRUE,
  "skill",   5.3,  6.5,  3.0, 1.1,  "/req-update  (1.5c)",      "skill Claude Code :\nChrome + req_load.py",     "white",   "#334155", TRUE,
  "monitor", 5.3,  9.45,  3.0, 1.1,  "req_monitor  (1.5b)",      "nouvelle publication\nplus récente que nous ?", "white",   "#334155", TRUE,
  "issue",   1.7,  9.45, 2.6, 1.1,  "Issue « REQ à jour »",     "te dit de lancer\n/req-update",   "#fee2e2", "#dc2626", TRUE,
  "stage",   9.6,  2.0,  3.4, 1.1,  "REQ_FILES  (stage)",       "req/<date>/*.csv.gz\ngardés pour toujours",       "#fefce8", "#a16207", TRUE,
  "tables",  9.6,  4.4,  3.4, 1.6,  "6 tables REQ_*",           "COMPANY, NAME,\nESTABLISHMENT + 3 autres\n+ snapshot_date", "white", "#334155", TRUE,
  "log",     9.6,  6.8,  3.4, 1.1,  "INGESTION_LOG  (table)",   "1 ligne par CSV chargé\n(source = REQ)",         "white",   "#334155", FALSE,
  "ent",     14.0, 2.0,  3.4, 1.1,  "stg_req__entreprises",     "1 ligne = 1 NEQ\nsnapshot le plus récent",       "white",   "#334155", TRUE,
  "noms",    14.0, 3.9,  3.4, 1.1,  "stg_req__noms",            "noms et autres noms\n(relier SEAO, lobby)",     "white",   "#334155", TRUE,
  "etab",    14.0, 5.5,  3.4, 1.0,  "stg_req__etablissements",  "adresses, activité",                            "white",   "#334155", TRUE,
  "autres",  14.0, 6.85, 3.4, 0.9,  "stg_seao__*, stg_rena__*", "autres sources",                                "white",   muted,     TRUE,
  "health",  14.0, 9.3,  3.4, 1.1,  "SOURCE_HEALTH  (vue)",     "+ ligne REQ : cadence\n15 j, alerte après 21 j", "white",   "#334155", FALSE,
  "dim",     17.8, 4.3,  2.7, 1.1,  "dim_organisation",         "1 ligne = 1 organisation\nSEAO, REQ, RENA, lobby", "white",   "#334155", TRUE,
  "app",     21.9, 7.6,  2.4, 1.1,  "app/health.py",            "Streamlit local\n+ carte REQ",                    "white",   "#334155", FALSE
)

# Edges -----------------------------------------------------------------------
# Data flows in the arrow direction. `from`/`to` are node ids (style is derived from them).
# `path` lists the points, built with the anchors R/L/T/B(id, offset) and elbow() from draw.R.
edges <- list(
  list(from = "zip",     to = "chrome",  path = elbow(R("zip", -0.3), L("chrome"), 3.4)),
  list(from = "chrome",  to = "load",    path = list(B("chrome"), T("load")), label = "ZIP", lx = 5.3, ly = 3.15),
  list(from = "skill",   to = "load",    path = list(T("skill"), B("load")), label = "lance", lx = 5.3, ly = 5.4),
  list(from = "load",    to = "stage",   path = elbow(R("load", -0.25), L("stage"), 7.2), label = "PUT", lx = 7.2, ly = 2.9),
  list(from = "stage",   to = "tables",  path = list(B("stage"), T("tables")), label = "COPY INTO", lx = 9.6, ly = 3.05),
  list(from = "load",    to = "log",     path = elbow(R("load", 0.25), L("log"), 7.2), label = "même transaction\n(6 CSV ou rien)", lx = 7.2, ly = 5.6),
  list(from = "tables",  to = "ent",     path = elbow(R("tables", -0.4), L("ent"), 11.8)),
  list(from = "tables",  to = "noms",    path = elbow(R("tables", 0), L("noms"), 11.8)),
  list(from = "tables",  to = "etab",    path = elbow(R("tables", 0.4), L("etab"), 11.8)),
  list(from = "ent",     to = "dim",     path = elbow(R("ent"), L("dim", -0.3), 16.1), label = "NEQ", lx = 16.1, ly = 3.0),
  list(from = "noms",    to = "dim",     path = elbow(R("noms"), L("dim", 0.0), 16.25)),
  list(from = "autres",  to = "dim",     path = elbow(R("autres"), L("dim", 0.3), 16.1), label = "NEQ", lx = 16.1, ly = 6.2, col = muted),
  list(from = "ckan",    to = "monitor", path = elbow(R("ckan"), L("monitor", -0.25), 3.4), label = "API", lx = 3.4, ly = 7.6),
  list(from = "log",     to = "monitor", path = list(B("log", -0.8), c(8.8, 8.95), R("monitor", -0.25)), label = "notre dernier\nchargement", lx = 7.9, ly = 8.95),
  list(from = "monitor", to = "issue",   path = list(L("monitor"), R("issue")), label = "si nouvelle", lx = 3.4, ly = 8.9, col = "#dc2626"),
  list(from = "log",     to = "health",  path = list(B("log", 0.6), c(10.2, 9.15), L("health", -0.15)), label = "lu par", lx = 11.2, ly = 9.15),
  list(from = "health",  to = "app",     path = list(R("health"), c(21.9, 9.3), B("app")))
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "req.png"), xlim = c(0, 23.2), ylim = c(-0.45, 10.7))
