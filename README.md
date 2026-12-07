# veille-gouv

Qui fait affaire avec l'État québécois, et qui tente d'influencer ses décisions ? Un outil citoyen, gratuit, construit uniquement à partir de sources officielles.

La valeur est dans les **liens entre sources** : une même organisation suivie à travers les contrats publics, le lobbying et les décisions gouvernementales.

## Sources

| Source | Contenu | Clé de liaison |
|---|---|---|
| SEAO | contrats publics, avis, modifications | NEQ du fournisseur |
| Registre des entreprises (REQ) | entreprises, noms, établissements | NEQ |
| Carrefour Lobby Québec | mandats de lobbying | nom, puis NEQ |
| Assemblée nationale | projets de loi, mandats de commissions | numéro de projet de loi |

## Stack

- **Ingestion** : Python → Snowflake (ELT)
- **Transformation** : dbt
- **Résolution d'entités** : identifiants (NEQ) d'abord, appariement approximatif ensuite, LLM pour les cas ambigus
- **LLM** : extraction structurée et résumés avec citations vers la source

## Principes

- Chaque affirmation générée cite sa source ; une affirmation sans citation est rejetée.
- Chaque lien entre entités garde son score de confiance et sa provenance.
- Chaque exécution d'ingestion est journalisée (statut, lignes, schéma, fraîcheur).

## Documentation

- [`docs/decisions.md`](docs/decisions.md) : positionnement, décisions, questions ouvertes
- [`docs/exploration.md`](docs/exploration.md) : premières explorations et projets existants
- [`docs/sources/`](docs/sources/) : fiche détaillée par source
- [`docs/architecture/`](docs/architecture/) : schémas des flux de données (R + ggplot2)
- `uv run app/health.py` : tableau de bord local de la santé des pipelines (temporaire, avant la page /statut)
- [`web/`](web/README.md) : coquille de l'interface (Astro), échantillon réel des marts + lobbying fictif
- [`docs/focus_group_ui_2026-12-07.md`](docs/focus_group_ui_2026-12-07.md) : focus group simulé (pages, thème, vocabulaire)
