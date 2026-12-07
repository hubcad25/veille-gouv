# Entity resolution: how SEAO supplier records (a NEQ record, or NAME: records for suppliers without NEQ)
# merge into one organisation (int_organisation__name_matches). Four real SEAO companies → entites.png
# Built: normalize_name, NAME: spellings regrouped, case ① (exact legal name, 1 NEQ). Planned: ② ③ ④.
# Run: Rscript docs/architecture/entites.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,    ~title,                         ~subtitle,                          ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "now",  "Aujourd'hui",                  "fiches fournisseurs SEAO",          0.2,   4.6,   0.3,  13.8,  "#eff6ff", "#3b82f6", FALSE,
  "norm", "normalize_name()",             "nom → clé de comparaison",          5.0,   8.6,   0.3,  13.8,  "#fefce8", "#ca8a04", FALSE,
  "req",  "REQ · stg_req__noms",          "noms actuels et anciens",   9.0,  12.8,   0.3,  13.8,  "#dcfce7", "#16a34a", FALSE,
  "after", "Après",                       "dim_organisation",                 13.2,  17.4,   0.3,  13.8,  "#fff7ed", "#ea580c", FALSE
)

# Nodes -----------------------------------------------------------------------
# Keep body lines ≤ 25 characters so they fit the boxes. Counts = adjudications in fct_contrat.
nodes <- tribble(
  ~id,    ~x,    ~y,    ~w,  ~h,  ~title,                      ~body,                                          ~fill,     ~col,      ~planned,
  # ① WSP: exact match, 1 NEQ
  "w_n",  2.4,   2.3,  3.8, 1.0,  "NAME:WSP CANADA INC.",      "40 adj. · 7,9 M$",                             "white",   "#334155", FALSE,
  "w_q",  2.4,   3.6,  3.8, 1.0,  "1148357057  (NEQ)",         "2 101 adj. · 723,7 M$",                        "white",   "#334155", FALSE,
  "w_k",  6.8,   2.3,  3.2, 1.0,  "WSP CANADA",                "« inc. » retiré",                              "white",   "#334155", FALSE,
  "w_r",  10.9,  2.3,  3.4, 1.0,  "① 1 NEQ, même clé",         "nom légal → 1148357057",                       "white",   "#334155", FALSE,
  "w_a",  15.3,  2.95, 3.8, 2.3,  "WSP Canada",                "1148357057\n2 141 adj. · 731,6 M$\n2 fiches → 1", "white", "#334155", FALSE,
  # ② Hydro-Québec: exact match, several NEQ, tiebreak
  "h_n1", 2.4,   5.6,  3.8, 1.0,  "NAME:HYDRO-QUÉBEC",         "66 adj. · 72,7 M$",                            "white",   "#334155", FALSE,
  "h_n2", 2.4,   6.8,  3.8, 1.0,  "NAME:HYDRO QUEBEC",         "62 adj. · 57,7 M$",                            "white",   "#334155", FALSE,
  "h_q",  2.4,   8.0,  3.8, 1.0,  "8811141181  (NEQ)",         "257 adj. · 147,9 M$",                          "white",   "#334155", FALSE,
  "h_k",  6.8,   6.2,  3.2, 1.3,  "HYDRO QUEBEC",              "5 graphies → 1 fiche\nNAME:HYDRO QUEBEC",    "white",   "#334155", FALSE,
  "h_r",  10.9,  6.2,  3.4, 1.5,  "② 3 NEQ, même clé",         "nom actuel + non radié\n→ 8811141181",         "white",   "#334155", TRUE,
  "h_a",  15.3,  6.8,  3.8, 2.6,  "Hydro-Québec",              "8811141181\n385 adj. · 278,3 M$\n3 fiches → 1", "white",  "#334155", TRUE,
  # ③ Stantec: typo, fuzzy match on another name of the NEQ, confirmed by postal code
  "s_n",  2.4,   9.6,  3.8, 1.0,  "NAME:GROUPEMENT",           "MOBILITÉ INTER-RIVESS\n(faute) · 1 adj. · 8,3 M$",       "white",   "#334155", FALSE,
  "s_q",  2.4,  10.8,  3.8, 1.0,  "1170241336  (Stantec)",         "1 518 adj. · 450,4 M$",                         "white",   "#334155", FALSE,
  "s_k",  6.8,   9.6,  3.2, 1.0,  "GROUPEMENT MOBILITE",       "INTER RIVESS",                                 "white",   "#334155", FALSE,
  "s_r",  10.9,  9.6,  3.4, 1.5,  "③ aucune clé égale",        "Jaro-Winkler 0,99 :\nautre nom du NEQ\n+ même code postal", "white", "#334155", TRUE,
  "s_a",  15.3,  10.2, 3.8, 2.0,  "Stantec",                   "1170241336\n1 519 adj. · 458,7 M$\n2 fiches → 1",            "white",   "#334155", TRUE,
  # ④ no link: many close names, nothing confirms
  "r_n",  2.4,  12.6,  3.8, 1.0,  "NAME:RÉSIDENCE MARIE",      "VEILLEUX · 3 adj. · 8,7 M$",                   "white",   "#334155", FALSE,
  "r_k",  6.8,  12.6,  3.2, 1.0,  "RESIDENCE MARIE",           "VEILLEUX",                                     "white",   "#334155", FALSE,
  "r_r",  10.9, 12.6,  3.4, 1.5,  "④ aucune clé égale",        "0,94 « Marie Michelle »\n234 noms proches\nrien ne confirme", "white", "#334155", TRUE,
  "r_a",  15.3, 12.6,  3.8, 1.0,  "Pas de lien",               "la fiche NAME: reste",                         "#fee2e2", "#dc2626", TRUE
)

# Edges -----------------------------------------------------------------------
edges <- list(
  list(from = "w_n",  to = "w_k", path = list(R("w_n"), L("w_k"))),
  list(from = "w_k",  to = "w_r", path = list(R("w_k"), L("w_r"))),
  list(from = "w_r",  to = "w_a", path = list(R("w_r"), L("w_a", -0.65))),
  list(from = "w_q",  to = "w_a", path = list(R("w_q"), L("w_a", 0.65)), label = "déjà par NEQ", lx = 10.9, ly = 3.6),
  list(from = "h_n1", to = "h_k", path = elbow(R("h_n1"), L("h_k", -0.25), 4.8)),
  list(from = "h_n2", to = "h_k", path = elbow(R("h_n2"), L("h_k", 0.25), 4.8)),
  list(from = "h_k",  to = "h_r", path = list(R("h_k"), L("h_r"))),
  list(from = "h_r",  to = "h_a", path = list(R("h_r"), L("h_a", -0.6))),
  list(from = "h_q",  to = "h_a", path = list(R("h_q"), L("h_a", 1.2)), label = "déjà par NEQ", lx = 10.9, ly = 8.0),
  list(from = "s_n",  to = "s_k", path = list(R("s_n"), L("s_k"))),
  list(from = "s_k",  to = "s_r", path = list(R("s_k"), L("s_r"))),
  list(from = "s_r",  to = "s_a", path = list(R("s_r"), L("s_a", -0.6))),
  list(from = "s_q",  to = "s_a", path = list(R("s_q"), L("s_a", 0.6)), label = "déjà par NEQ", lx = 10.9, ly = 10.8),
  list(from = "r_n",  to = "r_k", path = list(R("r_n"), L("r_k"))),
  list(from = "r_k",  to = "r_r", path = list(R("r_k"), L("r_r"))),
  list(from = "r_r",  to = "r_a", path = list(R("r_r"), L("r_a")), col = "#dc2626")
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "entites.png"), xlim = c(0, 17.6), ylim = c(0, 14))
