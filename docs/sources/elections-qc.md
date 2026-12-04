# Source : Contributions politiques — Élections Québec

Rapport sur la faisabilité d'ingestion des données de contributions politiques (provincial, municipal, scolaire) publiées par Élections Québec (anciennement DGEQ), pour le projet `veille-gouv`.

Légende : **[Vérifié]** = constaté directement (fichier téléchargé, page web lue, requête API exécutée le 2026-10-06). **[Supposé]** = déduction non confirmée par une source officielle.

## 1. Modes d'accès

| Mode | URL | Statut | Notes |
|---|---|---|---|
| CSV provincial | `https://donnees.electionsquebec.qc.ca/production/provincial/financement/contribution/contributions-pro-fr.csv` | **[Vérifié]** HTTP 200, sans auth | ISO-8859-1, `;` séparateur, 2 lignes de préambule (date de production + ligne vide) |
| CSV municipal | `https://donnees.electionsquebec.qc.ca/production/municipal/financement/contribution/contributions-mun-fr.csv` | **[Vérifié]** HTTP 200 | même format |
| CSV scolaire | `https://donnees.electionsquebec.qc.ca/production/scolaire/financement/contribution/contributions-sco-fr.csv` | **[Vérifié]** HTTP 200 | contributions aux commissions scolaires (candidats/candidates) |
| API JSON (non documentée) | `https://api.electionsquebec.qc.ca/donateurs/recherche-provincial/?debut_page=0&nombre_ligne_retourner=N&entite=PAR&type_contribution=GCE&col_tri=annee&ordre_tri=desc` | **[Vérifié]** répond en JSON, pas de clé API requise | Champs : `annee, date_scrutin, entite, id_campagne, id_entite, montant, municipalite, nbr_versement, nom, nom_candidat, nom_entite, sigle_entite, type_contribution`. Pagination `debut_page`/`nombre_ligne_retourner`; `total` observé = 10000 (plafond probable — **[Supposé]**) |
| Interface web « Recherche sur les donateurs » | `electionsquebec.qc.ca/financement-depenses-et-contributions/recherche-sur-les-donateurs/` | **[Vérifié]** page existe | Recherche manuelle + export CSV par l'UI |
| robots.txt | `electionsquebec.qc.ca/robots.txt` | **[Vérifié]** n'interdit que `/wp-admin/`, `Crawl-delay: 10` | `donnees.electionsquebec.qc.ca` et `api.electionsquebec.qc.ca` n'exposent pas de robots.txt (404/Forbidden) — pas de règle explicite trouvée |

**Historique disponible** : **[Vérifié via page officielle]** « l'année en cours et les six années précédentes » pour le provincial ; **[Vérifié via page officielle]** sept ans pour le municipal. **[Vérifié empiriquement]** le CSV provincial actuel couvre 2019–2026 (8 années fiscales, probablement parce que l'année en cours chevauche deux exercices).

**Fréquence de mise à jour** : **[Vérifié via page officielle]** mise à jour annuelle, après le dépôt des rapports financiers (dernier trimestre de l'année pour le municipal). Le champ « Date de production » dans l'en-tête du CSV donne l'horodatage exact de chaque extraction (ex. `2026-10-06`).

**Licence / conditions d'utilisation** :
- **[Vérifié]** Les rapports financiers des partis, candidats et députés sont rendus publics en vertu de la Loi électorale (art. 488, Loi électorale, RLRQ c. E-3.3) — cette divulgation est un régime de transparence démocratique, pas une licence de réutilisation ouverte explicite (type CC-BY).
- **[Supposé, à valider par un juriste]** Aucune clause de type « conditions d'utilisation / interdiction de réutilisation commerciale » n'a été trouvée sur les pages consultées pour les données de contributions elles-mêmes (contrairement à la **liste électorale permanente**, qui est, elle, explicitement protégée : Titre III.1 de la Loi électorale / art. 40.41, qui interdit toute utilisation ou communication de renseignements de la liste électorale à des fins autres que celles prévues par la loi, avec engagement écrit de confidentialité).
- **[Vérifié]** Depuis une modification législative (LQ 2021, c. 25), les partis politiques sont soumis à la *Loi sur la protection des renseignements personnels dans le secteur privé* (Loi 25, RLRQ c. P-39.1), avec exceptions adaptées — mais cette obligation vise la collecte par les partis, pas la réutilisation par un tiers des données déjà publiées par Élections Québec.
- **[Supposé]** Le fait que les codes postaux provinciaux aient été retirés spécifiquement « par souci de protection des renseignements personnels » (voir §2) indique qu'Élections Québec applique elle-même une logique de minimisation des RP, et pourrait être sensible/réactive si un usage commercial à grande échelle de ces données nominatives était rendu public. **Recommandation : obtenir un avis juridique formel avant usage commercial**, surtout que `veille-gouv` est un produit B2B dont la valeur repose justement sur le croisement nominatif de personnes physiques (donateurs) — un usage que le législateur a visiblement voulu limiter en retirant le code postal.

## 2. Schéma détaillé (constaté sur les CSV réels, octobre 2026)

### Provincial — `contributions-pro-fr.csv`
**[Vérifié]** Colonnes (après les 2 lignes de préambule) :

| Colonne | Type | Exemple | Notes |
|---|---|---|---|
| `Type d'entité politique` | catégorie | `Parti`, `Campagne`, `Candidat`, `Député` | |
| `Nom, prénom` | texte | `Bourgouin, Diane` | Format `Nom, Prénom` |
| `Montant total` | texte numérique (virgule décimale) | `200,00` | à convertir |
| `Municipalité` | texte | `Saguenay`, `Québec` | ville de résidence déclarée, pas d'adresse complète |
| `Entité politique` | texte | `Coalition avenir Québec` | parti/entité bénéficiaire |
| `Nombre de versements des donateurs` | entier | `1` | |
| `Personne candidate` | texte, souvent vide | `Roy, Mario` | rempli seulement pour `Campagne` |
| `Date de l'événement` | date ou vide | `2025-06-14` | événement de financement |
| `Année financière` | entier | `2022` | |

**IMPORTANT — changement constaté** : **[Vérifié]** le CSV téléchargé en mai 2026 (conservé dans `donateurs_pq`) contenait encore une colonne `Code postal` (6 caractères, ex. `G7N1M7`). **[Vérifié]** le CSV téléchargé le 2026-10-06 (après le changement de politique annoncé pour le 1er juillet 2026) **n'a plus cette colonne du tout**. Cela confirme la mention officielle : « nous ne diffusons plus le code postal des donatrices et donateurs, par souci de protection des renseignements personnels ». **Conséquence directe pour la liaison** : tout pipeline construit aujourd'hui ne peut plus compter sur le code postal provincial comme clé de désambiguïsation — seul nom + municipalité restent disponibles.

### Municipal — `contributions-mun-fr.csv`
**[Vérifié]** Colonnes : `Type d'entité politique` (`Entité`), `Nom, prénom`, `Montant total`, `Municipalité`, `Entité politique`, `Municipalité entité politique (désignation)`, `Personne candidate`, `Date de l'événement`, `Année financière`. **Aucune colonne code postal** dans le fichier actuel (malgré un résumé de page web suggérant le contraire — à vérifier directement sur le fichier, qui prime).

### Scolaire — `contributions-sco-fr.csv`
**[Vérifié]** Colonnes : `Nom, prénom`, `Montant total`, `Municipalité`, `Entité politique` (= nom du candidat/de la candidate), `Commission scolaire`, `Date de l'événement`, `Année financière`. **[Vérifié]** qualité de données plus faible : casse incohérente (`"pietro, mercuri"` vs `"Mercuri, Pietro"` pour la même personne dans l'échantillon), montants avec espaces de remplissage (`"         100,00"`).

### API JSON
**[Vérifié]** Mêmes informations que le CSV provincial mais sans code postal non plus, avec en plus `sigle_entite`, `id_entite`, `id_campagne`.

## 3. Identifiants utilisables pour la liaison

| Champ | Disponible ? | Utilité pour la liaison |
|---|---|---|
| Nom complet (`Nom, Prénom`) | Oui, partout | Clé principale, mais homonymes fréquents (noms québécois courants) |
| Code postal | **[Vérifié]** Non, pour le provincial depuis juillet 2026 ; absent aussi du municipal et scolaire actuels | Clé de désambiguïsation perdue |
| Municipalité (ville) | Oui, partout | Granularité large (une ville comme Montréal regroupe des millions d'habitants) — insuffisant seul pour désambiguïser les homonymes |
| NEQ / identifiant d'entreprise | **Absent** — les contributions politiques au Québec ne peuvent provenir que d'électeurs (personnes physiques), jamais d'entreprises (interdiction légale des dons corporatifs depuis 2013) | Aucun lien direct donateur → entreprise dans la donnée elle-même |
| Date de naissance / autre identifiant unique | Absent | — |

**Faisabilité du matching personne ↔ administrateur REQ** :
- **[Vérifié]** Au Québec, seuls les électeurs (personnes physiques) peuvent contribuer à une entité politique — donc tout lien avec une entreprise doit passer par le rapprochement *nom + ville* d'un donateur avec un administrateur/actionnaire déclaré au REQ, comme prévu dans la stratégie du projet.
- **[Vérifié — point critique découvert durant cette recherche]** Le jeu de données ouvertes en vrac du REQ (`donneesquebec.ca/recherche/dataset/registre-des-entreprises`) **exclut les noms, prénoms et adresses des personnes physiques (administrateurs) pour protection des renseignements personnels**. Les noms des administrateurs ne sont visibles qu'au cas par cas via la recherche individuelle sur `registreentreprises.gouv.qc.ca` (par NEQ), pas en masse. **Cela change l'ordre de grandeur de l'effort** : impossible de faire un *bulk join* nom-donateur ↔ nom-administrateur ; il faut soit (a) scraper la fiche REQ par NEQ un à un (lent, potentiellement contraire aux conditions d'utilisation du site, à valider), soit (b) partir d'une liste cible restreinte d'entreprises/personnes d'intérêt (ex. clients de la veille) et vérifier manuellement/semi-automatiquement, soit (c) utiliser une source tierce qui a déjà extrait ces données (à vérifier avec l'agent REQ).
- **[Supposé]** Même avec les deux listes en main, le matching nom+ville est à haut risque de faux positifs (ex. « Tremblay, Michel » apparaît dans l'échantillon provincial avec 19 codes postaux distincts avant même de parler d'homonymes avec le REQ) et de faux négatifs (variantes d'accents, noms composés, ordre nom/prénom inversé, surnoms). Un score de confiance + révision humaine (déjà prévu dans les principes d'architecture de `veille-gouv`) est indispensable ; un matching automatique sans révision serait peu fiable pour un produit vendu à des clients B2B.

## 4. Volume et qualité (constatés sur le CSV provincial complet, `donateurs_pq/data/raw/contributions-pro-fr.csv`, 2019–2026)

| Mesure | Valeur |
|---|---|
| Lignes totales | 223 881 |
| Par année (ex. 2022, année électorale) | 48 202 ; les autres années ~23 000–33 000 |
| Noms uniques (`Nom, prénom`) | 84 569 |
| Paires uniques (nom, code postal) [données de mai 2026, avec code postal encore présent] | 108 697 |
| Noms associés à >1 code postal distinct | 14 876 (≈17,6 % des noms) |
| Record d'homonymie | `Gagnon, Michel` → 22 codes postaux distincts ; `Tremblay, Richard` → 20 ; etc. |
| Valeurs manquantes (code postal, municipalité) | 0 sur 223 881 (complétude élevée dans ce fichier historique) |

**Qualité** : format nom relativement cohérent (`Nom, Prénom`) côté provincial/municipal, mais variantes de casse observées dans le fichier scolaire. Pas de déduplication visible de la même personne apparaissant sous forme légèrement différente (ex. abréviations de prénom) — non quantifié ici, à creuser en pratique.

## 5. Pièges et contraintes légales/éthiques

- **Retrait du code postal (provincial, juillet 2026)** : confirmé, impact direct sur la précision du matching — voir §2–3.
- **Interdiction des contributions corporatives** : seules des personnes physiques apparaissent ; aucune entreprise n'est nommée comme donatrice. Le pont vers les entreprises est donc indirect et fragile (voir §3).
- **Liste électorale vs données de financement** : ne pas confondre — la liste électorale (RLRQ art. 40.41, Titre III.1) est strictement protégée et son usage hors des fins prévues par la loi est sanctionné ; les données de financement publiées par Élections Québec ne semblent pas soumises à une clause équivalente explicite, mais **aucune licence ouverte formelle n'a été trouvée** — à faire valider par un conseiller juridique avant exploitation commerciale, vu la sensibilité politique du sujet (identifier qui donne à quel parti).
- **Loi 25** : s'applique à la collecte/l'utilisation de renseignements personnels par `veille-gouv` elle-même (nom + historique de don = renseignement personnel sensible de nature politique). Nécessite une évaluation des facteurs relatifs à la vie privée (EFVP) si le produit croise ces données avec d'autres sources pour en tirer des profils de personnes/organisations.
- **Réputation** : même si légal, publier/vendre un outil qui relie des dons politiques personnels (opinions politiques) à des dossiers d'entreprises est sensible — considérer un usage agrégé (ex. « tel administrateur a contribué à tel parti », cité avec source officielle) plutôt qu'un scraping massif, et prévoir une politique de retrait sur demande.
- **robots.txt / ToS techniques** : aucune interdiction technique trouvée sur les sous-domaines de données, mais `Crawl-delay: 10` sur le domaine principal — respecter un rythme de requêtes raisonnable, surtout pour d'éventuels appels répétés à la recherche REQ par NEQ.

## 6. Effort estimé et approche recommandée

| Tâche | Effort estimé |
|---|---|
| Ingestion CSV (provincial + municipal + scolaire), parsing ISO-8859-1/`;`, normalisation montants/dates | **Faible** (1–2 jours) — le script `donateurs_pq/scripts/process_donations.py` est un bon point de départ, à généraliser (actuellement il reposait sur la colonne `Code postal`, désormais absente côté provincial — **à corriger**) |
| Normalisation des noms (casse, accents, ordre nom/prénom) + dédoublonnage intra-source | **Moyen** (quelques jours) |
| Matching donateur ↔ administrateur REQ en bulk | **Élevé / bloqué** tant que les données REQ en vrac n'exposent pas les noms d'administrateurs — nécessite une décision d'architecture (scraping ciblé par NEQ vs source tierce vs limitation du produit à une liste de cibles) |
| Pipeline de mise à jour automatisée (CSV annuels + API) | **Faible** une fois le parsing stabilisé — une exécution par an suffit (fréquence de mise à jour de la source), avec veille sur la date de production dans l'en-tête |

**Recommandation** : traiter cette source comme une donnée d'enrichissement « best effort » plutôt qu'un pivot fiable comme le NEQ. L'ingestion brute (CSV → table normalisée par nom+ville+parti+année) est simple et peu coûteuse ; c'est le rapprochement avec le REQ qui est le vrai risque de projet, à cause de l'absence de noms d'administrateurs dans les données ouvertes du REQ — point à remonter immédiatement à l'agent REQ et à la décision d'architecture globale.

## Sources consultées

- https://www.electionsquebec.qc.ca/donnees-ouvertes/
- https://www.electionsquebec.qc.ca/financement-depenses-et-contributions/recherche-sur-les-donateurs/
- https://www.electionsquebec.qc.ca/?p=2639
- https://donnees.electionsquebec.qc.ca/production/provincial/financement/contribution/contributions-pro-fr.csv
- https://donnees.electionsquebec.qc.ca/production/municipal/financement/contribution/contributions-mun-fr.csv
- https://donnees.electionsquebec.qc.ca/production/scolaire/financement/contribution/contributions-sco-fr.csv
- https://api.electionsquebec.qc.ca/donateurs/recherche-provincial/
- https://www.electionsquebec.qc.ca/robots.txt
- https://www.donneesquebec.ca/recherche/fr/dataset/registre-des-entreprises
- Loi électorale, RLRQ c. E-3.3 (art. 488 publication des rapports financiers ; art. 40.41 et Titre III.1 protection de la liste électorale) — texte consulté via recherches secondaires, **à valider directement sur Publications Québec / LégisQuébec avant toute décision**
- Loi sur la protection des renseignements personnels dans le secteur privé (Loi 25), RLRQ c. P-39.1
