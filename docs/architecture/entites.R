# Entity resolution (step 3, planned): three real SEAO cases through name matching → entites.png
# Run: Rscript docs/architecture/entites.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))
zones <- tribble(
  ~id,   ~title,                  ~subtitle,                        ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "seao", "SEAO",                 "fiches sans NEQ (NAME:)",        0.2,   4.0,   0.3, 11.0,  "#eff6ff", "#3b82f6", TRUE,
  "norm", "normalize_name()",     "même macro des deux côtés",      4.4,   8.2,   0.3, 11.0,  "#fefce8", "#ca8a04", TRUE,
  "req",  "REQ · stg_req__noms",  "clé comparée à tous les noms",   8.6,  12.6,   0.3, 11.0,  "#dcfce7", "#16a34a", TRUE,
  "map",  "Correspondance",       "nom SEAO → NEQ, méthode, score", 13.0, 16.8,   0.3, 11.0,  "#fff7ed", "#ea580c", TRUE
)

nodes <- tribble(
  ~id,   ~x,    ~y,   ~w,  ~h,  ~title,                        ~body,                                ~fill,     ~col,      ~planned,
  "s1",  2.1,   2.6,  3.2, 1.1, "Réfection Pont",              "Laviolette S.E.P.\n187 M$",           "white",   "#334155", TRUE,
  "s2a", 2.1,   5.0,  3.2, 1.0, "Hydro-Québec",                "72,7 M$",                             "white",   "#334155", TRUE,
  "s2b", 2.1,   6.4,  3.2, 1.0, "Hydro Quebec",                "57,7 M$",                             "white",   "#334155", TRUE,
  "s3",  2.1,   9.2,  3.2, 1.1, "Société Conseil",             "Groupe LGS / SAP\n612 M$",            "white",   "#334155", TRUE,
  "k1",  6.3,   2.6,  3.2, 1.1, "REFECTION PONT",              "LAVIOLETTE S E P",                    "white",   "#334155", TRUE,
  "k2",  6.3,   5.7,  3.2, 1.1, "HYDRO QUEBEC",                "2 fiches → 1 clé",                    "white",   "#334155", TRUE,
  "k3",  6.3,   9.2,  3.2, 1.1, "SOCIETE CONSEIL",             "GROUPE LGS SAP",                      "white",   "#334155", TRUE,
  "r1",  10.6,  2.6,  3.4, 1.1, "① 1 NEQ, même clé",           "lien direct",                         "white",   "#334155", TRUE,
  "r2",  10.6,  5.7,  3.4, 1.5, "② 3 NEQ, même clé",           "départager : nom actuel\n+ non radié\n→ 8811141181", "white", "#334155", TRUE,
  "r3",  10.6,  9.2,  3.4, 1.5, "③ aucune clé égale",          "Jaro-Winkler :\nGROUPE LGS ≈ 0,97\nseul candidat", "white", "#334155", TRUE,
  "m1",  14.9,  2.6,  3.2, 1.1, "NEQ du REQ",                  "method = exact",                      "white",   "#334155", TRUE,
  "m2",  14.9,  5.7,  3.2, 1.1, "8811141181",                  "method = exact_tiebreak",             "white",   "#334155", TRUE,
  "m3",  14.9,  9.2,  3.2, 1.1, "1142691709",                  "method = fuzzy\nscore = 0,97",        "white",   "#334155", TRUE
)

edges <- list(
  list(from = "s1",  to = "k1", path = list(R("s1"), L("k1"))),
  list(from = "s2a", to = "k2", path = elbow(R("s2a"), L("k2", -0.25), 4.2)),
  list(from = "s2b", to = "k2", path = elbow(R("s2b"), L("k2", 0.25), 4.2)),
  list(from = "s3",  to = "k3", path = list(R("s3"), L("k3"))),
  list(from = "k1",  to = "r1", path = list(R("k1"), L("r1")), label = "clé", lx = 8.4, ly = 2.6),
  list(from = "k2",  to = "r2", path = list(R("k2"), L("r2")), label = "clé", lx = 8.4, ly = 5.7),
  list(from = "k3",  to = "r3", path = list(R("k3"), L("r3")), label = "clé", lx = 8.4, ly = 9.2),
  list(from = "r1",  to = "m1", path = list(R("r1"), L("m1"))),
  list(from = "r2",  to = "m2", path = list(R("r2"), L("m2"))),
  list(from = "r3",  to = "m3", path = list(R("r3"), L("m3")))
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "entites.png"), xlim = c(0, 17), ylim = c(0, 11.2))
