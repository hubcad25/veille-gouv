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
| `/organisation/<NEQ>` | 3 chiffres, identité REQ, contrats (tri, export CSV, colonne « Lobbying avant »), mandats, principaux clients |
| `/organisme/<slug>` | 3 chiffres, montant par année (gré à gré), principaux fournisseurs, lobbying reçu, contrats récents |
| `/contrats` | liste filtrable (texte, années, montant, gré à gré), export CSV de tout le filtre |
| `/methode` | sources et vocabulaire |

## Données

- `src/lib/data.ts` est le seul point d'accès : les pages ne lisent jamais les JSON directement. Le jour où D1 remplace l'échantillon, seul ce fichier change.
- Échantillon : 347 entreprises (plus gros montants, noms connus, sociétés à numéro, tirage au hasard), leurs 150 contrats les plus récents, 120 plus gros organismes publics et leurs 150 contrats les plus récents.
- Lu avec le compte dbt (`VEILLE_GOUV_TRANSFORMER`) : le rôle loader n'a aucun droit sur `MARTS`. L'export de nuit vers D1 devra avoir son propre rôle en lecture seule.
- **Lobbying entièrement fictif** (`is_simulated = true`) : lobbyistes et cabinets inventés, institutions et dates calquées sur de vrais contrats, 25 % reliés par « nom similaire » pour tester l'affichage des liens probables. Aucune donnée du Carrefour Lobby (non autorisée).
- Organismes publics identifiés par leur nom (les identifiants SEAO ne sont pas stables). Surprise : un même ministère apparaît sous deux graphies qui ne diffèrent que par la casse (« Mobilité durable » / « mobilité durable ») ; deux pages pour l'instant, à fusionner lors de la résolution des acheteurs dans dbt.
