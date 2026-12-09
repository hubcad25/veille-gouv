# SEAO — Système électronique d'appel d'offres du Québec

Statut : **recherche terminée, recommandation : abandonner le scraper Playwright existant au profit des données ouvertes officielles.**

## 0. Résumé exécutif

Le SEAO publie depuis juin 2013 (couvrant les données depuis 2009) un jeu de **données ouvertes officiel** sur donnees.quebec.ca, sous licence **CC-BY 4.0**, mis à jour **chaque semaine** (fichiers `hebdo_*`) et chaque mois (`mensuel_*`), au format **JSON inspiré d'Open Contracting Data Standard (OCDS)**. Ce fichier contient à la fois les avis d'appel d'offres en cours, les adjudications et les contrats conclus, **avec le NEQ du fournisseur présent dans 91 % des cas** sur l'échantillon réel testé (6-12 oct. 2026, 3 862 parties-fournisseurs). C'est très largement suffisant pour la résolution d'entités par NEQ prévue dans `veille-gouv`.

Le scraper Playwright existant (`../veille-seao`) ne collecte que les avis **publiés/ouverts** (page `/toutes-categories`, `statIds=6`), télécharge des PDF non structurés et ne capture **aucun NEQ, aucun fournisseur, aucun montant de contrat** — il ne couvre donc pas du tout le cas d'usage « contrats octroyés » central à la valeur de veille-gouv. Les données ouvertes couvrent un périmètre strictement supérieur, pour un coût d'ingestion bien moindre (téléchargement HTTP + parsing JSON vs. navigateur headless + anti-bot).

## 1. Modes d'accès

| Mode | Détail | Vérifié |
|---|---|---|
| **Données ouvertes (recommandé)** | Jeu de données « Système électronique d'appel d'offres (SEAO) » sur [donneesquebec.ca](https://www.donneesquebec.ca/recherche/dataset/systeme-electronique-dappel-doffres-seao), téléchargement direct de fichiers JSON/XML (pas d'authentification), API CKAN (`/api/3/action/package_show?id=systeme-electronique-dappel-doffres-seao`) pour lister les ressources programmatiquement | Oui — téléchargé et parsé |
| **Scraping du site seao.gouv.qc.ca** | Scraper Playwright existant dans `../veille-seao` ; site 100 % rendu en JS, nécessite un navigateur headless | Oui — lu le code, non modifié |
| **API officielle** | Aucune API REST publique documentée pour consulter les avis/contrats individuellement (hors CKAN pour les métadonnées du jeu de données) | Vérifié par absence — rien trouvé en recherche web |
| **Téléchargement massif historique** | Fichiers annuels ZIP (XML) 2009-2024, fichiers mensuels/hebdomadaires JSON depuis mars 2021 | Oui — liste des 436 ressources récupérée via CKAN |

- **Fréquence de mise à jour** : hebdomadaire pour le format JSON courant (`hebdo_AAAAMMJJ_AAAAMMJJ.json`, p. ex. `hebdo_20260928_20261004.json` publié le 2026-10-05, soit **1 jour après la fin de la période couverte**) ; mensuelle en complément (`mensuel_*`). — Vérifié (liste des ressources CKAN, triées par date de création).
- **Historique disponible** : XML — contrats conclus depuis 2009 ; fichiers annuels jusqu'à « Mai 2024 » (dernière ressource XML vue), puis **le format XML semble abandonné au profit du JSON**. JSON — depuis mars 2021 (`mensuel_20210301_20210331.json`), jusqu'à aujourd'hui, en continu. — Vérifié.
- **Licence** : Creative Commons Attribution 4.0 (CC-BY), confirmée dans le payload JSON lui-même (`license: https://www.donneesquebec.ca/fr/licence/#cc-by`) et dans les métadonnées CKAN (`license_title: Attribution (CC-BY 4.0)`). Réutilisation commerciale permise avec attribution. — Vérifié.
- **Conditions d'utilisation** : FAQ officielle précise que les données appartiennent aux organismes publics qui les ont saisies ; le SCT (Secrétariat du Conseil du trésor) les diffuse. Anomalies à signaler à `donnees@sct.gouv.qc.ca`. — Vérifié (FAQ PDF téléchargée et lue).
- **robots.txt** : `seao.gouv.qc.ca/robots.txt` n'interdit rien (`Disallow:` vide) ; `donneesquebec.ca/robots.txt` interdit certains chemins de recherche paramétrés et impose `Crawl-Delay: 10`, mais pas les téléchargements de ressources (`/recherche/dataset/*/resource/*/download/*`). — Vérifié par requête directe.
- **Limites de débit** : aucune limite documentée pour le téléchargement des fichiers ouverts ; le site seao.gouv.qc.ca lui-même n'a pas de limite affichée mais est fortement rendu en JS (nécessite Playwright, coûteux en requêtes/compute).

## 2. Schéma détaillé

### 2.1 Format JSON (courant, OCDS-like) — recommandé

Structure : un objet `releases[]`, chaque élément étant un **« release »** OCDS représentant un événement (nouvel avis, mise à jour, adjudication, contrat, annulation...).

Champs observés sur l'échantillon réel (`hebdo_20260928_20261004.json`) :

| Champ | Type / exemple réel | Description |
|---|---|---|
| `ocid` | `ocds-ec9k95-1822825` | Identifiant de cas (regroupe tous les releases d'un même avis/contrat) |
| `id` | `20260930214050` | Identifiant du release (timestamp-like) |
| `date` | `2026-09-30T17:40:49-04:00` | Date de l'événement |
| `tag` | `["contract"]`, `["tender"]`, `["tenderUpdate"]`, `["awardUpdate"]`, `["contractUpdate"]`, `["contractTermination"]`, `["tenderCancellation"]` | Type d'événement — voir distribution ci-dessous |
| `parties[]` | — | Organismes/entreprises impliqués, avec `roles: ["buyer"]` ou `["supplier"]` |
| `parties[].name` | `"FIDEMA GROUPE CONSEILS INC."` | Nom (fournisseur ou acheteur) |
| `parties[].id` | `"FO-1142493551"` (fournisseur), `"OP-36393"` (organisme public) | ID interne SEAO — préfixe `FO-` = fournisseur, `OP-` = organisme public |
| `parties[].address` | rue, ville, région, code postal, pays | Adresse complète |
| `parties[].details.neq` | `"1142493551"` | **NEQ du fournisseur — clé de liaison REQ** |
| `parties[].details.municipal` | `"0"`/`"1"` | Indique un organisme municipal |
| `buyer` | `{name, id}` | Raccourci vers le party acheteur |
| `tender.id` | `"FID-2021-16"` | Numéro de référence de l'avis |
| `tender.title` | texte | Titre de l'avis |
| `tender.status` | `active`, `complete`, `cancelled` | Statut |
| `tender.procuringEntity` | `{name, id}` | Organisme donneur d'ouvrage |
| `tender.items[]` | code UNSPSC + description | Classification du bien/service |
| `tender.procurementMethod` | `open`, `direct`, `selective` | Mode d'adjudication |
| `tender.procurementMethodDetails` | `"Contrat de gré à gré"`, `"Avis d'appel d'offres"` | Détail |
| `tender.procurementMethodRationale` | texte | Justification (gré à gré) |
| `tender.tenderPeriod.{startDate,endDate,durationInDay}` | dates | Période de soumission |
| `tender.numberOfTenderers` | entier | Nombre de soumissionnaires |
| `tender.tenderers[]` | `{id, name}` | Liste des soumissionnaires (pas seulement l'adjudicataire) |
| `tender.documents[].url` | `https://seao.gouv.qc.ca/avis-resultat-recherche/consulter?ItemId=...` | **Lien direct vers l'avis détaillé sur seao.gouv.qc.ca (même ItemId que le scraper Playwright)** |
| `awards[]` | — | Adjudication(s) |
| `awards[].value.{amount,currency}` | `1986.59`, `CAD` | Montant adjugé |
| `awards[].suppliers[]` | `{id, name}` | Fournisseur(s) retenu(s) |
| `contracts[]` | — | Contrat(s) |
| `contracts[].value.{amount,currency}` | montant | Montant final du contrat |
| `contracts[].dateSigned` | date | Date de signature |
| `contracts[].status` | `active`, `terminated` | Statut |

Distribution des `tag` sur l'échantillon réel (4 775 releases, semaine du 2026-09-28 au 2026-10-04) :

| tag | count | signification |
|---|---|---|
| `tenderUpdate` | 2 963 | mise à jour d'un avis existant |
| `contractUpdate` | 1 055 | mise à jour d'un contrat |
| `contract` | 798 | nouveau contrat conclu |
| `tender` | 268 | nouvel avis publié |
| `awardUpdate` | 509 | mise à jour d'une adjudication |
| `contractTermination` | 175 | résiliation de contrat |
| `tenderCancellation` | 88 | annulation d'avis |

Note : un même `ocid` peut apparaître plusieurs fois (historique de mises à jour) — nécessite une logique de « dernier état connu » par `ocid`, comme tout flux OCDS.

**Constaté au chargement de l'historique (2026-12-04)** : le `id` d'un release n'est **pas** une version unique. Une même paire (`ocid`, `id`) revient dans plusieurs fichiers hebdo avec un contenu différent (21 229 cas sur les 59 premiers fichiers). Données Québec republie parfois un fichier corrigé **sous le même nom** (22 noms sur 319, p. ex. `hebdo_20220606_20220612` : 2 ressources, 6,6 Mo puis 9,4 Mo) : on ne garde que la plus récente (`last_modified`). Pour le dernier état : trier par `date` du release puis par fichier le plus récent, pas par `id`.

**Changement de format du 2024-06-10** (`hebdo_20240610_20240616`, constaté par l'empreinte de schéma) : plusieurs champs changent de nom, à fusionner en staging.

| Avant (2021 → 2024-06-09) | Après (2024-06-10 →) |
|---|---|
| `parties[].details.NEQ` | `parties[].details.neq` |
| `parties[].details.Municipal` | `parties[].details.municipal` |
| `awards[].value.totalamount` | `awards[].value.totalAmount` |
| `tender.tenderPeriod.durationInDays` | `tender.tenderPeriod.durationInDay` |
| `contracts[].implementation.transactions[]` | retiré |
| — | ajoutés : `contracts[].amendments[]`, `relatedProcesses[]`, `tender.lots[].contractPeriod`, `tender.procurementMethodRationale` |

Ex. : `COALESCE(details:neq, details:NEQ)`. Sans ça, le NEQ de tous les contrats d'avant juin 2024 serait vide.

**Limite connue de l'empreinte de schéma** : elle porte sur les champs *présents dans le fichier de la semaine*, pas sur le format officiel. Une semaine calme peut omettre un champ optionnel et donner une fausse alerte (ex. `hebdo_20251229_20260104`, Fêtes, 435 lignes, sans `tender.value`). Fréquence observée : environ 1 fois par an. Décision (2026-12-04) : accepter ces fausses alertes plutôt que bâtir un contrôle champ par champ (liste des chemins par fichier, alerte sur champ jamais vu ou disparition d'un champ habituel) ; à reconsidérer si elles deviennent fréquentes.

**Modélisation retenue pour l'étape 2** (même logique qu'OCDS : *releases* → *compiled release*) :
- Vrai doublon = même `ocid`, même `id` **et** même contenu (`HASH(data)`) : on n'en garde qu'un.
- `stg_seao__versions` : une ligne par version distincte (`ocid`, `id`, `HASH(data)`), avec le premier fichier où elle apparaît. Sert à montrer les changements (ex. montant corrigé de 26 100 $ à 22 600 $, `ocds-ec9k95-1582757`, hebdo du 2022-05-30).
- `stg_seao__contrats` : état actuel, une ligne par `ocid` : version vue dans le fichier le plus récent, puis `date` la plus récente (ordre inversé au staging, voir ci-dessous).
- Pas de snapshot dbt : `RAW` garde tous les fichiers, l'historique se recalcule à partir d'eux.

### 2.1 bis Constaté au staging (2026-12-06, `stg_seao__*`)

Sur 981 810 releases (295 fichiers hebdo, avril 2021 → novembre 2026) : 955 175 versions distinctes, 418 963 dossiers (`ocid`), 61 034 fournisseurs.

- **Copies identiques** : 26 635 releases republiées telles quelles dans un fichier plus récent (20 218 versions concernées). Retirées dans `stg_seao__versions`.
- **`id` + `date` ne datent pas le changement** : 121 297 paires (`ocid`, `id`) ont plusieurs contenus, **toujours avec la même `date`**. SEAO republie le même release avec le contenu à jour (avenant ajouté, montant changé, fournisseur ajouté, `tag` qui passe de `contract` à `tenderUpdate` puis `awardUpdate`). La `date` reste la date de publication d'origine. Seul le fichier indique ce qui est récent.
- **Décision : l'état actuel se prend dans le dernier fichier**, puis par `date`. Trier d'abord par `date` choisissait une version périmée pour 67 dossiers (ex. `ocds-ec9k95-20006270` : un release `tender` daté 2025-05-08, remplacé par des `tenderUpdate` datés 2024-07-08 dans des fichiers plus récents). Chaque `ocid` n'a qu'une version dans son dernier fichier : aucun ex aequo.
- **Retours en arrière** : 842 cas où une version A revient après une version B. On garde la dernière vue, donc A.
- **`id` non complété par des zéros** avant 2024 (`2022315125935` = 2022-03-15 12:59:35) : ne jamais trier les `id` comme du texte.
- **`date` change de notation** (`…Z` jusqu'à mi-2024, `…-04:00` ensuite). Certaines anciennes valeurs en `Z` sont en fait l'heure locale (4 h d'écart pour le même release). Gardées telles quelles, converties en UTC comme écrites.
- **Ordre des tableaux** : certaines versions ne diffèrent que par l'ordre de `parties` ou `bids`. Elles restent des versions distinctes (sans effet sur l'état actuel).
- **Releases `tender` vides** : 60 047 releases `tender` n'ont pas d'objet `tender` (juste l'acheteur). 7 901 dossiers ont un état actuel sans `tender` (titre vide).
- **Identifiant du fournisseur instable** : avant 2024-06-10, `FO-<n>` est un numéro interne qui change d'un dossier à l'autre (18 477 NEQ ont plusieurs `FO-`) ; ensuite c'est `FO-<NEQ>`. La clé de `stg_seao__fournisseurs` est donc le NEQ (10 chiffres), sinon le nom normalisé.
- **NEQ bidons** : `0`, `00000`, 9 ou 14 chiffres (personnes physiques, fournisseurs étrangers). Plusieurs personnes partagent l'id `FO-0`. NEQ mis à nul (valeur brute dans `neq_raw`). Fournisseurs : 42 403 avec NEQ, 18 631 sans.
- **Plusieurs noms par NEQ** (casse, ponctuation, changement de nom) : 17 439 fournisseurs, jusqu'à 77 noms (`GROUPE COLAS QUÉBEC INC.`). On garde le nom du dossier le plus récent.
- **Rôles combinés** : `["tenderer", "supplier"]` dans l'ancien format (7 742 parties). Filtre `array_contains`, pas `roles[0]`.
- **Montants aberrants** : contrat 6 G$ pour du papier hygiénique (STM, `ocds-ec9k95-20070723`, adjudication 26 778 $) ; 529 dossiers dont le contrat dépasse 100 fois l'adjudication, 173 l'inverse. Gardés tels quels (à signaler dans les marts). Devise : toujours `CAD` ou vide.
- **Dates bidon** : 3 dates de signature avant 2000, dont `0001-01-01`.
- **Libellés de mode d'adjudication** : apostrophes `'` et `’` mélangées (normalisées en `'`) ; « suite à » et « à la suite de » coexistent ; `procurementMethod` contredit parfois le détail (`selective` / « Contrat de gré à gré », 4 329 releases). Pour « gré à gré », se fier au détail.
- **Pays** : `CAN` et `CA` coexistent (199 fournisseurs en `CA`).
- **Vieux dossiers** : 66 969 dossiers ont une `date` d'avant 2021 (jusqu'à 2004) : ils sont republiés dans les fichiers depuis 2021.
- **NEQ fournisseurs absents du REQ** (tests dbt, 2026-12-07) : 206 des 42 403 NEQ valides (0,5 %) ne sont pas dans le dernier ZIP REQ (snapshot 2026-11-16). Surtout récents (dernier dossier en 2025 : 72, en 2026 : 84), mais aussi 50 vus pour la dernière fois en 2021–2024 (NEQ mal saisis ou radiés depuis longtemps ?). Test `relationships` en `warn` ; l'API REQ par NEQ comblera les trous récents. Aucun montant négatif, aucun doublon d'`ocid` ni de NEQ.

### 2.1 ter Constaté aux marts (2026-12-07, `stg_seao__adjudications`, `fct_contrat`, `dim_organisation`)

- **Grain de `fct_contrat` = 1 adjudication** (`ocid` × `awards[].id`) : chaque adjudication a **exactement un** fournisseur (`awards[].suppliers[]`, 458 482 sur 458 482), les `id` d'adjudication sont uniques dans un dossier, et chaque contrat pointe vers une seule adjudication (`contracts[].awardID`). C'est donc « dossier × fournisseur adjugé », découpé par lot quand un même fournisseur gagne plusieurs lots d'un dossier (12 893 paires dossier × fournisseur sur plusieurs lignes) : sommer par `organisation_key` pour les totaux.
- **Le fournisseur adjugé n'est pas toujours une partie « supplier »** : 42 047 adjudications (9 %) nomment un fournisseur absent de `parties` au rôle `supplier`. 9 887 sont listés seulement comme `tenderer` (autre rôle que `supplier`) ; 32 160 n'ont aucune partie avec cet `id` (dossiers de 2024-09 et plus). `stg_seao__fournisseurs` ne partait que des parties « supplier » : il inclut maintenant aussi tous les fournisseurs adjugés.
- **NEQ tiré de l'id `FO-`** : depuis le 2024-06-10, l'id est `FO-` + NEQ. Quand la partie existe, les 10 chiffres égalent toujours son NEQ (256 412 adjudications) ; quand elle manque (23 491 adjudications, 9 612 NEQ), on prend le NEQ dans l'id : 9 603 sont au REQ. Les anciens `FO-<n>` (4 à 9 chiffres) ne sont jamais des NEQ : clé sur le nom.
- **Même fournisseur listé deux fois** dans `parties` (même id, même rôle) : 34 996 dossiers, jusqu'à 24 fois. `supplier_count` de `stg_seao__contrats` compte ces doublons (il surestime) ; `fct_contrat` n'en dépend pas.
- **Fournisseur vide** : 2 adjudications ont `{"id": "FO-"}` sans nom (ex. `ocds-ec9k95-1594938`, 11,9 M$). Retirées.
- **Contrats orphelins** : 1 469 contrats (1,07 G$ sur 298,6 G$, 0,4 %) pointent vers une adjudication absente de l'état actuel (vieux dossiers, souvent sans adjudication du tout). Pas de fournisseur attribuable : hors de `fct_contrat`.
- **Gré à gré** : `is_direct_award` = détail `Contrat de gré à gré`. Tous les dossiers adjugés ont un détail (aucun nul). 221 645 adjudications sur 458 480 (48 %), 75,1 G$ sur 351,2 G$. Les autres détails (appel d'offres public ou sur invitation, achat regroupé, « Contrat relatif aux infrastructures de transport », « Appel d'offres public non publié au SEAO ») comptent comme non. Le code `procurementMethod` n'est pas utilisé (`selective` ou `open` avec « gré à gré » : 2 523 dossiers).
- **Montants** : `amount` = montant du contrat, sinon de l'adjudication (66 205 adjudications sans contrat, 5 334 sans aucun montant). 1 368 lignes ont un contrat et une adjudication à plus de 100 fois d'écart : gardées, marquées `is_amount_outlier`.
- **Acheteurs hors de `dim_organisation`** : 3 625 `buyer_id` (`OP-…`) pour 2 222 noms ; l'id désigne une unité d'achat (direction, centre d'acquisitions) et les noms changent (fusions Santé Québec). Gardés comme attributs de `fct_contrat` ; une dimension des organismes publics (à relier aux institutions du lobbyisme) reste à faire. Fait en 3.3 : voir 2.1 sexies.
- **NEQ inconnus du REQ** : 215 NEQ fournisseurs (206 + 9 venus des ids `FO-`) ne sont pas dans le dernier ZIP. Ils restent dans `dim_organisation` (`is_in_req = false`, champs `req_*` nuls, nom pris au SEAO).

### 2.1 quater Constaté à la résolution d'entités (2026-12-07, `int_organisation__name_matches`, passe facile)

- **Fournisseurs sans NEQ** : 19 906 clés `NAME:` (38 877 adjudications, 21,5 G$). Après normalisation (`normalize_name`), 17 540 noms distincts : les mêmes noms reviennent avec et sans accents, tirets, « inc. » (ex. 5 graphies d'Hydro-Québec, 3 de WSP Canada en plus de son NEQ).
- **Rattachées à un NEQ par nom légal exact** : 2 724 fiches, 6 692 adjudications, 6,28 G$. Les plus gros montants sont des **consortiums inscrits au REQ** avec leur propre NEQ (SEP, « Groupement de personnes » : « Réfection Pont Laviolette S.E.P. », « Consortium WSP / EXP ») et des fournisseurs étrangers de santé et de logiciels immatriculés au Québec (Sectra Canada, 1,1 G$ en 2 adjudications ; Somagen, Teleflex, Johnson & Johnson).
- **Noms qui désignent une division ou une adresse** (« WSP CANADA INC. - LAVAL », « Hydro-Québec VP Affaires publiques ») : aucune clé égale, laissés à l'étape suivante.
- **Restent sans NEQ** : 17 182 fiches regroupées en 15 282 organisations `NAME:` (32 185 adjudications, 15,2 G$) ; 1 791 de ces fiches ont plusieurs NEQ candidats (`req_candidate_count` > 1), à départager plus tard ; 847 autres n'égalent qu'un « autre nom » d'un seul NEQ et sont exclues à cause des faux positifs (environ 1/3 sur 40, `docs/sources/req.md`), à reprendre avec une confirmation (code postal).

### 2.1 quinquies Constaté au départage et à la confirmation par code postal (3.2c, 2026-12-07)

- **Codes postaux SEAO** : écrits avec ou sans espace, en minuscules (« J1S 2z3 »), parfois absents ou d'un autre pays ; normalisés (majuscules, sans espace, format A9A9A9) avant comparaison. Une fiche `NAME:` a souvent plusieurs codes (un par dossier : « Teknika HBA » en a 3, « Dessau inc. » 5) : un seul en commun avec le REQ suffit.
- **Rattachées en 3.2c** : 994 fiches `NAME:` (2 915 adjudications, 2,70 G$) : départage entre plusieurs NEQ 854 fiches (2,46 G$ ; Hydro-Québec 5 graphies, 0,15 G$), autre nom + code postal 140 fiches (0,24 G$ ; « CRT - L.A. Hébert Ltée », 0,11 G$ en 1 adjudication). Restent 14 288 organisations `NAME:` (29 270 adjudications, 12,5 G$).
- **Fusionnées entre elles en 3.2e** : fautes de frappe et suffixes (« Abbott medical Canda Co », « Intergra Canada », « CANADIAN RESEARCH KNOWLEDGE NE TWORK » : 9 adj., 432 M$, écrit avec une espace dans « NETWORK »). Même code postal SEAO + Jaro-Winkler ≥ 95, sans personnes ni filiales : 137 fiches fusionnées dans 120 (`name_merge` ; 182 dans 165 avant le correctif). Surprises : la même direction publiée sous plusieurs noms (« Ville de Montréal - Service de police » et « … Service des finances », même code postal), des numéros collés au nom (« Société de transport de Montréal 08 », « Denis Sheink_1 » / « _2 »), le même juge écrit de 2 ou 3 façons (exclus : tous les juges partagent l'adresse du palais de justice) ; des personnes différentes à la même adresse à une lettre près (« Michel Girard » / « Michèle Girard », même clinique : personnes exclues de la fusion) ; une filiale publiée sous le nom de la société mère à la même adresse (« Stemcell Technologies » / « Stemcell Technologies Canada Inc. », « Avmax Spares » / « Avmax Spares USA » : non fusionnées) ; 4 255 noms de fournisseurs sans NEQ ressemblent à des personnes (494 avec un titre, 544 au format « NOM, Prénom »).
- **Noms de marque ou de division** publiés au lieu du nom de l'entreprise (« Johnson & Johnson Medtech », « Restauration PremiereAction » = FirstOnSite, « Figurr Collectif d'Architectes » = Rubin & Rotman) : retrouvés quand le REQ les a comme autre nom et que le code postal concorde.
- **Consortiums** : jamais rattachés à une firme membre ; un consortium publié avec le nom légal de sa propre SEP est rattaché à celle-ci (« Consortium Genivar / Teknika HBA »).


### 2.1 sexies Constaté aux acheteurs (3.3, 2026-12-08, `int_organisation__buyer_matches`)

- **Ids instables** : 3 304 `buyer_id` (`OP-…`) pour 2 094 noms dans `fct_contrat` ; un même nom peut avoir 2 à 7 ids (Centre d'acquisitions gouvernementales : 4), et une organisation jusqu'à 99 ids (Ville de Montréal). L'id n'est pas utilisé comme clé.
- **Le nom désigne souvent l'unité d'achat** : « Ministère des Transports et de la Mobilité durable (Direction de l'administration des appels d'offres publics) », « Ville de Montréal - Arrondissement de Ville-Marie », « SQI-Direction immobilière Outaouais » (56 noms de la SQI, 66 de la Ville de Montréal). Ramenés à l'organisme parent par le seed `seao_buyer_parents`.
- **Graphies** : point final (« Hydro-Québec. », « Ville de Gatineau. »), espaces doubles, casse (« Mobilité » / « mobilité »), tiret long ; `normalize_name` seul regroupe 2 094 noms en 1 992.
- **Anciens noms** : « Ministère des Transports (…) », « MTQ - … », « CGER (Ministère des transports) » pour le MTMD ; « Ministère de la Sécurité publique » pour l'actuel Ministère de la Sécurité intérieure (même NEQ 8823588635 au REQ, le nom est aussi un ancien nom de Sécurité publique Canada).
- **Sigles ajoutés** : « Réseau de transport métropolitain (EXO) », « … (ARTM) », « … (SEPAQ) », « CIUSSS MCQ » : le nom normalisé ne correspond plus au REQ.
- **Organismes publics au REQ** : presque tous ont un NEQ (souvent 88…), « non immatriculé » ; les villes ont souvent 2 NEQ (ancien et actuel après les fusions de 2002), un seul porte le nom légal actuel. Les CISSS / CIUSSS sont devenus des autres noms de Santé Québec (8879690699) : non fusionnés.
- **Résultat** : 1 844 organisations acheteuses, dont 1 148 avec NEQ (292,8 G$ sur 352,7) ; 284 sont aussi fournisseurs (Hydro-Québec, CAG, SQI, MTMD, Ville de Montréal).

### 2.2 Format XML (historique, 2009 → mai 2024, apparemment discontinué)

Trois types de fichiers par période (mensuel) :
- `Avis_AAAAMMJJ_AAAAMMJJ.xml` — contrats conclus + info avis associée
- `Depenses_AAAAMMJJ_AAAAMMJJ.xml` — dépenses supplémentaires associées à un contrat
- `Contrats_AAAAMMJJ_AAAAMMJJ.xml` — information finale des contrats terminés
- Variantes `*Revisions_*` pour les corrections a posteriori

Champs clés section `<fournisseur>` : `NomOrganisation`, `Adresse1/2`, `Ville`, `Province`, `Pays`, `CodePostal`, **`Neq`** (« Numéro d'entreprise du Québec »), `Admissible` (0/1), `Conforme` (0/1), `Adjudicataire` (0/1), `MontantSoumis`, `MontantSoumisUnite` (code d'unité : $, $/année, $/km...), `MontantContrat`.

Champs section `<avis>` : `NumeroSEAO`, `Numero`, `Organisme`, `Municipal` (0/1), adresse, `Titre`, `Type` (codes 3/9/10/14/16/17 — appel d'offres public, gré à gré, invitation, infrastructures transport, etc.), `Nature` (1-8 : approvisionnement, services, construction, concession, vente...), `Precision`, `DatePublication`, `DateFermeture`, `DateSaisieOuverture`, `DateSaisieAdjudication`, `DateAdjudication`, `RegionLivraison` (liste de codes régions administratives QC), `UNSPSCPrincipale`, `Disposition` (code justifiant gré à gré/invitation, annexe C de la spec).

Source : spécification officielle « Format XML pour les données ouvertes du SEAO », SCT, mise à jour 2021-03-05 (téléchargée et lue intégralement).

### 2.3 Entités / relations (vision unifiée pour veille-gouv)

```
Organisme public (buyer / procuringEntity)
  — id interne "OP-xxxxx", nom, adresse, indicateur municipal
Avis (tender)
  — id SEAO (numéro+référence), titre, catégorie UNSPSC, dates, mode d'adjudication
  — 1 avis -> 1 organisme public (procuringEntity)
  — 1 avis -> N soumissionnaires (tenderers)
Adjudication (award)
  — montant, date, 1..N fournisseurs retenus
Contrat (contract)
  — montant final, date signature, statut (actif/résilié), dépenses supplémentaires
Fournisseur (party, role=supplier)
  — id interne "FO-xxxxx", nom, adresse, NEQ (clé de liaison REQ)
```

Le lien structurant pour veille-gouv est `parties[].details.neq` (fournisseurs) → **NEQ**, directement comparable aux NEQ du Registraire des entreprises du Québec (REQ) et, potentiellement, aux entités identifiées dans Carrefour Lobby Québec (si ce registre expose aussi un NEQ ou un nom d'entreprise fuzzy-matchable) et aux donateurs d'Élections Québec (via raison sociale, moins fiable sans NEQ).

## 3. Identifiants utilisables pour la liaison

| Identifiant | Présence | Couverture mesurée (échantillon réel) | Fiabilité pour liaison |
|---|---|---|---|
| **NEQ fournisseur** (`parties[].details.neq`) | Format JSON uniquement | **3 514 / 3 862 parties-fournisseurs = 91,0 %** sur la semaine du 2026-09-28 au 2026-10-04 (4 775 releases) | Excellente — identifiant déterministe, format numérique 10 chiffres, directement comparable au NEQ du REQ |
| Nom du fournisseur (`parties[].name`) | Toujours présent | 100 % | Bonne en repli (fuzzy matching), mais variantes de casse/ponctuation observées (ex. `"VILLE DE WESTMOUNT"` vs `"Ville de Forestville."`) |
| ID interne SEAO fournisseur (`FO-xxxxx`) | Toujours présent | 100 % | Utile pour dédupliquer *au sein* de SEAO seulement (stable dans le temps pour un même fournisseur), mais inutile pour lier à d'autres sources (pas un identifiant externe) |
| Adresse fournisseur | Quasi toujours présente | ~100 % quand fournisseur québécois | Utile comme signal secondaire de désambiguïsation |
| NEQ organisme public (buyer) | **Absent** — les organismes publics ont un id interne `OP-xxxxx`, pas de NEQ | n/a | Les organismes publics n'ont généralement pas de NEQ (ce sont des entités de droit public, pas des entreprises) ; liaison à faire par nom normalisé ou référentiel SCT des organismes |

**Cas où le NEQ est absent (9 %)** — observé sur l'échantillon réel : personnes physiques (ex. `"Francis Bruneault"`, consultants individuels), fournisseurs hors Québec (ex. `"AVIDITY SCIENCE LLC"`, USA), autres organismes publics agissant comme fournisseurs entre eux (ex. `"SOCIETE DE TRANSPORT DE MONTREAL (STM)"`, `"VILLE DE WESTMOUNT"`), associations/OBNL, et quelques entreprises québécoises apparemment mal saisies par l'organisme acheteur (ex. `"BENTLEY SYSTEMS INC."` — gap de qualité de saisie, pas structurel).

## 4. Volume et qualité

| Mesure | Valeur | Source |
|---|---|---|
| Taille fichier hebdomadaire JSON | ~19 Mo (4 775 releases) pour 1 semaine | Téléchargé et mesuré (`hebdo_20260928_20261004.json`) |
| Taille fichier mensuel JSON | ~68 Mo (`mensuel_20260901_20260930.json`, métadonnée CKAN `size`) | Vérifié via API CKAN |
| Volume annuel estimé | Grossièrement ~800 Mo/an de JSON brut (12 × fichier mensuel), en sachant qu'une bonne part est de la répétition (mises à jour successives d'un même `ocid`) | Estimation, non un décompte exact de contrats/an |
| Nombre de ressources publiées au total (jeu de données) | 436 (CKAN `package_show`) | Vérifié |
| Encodage | UTF-8 (JSON standard) ; XML — UTF-8 selon métadonnées CKAN (`relidi_confic_utf8: oui`) | Vérifié pour JSON (parsé sans erreur) |
| Doublons / révisions | Le flux est **append-only avec releases de mise à jour** (`tenderUpdate`, `contractUpdate`, `awardUpdate`) — un même avis/contrat (`ocid`) apparaît plusieurs fois dans le temps ; il faut matérialiser le « dernier état » par `ocid` pour obtenir une vue « contrats actuels » propre | Observé directement dans l'échantillon |
| Champs vides | Très peu de champs vides sur les champs obligatoires (nom, montant, dates) ; le NEQ est le champ le plus souvent manquant (9 %), pour des raisons structurelles documentées ci-dessus, pas une erreur de collecte | Observé |

## 5. Pièges identifiés

- **Rupture de format** : le format XML (historique, depuis 2009) semble abandonné au profit du JSON/OCDS depuis ~2021-2024 (dernière ressource XML vue : « Mai 2024 »). Un pipeline d'ingestion long terme doit gérer **deux schémas différents** selon la période couverte (XML plat avant ~2021-2024, JSON OCDS avec releases/événements après).
- **Flux d'événements, pas de table d'état** : le JSON est un flux de « releases » OCDS (append-only), pas une table de contrats à l'état courant — il faut reconstruire l'état courant par `ocid` (garder le dernier release pertinent par type), sinon on double-compte ou on rate des annulations/résiliations.
- **NEQ absent pour ~9 % des fournisseurs**, pour des raisons variées (personnes physiques sans NEQ, fournisseurs hors Québec, organismes publics comme fournisseurs, saisie incomplète par l'organisme acheteur) — prévoir un repli vers fuzzy matching sur nom+adresse pour ces cas, avec score de confiance réduit.
- **Le scraper Playwright existant ne couvre pas du tout les contrats octroyés** : il s'arrête à la liste des avis publiés/ouverts (`statIds=6`) et télécharge des PDF d'avis non structurés (devis, bordereaux) — ces PDF ne contiennent typiquement pas le nom de l'adjudicataire final puisqu'il n'est pas encore connu au moment de la publication de l'avis. Utiliser ce scraper pour la valeur « lien fournisseur ↔ contrat » serait une impasse.
- **Montants** : séparateur décimal `.` (JSON = nombre natif, pas de souci) ; en XML, le séparateur décimal était explicitement documenté comme `.` également (attention si réutilisation de code pensé pour du CSV européen à virgule).
- **Pas d'API temps réel** pour interroger un avis individuel par ID — seul le téléchargement des fichiers périodiques (hebdo/mensuel) est pris en charge pour les données ouvertes ; pour le détail humain-lisible d'un avis (documents d'appel d'offres, PDF), il faut retourner au site seao.gouv.qc.ca via l'URL `tender.documents[].url` (même `ItemId` que celui utilisé par le scraper Playwright — donc les deux sources sont liables entre elles si on veut un jour les PDF).

## 6. Effort estimé et approche recommandée

**Recommandation : ingérer directement les données ouvertes JSON (OCDS), abandonner le scraper Playwright pour la finalité « contrats octroyés + liaison fournisseur ».**

Approche :
1. Pipeline de téléchargement hebdomadaire des fichiers `hebdo_AAAAMMJJ_AAAAMMJJ.json` via l'API CKAN `package_show` (lister les ressources, filtrer les nouvelles depuis le dernier run) — **pas besoin de Playwright, HTTP simple**.
2. Parsing JSON → table de releases brute (append-only, pour traçabilité/historique) + vue matérialisée « dernier état par `ocid` » pour les cas d'usage applicatifs.
3. Extraction `parties[].details.neq` comme clé de liaison primaire vers REQ ; repli fuzzy (nom+adresse) avec score de confiance réduit pour les ~9 % sans NEQ.
4. Rattrapage de l'historique : télécharger les fichiers mensuels JSON depuis mars 2021 (379 ressources, ~quelques Go au total) pour la profondeur historique moderne ; évaluer séparément si l'historique XML (2009-2021) vaut l'effort d'un parseur dédié (probablement oui pour une vue long terme, mais priorité secondaire).
5. Le scraper Playwright (`../veille-seao`) peut être conservé séparément, hors scope de ce rapport de liaison, uniquement s'il existe un besoin produit de suivre les avis ouverts en temps quasi réel pour alerter un client avant l'adjudication (cas d'usage différent de la liaison d'entités) — mais même pour ce cas, le flux JSON hebdomadaire contient déjà les `tag: ["tender"]` récents avec un délai d'au plus quelques jours.

**Effort estimé** : 2-4 jours pour un pipeline d'ingestion robuste (téléchargement incrémental, parsing OCDS, matérialisation par `ocid`, mapping NEQ) — nettement moins que maintenir/étendre le scraper Playwright, qui aurait de toute façon dû être complété par un scraping des pages d'adjudication/résultats pour obtenir les fournisseurs (fonctionnalité absente aujourd'hui).

## 7. Sources citées

- Jeu de données officiel : https://www.donneesquebec.ca/recherche/dataset/systeme-electronique-dappel-doffres-seao
- FAQ données ouvertes SEAO (PDF, lu intégralement) : https://www.donneesquebec.ca/recherche/dataset/d23b2e02-085d-43e5-9e6e-e1d558ebfdd5/resource/e9589860-8f09-42f1-b5b4-fd3870ee4703/download/faqseao.pdf
- Spécification format XML (PDF, lue intégralement) : https://pab.donneesquebec.ca/recherche/dataset/d23b2e02-085d-43e5-9e6e-e1d558ebfdd5/resource/af41596c-b07f-4664-82c8-577e1ef9a6f3/download/seao-specificationsxml-donneesouvertes-20210305.pdf
- Licence CC-BY Québec : https://www.donneesquebec.ca/fr/licence/#cc-by
- API CKAN du jeu de données : https://www.donneesquebec.ca/api/3/action/package_show?id=systeme-electronique-dappel-doffres-seao
- Échantillon réel analysé : `hebdo_20260928_20261004.json` (téléchargé le 2026-10-06) : https://www.donneesquebec.ca/recherche/dataset/d23b2e02-085d-43e5-9e6e-e1d558ebfdd5/resource/048e71e2-e17d-46bc-b5a6-096b00aa9ca0/download/hebdo_20260928_20261004.json
- robots.txt : https://seao.gouv.qc.ca/robots.txt, https://www.donneesquebec.ca/robots.txt

## 8. Échantillon fourni

`data/samples/seao/hebdo_sample_20260928_20261004.json` — extrait des 80 premiers releases du fichier hebdomadaire réel du 2026-09-28 au 2026-10-04 (272 Ko), conservant la structure OCDS complète (avis, adjudications, contrats, fournisseurs avec NEQ). Les constats de couverture du NEQ (section 3) sont basés sur l'analyse du fichier complet (4 775 releases, 19 Mo), pas seulement cet extrait.
