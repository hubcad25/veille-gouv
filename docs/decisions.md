# Décisions

## Valeur
Pas le RAG (commodité), mais les **liens entre sources** : une même organisation suivie à travers les contrats, le lobbying et les décisions. Chaîne idéale : X fait du lobbying auprès d'une institution → l'institution lui accorde un contrat ou annonce une mesure qui l'avantage (communiqué de presse).

## Positionnement (décidé le 2026-11-27)
Ne pas concurrencer The Public Ledger sur l'étendue des données : viser la profondeur sur le Québec.
- **Mieux relier** : une organisation = un NEQ (fusionner les fiches éparpillées), appariement par nom en repli.
- **Mieux interpréter** : correspondance entre l'objet du mandat de lobbying et l'objet du contrat ; signaux gré à gré et avis d'intention.
- **Mieux montrer** : en français, pour le public québécois, avec un fil simple (« qui a obtenu quoi cette semaine, et qui avait fait du lobbying pour ça »).
- **Référence de comparaison** : mesurer contre The Public Ledger (ex. : part des fiches qu'il sépare et que l'appariement par NEQ regroupe). Métrique à citer dans le portfolio.

## Décisions
- Modèles hébergés sur **Azure** (ingestion, extraction, résumés). Petit modèle pour l'extraction en volume, gros modèle pour les résumés destinés aux clients.
- **2026-11-27 : projet personnel, gratuit** (pas un produit Opubliq). Stack : ELT dans Snowflake + dbt (remplace Python + Postgres). Pas d'alertes ni d'appli web pour l'instant.
- **Lobbying Québec (Carrefour Lobby)** : les conditions interdisent tout robot, outil d'IA ou moyen automatisé d'extraction, donc un script Python aussi. Exploration privée pour l'instant ; autorisation écrite du Commissaire au lobbyisme avant toute publication.
- **Lobbying fédéral** (lobbycanada.gc.ca, données ouvertes, licence du gouvernement ouvert) : le téléchargement par script renvoie un 403 (vérification anti-robot, constatée le 2026-11-27). Ne pas contourner : téléchargement manuel pour l'instant, puis demander au Commissariat au lobbying un accès adapté à l'automatisation.
- **2026-12-04 : santé des pipelines.** Toute exécution est journalisée dans `RAW.INGESTION_LOG` ; les échecs ouvrent une issue GitHub `pipeline` (pas de courriel). Une vue `SOURCE_HEALTH` résume chaque source, puis la santé dbt à l'étape 2 ; affichage prévu sur une page `/statut` du site. Ajouter ou modifier une source ou un modèle n'est terminé que lorsque sa cadence attendue et ses métriques de santé y figurent, et que son schéma dans `docs/architecture/` est à jour (même commit).
- **2026-12-04 : limite des alertes.** Les contrôles tournent *dans* les GitHub Actions : si un workflow ne tourne plus, rien n'alerte. GitHub désactive les workflows planifiés d'un repo public après 60 jours sans commit (courriel d'avertissement seulement). En cas de pause du projet : réactiver les workflows au retour, ou faire un commit avant 60 jours.
- **2026-12-07 : étape 3 (résolution d'entités) en SQL dans dbt**, pas Splink : normalisation des noms + `JAROWINKLER_SIMILARITY` dans Snowflake. Splink seulement si la précision du SQL est trop faible.
- **2026-12-07 : acheteurs dans `dim_organisation` (rôles)**, pas de `dim_acheteur` séparée : une ligne par entité, drapeaux `is_seao_buyer` / `is_seao_supplier` (Hydro-Québec acheteur et fournisseur = une ligne, NEQ 8811141181) ; `fct_contrat.buyer_organisation_key`. Clé acheteur dans le même espace que les fournisseurs (NEQ trouvé par nom au REQ, sinon `NAME:` + nom normalisé). Une direction ou un arrondissement est ramené à son organisme parent (seed `seao_buyer_parents`), sans ligne ni colonne `parent_organisation_key` : pas de personnalité juridique, et le lobbying vise l'institution. Construit en 3.3 (2026-12-08).
- **2026-12-07 : Assemblée nationale retirée** (tâche 4.2 du plan) : voir le tableau des sources.

## Questions ouvertes
- Lier le lobbying aux décisions : par les avis d'intention du SEAO et la Gazette officielle plutôt que par les communiqués ?
- Comment simplifier l'information pour le grand public (après l'infrastructure).

## Sources (détail)
| Source | Contenu | Accès (vérifié le 2026-11-27) | Apport |
|---|---|---|---|
| SEAO | contrats, avis, modifications | données ouvertes, JSON hebdomadaire, CC-BY ; NEQ du fournisseur dans environ 91 % des cas | central |
| REQ | entreprises, NEQ (pivot) | données ouvertes, CC BY-NC-SA, aux deux mois | central (démasquer les sociétés à numéro) |
| RENA (Autorité des marchés publics) | entreprises non admissibles aux contrats publics | données ouvertes, mensuel | **retiré le 2026-12-04** : un contrat à une entreprise inadmissible ne devrait pas arriver, donc peu de signal ; à réintégrer si un besoin apparaît |
| Carrefour Lobby Québec | mandats de lobbying | pas de données ouvertes ; API interne derrière le site (clé publique changée depuis octobre, 401) ; conditions restrictives | central |
| Communiqués du gouvernement | annonces, financements, ententes | à évaluer (quebec.ca, salles de presse) | pour fermer la chaîne lobbying → décision |
| Assemblée nationale | projets de loi (étapes, dates), mandats de commissions (consultations), documents déposés, députés | données ouvertes CSV, en continu ; 42e et 43e législatures (702 projets de loi, 1 879 mandats de commissions) ; témoins et mémoires seulement sur les pages web | **retirée le 2026-12-07** : se relie seulement aux mandats de lobbying (numéros et titres de projets de loi cités), sans NEQ ; sans accès au Carrefour Lobby, aucun croisement. À réintégrer si l'accès au lobby est obtenu |
| Lobbying fédéral | enregistrements, communications mensuelles | données ouvertes ; 403 anti-robot par script | faible (surtout des multinationales, vise Ottawa) |
| Élections Québec | contributions politiques (nom, municipalité, montant, parti) | CSV ouvert, toujours public au 2026-11-27 (code postal retiré par la loi 98) | plus tard : seulement pour enrichir les fiches de lobbyistes (dons plafonnés à environ 100 $, particuliers seulement) |

Sources de départ : SEAO, REQ, Carrefour Lobby. Candidats par la suite : Gazette officielle, décrets, contrats de la Ville de Montréal, divulgation proactive.
