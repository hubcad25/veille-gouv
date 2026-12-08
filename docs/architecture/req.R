# REQ (Registraire des entreprises) data flow diagram → req.png
# Run: Rscript docs/architecture/req.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,       ~title,                       ~subtitle,                              ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "src",     "Registraire (REQ)",          "source externe",                        0.2,   3.2,  -2.9,   4.6,   "#f1f5f9", "#94a3b8", FALSE,
  "local",   "/req-update",                "skill qui enchaîne ces étapes",         3.6,   7.0,   0.6,   7.6,   "#fefce8", "#ca8a04", FALSE,
  "gha_api", "GitHub Actions",             "lun. + mar., après seao_sync.py",       3.6,   7.0,  -2.9,   0.2,   "#f5f3ff", "#8b5cf6", TRUE,
  "gha",     "GitHub Actions",             "chaque jour",                           3.6,   7.0,   8.0,  10.3,   "#f5f3ff", "#8b5cf6", FALSE,
  "sf",      "Snowflake · VEILLE_GOUV",    NA,                                      7.4,  24.4,  -3.55, 10.5,   NA,        "#0ea5e9", FALSE,
  "raw",     "RAW",                        "tel que reçu · 1 snapshot par chargement", 7.7, 11.5, -2.9,   8.0,   "#dcfce7", "#16a34a", FALSE,
  "staging", "STAGING",                    "vues · dbt_build.yml",           12.1,  15.9,  0.4,   7.6,   "#eff6ff", "#3b82f6", FALSE,
  "mon",     "Surveillance",               "MARTS · vue SQL",                       12.1,  15.9,  8.0,  10.2,   "#fdf2f8", "#db2777", FALSE,
  "int",     "Résolution",                 "tables dans STAGING",                   16.2,  20.6,  0.4,   7.35,   "#eef2ff", "#6366f1", FALSE,
  "marts",   "MARTS",                      "tables · dbt_build.yml",       21.3,  24.1,  1.55,  6.8,   "#fff7ed", "#ea580c", FALSE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes.
nodes <- tribble(
  ~id,       ~x,   ~y,   ~w,  ~h,   ~title,                     ~body,                                            ~fill,     ~col,      ~planned,
  "zip",     1.7,  3.0,  2.6, 1.3,  "ZIP du REQ",               "6 CSV · 270 Mo\n2×/mois, sans archives",        "white",   "#334155", FALSE,
  "api",     1.7, -1.4,  2.6, 1.1,  "API REQ (par NEQ)",        "1 entreprise par appel\naccès à demander",   "white",   "#334155", TRUE,
  "fetch",   5.3, -1.4,  3.0, 1.3,  "req_api_fetch.py",         "NEQ SEAO absents du ZIP\n+ 20 NEQ témoins\n+ INGESTION_LOG", "white", "#334155", TRUE,
  "apiresp", 9.6, -1.4,  3.4, 1.1,  "REQ_API_RESPONSE",         "1 appel = 1 ligne\nJSON brut, ajout seul",   "white",   "#334155", TRUE,
  "ckan",    1.7,  7.3,  2.6, 1.1,  "Données Québec",           "CKAN : date de\npublication du ZIP",       "white",   "#334155", TRUE,
  "chrome",  5.3,  2.0,  3.0, 1.1,  "Chrome",                   "vrai navigateur\n(Cloudflare bloque curl)", "white", "#334155", FALSE,
  "load",    5.3,  4.3,  3.0, 1.1,  "req_load.py",              "ZIP → 6 CSV compressés\n1 snapshot daté",       "white",   "#334155", FALSE,
  "checks",  5.3,  6.8,  3.0, 1.1,  "ingestion_checks.py",      "contrôles après\nle chargement",                "white",   "#334155", FALSE,
  "monitor", 5.3,  9.45,  3.0, 1.1,  "req_monitor.py",           "NEQ inconnus > 2 %\nou snapshot > 90 j ?", "white",   "#334155", FALSE,
  "issue",   1.7,  9.45, 2.6, 1.1,  "Issue « REQ à jour »",     "lancer /req-update ;\nle skill la ferme",   "#fee2e2", "#dc2626", FALSE,
  "stage",   9.6,  2.0,  3.4, 1.1,  "REQ_FILES  (stage)",       "req/<date>/*.csv.gz\ngardés pour toujours",       "#fefce8", "#a16207", FALSE,
  "tables",  9.6,  4.4,  3.4, 1.6,  "6 tables REQ_*",           "COMPANY, NAME,\nESTABLISHMENT + 3 autres\n8,1 M lignes / snapshot", "white", "#334155", FALSE,
  "log",     9.6,  6.8,  3.4, 1.1,  "INGESTION_LOG  (table)",   "6 lignes par snapshot\n(source = REQ)",         "white",   "#334155", FALSE,
  "ent",     14.0, 2.0,  3.4, 1.1,  "stg_req__entreprises",     "1 ligne = 1 NEQ\nsnapshot le plus récent",       "white",   "#334155", FALSE,
  "noms",    14.0, 3.9,  3.4, 1.1,  "stg_req__noms",            "noms et autres noms\n(relier SEAO, lobby)",     "white",   "#334155", FALSE,
  "etab",    14.0, 5.5,  3.4, 1.0,  "stg_req__etablissements",  "adresses, activité",                            "white",   "#334155", TRUE,
  "autres",  14.0, 6.85, 3.4, 0.9,  "stg_seao__*",             "fournisseurs, acheteurs",                           "white",   muted,     FALSE,
  "health",  14.0, 9.3,  3.4, 1.1,  "SOURCE_HEALTH  (vue)",     "REQ : % NEQ SEAO inconnus\n(> 2 %) ou âge > 90 j", "white",   "#334155", FALSE,
  "postal",  18.4, 1.75, 4.2, 1.1,  "int_req__postal_codes",    "1 ligne = NEQ × code postal\nsiège + établissements", "white", "#334155", FALSE,
  "match",   18.4, 4.2,  4.2, 1.3,  "int_organisation__name_matches", "nom SEAO → 1 NEQ (exact,\ndépartage, autre nom)\nconfirmé par code postal", "white", "#334155", FALSE,
  "bmatch",  18.4, 6.85, 4.2, 0.8,  "int_organisation__buyer_matches", "acheteur → 1 NEQ (nom légal)", "white", "#334155", FALSE,
  "dim",     22.7, 4.3,  2.7, 1.1,  "dim_organisation",         "1 ligne = 1 organisation\nfournisseur et/ou acheteur", "white", "#334155", FALSE,
  "app",     25.8, 7.6,  2.4, 1.1,  "app/health.py",            "Streamlit local\n+ carte REQ",                    "white",   "#334155", FALSE
)

# Edges -----------------------------------------------------------------------
# Data flows in the arrow direction. `from`/`to` are node ids (style is derived from them).
# `path` lists the points, built with the anchors R/L/T/B(id, offset) and elbow() from draw.R.
edges <- list(
  list(from = "zip",     to = "chrome",  path = elbow(R("zip", -0.3), L("chrome"), 3.4)),
  list(from = "chrome",  to = "load",    path = list(B("chrome"), T("load")), label = "ZIP", lx = 5.3, ly = 3.15),
  list(from = "log",     to = "checks",  path = list(L("log", 0.35), R("checks", 0.35))),
  list(from = "health",  to = "checks",  path = list(L("health", -0.35), c(11.9, 8.95), c(11.9, 7.8), c(5.9, 7.8), B("checks", 0.6)), label = "seuils", lx = 9.6, ly = 7.8),
  list(from = "load",    to = "stage",   path = elbow(R("load", -0.25), L("stage"), 7.2), label = "PUT", lx = 7.2, ly = 2.9),
  list(from = "stage",   to = "tables",  path = list(B("stage"), T("tables")), label = "COPY INTO", lx = 9.6, ly = 3.05),
  list(from = "load",    to = "log",     path = elbow(R("load", 0.25), L("log", -0.25), 7.2), label = "même transaction\n(6 CSV ou rien)", lx = 7.2, ly = 5.6),
  list(from = "api",     to = "fetch",   path = list(R("api"), L("fetch")), label = "JSON", lx = 3.4, ly = -1.7),
  list(from = "fetch",   to = "apiresp", path = list(R("fetch"), L("apiresp")), label = "INSERT", lx = 7.35, ly = -1.7),
  list(from = "apiresp", to = "ent",     path = elbow(R("apiresp"), L("ent", -0.35), 11.95), label = "NEQ absents\ndu ZIP", lx = 11.95, ly = -0.2),
  list(from = "ckan",    to = "monitor", path = list(R("ckan"), c(3.35, 7.3), c(3.35, 9.15), L("monitor", -0.3))),
  list(from = "tables",  to = "ent",     path = elbow(R("tables", -0.4), L("ent"), 11.8)),
  list(from = "tables",  to = "noms",    path = elbow(R("tables", 0), L("noms"), 11.8)),
  list(from = "tables",  to = "etab",    path = elbow(R("tables", 0.4), L("etab"), 11.8)),
  list(from = "ent",     to = "dim",     path = elbow(R("ent", 0.45), L("dim", -0.35), 21.0), label = "NEQ", lx = 16.9, ly = 2.45),
  list(from = "ent",     to = "postal",  path = list(R("ent", -0.25), L("postal", 0))),
  list(from = "tables",  to = "postal",  path = list(R("tables", -0.7), c(11.65, 3.7), c(11.65, 0.2), c(16.9, 0.2), T("postal", -1.5)), label = "ESTABLISHMENT", lx = 14.0, ly = 0.2),
  list(from = "postal",  to = "match",   path = list(B("postal"), T("match"))),
  list(from = "noms",    to = "match",   path = list(R("noms"), L("match", -0.3))),
  list(from = "noms",    to = "ent",     path = list(T("noms"), B("ent")), label = "meilleur nom", lx = 14.0, ly = 2.95),
  list(from = "autres",  to = "match",   path = elbow(R("autres", -0.2), L("match", 0.3), 16.05), col = muted),
  list(from = "match",   to = "dim",     path = list(R("match"), L("dim", -0.1))),
  list(from = "autres",  to = "dim",     path = list(R("autres", 0.3), c(15.95, 7.15), c(15.95, 7.55), c(21.1, 7.55), c(21.1, 4.65), L("dim", 0.35)), label = "NEQ", lx = 18.4, ly = 7.55, col = muted),
  list(from = "autres",  to = "bmatch",  path = list(R("autres"), L("bmatch")), col = muted),
  list(from = "noms",    to = "bmatch",  path = list(R("noms", 0.35), c(15.85, 4.25), c(15.85, 6.6), L("bmatch", -0.25))),
  list(from = "bmatch",  to = "dim",     path = elbow(R("bmatch"), L("dim", 0.15), 20.9)),
  list(from = "monitor", to = "issue",   path = list(L("monitor"), R("issue")), label = "si dépassé", lx = 3.4, ly = 9.75, col = "#dc2626"),
  list(from = "health",  to = "monitor", path = list(L("health", 0.15), R("monitor", 0)), label = "seuils REQ", lx = 9.0, ly = 9.45),
  list(from = "log",     to = "health",  path = list(B("log", 0.6), c(10.2, 9.15), L("health", -0.15)), label = "lu par", lx = 11.2, ly = 9.15),
  list(from = "health",  to = "app",     path = list(R("health"), c(25.8, 9.3), B("app")))
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "req.png"), xlim = c(0, 27.6), ylim = c(-3.75, 10.7))
