# Architecture

Schémas des flux de données, écrits en code (R + ggplot2) pour vivre dans git à côté de ce qu'ils décrivent.

## SEAO

![Flux SEAO](seao.png)

| Objet | Schéma | 1 ligne = … | Fabriqué à partir de | Par / quand |
|---|---|---|---|---|
| `SEAO_FILES` | RAW | pas une table : un dossier de **fichiers** (`seao/<date>/hebdo_*.ndjson.gz`), gardés pour toujours | `hebdo_*.json` de Données Québec, 1 release par ligne | `scripts/seao_sync.py`, GitHub Actions lun. + mar. |
| `SEAO_WEEKLY` | RAW | 1 release OCDS (JSON brut) + fichier d'origine + date de chargement | les fichiers de `SEAO_FILES` (`COPY INTO`) | `seao_sync.py` |
| `INGESTION_LOG` | RAW | 1 chargement : statut, lignes, empreinte du schéma, date source ; ou 1 `dbt build` complet (`source = DBT` : modèles construits, `PASS/WARN/ERROR/SKIP`, `ERROR` si un modèle ou un test échoue) | chaque exécution de `seao_sync.py` ; chaque `dbt build` sans `--select` | `seao_sync.py`, même transaction que le `COPY` ; hook `on-run-end` de dbt (`dbt/macros/log_dbt_run.sql`, droit `INSERT` seul : `sql/09_dbt_health.sql`) |
| `stg_seao__versions` | STAGING | 1 version distincte (`ocid`, `id`, contenu) + 1er et dernier fichier où elle apparaît | `SEAO_WEEKLY`, copies identiques retirées | dbt (vue), `dbt_build.yml` |
| `stg_seao__contrats` | STAGING | 1 dossier (`ocid`) dans son état actuel : acheteur, avis, mode d'adjudication, montants, dates, nombre de fournisseurs | `stg_seao__versions` : la version du dernier fichier, puis la plus récente par date (la `date` ne change pas lors des mises à jour) | dbt (vue), `dbt_build.yml` |
| `stg_seao__adjudications` | STAGING | 1 adjudication (`ocid` × `awards[].id`) : son fournisseur (toujours un seul) résolu en NEQ ou en clé de nom, son contrat (`awardID`) | `stg_seao__contrats` : `awards`, partie de même id (tout rôle), sinon NEQ tiré de l'id `FO-<NEQ>` | dbt (vue), `dbt_build.yml` |
| `stg_seao__fournisseurs` | STAGING | 1 fournisseur (NEQ valide, sinon nom normalisé) : nom, NEQ, adresse de son dossier le plus récent, nombre de dossiers et d'adjudications | `stg_seao__contrats` (`parties` au rôle `supplier`) + tous les fournisseurs de `stg_seao__adjudications` ; même clé (macro `seao_supplier_key`) | dbt (vue), `dbt_build.yml` |
| `int_organisation__name_matches` | STAGING (table) | 1 clé fournisseur SEAO → `organisation_key` résolue + `match_method` (`neq`, `name_exact`, `name_tiebreak_status`, `name_tiebreak_postal`, `other_name_postal`, `name_current_legal`, `name_merge`, `unmatched`), `req_candidate_count`, `is_tiebreak_conflict` ; 63 948 lignes | `stg_seao__fournisseurs` + `stg_seao__adjudications` (codes postaux, dates) + noms d'acheteurs de `stg_seao__contrats` + `stg_req__noms` + `stg_req__entreprises` + `int_req__postal_codes` + `int_seao__person_names`, macro `normalize_name` (voir « Résolution d'entités ») | dbt (table), `dbt_build.yml` |
| `person_first_names` | STAGING (seed) | 1 prénom courant (français, anglais), majuscules sans accents ; 255 lignes | `dbt/seeds/person_first_names.csv` (complète les prénoms lus dans les noms « NOM, Prénom » de SEAO) | dbt (`dbt build` / `dbt seed`) |
| `int_seao__person_names` | STAGING (table) | 1 nom normalisé de fournisseur SEAO sans NEQ qui ressemble à une personne + `person_rule` (`title`, `comma`, `first_name`), `person_spelling_count` ; 4 255 noms | `stg_seao__fournisseurs` + `person_first_names`, macro `normalize_name` (voir « Résolution d'entités », règle 5 : jamais fusionnées) | dbt (table), `dbt_build.yml` |
| `seao_buyer_parents` | STAGING (seed) | 1 correspondance manuelle : nom d'acheteur normalisé (`exact` ou `prefix` en mots entiers) → organisme parent (`parent_name`, `parent_neq` facultatif) + `source` ; 25 lignes | `dbt/seeds/seao_buyer_parents.csv` (directions, services, arrondissements, sigles ajoutés, ministères renommés) | dbt (`dbt build` / `dbt seed`) |
| `int_organisation__buyer_matches` | STAGING (table) | 1 nom d'acheteur SEAO → `organisation_key` (même espace de clés que les fournisseurs) + `match_method` (`seed_neq`, `name_exact`, `name_current_legal`, `supplier_resolution`, `name_merge`, `unmatched`), `parent_pattern` ; 2 094 noms → 1 844 organisations (dans `fct_contrat`) | `stg_seao__contrats` + `seao_buyer_parents` + `stg_req__noms` + `int_organisation__name_matches` (voir « Acheteurs ») | dbt (table), `dbt_build.yml` |
| `fct_contrat` | MARTS | 1 adjudication (`ocid` × `award_id`, clé `contract_key`) : fournisseur résolu (`organisation_key`, `match_method`, clé publiée `seao_supplier_key`), acheteur résolu (`buyer_organisation_key`, `buyer_match_method` ; `buyer_id`, `buyer_name` tels que publiés = unité d'achat), objet, montants de l'adjudication et du contrat (`amount`), `is_direct_award` (détail « Contrat de gré à gré »), `is_amount_outlier` ; 459 913 lignes | `stg_seao__adjudications` + `stg_seao__contrats` + `int_organisation__name_matches` + `int_organisation__buyer_matches` | dbt (table), `dbt_build.yml` |
| `dim_organisation` | MARTS | 1 organisation vue dans une source (`organisation_key` = NEQ, sinon `NAME:` + nom normalisé), fournisseur et/ou acheteur (`is_seao_supplier`, `is_seao_buyer`) : nom, `seao_key_count` (fiches fournisseur regroupées, 0 pour un acheteur seul), champs `seao_*`, `seao_buyer_*` (nom, nombre de noms et d'ids, adjudications, montant hors aberrants, dates) et `req_*` ; 60 852 lignes, dont 14 741 `NAME:`, 1 844 acheteurs (284 aussi fournisseurs). Pas encore le lobby | `stg_seao__fournisseurs` + `int_organisation__name_matches` + `fct_contrat` (rôle acheteur) + `stg_req__entreprises` (lobby à l'étape 4) | dbt (table), `dbt_build.yml` |
| Issue « Pipeline en échec : dbt build » | GitHub | 1 issue ouverte à la fois (commentée ensuite) si `dbt build` échoue (modèle ou test en erreur ; un `warn` ne compte pas) | sortie de `dbt build` (lignes ERROR / FAIL) | workflow `dbt_build.yml` : après chaque `SEAO sync` réussi, et lancé à la fin de `/req-update` ; un build à la fois |
| `SOURCE_HEALTH` | MARTS | 1 source : dernier chargement (UTC et heure de Montréal), retard vs cadence, volumes, dernier changement de schéma, erreurs, statut `OK` / `LATE` / `ERROR` | `INGESTION_LOG` ; la cadence attendue de chaque source est définie ici (lue par `ingestion_checks.py`) ; ligne `DBT` : cadence 7 j, alerte après 10, `ERROR` si le dernier build a échoué | vue SQL `sql/05_source_health.sql` (reste hors de dbt) |

## REQ

![Flux REQ](req.png)

| Objet | Schéma | 1 ligne = … | Fabriqué à partir de | Par / quand |
|---|---|---|---|---|
| `REQ_FILES` | RAW | pas une table : les 6 CSV compressés d'un snapshot (`req/<snapshot_date>/*.csv.gz`), gardés pour toujours | ZIP des données ouvertes, téléchargé dans Chrome | `scripts/req_load.py`, lancé par `/req-update` |
| `REQ_COMPANY` | RAW | 1 entreprise (NEQ) d'un snapshot : statut, forme juridique, activité, adresse du siège (37 colonnes brutes) | `Entreprise.csv` | `req_load.py`, les 6 tables dans une seule transaction |
| `REQ_NAME` | RAW | 1 nom (légal, autre nom, version anglaise) d'une entreprise, avec ses dates | `Nom.csv` | `req_load.py` |
| `REQ_ESTABLISHMENT` | RAW | 1 établissement d'une entreprise : adresse, activité | `Etablissements.csv` | `req_load.py` |
| `REQ_MERGER_SPLIT` | RAW | 1 lien de fusion ou scission entre deux NEQ | `FusionScissions.csv` | `req_load.py` |
| `REQ_CONTINUATION_TRANSFORMATION` | RAW | 1 changement de régime juridique | `ContinuationsTransformations.csv` | `req_load.py` |
| `REQ_CODE_VALUE` | RAW | 1 code → libellé (référence des champs codés) | `DomaineValeur.csv` | `req_load.py` |
| `stg_req__noms` | STAGING | 1 nom distinct d'une entreprise (nom, dénomination sociale, autre nom, version) : type, statut, dates, `is_current` | `REQ_NAME` du dernier snapshot, libellés par `REQ_CODE_VALUE` ; doublons exacts retirés, 1 ligne décalée réalignée | dbt (vue), `dbt_build.yml` |
| `stg_req__entreprises` | STAGING | 1 entreprise (NEQ) du dernier snapshot : statut, `is_active`, forme juridique, activité, employés, adresse, `legal_name` et `display_name` | `REQ_COMPANY` + `REQ_CODE_VALUE` + meilleur nom de `stg_req__noms` ; 1 ligne décalée réalignée | dbt (vue), `dbt_build.yml` |
| `int_req__postal_codes` | STAGING (table) | 1 NEQ × 1 code postal (sans espace) du dernier snapshot : siège (`address_line2..4`) et établissements (`LIGN2..4_ADR`), code pris en fin de ligne ; 2,1 M lignes, 2,0 M NEQ | `stg_req__entreprises` + `REQ_ESTABLISHMENT` | dbt (table), `dbt_build.yml` |
| `int_organisation__name_matches` | STAGING (table) | 1 clé fournisseur SEAO → organisation ; une fiche `NAME:` est rattachée à un NEQ par son **nom légal** s'il est le seul NEQ à porter cette clé, par départage quand plusieurs NEQ la portent (nom légal actuel + immatriculée, sinon code postal commun), ou par un **autre nom** d'un seul NEQ confirmé par un code postal commun | `stg_req__noms` + `stg_req__entreprises` + `int_req__postal_codes` + `stg_seao__fournisseurs`, macro `normalize_name` | dbt (table), `dbt_build.yml` |
| `int_organisation__buyer_matches` | STAGING (table) | 1 nom d'acheteur SEAO → organisation ; NEQ par nom légal d'un seul NEQ, ou par le seul NEQ qui le porte comme nom légal **actuel** (organismes publics « non immatriculés »), après le seed des organismes parents | `stg_req__noms` + `stg_seao__contrats` + `seao_buyer_parents` | dbt (table), `dbt_build.yml` |
| `dim_organisation` | MARTS | 1 organisation vue dans une source (fournisseur et/ou acheteur) ; champs `req_*` du dernier snapshot quand le NEQ y est (`is_in_req`), nuls sinon (215 NEQ SEAO absents du ZIP). Le REQ seul ne crée pas de ligne, sauf un NEQ trouvé par son nom (1 155 NEQ absents des fiches SEAO avec NEQ) | `stg_seao__fournisseurs` + `int_organisation__name_matches` + `stg_req__entreprises` | dbt (table), `dbt_build.yml` |
| `SOURCE_HEALTH` (ligne REQ) | MARTS | âge du snapshot et `unknown_neq_pct` : part des NEQ fournisseurs SEAO (90 derniers jours) absents du dernier snapshot | `INGESTION_LOG`, `SEAO_WEEKLY`, `REQ_COMPANY` | vue SQL ; recharger le REQ si > 2 % ou > 90 jours |
| Issue « REQ à jour : lancer /req-update » | GitHub | 1 issue ouverte à la fois (commentée ensuite) quand la ligne REQ est `LATE` | ligne REQ de `SOURCE_HEALTH` | `scripts/req_monitor.py`, workflow `req_monitor.yml` chaque jour ; fermée par `/req-update` |
| `REQ_API_RESPONSE` *(prévu)* | RAW | 1 appel à l'API REQ par NEQ : NEQ, JSON brut, `fetched_at_utc` ; ajout seulement, jamais modifié | API « dossier d'une entreprise par NEQ » du Registraire (accès à demander, rencontre à planifier) | `scripts/req_api_fetch.py`, GitHub Actions lun. + mar. après `seao_sync.py` ; 1 ligne `INGESTION_LOG` par exécution (`source = REQ_API`) |
| `stg_req__entreprises` *(prévu : ajout API)* | STAGING | + les NEQ absents du dernier ZIP, pris dans la réponse API la plus récente ; dès qu'un ZIP contient le NEQ, le ZIP l'emporte | `REQ_API_RESPONSE` | dbt (vue), étape 2 |

### Quand retélécharger le ZIP du REQ (prévu)

Le ZIP reste la base ; l'API ne comble que les NEQ fournisseurs SEAO absents du dernier ZIP (0 à 5 par semaine sur ~2 200 NEQ, juin–nov. 2026). Contrôles, du plus fort au plus faible :

1. **Nouveau ZIP publié** : `metadata_modified` du jeu de données sur Données Québec (API CKAN `package_show`, pas derrière Cloudflare) est plus récent que le dernier chargement REQ. Lu par `req_monitor.py`.
2. **Écart API ↔ ZIP** : chaque exécution de `req_api_fetch.py` interroge aussi ~20 NEQ témoins (fournisseurs SEAO actifs, tirés au hasard) ; si plus de 5 % ont un statut ou un nom différent du ZIP, le ZIP est périmé.
3. **Âge du snapshot** : plus de 90 jours (filet de sécurité, inchangé).

Les NEQ témoins servent aussi de **ping** : au moins un appel par exécution, même sans NEQ inconnu. `SOURCE_HEALTH` aura une ligne `REQ_API` (cadence 7 jours, alerte après 10). Le seuil `unknown_neq_pct` > 2 % devient un contrôle de l'API : au-delà, après les appels, l'API ne comble plus les trous.

## Carrefour Lobby (RAW prêt en simulation, API en attente d'autorisation)

![Flux Carrefour Lobby](clq.png)

RAW écrit et testable en simulation ; l'accès à l'API reste prévu (conditions d'utilisation, art. 3.3). Tables créées le 2026-12-05 (`sql/07_clq.sql`), chargées avec les échantillons.

| Objet | Schéma | 1 ligne = … | Fabriqué à partir de | Par / quand |
|---|---|---|---|---|
| `CLQ_FILES` | RAW | pas une table : 1 fichier NDJSON compressé par réponse d'API (`clq/<date>/mandates_recent_001.ndjson.gz`, `institutions.ndjson.gz`…), gardés pour toujours ; simulation sous `clq_sim/<date>/` | réponses de l'API, JSON tel que reçu | `scripts/clq_sync.py`, GitHub Actions chaque jour (désactivé tant que non autorisé) |
| `CLQ_MANDATES` | RAW | 1 mandat (une version, ex. `2600799v2`) en JSON brut + `endpoint` (`mandates/recent` ou `search`) + `snapshot_date` | `results` de `/mandates/recent`, `items` de `/search` ; noms de champs **différents** selon l'endpoint, unifiés en étape 2 | `clq_sync.py --api` ; d'ici là, échantillons via `--from-files` (`source = CLQ_SIM`), vidés à l'activation |
| `CLQ_INSTITUTIONS` | RAW | 1 institution du catalogue (JSON brut) + `snapshot_date` | `/ed/catalogs/institutions` | `clq_sync.py --api` ; d'ici là, échantillons via `--from-files` (`source = CLQ_SIM`), vidés à l'activation |
| `INGESTION_LOG` | RAW | 1 ligne par fichier, `source = CLQ` (ou `CLQ_SIM` en simulation), même transaction que les `COPY` | chaque exécution de `clq_sync.py` | `clq_sync.py` |
| `SOURCE_HEALTH` (ligne CLQ) | MARTS | cadence 1 jour, alerte après 3 ; ligne **commentée** jusqu'à l'activation ; `CLQ_SIM` n'y figure jamais | `INGESTION_LOG` | vue SQL `sql/05_source_health.sql` |

## Résolution d'entités (cas ①, ②, ③ et ⑤ construits, approché prévu)

![Résolution d'entités : 4 entreprises réelles](entites.png)

Avant l'étape 3, `dim_organisation` avait une fiche par NEQ, plus une fiche `NAME:<nom>` par fournisseur SEAO publié sans NEQ (19 906 fiches, 8 % des adjudications, 21,5 G$). L'étape 3 rattache les fiches `NAME:` à un NEQ : leurs adjudications rejoignent la fiche du NEQ. Modèle dbt `int_organisation__name_matches` (table dans STAGING, entre STAGING et MARTS : le rôle dbt ne crée que dans ces deux schémas), lu par `dim_organisation` et `fct_contrat` (`match_method` par adjudication).

**Normalisation** (macro `normalize_name`, même code sur SEAO et REQ) : majuscules, sans accents, points retirés, `&` → `ET`, autre ponctuation → espace, formes juridiques et articles retirés (`INC`, `LTEE`, `LTD`, `LIMITED`, `CORP`, `SENC`, `SENCRL`, `SEC`, `ENR`, `CIE`, `LLC`, `ULC`, `LE`, `LA`, `LES`, `L`, `THE`…). Les fiches `NAME:` sans lien sont regroupées par nom normalisé : clé `NAME:` + nom normalisé, nom affiché = graphie SEAO présente dans le plus de dossiers. Ex. 5 graphies d'Hydro-Québec → `NAME:HYDRO QUEBEC`.

1. **Exact, 1 NEQ** *(construit)* : la clé normalisée égale celle d'un seul NEQ du REQ, et c'est un nom légal (« Nom » ou « Dénomination sociale », actuel ou ancien) de ce NEQ : 2 724 fiches, 6 692 adjudications, 6,28 G$ (862 de ces NEQ n'avaient pas de fiche). Ex. WSP Canada.
   **Liens par « autre nom » exclus** : 847 fiches (0,65 G$) n'égalent qu'un « autre nom » d'un seul NEQ ; sur 40 tirées au hasard, environ un tiers étaient fausses (« Asana » → ancienne marque d'Aliments Ultima, radiée ; « Yvon Larouche » → un OBNL ; TomTec, Articulate, Bertec → entreprises individuelles homonymes). Reprises en 3.2c avec une confirmation par code postal (cas 3).
2. **Exact, plusieurs NEQ** *(construit, 3.2c)* : la clé est un nom (tous types) de 2 NEQ ou plus. D'abord `name_tiebreak_status` : un seul de ces NEQ l'a comme **nom légal actuel** et est **immatriculé** (651 fiches, 1 782 adj., 1,05 G$) ; sinon `name_tiebreak_postal` : un seul partage un **code postal** avec la fiche (203 fiches, 852 adj., 1,41 G$ ; Hydro-Québec, villes, cégeps sont « non immatriculés », donc trouvés par le code postal). Total 854 fiches, 2,46 G$ (enquête : 862). Ex. Hydro-Québec.
   **Désaccords** (49 fiches) : les deux règles donnent deux NEQ, presque toujours le même nom réimmatriculé sous un nouveau NEQ après radiation (le code postal pointe l'ancien). Tranché par les dates SEAO de la fiche (adjudications, sinon semaines vues) : le NEQ immatriculé avant la première et encore immatriculé, ou radié après la dernière (41 fiches ; BMT Canada 2026 → nouveau NEQ, Mosaic 3D 2011 → ancien). Si les deux ou aucun ne couvrent toute la période, pas de lien (8 fiches : Claude Miville, Takeda Canada, Centre Mont-Royal…) ; une fiche n'est pas coupée entre deux NEQ.
3. **Autre nom d'un seul NEQ + code postal** *(construit, 3.2c)* : `other_name_postal`, la clé n'égale qu'un « autre nom » d'un seul NEQ et un code postal SEAO égale un code postal REQ de ce NEQ ; statut actif non exigé (140 fiches, 281 adj., 0,24 G$ ; enquête : 149 / 0,32 G$, l'écart vient des consortiums exclus). Ex. CRT - L.A. Hébert.
4. **Approché** *(prévu)* : Jaro-Winkler ≥ 0,90, entreprises du Québec seulement, un seul candidat et un code postal commun (≈ 95 fiches, 0,12 G$, enquête 3.2b). Ex. une faute de frappe sur un autre nom de Stantec.
5. **Fusion `NAME:` ↔ `NAME:`** *(construit, 3.2e)* : `name_merge`, une fiche restée sans NEQ après les règles 1 à 3 rejoint une autre fiche sans NEQ quand elles ont un **code postal SEAO commun** et `JAROWINKLER_SIMILARITY` ≥ 95 sur les noms normalisés (jointure approchée bloquée par code postal : 195 paires avant les exclusions). **Pas de fusion de personnes** (correctif 3.2e, décision du 2026-12-09) : une lettre d'écart à la même adresse (même clinique, même immeuble) ne prouve rien pour une personne (« Michel Girard » / « Michèle Girard », « Georges Lapierre » / « Laperrière ») ; seules des entreprises et organisations fusionnent. Personnes = `int_seao__person_names` (4 255 noms) : aucun mot d'entreprise (INC, LTÉE, ENR, GROUPE, SERVICES, CONSTRUCTION, CENTRE, CLINIQUE, SOCIÉTÉ, ASSOCIATION, COOP, CANADA, DESIGN…) et un titre ou une profession (Honorable, Me, Dr, M.D., ing., CPA, LL.B., notaire, designer… : 494), le format « NOM, Prénom » (544) ou 2 à 4 mots commençant par un prénom connu (prénoms après la virgule des noms « NOM, Prénom » de SEAO + seed `person_first_names`, 255 prénoms courants : 3 217) ; une seule graphie suffit (dans le doute, pas de fusion). Consortiums et juges (« Honorable » : tous à l'adresse du palais de justice) exclus aussi. Paires rejetées : chaque nom a un mot de 4 lettres ou plus absent de l'autre (pas une faute : Jaro-Winkler < 85 avec chaque mot de l'autre, ni contenu dans l'autre nom sans espaces ; une autre unité : « Ville de Montréal - Service des finances » / « Service de police ») ; un nom ajoute seulement un pays (CANADA, USA, INTERNATIONAL… sauf après DE, DU, DES, OF : filiale, « Stemcell Technologies » / « … Canada Inc. », « Avmax Spares » / « … USA »). Clé gardée = la fiche avec le **plus d'adjudications**, à égalité le nom normalisé le plus petit (ordre alphabétique) : déterministe, change seulement si les comptes d'adjudications changent. **Pas d'enchaînement** : une fiche est un « pivot » si aucune de ses paires n'a plus d'adjudications ; une fiche rejoint sa paire la mieux classée qui est un pivot, sinon elle reste seule. Chaque fusion est donc une paire directe ≥ 95 avec la fiche gardée (A~B, B~C, A non~C, A en tête : C reste seule). 137 fiches fusionnées dans 120 (206 adj., 0,47 G$ ; groupes concernés 1 721 adj., 1,41 G$) ; 3.2b estimait −221 avant les rattachements de 3.2c et l'exclusion des juges. Première version (sans exclusion des personnes) : 182 fiches dans 165 ; le correctif retire 45 paires, toutes par règle, liste complète relue à la main : 36 personnes, 8 filiales par pays, 1 autre unité de la Ville de Montréal ; aucune paire restante rejetée à la main (douteuses gardées : « Lumos Clean Energy Advisors » / « … Value Advisors Inc », « Stinson ITS » / « Stinson STI », même adresse). Ex. « CANADIAN RESEARCH KNOWLEDGE NE TWORK » (9 adj., 432 M$) → `NAME:CANADIAN RESEARCH KNOWLEDGE NETWORK` (58 adj.). Un acheteur au nom d'une fiche fusionnée prend la clé gardée (`name_merge` dans `int_organisation__buyer_matches` ; aucun aujourd'hui).
6. **Pas de lien** quand rien ne confirme : un score élevé seul ne suffit pas (« Résidence Marie Veilleux » ≈ 0,94 avec « Résidence Marie Michelle »).

Codes postaux : SEAO = tous ceux de la fiche (`stg_seao__fournisseurs` + `stg_seao__adjudications`) ; REQ = `int_req__postal_codes` (siège + établissements). **Consortiums** (Consortium, Groupement, coentreprise, SEP, JV, « A / B », « A + B », « A inc. et B ») : jamais rattachés à une firme membre (ni par autre nom, ni par départage sur un nom non légal) ; seul leur propre NEQ (nom légal) compte. Ils deviendront une relation consortium → membre à l'étape 4.

Précision (échantillons aléatoires de 20 fiches jugées à la main, 3.2c) : `name_tiebreak_status` 20/20 ; `name_tiebreak_postal` 18/20 + 2 douteux (« Générale Électrique du Canada » → GE Santé Technologies Canada, « Teknika HBA » → Les Services EXP, qui l'a absorbée) ; `other_name_postal` 19/20 + 1 douteux (« Receveur général du Canada » → Agence du revenu du Canada). `name_merge` (3.2e) : 20/20 ; mais la liste complète contenait 36 paires de personnes (« Michel Girard » / « Michèle Girard », « Georges Laperrière » / « Georges Lapierre ») : correctif, personnes exclues, puis les 137 fiches restantes relues une à une.

Résultat : passe facile (3.2a) `dim_organisation` 63 948 → 60 186 lignes, fiches `NAME:` 19 906 → 15 282 ; puis 3.2c 60 186 → 59 485 lignes, fiches `NAME:` 15 282 → 14 288 (994 fiches rattachées, 2 915 adj., 2,70 G$ ; restent 15 965 clés SEAO non rattachées, 29 270 adjudications, 12,5 G$). `fct_contrat` inchangé (459 913 lignes, 352,7 G$). Puis 3.2e (fusion `NAME:` ↔ `NAME:`, avec le correctif sans personnes) : `dim_organisation` 61 034 → 60 897 lignes, fiches `NAME:` 14 923 → 14 786 (fournisseurs sans NEQ : 14 265 noms normalisés → 14 128 organisations ; restent 15 731 clés SEAO `unmatched`, 28 986 adjudications, 12,00 G$), `fct_contrat` inchangé (459 913 lignes, 352 736 693 328,27 $). Première version sans le correctif : 60 852 lignes, 14 741 fiches `NAME:`.

Exclus : consortiums sans NEQ propre, personnes, entreprises hors Québec (absentes du REQ). Un consortium inscrit au REQ (« Groupement de personnes », SEP) a son propre NEQ et est rattaché à celui-ci.

### Acheteurs (3.3, 2026-12-08)

Les acheteurs SEAO n'ont pas de NEQ et leur id (`OP-<n>`) change par unité d'achat : 3 304 ids pour 2 094 noms dans `fct_contrat`. Décision (2026-12-07, `docs/decisions.md`) : **acheteurs dans `dim_organisation`**, une ligne par entité avec rôles (`is_seao_buyer`, `is_seao_supplier`), pas de `dim_acheteur`. Modèle `int_organisation__buyer_matches` (1 nom d'acheteur → `organisation_key`), lu par `fct_contrat.buyer_organisation_key` ; `buyer_id` et `buyer_name` restent tels que publiés.

Règles, dans l'ordre (même espace de clés que les fournisseurs : Hydro-Québec acheteur et fournisseur = une ligne, NEQ 8811141181) :

1. **Organisme parent** (seed `dbt/seeds/seao_buyer_parents.csv`, 25 lignes, source de chaque ligne dans `source`) : le nom normalisé est remplacé par celui du parent. `exact`, sinon `prefix` en mots entiers (la ligne exacte gagne, puis le motif le plus long ; exclusions par lignes exactes : Ville de Montréal-Est, Montréal-Ouest). `parent_neq` seulement quand les règles du REQ ne trouvent pas le NEQ (autre nom : Revenu Québec, Loto-Québec, Parc olympique ; deux NEQ au même nom légal actuel : SAQ, Héma-Québec, on garde le NEQ 88 de l'organisme public). 157 noms, 100 013 adjudications, 135 G$. Ex. 7 noms du MTMD (dont « Ministère des Transports (…) », « MTQ - … », « CGER (Ministère des transports) ») → NEQ 8813812425 ; 66 services et arrondissements → Ville de Montréal ; 56 directions → SQI.
2. `name_exact` : nom légal d'un seul NEQ (règle des fournisseurs, 3.2a) ; 978 organisations, 197,6 G$. Les ministères renommés sont trouvés par leurs anciens noms légaux (MTQ → MTMD).
3. `name_current_legal` : plusieurs NEQ portent le nom, un seul l'a comme nom légal **actuel**, statut d'immatriculation non exigé (organismes publics « non immatriculés ») ; 156 organisations, 87,3 G$. Ex. Ville de Montréal : ancien NEQ 8811025574 (« La Cité de Montréal ») et actuel 8831854870 ; même chose pour la plupart des villes.
4. `supplier_resolution` : même nom qu'une fiche fournisseur `NAME:` rattachée par départage ou code postal (9 organisations, 1,8 G$ ; ex. Cégep de Jonquière).
5. `name_merge` (3.2e) : même nom qu'une fiche fournisseur `NAME:` fusionnée dans une autre (règle 5 des fournisseurs) : prend la clé `NAME:` gardée, pour que les deux rôles gardent une seule clé (aucun cas aujourd'hui).
6. Sinon `NAME:` + nom normalisé (696 organisations, 60,0 G$ : surtout des CISSS / CIUSSS).

La règle 3 s'applique aussi aux fiches fournisseurs dont le nom est un nom d'acheteur SEAO (`name_current_legal` dans `int_organisation__name_matches`, 26 fiches de villes, 23 NEQ), sinon « Ville de Montréal » fournisseur restait `NAME:` alors que l'acheteur avait son NEQ.

**Unité d'achat → parent, pas de colonne `parent_organisation_key`** : une direction, un service ou un arrondissement n'a pas de personnalité juridique ni de NEQ ; une ligne par unité aurait gonflé `dim_organisation` sans entité réelle, et l'étape 4 relie le lobbying aux institutions (ministère, ville), pas aux directions. L'unité reste lisible dans `fct_contrat.buyer_name`. **Non fusionnés** : les CISSS / CIUSSS dans Santé Québec (8879690699 les liste comme autres noms depuis 2024, mais les contrats antérieurs relèvent d'établissements alors distincts) ; les ministères fusionnés ou scindés sans ancien nom légal commun.

Résultat : acheteurs distincts 2 094 noms → 1 992 par `normalize_name` seul → **1 844 organisations**, dont 1 148 avec NEQ (292,8 G$ sur 352,7) ; MTMD = 1 acheteur (22 684 adj., 33,3 G$). `dim_organisation` 59 485 → 61 034 lignes (fournisseurs 59 485 → 59 474 par la règle 3 ; 1 560 acheteurs seuls). `fct_contrat` inchangé (459 913 lignes, 352,7 G$). Précision : 2 échantillons aléatoires de 20 liens jugés à la main, 20/20 (tous liens) et 20/20 (règles `name_current_legal` hors villes, `supplier_resolution`, `seed_neq`).

### Enquête 3.2b (2026-12-07)

Enquête seulement (SQL en lecture, aucun modèle changé). Base : les 15 282 fiches `NAME:` de `dim_organisation` après 3.2a, montants = somme de `fct_contrat.amount`. Codes postaux : SEAO = tous ceux de la fiche (`stg_seao__adjudications` + `stg_seao__fournisseurs`) ; REQ = siège (`stg_req__entreprises.address_line2..4`) + établissements (`RAW.REQ_ESTABLISHMENT.LIGN2..4_ADR`, dernier snapshot), code extrait en fin d'adresse.

**Catégories** (exclusives, attribuées dans cet ordre ; total 15 282 fiches, 32 185 adjudications, 15,24 G$) :

| # | Catégorie | Règle | Fiches | Adj. | G$ | Exemples |
|---|---|---|---|---|---|---|
| 1 | Plusieurs NEQ | clé = nom (tous types) de 2 NEQ ou plus | 1 484 | 4 001 | 5,25 | Epic (7 NEQ, 2,02 G$), Microsoft Corporation (0,61 G$), Ville de Longueuil |
| 2 | Autre nom d'un seul NEQ | clé = « autre nom » d'un seul NEQ (exclu en 3.2a) | 775 | 1 752 | 0,65 | CRT - L.A. Hébert Ltée, Produits médicaux Johnson & Johnson, Consortium Stantec - Tetra Tech |
| 3 | Organisme public | nom commence par Ministère, Ville, MRC, CISSS, Université, Cégep, Société de transport… | 178 | 334 | 0,22 | Ville de Montréal Service des finances, Ministère de la Sécurité publique, University of Toronto |
| 4 | Consortium | Consortium, Groupement, (Co)entreprise, SEP, JV, ou deux entreprises séparées par `/`, `+`, `\|`, « inc. et » | 412 | 536 | 1,79 | Société Conseil Groupe LGS / SAP (0,61 G$), Co-entreprise échangeur A-15/640 EBC-Demix, Groupement SNC-Lavalin/Stantec/HMM |
| 5 | Personne | « NOM, Prénom », titre (Me, Dr, Honorable) ou prénom connu, 2 à 4 mots, sans mot d'entreprise | 3 432 | 5 292 | 0,46 | Madeleine Dubé, « Cyrenne, Denis », Me Anick Hébert notaire en fidéicommis |
| 6 | Canada hors Québec | pays CAN, province ≠ QC | 2 135 | 6 336 | 2,24 | Canadian Research Knowledge Network, Viking Air, B. Braun |
| 7 | Hors Canada | autre pays | 3 777 | 9 021 | 2,72 | VMware International (IE), Unowhy (FR), Masabi LLC |
| 8 | Lieu inconnu | ni pays ni province | 848 | 1 327 | 0,25 | Min des Transports, Conduent, RStudio |
| 9 | Québec sans correspondance | province QC (ou code postal G, H, J) | 2 241 | 3 586 | 1,67 | Zimmer Biomet Canada (0,57 G$), Payette Englobe, Sièges Ducharme Intl.(1991) |

- Heuristiques vérifiées à la main : personnes 24/25 justes, consortiums 23/25. Les personnes sont sous-comptées : sur 40 fiches de la catégorie 9, ~25 sont des personnes, ~10 des entreprises (fautes, suffixes de lieu, divisions ; 254 fiches ont un suffixe « - … », « division » ou des parenthèses, 0,15 G$), ~5 autres (succession, fiducie, événement).
- Les catégories 1 et 2 contiennent aussi 374 personnes (homonymes d'entreprises individuelles) et 78 consortiums.

**Méthodes** (précision = liens jugés à la main sur un échantillon aléatoire : nom SEAO vs nom, activité et statut REQ) :

| Méthode | Règle testée | Rendement | Précision | Recommandation |
|---|---|---|---|---|
| a. Autre nom + code postal | cat. 2, un code postal SEAO = un code postal REQ du NEQ | 149 fiches, 0,32 G$ (540 des 775 ont un code postal SEAO) | 19/20 (1 douteux : « Big Kahuna » → Molson, radiée) | **Oui.** Statut actif non exigé : Téluq, cégeps, conseils de bande sont « non immatriculés », des radiées sont justes. Sans code postal : ≈ 1/3 faux (3.2a) |
| b1. Départage : nom légal actuel + immatriculée | cat. 1, un seul NEQ porte la clé comme nom légal actuel et est immatriculé | 678 fiches, 1,06 G$ | 20/20 (hors cas b2) | **Oui**, en premier |
| b2. Départage : code postal | cat. 1, un seul NEQ a un code postal commun | 362 fiches, 1,84 G$ (Microsoft, Ville de Longueuil, Roche, Hydro-Québec, STM) | 17/20 + 3 douteux (marque d'un autre NEQ : Equifax, Teknika HBA → EXP) | **Oui**, en second |
| b1 ∪ b2 | | 862 fiches, 2,46 G$ | 50 désaccords sur 178 : même nom réimmatriculé sous un nouveau NEQ après radiation (BMT Canada, Mosaic 3D, Claude Miville) ; le code postal pointe l'ancien NEQ | Désaccord : choisir selon la date d'adjudication vs dates REQ, sinon pas de lien. Epic (2,02 G$) reste `NAME:` |
| c. Jaro-Winkler | cat. 9, bloc = 1er mot, écart de longueur ≤ 8 ; 1 028 fiches ont un candidat ≥ 0,90 (0,43 G$) | 0,90–0,95 : 462 / 0,26 G$ ; 0,95–0,98 : 125 / 0,05 G$ ; ≥ 0,98 : 83 / 0,04 G$ (meilleur candidat unique) | sans code postal : 2/15, 9/15, 13/15 | Non sans confirmation |
| c + code postal | meilleur candidat unique et code postal commun | 0,90–0,95 : 28 ; 0,95–0,98 : 28 ; ≥ 0,98 : 39 (total 95 fiches, 0,12 G$) | 9/10, 10/10, 10/10 | **Oui, ≥ 0,90 + code postal + candidat unique**, faible rendement : basse priorité |
| d. via_consortium | consortium (tous types) dont le nom exact est au REQ | 78 fiches, 0,56 G$ : 38 (0,29 G$) ne trouvent que des NEQ de consortiums (SEP, souvent un par projet : « Consortium CIMA+/WSP (3603-23-FE02) ») ; 40 (0,28 G$) un « autre nom » d'une firme membre (REQ : 1 320 autres noms de consortiums sur 913 NEQ ; Dessau 82, Stantec 36, Englobe 17) | Jaro-Winkler sur la cat. 4 : ≈ 60 % (autre projet, autres partenaires) | Pas de fusion (un consortium n'est pas Stantec) : relation consortium → membre, à l'étape 4 |
| e. `NAME:` ↔ `NAME:` | même code postal SEAO et Jaro-Winkler ≥ 0,95, sans consortiums ni « Honorable » (juges à l'adresse du palais) | 231 paires, 420 fiches → 199 groupes (−221 fiches), 1,71 G$ concernés | ≥ 0,95 : 12/12 ; 0,90–0,95 : 8/12 ; 0,85–0,90 : surtout faux | **Oui, ≥ 0,95** |

**Reste `NAME:` par choix** : hors Québec non inscrits au REQ (cat. 6 à 8 : 6 760 fiches, 5,2 G$ ; une filiale inscrite est trouvée par b), personnes (le REQ ouvert n'a pas leur nom), organismes publics sans NEQ (rejoints par les acheteurs en 3.3 quand le nom est identique), consortiums sans NEQ propre, noms trop génériques (Epic : 7 NEQ sans code postal commun).

## Vocabulaire

- **Stage** (Snowflake) : un dossier de fichiers, comme un disque ; on y dépose les JSON avant de les lire. D'où le nom `SEAO_FILES`.
- **STAGING** (dbt) : un schéma de *tables* nettoyées. Même mot, aucun rapport.
- **RAW** : la preuve, jamais modifiée ; si un modèle a un bogue, on recalcule tout à partir d'ici.
- **STAGING** : une source à la fois, propre et typée. **MARTS** : ce que le site lit, sources reliées par NEQ.
- **Heures en UTC** : les colonnes `*_utc` sont en UTC. Pour l'heure de Montréal : `CONVERT_TIMEZONE('UTC', 'America/Toronto', loaded_at_utc)`.

## Règles

- **Source = `<flux>.R`**, jamais une image retouchée à la main. Le `.png` est généré et commité (GitHub l'affiche).
- **Un schéma par flux** (une source ou un pipeline), plus une vue d'ensemble quand il y en aura plusieurs.
- **Mis à jour dans le même commit** que le changement de pipeline ou de table (définition de terminé, `docs/decisions.md`).
- **Le schéma montre exactement ce qui existe et ce qui est prévu.** Tout ce qui est construit (table, script, vue, tableau de bord) y figure, avec ses flux réels.
- **Pas de numéros d'issue** (1.5b, 1.9…) : un schéma décrit le système, pas le backlog ; les noms sont ceux des fichiers et des objets réels.
- **Trait plein = construit, pointillé = prévu**, et rien d'autre : le style ne sert pas à nuancer. Pour une boîte ou un cadre, la colonne `planned` le décide ; pour une flèche, il est calculé (pointillé dès qu'un des deux bouts est prévu), donc on ne le règle jamais à la main.
- **Vérifier l'image** après chaque rendu : rien ne se chevauche, chaque flèche a sa pointe.
- **Une flèche suit les données** (de là où elles sont vers là où elles vont), pas « qui appelle qui ». Les étiquettes se lisent dans le sens de la flèche (« lu par », « COPY INTO »).
- Le détail des modèles dbt n'est pas dessiné ici : `dbt docs generate` produit le lignage automatiquement.

## Modifier un schéma

Dans `<flux>.R`, seuls trois tableaux changent : `zones` (cadres), `nodes` (boîtes, position x/y) et `edges` (flèches, points de passage). Puis :

Le code de dessin commun est dans `draw.R`.

```bash
Rscript docs/architecture/<flux>.R
```
