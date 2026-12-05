#set page(paper: "us-letter", margin: (x: 2cm, y: 1.8cm), numbering: "1")
#set text(font: "Noto Sans", size: 10.5pt, lang: "fr")
#set par(leading: 0.6em)
#show heading.where(level: 1): it => block(above: 1.6em, below: 0.8em, text(size: 16pt, fill: rgb("#1d4ed8"), it))
#show heading.where(level: 2): it => block(above: 1.2em, below: 0.5em, text(size: 12pt, it))
#show raw: set text(font: "DejaVu Sans Mono", size: 9pt)

#let box-c(fill, stroke, title, body) = block(
  width: 100%, fill: fill, stroke: (left: 3pt + stroke), inset: 9pt, radius: 3pt, breakable: false, above: 0.7em, below: 0.7em,
  [#text(weight: "bold", fill: stroke, title) \ #body],
)
#let exemple(body) = box-c(rgb("#f1f5f9"), rgb("#475569"), "Exemple", body)
#let decision(q, a, b) = box-c(rgb("#fef9c3"), rgb("#a16207"), "Décision : " + q, [
  *✅ A (suggéré) :* #a \
  *❌ B :* #b
])
#let decide(q, a, b) = box-c(rgb("#dcfce7"), rgb("#15803d"), "Décidé (2026-12-04) : " + q, [
  *✅ Retenu :* #a \
  *❌ Écarté :* #b
])
#let valide = box-c(rgb("#dcfce7"), rgb("#15803d"), "Étape validée le 2026-12-04", [Découpée en 1 epic + 9 tâches beads.])
#let valider = box-c(rgb("#dcfce7"), rgb("#15803d"), "À valider", [Cocher : #h(0.5em) ☐ OK #h(1em) ☐ À changer : #box(width: 1fr, repeat[.])])

#let tache(nom, temps, desc) = ([*#nom*], [#temps], [#desc])
#let taches(..rows) = table(
  columns: (11em, 4em, 1fr), stroke: 0.4pt + rgb("#cbd5e1"), inset: 6pt,
  fill: (_, y) => if y == 0 { rgb("#e2e8f0") },
  [*Tâche*], [*Temps*], [*Résultat concret*],
  ..rows.pos().flatten(),
)

#align(center)[
  #text(size: 22pt, weight: "bold")[veille-gouv : plan du projet]
  #v(-0.4em)
  #text(fill: rgb("#64748b"))[Plan initial · 2026-12-04 · étape 1 validée, étapes 2 à 5 = intentions (à replanifier après l'étape 1) · accès Carrefour Lobby demandé (en attente) · 5 étapes → issues beads]
]

#v(0.6em)

= Vue d'ensemble

#table(
  columns: (auto, 1fr, auto), stroke: 0.4pt + rgb("#cbd5e1"), inset: 7pt,
  fill: (_, y) => if y == 0 { rgb("#e2e8f0") },
  [*Étape*], [*Ce que ça prouve à la fin*], [*Temps*],
  [1. Ingestion], [SEAO, REQ et Carrefour Lobby arrivent seuls dans Snowflake], [12–16 h],
  [2. dbt], [Des tables propres et testées : une ligne = un contrat, une ligne = une organisation], [10–11 h],
  [3. Entités], [Une organisation = une fiche, même si son nom varie], [10–15 h],
  [4. Lobbying], [Le lien « X a fait du lobbying → X a obtenu un contrat »], [10–15 h],
  [5. Publication], [Un fil simple : « qui a obtenu quoi cette semaine »], [plus tard],
)

*Ordre :* chaque étape utilise le résultat de la précédente. On ne commence pas la 2 sans données dans la 1.

#decide(
  "comment organiser Snowflake ?",
  [*1 base, 3 schémas* : `RAW` (fichiers tels quels) → `STAGING` (nettoyé) → `MARTS` (prêt à consulter). Standard dbt, un seul endroit à surveiller, droits simples.],
  [*1 base par couche* (`RAW_DB`, `ANALYTICS_DB`). Utile en grande équipe pour séparer les droits ; ici, ça ajoute de la configuration sans gain.],
)


= Étape 1 : Ingestion (Snowflake RAW)

*But :* les 3 sources arrivent dans Snowflake *telles quelles*, sans transformation.

#taches(
  tache("1.1 Mise en place Snowflake", "30 min", [Base `VEILLE_GOUV`, schémas `RAW` / `STAGING` / `MARTS`, entrepôt X-Small, auto-suspend 60 s, resource monitor à 80 %]),
  tache("1.2 SEAO manuel", "1 h", [1 fichier JSON → stage `seao/<date>/` → `COPY INTO RAW.SEAO_WEEKLY` → `SELECT` qui marche]),
  tache("1.3 SEAO automatique", "3–4 h", [Script Python : trouve les nouveaux fichiers (API Données Québec) → les charge. Roule chaque lundi]),
  tache("1.4 Journal d'ingestion", "1 h", [Table `RAW.INGESTION_LOG` : date, source, fichier, nb de lignes, statut]),
  tache("1.5a REQ : chargement", "2 h", [Script local : ZIP → CSV compressés → stage `req/<date>/` → `RAW`]),
  tache("1.5b REQ : monitor", "1–2 h", [GitHub Action quotidien : date de publication (API Données Québec) plus récente que notre dernier fichier → issue GitHub (notification)]),
  tache("1.5c REQ : skill", "2 h", [Skill Claude Code `/req-update` : télécharge le ZIP dans Chrome (Cloudflare bloque les scripts), lance 1.5a, ferme l'issue]),
  tache("1.7a Carrefour Lobby : simulation", "3 h", [Pipeline complet jusqu'à `RAW`, alimenté par les échantillons (tables `_SIM`)]),
  tache("1.7b Carrefour Lobby : activation", "1–2 h", [Après l'autorisation : lecteur API (ou export), cron et contrôles activés]),
)

*Historique :* chaque fichier reste dans le stage, rangé par date, jamais supprimé (environ 1,4 Go/an, quelques cents).

#exemple[
  Après 1.2, cette requête doit renvoyer des contrats :
  ```sql
  SELECT data:tender:title::string, data:awards[0]:suppliers[0]:name::string
  FROM RAW.SEAO_WEEKLY LIMIT 5;
  ```
]

#decide(
  "où planifier le chargement hebdomadaire ?",
  [*GitHub Actions* (cron chaque lundi). Gratuit, visible dans le repo public (bon pour le portfolio), Python normal.],
  [*Tâche Snowflake* (`TASK`). Doit télécharger depuis Internet : exige une « external access integration », plus complexe, et consomme des crédits. *Airflow* : trop lourd pour 3 sources.],
)

#decide(
  "garder le JSON brut ou l'aplatir au chargement ?",
  [*Brut* (une colonne `VARIANT`). Si le SEAO ajoute un champ, rien ne casse. On aplatit dans dbt (étape 2).],
  [Aplatir dans Python avant Snowflake. Chaque changement de format casse le chargement, et ce n'est plus de l'ELT.],
)

#decide(
  "charger tout chaque fois, ou seulement le nouveau ?",
  [*Selon la source.* SEAO : incrémental (un fichier par semaine, on ajoute). REQ, Carrefour Lobby : instantané complet daté (`snapshot_date`), car les fiches changent sans prévenir. dbt garde la dernière version.],
  [*Tout recharger partout.* Simple, mais SEAO grossit chaque semaine et on perd l'historique (ex. : quand une entreprise a changé de nom au REQ).],
)

#decide(
  "où rouler le script d'ingestion ?",
  [*Hors de Snowflake* (GitHub Actions, ou ton ordi pour le REQ). Le script télécharge, envoie au stage (`PUT`) puis charge (`COPY INTO`) avec `snowflake-connector-python`.],
  [*Dans Snowflake* (procédure Snowpark + `TASK`). Exige une « external access integration » pour sortir sur Internet, et consomme des crédits.],
)

#decide(
  "où mettre les stages ?",
  [*Dans `VEILLE_GOUV.RAW`, un stage interne par source* (`SEAO_STAGE`, `REQ_STAGE`, …), chacun avec son format de fichier. Fichiers rangés par date, jamais supprimés.],
  [*Une base `UTIL_DB` à part* (comme dans le badge 1). Utile pour partager entre plusieurs projets ; ici, il n'y en a qu'un. *Stockage externe S3* : exige un compte AWS, sans gain à ce volume.],
)

#decide(
  "comment garder le REQ à jour malgré Cloudflare ?",
  [*Monitor + skill.* Un GitHub Action détecte la nouvelle publication (API Données Québec) et ouvre une issue ; `/req-update` télécharge dans Chrome et charge.],
  [*Navigateur automatisé* (Playwright) qui contourne Cloudflare : fragile et contraire à la règle de ne pas contourner les anti-robots. *Rappel manuel au calendrier* : on rate les publications.],
)

#valide


= Étape 2 : Modélisation dbt

*But :* passer du brut (`RAW`) à des tables lisibles et *testées* (`STAGING`, `MARTS`). Sources : SEAO et REQ (déjà chargés). Lobby : étape 4.

#taches(
  tache("2.1 Projet dbt + rôle", "1,5 h", [`dbt-core` + `dbt-snowflake` (via `uv`), rôle `VEILLE_GOUV_TRANSFORMER`, `sources.yml` sur `RAW`, `dbt debug` qui passe]),
  tache("2.2 Staging SEAO", "3–4 h", [`stg_seao__versions` (1 version distincte : vrais doublons retirés), `stg_seao__contrats` (état actuel par `ocid`), `stg_seao__fournisseurs`]),
  tache("2.3 Staging REQ", "2 h", [`stg_req__entreprises`, `stg_req__noms` : dernier snapshot, codes traduits par `REQ_CODE_VALUE`]),
  tache("2.4 Tests", "1 h", [NEQ = 10 chiffres, montant ≥ 0, `ocid` unique dans `stg_seao__contrats`, NEQ fournisseur connu du REQ (avertissement)]),
  tache("2.5 Premiers marts", "2 h", [`fct_contrat` (qui, quoi, combien, gré à gré oui/non), `dim_organisation` par NEQ]),
  tache("2.6 dbt automatique", "1 h", [`dbt_build.yml` déclenché après chaque chargement réussi (`workflow_run`) ou à la main après `/req-update` ; échec → issue « pipeline »]),
)

#exemple[
  Pourquoi `stg_seao__versions` (découvert au chargement, voir `docs/sources/seao.md`) : un même contrat (`ocid`, `id`) revient dans plusieurs fichiers hebdo avec un contenu différent (21 229 cas sur 59 fichiers). On garde chaque version distincte (sert à montrer « montant corrigé de 26 100 \$ à 22 600 \$ »), puis la plus récente devient l'état actuel.
]

#exemple[
  Une ligne de `fct_contrat` :
  #table(columns: 5, stroke: 0.4pt + rgb("#cbd5e1"), inset: 5pt, text(size: 9pt)[*Date*], text(size: 9pt)[*Fournisseur*], text(size: 9pt)[*NEQ*], text(size: 9pt)[*Montant*], text(size: 9pt)[*Gré à gré*],
  text(size: 9pt)[oct.–nov. 2026], text(size: 9pt)[9214-2025 Québec inc.], text(size: 9pt)[(10 chiffres)], text(size: 9pt)[49 M\$], text(size: 9pt)[oui])
]

== Décisions (prises le 2026-12-04)

#decide(
  "1. dbt Core (local) ou dbt Cloud ?",
  [*dbt Core.* Gratuit, tout le code est dans le repo, lancé par GitHub Actions après l'ingestion.],
  [dbt Cloud. Interface pratique, mais le plan gratuit est limité et le travail est moins visible dans le repo.],
)

#decide(
  "2. avec quel rôle Snowflake dbt roule-t-il ?",
  [*Nouveau rôle `VEILLE_GOUV_TRANSFORMER`* : lit `RAW`, crée et remplace dans `STAGING` et `MARTS`. Le chargeur garde ses droits minimaux (lecture + insertion dans `RAW`, rien d'autre).],
  [Réutiliser `VEILLE_GOUV_LOADER`. Un rôle de moins, mais le chargeur pourrait alors supprimer des tables : on perd la garantie « RAW intouchable ».],
)

#decide(
  "3. quand dbt roule-t-il ?",
  [*Workflow à part `dbt_build.yml`, déclenché par événement* : `workflow_run` quand `seao_sync` (puis `clq_sync`) réussit, `workflow_dispatch` à la fin de `/req-update`, `concurrency` pour ne jamais rouler deux fois en même temps. dbt passe après _toutes_ les sources ; ajouter une source = une ligne dans le déclencheur.],
  [Dans `seao_sync` (ignore REQ et lobby, qui arrivent à d'autres rythmes). Cron séparé (roule souvent pour rien, peut passer avant la fin d'un chargement).],
)

#decide(
  "4. vues ou tables ?",
  [*`STAGING` en vues, `MARTS` en tables.* L'app et le MCP ne lisent que les marts : calculés une fois par run, lus vite et souvent. Le staging ne coûte rien à stocker et suit `RAW`.],
  [Tout en tables. Lectures plus rapides partout, mais chaque `dbt build` recalcule tout le staging (SEAO grossit chaque semaine).],
)

#decide(
  "5. quels snapshots REQ dans le staging ?",
  [*Le dernier seulement.* « Une ligne = une entreprise » ; l'historique reste dans `RAW` si on en a besoin plus tard.],
  [Tous les snapshots (avec `snapshot_date`). Permet « depuis quand ce nom ? », mais multiplie les lignes et complique chaque jointure.],
)

#decide(
  "6. SOURCE_HEALTH : rester en vue SQL ou passer dans dbt ?",
  [*Rester en vue SQL* (`sql/05_source_health.sql`). La surveillance de l'ingestion ne doit pas dépendre de dbt : si dbt plante, on veut quand même voir les retards.],
  [La passer en modèle dbt. Lignage complet et tests dbt, mais un dbt en panne aveugle aussi la surveillance.],
)

#decide(
  "7. staging lobby maintenant ou à l'étape 4 ?",
  [*Étape 4* (4.1). Les échantillons (tables `_SIM`) n'ont ni NEQ ni institutions visées : un staging bâti dessus serait à refaire avec les vraies données.],
  [Maintenant, sur les tables `_SIM`. Avance le travail, mais sur 10 mandats et des champs encore incertains.],
)

#valider

= Étape 3 : Résolution d'entités

*But :* une organisation réelle = une seule fiche. C'est la métrique du portfolio contre The Public Ledger.

#taches(
  tache("3.1 Liens par NEQ", "2 h", [SEAO × REQ joints par NEQ (cas simples, environ 91 %)]),
  tache("3.2 Repli par nom", "4 h", [Noms normalisés (« inc. », accents) + similarité dans Snowflake (`JAROWINKLER_SIMILARITY`)]),
  tache("3.3 Arbitrage LLM", "3 h", [Paires ambiguës seulement → LLM Azure, réponse structurée oui/non + raison]),
  tache("3.4 File de révision", "2 h", [Table des cas incertains, avec score et provenance]),
  tache("3.5 Métrique", "2 h", [« X fiches Public Ledger regroupées en Y organisations »]),
)

#exemple[
  The Public Ledger : *5 fiches* (« 9214-2025 Québec inc. », « 9214-2025 Québec inc. (Trimoz Technologies) », …). \
  veille-gouv : *1 organisation*, un seul NEQ, alias : Clic Santé, Trimoz Technologies.
]

#decision(
  "similarité de noms en SQL (dbt) ou en Python (Splink) ?",
  [*SQL dans dbt d'abord.* Reste dans la stack, suffisant pour le repli (environ 9 % des cas).],
  [Splink en Python. Plus puissant, mais un 2#super[e] outil à maintenir. À reconsidérer seulement si la précision du SQL est trop faible.],
)

#valider


= Étape 4 : Lobbying et liens

*But :* fermer la chaîne « lobbying → contrat » (ou « lobbying → projet de loi »).

#taches(
  tache("4.1 Staging lobbying", "2 h", [`stg_clq__mandats` : client, lobbyiste, institutions visées, objet, dates]),
  tache("4.2 Assemblée nationale", "2 h", [CSV projets de loi + étapes → `RAW`, puis staging]),
  tache("4.3 Références aux projets de loi", "3 h", [Expression régulière « projet de loi n° X », puis LLM pour les titres seulement]),
  tache("4.4 Objet mandat ↔ objet contrat", "4–6 h", [LLM : « ce mandat vise-t-il ce contrat ? » → oui/non + citation]),
  tache("4.5 Signaux", "2 h", [Contrat de gré à gré + mandat actif à la même date = signal à vérifier]),
)

#exemple[
  *Mandat* (2026-05-01 → 2026-12-31) : 9214-2025 Québec inc. veut « s'interconnecter aux plateformes du réseau public ». \
  *Contrat* (SEAO) : Santé Québec → 9214-2025 Québec inc., 49 M\$, gré à gré, « un seul contractant possible ». \
  → *Signal* : mandat actif + gré à gré + même institution.
]

#decision(
  "regex ou LLM pour trouver les projets de loi cités ?",
  [*Regex d'abord, LLM en repli.* La regex trouve « projet de loi n° 62 » gratuitement et sans erreur ; le LLM sert seulement quand le mandat cite un titre.],
  [LLM partout. Plus simple à coder, mais coûte plus et peut inventer un numéro.],
)


#valider

= Étape 5 : Publication (plus tard)

Pas découpée pour l'instant. Idée : un fil hebdomadaire en français, « qui a obtenu quoi cette semaine, et qui avait fait du lobbying pour ça ». On la détaille quand l'étape 3 est finie.

= Dans beads

#exemple[
  - 5 *epics* (une par étape), chacune avec ses tâches.
  - Dépendances : 1.3 bloquée par 1.2 ; 2.2 bloquée par 1.2 ; 4.4 bloquée par 3.1 (il faut les organisations unifiées).
  - `bd ready` affichera alors *seulement* la prochaine tâche faisable. Au départ : *1.1 Mise en place Snowflake*.
]
