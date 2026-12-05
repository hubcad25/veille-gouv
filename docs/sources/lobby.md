# Source : Carrefour Lobby Québec (registre des lobbyistes)

Statut : chargement RAW écrit et testable en simulation (voir « Ingestion ») ; API non appelée en attendant l'autorisation. Toutes les observations techniques ci-dessous ont été **vérifiées** le 2026-10-06 par appels `curl`/`WebFetch` directs (voir commandes citées). Les points non vérifiés sont marqués **[hypothèse]**.

## 1. Accès, mise à jour, historique, licence

| Point | Constat | Source |
|---|---|---|
| URL publique | `https://www.carrefourlobby.quebec/recherche-mandats` (SPA Angular) | vérifié, `curl` sur la page |
| Domaine corporatif | `https://lobbyisme.quebec/` (site vitrine du Commissaire au lobbyisme), distinct de `carrefourlobby.quebec` (plateforme du registre) | vérifié |
| `robots.txt` carrefourlobby.quebec | `Allow: /` général, mais **`Disallow`** explicite sur les pages de détail et fiches : `/details-leo/`, `/details-loc/`, `/declaration-leo/`, `/declaration-loc/`, `/fiche-lobbyiste-introuvable/`, `/fiche-entreprise-introuvable/`, `/publique/carte-identite/lobbyiste/`, `/publique/carte-identite/entreprise/`, `/decision/` | vérifié (`curl https://www.carrefourlobby.quebec/robots.txt`) |
| Conditions d'utilisation | Art. 3.3 (via centre d'aide) : **interdiction explicite** d'utiliser « un robot, tout outil d'intelligence artificielle ou tout autre dispositif, mécanisme ou moyen automatisé d'extraction ». Réutilisation commerciale et extraction massive **interdites sans autorisation écrite préalable** de Lobbyisme Québec. Pas de licence ouverte ; contenu reproductible gratuitement seulement pour usage personnel non commercial avec mention de la source. | vérifié via `centredeservices.lobbyisme.quebec/portal/fr/kb/articles/conditions-d-utilisation-de-carrefour-lobby` (résumé WebFetch, à relire par un juriste) |
| Données ouvertes (donneesquebec.ca) | **Aucun jeu de données lobbyisme trouvé** sur donneesquebec.ca lors de la recherche web | recherche web, absence non garantie à 100 % — à revérifier directement sur le portail |
| API officielle documentée/publique | Aucune API publique **documentée** annoncée. **Mais** le frontend Angular appelle une API JSON interne non authentifiée pour la recherche publique (voir §5) | vérifié par inspection du bundle JS |
| Historique / ancien registre (avant 2022) | Carrefour Lobby Québec a remplacé l'ancien registre en ligne le 13 octobre 2022 (bascule officielle) ; les lobbyistes avaient jusqu'au 10 déc. 2022 (ou 13 jan. 2023 avec extension) pour migrer leurs dossiers. Les données ont été **migrées** vers la nouvelle plateforme. Accessibilité d'un **export brut de l'ancien registre** (pré-2022) : **non confirmée** — [hypothèse : probablement non disponible publiquement sous forme brute, seulement via les mandats migrés/affichés dans Carrefour Lobby] | recherche web (Blakes, articles juridiques) ; non vérifié directement sur le site |
| Fréquence de mise à jour | Mandats publiés en continu, horodatage `publishedDate` à la seconde près observé sur des mandats datés du jour même (2026-10-06) | vérifié (échantillon live) |

**Risque majeur à noter** : les conditions d'utilisation interdisent explicitement le scraping/l'extraction automatisée et la réutilisation commerciale sans autorisation écrite. Un pipeline d'ingestion automatisé pour un produit B2B payant est **en tension directe avec ces conditions**. À traiter avant tout développement : (a) demander une autorisation écrite au Commissaire au lobbyisme, ou (b) limiter l'usage à une veille interne non commercialisée en l'état, ou (c) valider juridiquement une interprétation plus souple (l'art. 3.3 vise peut-être surtout le prélèvement massif / la republication brute, pas la consultation automatisée à faible volume à des fins d'analyse). **Ne pas construire de pipeline de production avant clarification légale.**

## 2. Architecture technique observée

- Page `recherche-mandats` : coquille HTML statique + bundle Angular (`main.*.js`, `polyfills.*.js`, `runtime.*.js`) — **SPA pure**, aucune donnée dans le HTML initial.
- Le bundle JS contient en clair une **URL de base d'API** et une **clé d'abonnement Azure APIM** :
  - `baseURL: "https://be-prod-api.azure-api.net/api/clq"`
  - `OcpApimSubscriptionKey: "1f890884f0f44a918119d079665a5a15"` (clé publique côté client, utilisée par tous les visiteurs anonymes du site — pas un secret applicatif)
- Endpoints publics identifiés et **testés avec succès** (HTTP 200, `curl`, pas de navigateur) :
  - `POST /public-api/search` — recherche de mandats. Corps JSON : `{searchterms, entrepclient, neq, lobbyist, maxhits, institution, activeOnly, fromDate, toDate, dateType, source}`. `source` doit valoir `"all"` ou `"new"` (autres valeurs → `400 Source not valid`).
  - `POST /public-api/mandates/recent` — corps `{nextToken}`, pagination par jeton de continuation.
  - `GET /ed/catalogs/institutions` — catalogue des institutions visées (ministères, municipalités, organismes), ~2173 entrées retournées en un seul appel.
  - `GET /public-api/getmandate/{id}/{id2}` — **endpoint de détail existe** (décision, fiche complète) mais la **paire d'identifiants exacte n'a pas été résolue** par rétro-ingénierie statique du bundle minifié (plusieurs combinaisons de `collectiveSpaceId`/`mandateId`/`declarationNo` testées, toutes en erreur `400 Invalid request`). Nécessitera une capture réseau (DevTools/proxy) pour confirmer — non fait ici car hors périmètre (pas de navigateur Chrome utilisé).
  - Autres routes vues dans le code mais non testées : `/public-api/mandates/by-period`, `/public-api/mandates/compare`, `/public-api/config/warning-homepage-config`.
- **Aucune pagination par offset classique** vue côté recherche : `maxhits` + score de pertinence (type recherche plein texte/ElasticSearch — index nommés `mandats-nlc_prod2`, `mandats-nle_prod2`, suggérant un moteur type OpenSearch/Elasticsearch côté backend).

## 3. Schéma observé (via `/public-api/search`)

Champs retournés par item de résultat (voir échantillons dans `data/samples/lobby/`) :

| Champ | Type | Exemple | Notes |
|---|---|---|---|
| `id` | UUID | `1dfaeba7-64a6-4e94-92b6-f2f0b4a90a99` | identifiant du mandat/déclaration |
| `collectiveSpaceId` | UUID | `e83e6ce8-01fc-48e1-8ac4-2d6cde3cc127` | « espace collectif » = dossier client regroupant ses mandats |
| `declarationNo` / `declarationInitiale` / `mandateNo` | string | `2601835v1` / `2601835` / `2601835v1` | numéro de déclaration, `vN` = version |
| `lobbyType` / `mandateType` | enum | `LEO` / `nle`, `LOC` / `nlc` | **LOC** = lobbyiste-conseil ; **LEO** = lobbyiste d'entreprise ou d'organisation ; `nlc`/`nle`/`nlo` = sous-type de notice (conseil/entreprise/organisation) — **[hypothèse sur NLO]**, catégorie « organisation » pas observée dans l'échantillon mais probable par symétrie avec la loi |
| `lobbyistName` / `lobbyistId` | string / UUID | « Jean Polloni » / `27e156c7-...` | nom du lobbyiste (personne physique), présent pour LOC |
| `enterpriseName` | string | « 9407-4507 Québec inc. », « WINSTON HYDRO INC. » | nom du client/entreprise — **pas de NEQ visible dans la réponse de recherche** |
| `mandateSummary` | texte libre | — | description de l'objet du mandat, souvent multi-points |
| `fromDate` / `toDate` | datetime | — | période du mandat |
| `lastUpdate` / `publishedDate` | datetime ISO | — | fraîcheur |
| `status` | enum | `active`, `inactive` | |
| `isConfidential`, `hasSanctions`, `hasNotes` | bool | — | |
| `matched_queries`, `score` | — | — | artefacts moteur de recherche, pas des données métier |

Catalogue `/ed/catalogs/institutions` (référentiel séparé) : `institutionId`, `standardizedName`, `institutionName`, `type` (`Gouvernemental`, probablement aussi `Municipal`), `group`, `administrativeRegionName`, `mrcName`, `isSubjected`. Permet de normaliser les institutions visées par nom standardisé plutôt que texte libre.

**Champs attendus mais non confirmés dans l'échantillon public** (probablement disponibles seulement via la fiche détaillée `/getmandate/...`, non résolue) : NEQ du client, titulaires de charges publiques visés (noms, fonctions), montants/rémunération, historique des communications/interventions, pièces jointes. **[hypothèse]** — à confirmer en résolvant l'endpoint de détail.

## 4. Identifiants utilisables pour la liaison inter-sources

| Identifiant | Disponible où | Fiabilité pour liaison |
|---|---|---|
| **NEQ** | Le paramètre de recherche `neq` existe dans `/public-api/search` (testé, accepté, retourne `total/items` filtrés) → **le NEQ est bien un champ structuré côté backend**, mais il n'apparaît **pas** dans la réponse JSON de recherche elle-même (seulement `enterpriseName` en texte libre) | Fort si récupérable via la fiche détail (non confirmé) ; sinon il faut repasser par un matching nom d'entreprise ↔ REQ, moins fiable |
| **Nom de l'entreprise/client** (`enterpriseName`) | Toujours présent | Moyen — texte libre, variantes de graphie possibles, nécessite normalisation/fuzzy matching avant jointure au REQ |
| **Nom du lobbyiste** (`lobbyistName`, `lobbyistId` interne) | Présent pour les mandats LOC (lobbyiste-conseil) | Utile pour relier une personne à plusieurs mandats/clients dans le temps, et potentiellement à des contributions politiques (Élections Québec) par nom — homonymes à gérer |
| **Institutions visées** (`institutionName`/`institutionId` du catalogue) | Catalogue séparé avec identifiants stables | Bon pivot pour relier aux ministères/municipalités suivis dans SEAO ou le Journal des débats |
| **Titulaires de charge publique** (fonctionnaires/élus visés) | Non observé dans les champs publics retournés par la recherche ; probablement dans la fiche détail | **[hypothèse]** — si disponible, pivot précieux personne ↔ institution, à lier aux contributions politiques et contrats |

**Conclusion liaison** : le registre confirme structurellement l'existence d'un champ NEQ interrogeable, ce qui est une bonne nouvelle pour le pivot REQ évoqué dans le README. Mais tant que l'endpoint de détail n'est pas résolu, l'ingestion de production devra probablement s'appuyer sur le **nom d'entreprise + fuzzy matching** comme première passe, avec le NEQ comme raffinement si on parvient à l'extraire de la fiche détaillée (ou en soumettant une demande d'accès/API à Lobbyisme Québec).

## 5. Volume et qualité

- Recherche plein texte avec terme générique (`"*"`, `activeOnly:true`) → **`total: 24366`** mandats actuellement indexés (incluant vraisemblablement toutes les versions `vN` d'un même dossier) — vérifié en direct le 2026-10-06.
- Un article/billet antérieur citait ~4 796 mandats actifs à un moment donné (chiffre probablement daté, pré-2026, ne pas réutiliser comme actuel).
- Mandats publiés en flux continu (plusieurs publications le jour même observées).
- Qualité : champs structurés propres (dates ISO, enums `status`/`lobbyType`), mais `enterpriseName` en texte libre (variantes probables : raison sociale complète vs abrégée, plusieurs municipalités listées dans un seul champ pour les mandats de regroupement — vu dans l'échantillon « Municipalité de Saint-Esprit, Municipalité de Sainte-Julienne... »).

## 6. Pièges

1. **SPA + API JSON non documentée** : fonctionne aujourd'hui via clé APIM exposée côté client, mais c'est un détail d'implémentation non contractuel — peut changer sans préavis (rotation de clé, renommage d'endpoints, migration de plateforme comme en 2022).
2. **Conditions d'utilisation hostiles au scraping** (art. 3.3) — risque contractuel/légal, pas seulement technique. Voir §1.
3. **Endpoint de détail non résolu** : les champs les plus utiles pour la liaison (NEQ exact, titulaires de charge publique, montants) sont probablement dans `/public-api/getmandate/{a}/{b}`, pas dans `/public-api/search`. Il faudra une capture réseau (navigateur) pour trouver la bonne combinaison d'identifiants — non fait dans cette recherche (consigne : pas de navigateur Chrome).
4. **Versions multiples par dossier** (`v1`, `v2`, `v3`...) : le total de 24 366 mélange probablement des versions successives d'un même mandat ; il faudra dédupliquer sur `declarationInitiale`/`collectiveSpaceId` pour compter des mandats uniques.
5. **robots.txt interdit explicitement le crawl des pages de détail** (`/details-leo/`, `/details-loc/`, fiches lobbyiste/entreprise) — cohérent avec le risque légal, renforce qu'il faut éviter de crawler les pages HTML et plutôt viser une entente d'accès officielle si on va au-delà d'un usage ponctuel.
6. Pas de limite de débit observée pendant les quelques appels de test, mais aucun test de charge n'a été fait (volontairement, compte tenu du §1).

## 7. Effort estimé et recommandation

- **Faisabilité technique** : élevée. L'API JSON interne est simple (POST JSON, pas d'auth complexe), retourne des données structurées propres. Un connecteur Python (requests + clé APIM) pourrait tourner une recherche large (`searchterms:"*"`, pagination par `nextToken` ou balayage par lettre/plage de dates) en quelques jours de développement, **une fois l'endpoint de détail résolu**.
- **Effort réel dominant** : non technique — obtenir une clarification/autorisation du Commissaire au lobbyisme avant de bâtir un pipeline commercial, et résoudre l'endpoint de détail (nécessite une session DevTools/proxy, hors périmètre de cette recherche).
- **Recommandation** :
  1. Contacter Lobbyisme Québec pour clarifier si l'usage prévu (veille B2B avec revente d'accès) requiert une autorisation sous l'art. 3.3, avant d'investir dans le pipeline.
  2. En parallèle, résoudre l'endpoint `getmandate` via capture réseau pour confirmer la présence du NEQ et des titulaires de charge publique — ceci déterminera si le NEQ est réellement exploitable pour la liaison REQ sans fuzzy matching.
  3. Si autorisé, ingestion via l'API JSON interne (pas de scraping HTML) avec journalisation standard (statut, nb de lignes, fraîcheur) comme prévu dans les principes d'architecture du projet.

## Ingestion (RAW)

Construit sans appeler l'API : `scripts/clq_sync.py` lit des réponses enregistrées et les traite comme le snapshot du jour.

- **Lecteurs** : `--from-files <dossier>` (fait) ; `--api` = `read_api()`, qui lève `NotImplementedError` ; sa docstring décrit ce qu'il doit renvoyer (même forme que les fichiers).
- **Fichiers** : 1 réponse = 1 NDJSON (1 enregistrement par ligne, JSON tel que reçu) → gzip → `PUT` dans `@CLQ_FILES/clq/<date UTC>/` → `COPY INTO` → `INGESTION_LOG`, tout dans une transaction. Un snapshot déjà chargé ce jour-là → `SKIPPED`.
- **Tables** : `mandates/recent` et `search` → `RAW.CLQ_MANDATES` (colonne `endpoint`) ; catalogue → `RAW.CLQ_INSTITUTIONS`. Pas d'unification des champs (`clientDisplayName` vs `enterpriseName`, `displayNumber` vs `declarationNo`…) : étape 2.
- **`source_modified_utc`** = heure de l'appel (simulation : date de modification du fichier).
- **Simulation** : `--from-files` écrit dans les vraies tables, sous `clq_sim/<date>/`, avec `source = CLQ_SIM`. Le compte de service ne peut pas supprimer (RAW immuable) : les lignes d'échantillon sont retirées une seule fois, par l'admin, avant le premier vrai chargement (étape 3 ci-dessous). `CLQ_SIM` n'a pas de ligne de cadence dans `SOURCE_HEALTH`, donc ni retard ni carte dans `app/health.py`.

Lancer la simulation :

```bash
snow sql -f sql/07_clq.sql                      # une fois, connexion admin
uv run scripts/clq_sync.py --from-files data/samples/lobby --dry-run   # sans Snowflake
since=$(date -u +%Y-%m-%dT%H:%M:%S)
uv run scripts/clq_sync.py --from-files data/samples/lobby
uv run scripts/ingestion_checks.py --source CLQ_SIM --since "$since"
```

Activation une fois l'autorisation écrite obtenue :

1. Écrire `read_api()` dans `scripts/clq_sync.py` (identifiants et limites prévus par l'autorisation, pas la clé du site) ; tester `uv run scripts/clq_sync.py --api --dry-run`.
2. Décommenter `('CLQ', 1, 3)` dans `sql/05_source_health.sql`, puis `snow sql -f sql/05_source_health.sql` (admin).
3. Vider la simulation (admin) : `TRUNCATE TABLE RAW.CLQ_MANDATES; TRUNCATE TABLE RAW.CLQ_INSTITUTIONS;` et retirer `CLQ_SIM` de `RAW_TABLES` dans `scripts/ingestion_checks.py`. Les lignes `CLQ_SIM` de `INGESTION_LOG` restent (historique). Puis premier vrai chargement : `uv run scripts/clq_sync.py --api`, puis `uv run scripts/ingestion_checks.py --source CLQ --since <début>`.
4. `.github/workflows/clq_sync.yml` : décommenter le `schedule`, créer la variable de dépôt `CLQ_AUTHORIZED=true` (`gh variable set CLQ_AUTHORIZED --body true`).
5. Schéma `docs/architecture/clq.R` : `access` et zone `gha` en trait plein (`planned = FALSE`), re-rendre ; mettre à jour ce statut.
6. Optionnel (admin) : `REMOVE @RAW.CLQ_FILES/clq_sim/;`.

## Échantillon

3 petits fichiers JSON (résultats réels, requêtes de test uniques, volumétrie minimale) dans `data/samples/lobby/` :
- `recherche_hydro-quebec.json` — résultat de `/public-api/search` pour le terme « Hydro-Québec » (5 mandats).
- `mandats_recents.json` — résultat de `/public-api/mandates/recent` (5 mandats les plus récents).
- `catalogue_institutions_extrait.json` — 15 premières entrées du catalogue `/ed/catalogs/institutions` (catalogue complet ≈2173 entrées, tronqué ici pour rester un échantillon).
