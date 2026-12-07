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
  - Un job de nuit pousse les `MARTS` dans Cloudflare D1 (SQLite).
  - Le MCP tourne sur Cloudflare Workers (TypeScript, MCP distant supporté nativement) et interroge D1.
- **Hébergement : 0 $**, offre gratuite Cloudflare (D1 : 5 Go ; Workers : 100 000 requêtes/jour, pas de mise en veille).
  - Contrainte : le MCP s'écrit en TypeScript, pas en Python.
  - Si on dépasse les quotas : Workers payant (~5 $ US/mois).
- Alternatives écartées : VM à ~5 $/mois (Fly.io, DigitalOcean), Hugging Face Spaces + Gradio (gratuit, Python, mais mise en veille après 48 h), Oracle Cloud Always Free (carte de crédit, comptes inactifs supprimés).
- **Pour les IA qui naviguent sans connecteur** : un `llms.txt` et des pages entité propres, avec une URL stable par NEQ ou par ministère.

## Questions cibles d'un citoyen
1. « Quelles sont les activités de Microsoft avec le gouvernement du Québec depuis 3 semaines ? Résumé concis. »
2. « Telle entreprise de lobbyisme travaille avec quelles entreprises ? »
3. « Le ministère des Transports travaille sur quoi dernièrement ? »

## Outils MCP envisagés
Révisés le 2026-12-07 à partir de 20 questions écrites par les 4 personas simulés (`docs/focus_group_ui_2026-12-07.md`), chacun imaginant son IA branchée au connecteur.

| Outil | Rôle | Questions couvertes |
|---|---|---|
| `search_entity(name)` | Nom libre → entreprises (NEQ, clés `NAME:`, anciens noms) et organismes publics (« CIUSSS Mauricie », « MTQ Estrie ») | 20/20 |
| `entity_profile(id)` | Identité REQ, historique des noms et adresses, dirigeants | 5 (prête-nom, changement de nom avant un contrat) |
| `search_contracts(...)` | Filtres organisme, fournisseurs, période, montant, gré à gré ; regroupement par année ou fournisseur ; totaux + lien vers `/contrats` préfiltré (export CSV sur le site) | 10 |
| `lobbying_overlap(entity \| institution, window_days)` | Mandat actif pendant ou avant un contrat chez l'institution visée | 4/4 personas |
| `recent_changes(since)` | Nouveaux contrats, changements de nom, fusions | 3 personas |

Principe : les outils renvoient des faits datés avec leur source ; l'IA du citoyen fait le résumé.

### Règles communes
- Chaque fait porte l'URL de sa page sur le site, et chaque réponse la date des données (1re cause d'abandon, 4/4).
- Montants à vérifier (`is_amount_outlier`) exclus des totaux, comme sur le site.
- Lien nom → NEQ « probable » signalé comme tel (`match_method`) : risque de citer la mauvaise entité.
- Pas d'outil SQL libre : une requête lourde épuiserait le quota D1 du jour pour tout le monde, et l'IA contournerait nos règles (aberrants, doublons).
- Résultats bornés (nombre de lignes plafonné, filtres obligatoires) : le coût d'un appel est connu d'avance.

### Hors MCP ou à vérifier
- Alertes (Patrick, Geneviève) : un MCP ne pousse rien ; relève des alertes courriel.
- Dirigeants (REQ), région (Estrie, Mauricie) et date de fin de contrat (SEAO) : disponibilité dans les données non vérifiée.
- Lobbying encore fictif : `lobbying_overlap` attend les vraies données du Carrefour Lobby.

### Capacité et quotas (2026-12-07)
- Le SQL du MCP s'exécute dans D1, jamais dans Snowflake : zéro warehouse réveillé par un citoyen.
- Le site statique (Pages) ne consomme pas le quota Workers ; seul le MCP (et d'éventuelles pages dynamiques) le consomme.
- Limite gratuite (vérifiée) : D1 accepte 100 000 lignes écrites par jour, et au-delà toutes les requêtes sont bloquées jusqu'au lendemain, lectures comprises. `fct_contrat` seul fait 459 913 lignes : l'export complet chaque nuit ne passe pas.
- **Choix : D1 gratuit, export des seules lignes changées** (Workers payant à ~5 $ US/mois écarté : pas de budget).
  - Une empreinte par ligne permet de n'envoyer que ce qui a changé, soit quelques milliers de lignes les jours normaux.
  - Plafond d'environ 80 000 écritures par nuit, index compris ; le reste passe la nuit suivante. Le premier chargement s'étale donc sur 1 à 2 semaines.
  - Clés et colonnes des tables exportées gardées stables : une nouvelle colonne ou une clé changée réécrit toute la table.
  - Une passe de résolution d'entités (étape 3) déplace des milliers de contrats vers un NEQ : un ou deux jours de retard au pire.
  - Turso gratuit (10 M lignes écrites par mois) écarté : même travail de copie partielle, plateforme en plus.
- Quota par utilisateur : les appels viennent des serveurs d'Anthropic ou d'OpenAI, pas du citoyen, donc une limite par IP ne distingue personne. Sans compte, la meilleure option est une limite par session MCP (`Mcp-Session-Id`) plus un plafond global par jour.

## Prérequis
- Les `MARTS` qui alimentent ces outils n'existent pas encore : d'abord résolution nom → NEQ, puis tables d'activité par entité et par ministère.
