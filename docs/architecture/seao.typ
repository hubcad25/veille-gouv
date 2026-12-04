#set page(paper: "us-letter", flipped: true, margin: (x: 1.5cm, y: 1.3cm), numbering: "1")
#set text(font: "Noto Sans", size: 9.5pt, lang: "fr")
#show heading.where(level: 1): it => block(above: 1em, below: 0.6em, text(size: 15pt, fill: rgb("#1d4ed8"), it))
#show raw: set text(font: "DejaVu Sans Mono", size: 8.5pt)
#let note(fill, stroke, title, body) = block(width: 100%, fill: fill, stroke: (left: 3pt + stroke), inset: 8pt, radius: 3pt,
  [#text(weight: "bold", fill: stroke, title) \ #body])

#text(size: 20pt, weight: "bold")[SEAO : d'où viennent les données et où elles vont]
#v(-0.5em)
#text(fill: rgb("#64748b"))[Source : `docs/architecture/seao.dot` · trait plein = construit (étape 1) · pointillé = prévu (étapes 2+)]

#align(center, image("seao.svg", width: 100%, height: 16.8cm, fit: "contain"))

#set page(flipped: true)

= Chaque table : où, à partir de quoi, par qui

#table(
  columns: (auto, auto, 1fr, 1fr, auto), stroke: 0.4pt + rgb("#cbd5e1"), inset: 4pt,
  fill: (_, y) => if y == 0 { rgb("#e2e8f0") },
  [*Objet*], [*Schéma*], [*Contenu (1 ligne = …)*], [*Fabriqué à partir de*], [*Par / quand*],
  [`SEAO_FILES`], [RAW], [Pas une table : un dossier de *fichiers* (`seao/<date>/hebdo_*.ndjson.gz`), gardés pour toujours], [`hebdo_*.json` de Données Québec, converti en 1 release par ligne], [`seao_sync.py`, GitHub Actions lun.+mar.],
  [`SEAO_WEEKLY`], [RAW], [1 release OCDS (JSON brut) + fichier d'origine + date de chargement], [les fichiers du stage (`COPY INTO`)], [`seao_sync.py`],
  [`INGESTION_LOG`], [RAW], [1 chargement : statut, nb de lignes, empreinte du schéma, date source], [chaque exécution de `seao_sync.py`], [`seao_sync.py`, même transaction que le `COPY`],
  [`stg_seao__versions`], [STAGING], [1 version distincte (`ocid`, `id`, contenu) + 1#super[er] fichier où elle apparaît], [`SEAO_WEEKLY`, copies identiques retirées], [dbt, après l'ingestion (étape 2)],
  [`stg_seao__contrats`], [STAGING], [1 dossier (`ocid`) dans son état actuel, colonnes typées], [`stg_seao__versions` : la plus récente par date, puis par fichier], [dbt (étape 2)],
  [`stg_seao__fournisseurs`], [STAGING], [1 fournisseur : nom, NEQ, adresse], [`SEAO_WEEKLY` (`parties` avec rôle `supplier`)], [dbt (étape 2)],
  [`fct_contrat`], [MARTS], [1 contrat : qui, quoi, combien, gré à gré oui/non], [`stg_seao__contrats`], [dbt (étape 2)],
  [`dim_organisation`], [MARTS], [1 organisation (NEQ), toutes sources réunies], [`stg_seao__fournisseurs` + REQ + RENA + lobby], [dbt (étapes 2–3)],
  [`SOURCE_HEALTH`], [à décider (surveillance)], [1 source : dernier chargement, retard, volumes, changements de schéma], [`INGESTION_LOG` (+ résultats dbt à l'étape 2)], [vue SQL (1.9)],
)

#grid(columns: (1fr,), gutter: 8pt,
  note(rgb("#fef9c3"), rgb("#a16207"), "« Stage » ≠ « STAGING »", [
    - *Stage* (Snowflake) : un dossier de fichiers, comme un disque. On y dépose les JSON avant de les lire.
    - *STAGING* (dbt) : un schéma de *tables* nettoyées.
    - Même mot, deux choses sans rapport : d'où le nom `SEAO_FILES` pour le stage (renommé le 2026-12-04). `STAGING` reste, c'est le nom standard dbt.
  ]),
  note(rgb("#f1f5f9"), rgb("#475569"), "Pourquoi trois schémas", [
    - *RAW* : la preuve. Jamais modifié ; si un modèle a un bogue, on recalcule tout à partir d'ici.
    - *STAGING* : une source à la fois, propre et typée. Pas encore de liens entre sources.
    - *MARTS* : ce que le site lit. Les sources sont reliées (par NEQ).
  ]),
)
