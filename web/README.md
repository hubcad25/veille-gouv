# web : coquille de l'interface

Site statique Astro, prévu pour Cloudflare Pages (même plateforme que le futur MCP, `docs/vision_ia.md`). Interne pour l'instant. Choix de pages, de thème et de vocabulaire : `docs/focus_group_ui_2026-12-07.md`.

## Lancer

```sh
uv run scripts/web_sample.py   # échantillon des marts -> web/src/data/ (non versionné), ~1 min de warehouse
cd web && npm install
npm run dev                    # http://localhost:4321
npm run build && npm run preview
```

Astro est fixé à 7.3 : la 7.4 exige Node >= 22.23.4.

## Pages

| URL | Contenu |
|---|---|
| `/` | recherche (entreprise, NEQ, ancien nom, organisme public), côté client sur `search-index.json` |
| `/organisation/<NEQ>` ou `/organisation/nom-<nom normalisé>` | 3 chiffres, identité REQ, contrats (tri, export CSV, colonne « Lobbying avant », mention « rattaché par nom »), mandats, principaux clients ; sans NEQ (clé `NAME:`) : mention et pas de fiche REQ. Une organisation qui a aussi une page d'organisme (Hydro-Québec, Ville de Montréal) redirige vers `/organisme/<slug>#fournisseur` |
| `/organisme/<slug>` | une page par organisme acheteur (`buyer_organisation_key`) : 3 chiffres, noms publiés au SEAO (unités d'achat, graphies), montant par année, principaux fournisseurs, lobbying reçu, contrats récents (unité sous l'objet), section « Comme fournisseur » si l'organisme obtient aussi des contrats, identité REQ. Les anciens slugs (un par graphie SEAO) redirigent vers l'organisme |
| `/contrats` | liste filtrable (texte, organisme, années, montant min. et max., gré à gré), 50 par page, export CSV de tout le filtre |
| `/classements` | fournisseurs ou organismes publics classés par montant, nombre de contrats, part de gré à gré ; mêmes filtres ; calculé sur l'échantillon, donc indicatif |
| `/methode` | sources et vocabulaire |

## Données

- `src/lib/data.ts` est le seul point d'accès : les pages ne lisent jamais les JSON directement. Le jour où D1 remplace l'échantillon, seul ce fichier change.
- Échantillon : ~400 organisations (plus gros montants, noms connus, sociétés à numéro, tirage au hasard, 60 plus gros fournisseurs sans NEQ), leurs 150 contrats les plus récents, 120 plus gros organismes publics et leurs 150 contrats les plus récents.
- Lu avec le compte dbt (`VEILLE_GOUV_TRANSFORMER`) : le rôle loader n'a aucun droit sur `MARTS`. L'export de nuit vers D1 devra avoir son propre rôle en lecture seule.
- **Lobbying entièrement fictif** (`is_simulated = true`) : lobbyistes et cabinets inventés, institutions et dates calquées sur de vrais contrats, 25 % reliés par « nom similaire » pour tester l'affichage des liens probables. Aucune donnée du Carrefour Lobby (non autorisée).
- Organismes publics = organisations acheteuses de `dim_organisation` (étape 3.3), clé `buyer_organisation_key` : le MTMD (7 noms au SEAO) a une seule page, la Ville de Montréal regroupe 66 services et arrondissements. Le nom de l'unité (`buyer_name`) reste affiché sous chaque contrat et dans les exports. Filtres `?organisme=` : la clé ; un ancien lien avec un nom SEAO est converti vers son organisme.
- Fournisseurs : clé `NAME:` + nom normalisé (casse, accents, ponctuation) ; les contrats publiés sans NEQ mais rattachés à un NEQ par le nom (`match_method` autre que `neq`) portent la mention discrète « rattaché par nom » avec une infobulle sur la règle. Les anciens slugs `nom-…-2` (graphies séparées) n'existent plus.
