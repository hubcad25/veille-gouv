# Vision : rendre la plateforme utilisable « avec l'IA »

Statut : vision, rien de construit (2026-12-04).

## Contexte
- Outil citoyen gratuit : pas de clients payants, pas d'entreprises qui veulent un accès en direct.
- On n'héberge aucun LLM : c'est l'IA du citoyen (Claude, ChatGPT, etc., sur son propre abonnement) qui raisonne et résume.
- But : que ce soit transparent pour le citoyen d'utiliser les données à travers son IA.

## Choix
- **Serveur MCP distant et public** : le citoyen colle une URL comme connecteur dans son IA.
- **Pas d'API REST publique** ni de Snowflake Data Sharing : personne n'en a besoin.
- **Pas de requêtes live dans Snowflake** : chaque appel réveillerait un warehouse, donc coûterait de l'argent.
  - Un job de nuit exporte les `MARTS` en Parquet.
  - Le MCP (FastMCP en Python) interroge ces Parquet avec DuckDB.
- **Hébergement** : une seule petite VM (~5 $/mois, région Toronto : Fly.io ou DigitalOcean) qui sert le site et le MCP.
- **Pour les IA qui naviguent sans connecteur** : un `llms.txt` et des pages entité propres, avec une URL stable par NEQ ou par ministère.

## Questions cibles d'un citoyen
1. « Quelles sont les activités de Microsoft avec le gouvernement du Québec depuis 3 semaines ? Résumé concis. »
2. « Telle entreprise de lobbyisme travaille avec quelles entreprises ? »
3. « Le ministère des Transports travaille sur quoi dernièrement ? »

## Outils MCP envisagés
| Outil | Rôle | Question |
|---|---|---|
| `search_entity(name)` | Nom libre → NEQ et variantes de nom (outil clé : « Microsoft » = plusieurs entités) | toutes |
| `entity_activity(neq, since)` | Chronologie : contrats, mandats de lobbying, subventions | 1 |
| `lobbying_links(entity)` | Lobbyistes ↔ clients ↔ institutions visées | 2 |
| `ministry_activity(ministry, since)` | Contrats et lobbying reçus par un ministère | 3 |

Principe : les outils renvoient des faits datés avec leur source ; l'IA du citoyen fait le résumé.

## Prérequis
- Les `MARTS` qui alimentent ces outils n'existent pas encore : d'abord résolution nom → NEQ, puis tables d'activité par entité et par ministère.
