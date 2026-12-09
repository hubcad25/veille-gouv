# Entity resolution: how SEAO supplier records (a NEQ record, or NAME: records for suppliers without NEQ)
# merge into one organisation (int_organisation__name_matches). Four real SEAO companies → entites.png
# Built: normalize_name, NAME: spellings regrouped, cases ① (exact legal name, 1 NEQ), ② (several NEQs, tie-break),
# ③ (other name of 1 NEQ + postal code), ⑤ (NAME: records merged with each other, 3.2e). Planned: ④ (fuzzy + postal
# code). ⑥ = no link.
# Run: Rscript docs/architecture/entites.R
# Edit the three tables below (zones, nodes, edges); drawing code is shared in draw.R.

source(file.path(if (length(a <- grep("--file=", commandArgs(FALSE), value = TRUE))) dirname(sub("--file=", "", a)) else "docs/architecture", "draw.R"))

# Zones (clusters) ------------------------------------------------------------
zones <- tribble(
  ~id,    ~title,                         ~subtitle,                          ~xmin, ~xmax, ~ymin, ~ymax, ~fill,     ~col,      ~planned,
  "now",  "Avant",                        "fiches fournisseurs SEAO",          0.2,   4.6,   0.3,  19.8,  "#eff6ff", "#3b82f6", FALSE,
  "norm", "normalize_name()",             "nom → clé de comparaison",          5.0,   8.6,   0.3,  19.8,  "#fefce8", "#ca8a04", FALSE,
  "req",  "REQ · stg_req__noms",          "noms, statut, codes postaux",   9.0,  12.8,   0.3,  19.8,  "#dcfce7", "#16a34a", FALSE,
  "after", "Après",                       "dim_organisation",                 13.2,  17.4,   0.3,  19.8,  "#fff7ed", "#ea580c", FALSE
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
  "h_r",  10.9,  6.2,  3.4, 1.8,  "② 3 NEQ, même clé",         "nom légal actuel +\nimmatriculée : aucun ;\nmême code postal\n→ 8811141181",         "white",   "#334155", FALSE,
  "h_a",  15.3,  6.8,  3.8, 2.6,  "Hydro-Québec",              "8811141181\n431 adj. · 294,1 M$\n6 fiches → 1", "white",  "#334155", FALSE,
  # ③ L.A. Hébert: other name of a single NEQ, confirmed by postal code
  "l_n",  2.4,   9.6,  3.8, 1.0,  "NAME:CRT - L.A. HÉBERT",    "LTÉE · 1 adj. · 110,7 M$",                     "white",   "#334155", FALSE,
  "l_q",  2.4,  10.8,  3.8, 1.0,  "1143421148  (NEQ)",         "62 adj. · 344,1 M$",                           "white",   "#334155", FALSE,
  "l_k",  6.8,   9.6,  3.2, 1.0,  "CRT HEBERT",                "« L.A. » → LA, article",                       "white",   "#334155", FALSE,
  "l_r",  10.9,  9.6,  3.4, 1.5,  "③ autre nom d'1 NEQ",       "+ même code postal\nJ4Y3C1 → 1143421148",     "white",   "#334155", FALSE,
  "l_a",  15.3,  10.2, 3.8, 2.0,  "L.A. Hébert",               "1143421148\n63 adj. · 454,9 M$\n2 fiches → 1", "white",  "#334155", FALSE,
  # ④ Stantec (planned): typo, fuzzy match on another name of the NEQ, confirmed by postal code
  "s_n",  2.4,   12.9,  3.8, 1.0,  "NAME:GROUPEMENT",           "MOBILITÉ INTER-RIVESS\n(faute) · 1 adj. · 8,3 M$",       "white",   "#334155", FALSE,
  "s_q",  2.4,  14.1,  3.8, 1.0,  "1170241336  (Stantec)",         "1 518 adj. · 450,4 M$",                         "white",   "#334155", FALSE,
  "s_k",  6.8,   12.9,  3.2, 1.0,  "GROUPEMENT MOBILITE",       "INTER RIVESS",                                 "white",   "#334155", FALSE,
  "s_r",  10.9,  12.9,  3.4, 1.5,  "④ aucune clé égale",        "Jaro-Winkler 0,99 :\nautre nom du NEQ\n+ même code postal", "white", "#334155", TRUE,
  "s_a",  15.3,  13.5, 3.8, 2.0,  "Stantec",                   "1170241336\n1 519 adj. · 458,7 M$\n2 fiches → 1",            "white",   "#334155", TRUE,
  # ⑤ NAME: records merged with each other (3.2e): typo, same postal code, survivor = most awards, never persons
  "m_n1", 2.4,  15.9,  3.8, 1.0,  "NAME:CANADIAN RESEARCH",    "KNOWLEDGE NE TWORK\n9 adj. · 432,1 M$",        "white",   "#334155", FALSE,
  "m_n2", 2.4,  17.1,  3.8, 1.0,  "NAME:CANADIAN RESEARCH",    "KNOWLEDGE NETWORK\n58 adj. · 36,9 M$",         "white",   "#334155", FALSE,
  "m_k",  6.8,  15.9,  3.2, 1.0,  "CANADIAN RESEARCH",         "KNOWLEDGE NE TWORK",                           "white",   "#334155", FALSE,
  "m_r",  10.9, 15.9,  3.4, 2.1,  "⑤ aucun NEQ",               "autre fiche NAME:\nmême code postal\nJaro-Winkler 0,99\npersonnes exclues\n→ la plus d'adj.", "white", "#334155", FALSE,
  "m_a",  15.3, 16.5,  3.8, 2.3,  "Canadian Research",         "Knowledge Network (NAME:)\n68 adj. · 469,1 M$\n3 fiches → 1", "white", "#334155", FALSE,
  # ⑥ no link: many close names, nothing confirms
  "r_n",  2.4,  18.9,  3.8, 1.0,  "NAME:RÉSIDENCE MARIE",      "VEILLEUX · 3 adj. · 8,7 M$",                   "white",   "#334155", FALSE,
  "r_k",  6.8,  18.9,  3.2, 1.0,  "RESIDENCE MARIE",           "VEILLEUX",                                     "white",   "#334155", FALSE,
  "r_r",  10.9, 18.9,  3.4, 1.5,  "⑥ aucune clé égale",        "0,94 « Marie Michelle »\n234 noms proches\nrien ne confirme", "white", "#334155", TRUE,
  "r_a",  15.3, 18.9,  3.8, 1.0,  "Pas de lien",               "la fiche NAME: reste",                         "#fee2e2", "#dc2626", TRUE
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
  list(from = "l_n",  to = "l_k", path = list(R("l_n"), L("l_k"))),
  list(from = "l_k",  to = "l_r", path = list(R("l_k"), L("l_r"))),
  list(from = "l_r",  to = "l_a", path = list(R("l_r"), L("l_a", -0.6))),
  list(from = "l_q",  to = "l_a", path = list(R("l_q"), L("l_a", 0.6)), label = "déjà par NEQ", lx = 10.9, ly = 10.8),
  list(from = "s_n",  to = "s_k", path = list(R("s_n"), L("s_k"))),
  list(from = "s_k",  to = "s_r", path = list(R("s_k"), L("s_r"))),
  list(from = "s_r",  to = "s_a", path = list(R("s_r"), L("s_a", -0.6))),
  list(from = "s_q",  to = "s_a", path = list(R("s_q"), L("s_a", 0.6)), label = "déjà par NEQ", lx = 10.9, ly = 14.1),
  list(from = "m_n1", to = "m_k", path = list(R("m_n1"), L("m_k"))),
  list(from = "m_k",  to = "m_r", path = list(R("m_k"), L("m_r"))),
  list(from = "m_r",  to = "m_a", path = list(R("m_r"), L("m_a", -0.6))),
  list(from = "m_n2", to = "m_a", path = list(R("m_n2"), L("m_a", 0.6)), label = "survivante, clé gardée", lx = 10.9, ly = 17.1),
  list(from = "r_n",  to = "r_k", path = list(R("r_n"), L("r_k"))),
  list(from = "r_k",  to = "r_r", path = list(R("r_k"), L("r_r"))),
  list(from = "r_r",  to = "r_a", path = list(R("r_r"), L("r_a")), col = "#dc2626")
)

draw_flow(zones, nodes, edges, file.path(script_dir(), "entites.png"), xlim = c(0, 17.6), ylim = c(0, 20))
