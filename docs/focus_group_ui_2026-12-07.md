# Focus group simulé : interface web (2026-12-07)

Statut : **simulation**, pas de vrais utilisateurs. 4 personas joués par des LLM (sous-agents Claude Sonnet), un par persona, sans échange entre eux. Sert à prioriser la coquille UI ; à valider plus tard avec de vraies personnes.

## Personas

| Persona | Profil | Besoin principal |
|---|---|---|
| Geneviève, 41 ans | journaliste d'enquête (contrats publics, lobbying) | pistes d'histoires, faits citables |
| Marc, 58 ans | technicien, Trois-Rivières, sur son téléphone, pas technique | comprendre sans jargon |
| Amira, 29 ans | recherchiste d'un parti d'opposition | faits sûrs à 100 %, export Excel |
| Patrick, 47 ans | président d'une PME de génie-conseil, Sherbrooke | info concurrentielle, vite |

## Séance 1 : « Qu'est-ce que vous voulez dans cette interface ? »

### Usages cités
- Démasquer une société à numéro (« 9214-2025 Québec inc. ») : vrai nom, anciens noms, propriétaire (4/4).
- Croiser lobbying → contrat : qui a fait du lobbying auprès d'une institution avant d'en obtenir un contrat (4/4).
- Suivre un acheteur (ministère, ville) : ses contrats, surtout de gré à gré, sur une période (3/4).
- Repérer les hausses de montant après l'adjudication (dépassements) (3/4).
- Chercher par nom de personne (lobbyiste, dirigeant) à travers les sources (Geneviève).
- Chercher par ville ou région (Marc, Patrick).

### Pages demandées (par nombre de personas)
1. **Fiche organisation par NEQ** (4/4) : identité REQ, anciens noms, total des contrats, % de gré à gré, mandats de lobbying, chronologie commune.
2. **Recherche unique en page d'accueil** (4/4) : nom, NEQ ou personne.
3. **Fiche institution / ministère** (3/4) : top fournisseurs, gré à gré dans le temps, lobbying reçu.
4. **Liste de contrats filtrable et exportable** CSV/Excel (3/4) : période, montant, région, secteur, gré à gré.
5. **Fiche contrat** (2/4) : montant initial vs actuel, historique des versions.

Personne n'a demandé le « fil de la semaine » (étape 5 du plan).

### Ce qui fait fuir
- Chiffre sans source officielle ni date de mise à jour visible (4/4).
- Chiffres qui ne concordent pas avec le SEAO quand on vérifie (3/4).
- Lien déduit par ressemblance de nom présenté comme un fait ; deux NEQ fusionnés par erreur (2/4).
- Site lent, compte obligatoire, export bloqué ou mal formaté (dates ou montants en texte).
- Allure partisane ou militante (Marc, Amira : doit pouvoir être cité comme source neutre en Chambre).

## Séance 2 : thème visuel et ton

### Consensus
- **Impression** : sérieux, clair, transparent. Ni militant, ni amateur, ni « gouv.qc.ca ».
- **Couleurs** : fond clair, bleu foncé / gris / blanc, **un seul accent** (orange) pour les montants. Pas de rouge partout.
- **Typographie** : sans empattement, simple (Inter ou police système). Gros texte lisible sur mobile (Marc).
- **Mode sombre** : en option seulement.
- **Graphiques** : barres et séries temporelles, jamais décoratifs, source et date collées au graphique.
- **Ton** : factuel, sans adjectifs (« X a obtenu Y contrats totalisant Z $ »). Jamais « scandale », « corruption ». Pas de jargon : « l'entreprise qui a eu le contrat », pas « adjudicataire ».
- **Méthodologie** : infobulle expliquant le calcul de chaque chiffre (« non négociable » pour Geneviève).

### Divergence : densité
- Geneviève, Amira, Patrick : tableaux denses, triables, exportables ; pas de grosses cartes vides.
- Marc : commencer simple (3 gros chiffres), « voir plus » pour le détail.
- **Compromis retenu** : 3 gros chiffres en haut de chaque fiche, tableau dense en dessous.

### Références citées
- ProPublica Nonprofit Explorer (2×) : recherche + fiche + export, factuel.
- Site de l'Assemblée nationale (3×) : sérieux, chaque donnée sourcée et datée, mais design daté.
- Données Québec (2×) : ton neutre « données ouvertes ».
- OpenCorporates (fiche entreprise minimaliste), LittleSis (croisement argent–influence).
- Pour Marc : appli Desjardins, Hydro-Québec (gros chiffres, trouvés en 5 secondes).

### Signaux à éviter
- Militant : bannières rouges, « Dénoncez la corruption », poing levé, mèmes.
- Amateur : polices mélangées, couleurs criardes, clipart, fautes, boutons cassés sur mobile, graphiques Excel par défaut.
- Gouvernemental : texte légal en haut, menus à 10 niveaux, PDF au lieu de tableaux, recherche inefficace.

## Séance 3 : fiche organisation, liens incertains, vocabulaire, IA, retour

### Q1. Ordre des blocs de la fiche organisation
Rang moyen (1 = en haut) sur les 4 personas :

| Rang | Bloc | Moyenne | Retiré par |
|---|---|---|---|
| 1 | B. 3 gros chiffres (nombre de contrats, montant total, % gré à gré) | 1,0 | |
| 2 | A. Identité REQ (nom, anciens noms, NEQ, adresse, création) | 2,5 | |
| 2 | C. Tableau des contrats | 2,5 | |
| 4 | D. Mandats de lobbying | 4,5 | |
| 5 | F. Top 5 organismes acheteurs | 5,25 | Geneviève (redondant avec C trié) |
| 6 | G. Organisations liées | 6,0 | Amira (risque de diffamation par association) |
| 7 | E. Chronologie lobbying + contrats | 6,25 | Marc, Patrick (« beau mais pas consulté ») |

- B est unanime en tête : 3 gros chiffres, puis le détail.
- La chronologie, pourtant au cœur de la valeur du projet (lobbying → contrat), arrive dernière : à repenser (ex. une colonne « lobbying avant ce contrat » dans le tableau C plutôt qu'un graphique).
- G, si gardé : replié par défaut, tout en bas.

### Q2. Liens trouvés par ressemblance de nom (sans NEQ)
Unanime : **les afficher, mais jamais comme un fait.**
- Libellé en mots : « lien probable (nom similaire, NEQ non confirmé) ».
- Pourcentage secondaire (Geneviève, Patrick) ou absent (Amira : « un pourcentage nu sonne scientifique alors que c'est une heuristique »).
- Explication au clic : quels noms ont été comparés, méthode.
- Visuellement distinct (icône, couleur neutre), jamais de case cochée ni de vert/rouge, jamais fusionné en silence avec les liens confirmés.
- Filtre pour **exclure les liens probables**, y compris dans l'export (Amira).

### Q3. Vocabulaire

| Terme | Verdict | À afficher |
|---|---|---|
| NEQ | compris par 3/4, pas par Marc | « NEQ » + infobulle « numéro d'entreprise du Québec » |
| gré à gré | compris par 4/4 | garder + infobulle « contrat accordé sans appel d'offres » |
| adjudicataire | à remplacer (4/4) | « fournisseur retenu » |
| mandat de lobbying | compris | garder (infobulle pour le grand public) |
| organisme public | compris | garder |
| avis d'intention | flou pour 3/4 | infobulle « annonce d'un contrat à venir sans appel d'offres » |
| montant total après modifications | trop long (4/4) | « montant final » + infobulle (initial vs modifications) |

### Q4. Site ou connecteur IA
Unanime : **le site d'abord**, l'IA pour explorer.
- Site : vérifier, citer, exporter (preuve, numéro SEAO, NEQ).
- IA : questions croisées pour défricher (« qui a eu des contrats ET fait du lobbying auprès de tel ministère »).
- Personne ne citerait une réponse d'IA sans la vérifier sur le site : chaque réponse du MCP doit renvoyer une URL vers la page source du site.

### Q5. Ce qui ferait revenir
- **Alerte courriel sur une entreprise ou un ministère suivi** : 4/4.
- Fil « qui a obtenu quoi cette semaine » : secondaire, trop large (lu « de temps en temps »).
- Note : contredit la décision du 2026-11-27 « pas d'alertes pour l'instant » ; à rediscuter après la coquille.

## Conséquences pour la coquille UI
1. Pages, dans l'ordre : recherche (accueil), fiche organisation, fiche ministère ; liste filtrable avec export ensuite ; fiche contrat plus tard.
2. Fiche organisation : B → A → C → D ; F replié ; G et E hors de la première version.
3. Chaque chiffre : source + date de mise à jour + infobulle de méthode.
4. Liens probables : libellé en mots, explication, filtre d'exclusion.
5. Thème : clair, bleu foncé / gris, un accent orange, Inter, ton factuel sans adjectifs.

## Séance 4 : test du site (coquille, 2026-12-07)

Chaque persona (sous-agent Sonnet) a navigué seul dans Chrome sur `localhost:4321` (~20 à 40 actions), avec des tâches propres à son usage. Lobbying fictif : seul l'affichage était commenté.

### Ce qui marche
- Société à numéro démasquée en 10 secondes : 9508-9033 Québec inc. = ancienne LALEMA INC., radiée (Geneviève).
- Paire concurrent × organisme en 2 à 3 clics : classements → « contrats » → liste préfiltrée (Patrick).
- Filtres multiples combinés : « gré à gré > 1 M$ du MTMD depuis 2022 » isolé (13 contrats, 80 M$) (Amira).
- Accueil clair en 5 secondes ; infobulle « gré à gré » comprise ; page Méthode utile et jugée honnête (Marc, Geneviève).
- Source et date sous chaque bloc : citable (Geneviève, Amira).

### Problèmes, par nombre de personas

| Problème | Qui | Type |
|---|---|---|
| Doublons d'entités : « Pomerleau inc. » / « POMERLEAU INC. », 2 WSP, MTMD en 6 fiches (casse, directions) ; faussent les classements et les totaux | 4/4 | données (étape 3) |
| Colonne « Lobbying avant » : vide et ambiguë quand l'organisation n'a aucun mandat ; pas de filtre « lobbying avant » | 3/4 | UI |
| Montant aberrant non signalé : contrat STM de papier hygiénique à 6 000 036 046 $ → LALEMA 1re aux classements (6 G$) | Geneviève | UI (`is_amount_outlier` existe) |
| Liste « Autres noms / Anciens noms » de dizaines ou centaines de lignes (Hydro-Québec, WSP) avant les contrats | Marc | UI |
| Résultats de recherche quasi identiques (organisme vs fournisseur, avec ou sans NEQ) : lequel choisir ? | Marc, Amira | UI + données |
| « Lien probable » compris seulement après la page Méthode | Marc | UI |
| Filtres montant / années / gré à gré non repris de l'URL : lien partagé incomplet | Amira | UI |
| Date des données seulement en petit sous les tableaux | Amira | UI |

### Demandes
- Filtre « Lobbying avant : oui / non » sur `/contrats` et `/classements`, et indicateur visible sans ouvrir chaque fiche (Geneviève, Patrick).
- Total « officiel » par organisme public, toutes variantes de nom réunies (Amira).

## Séance 5 : test à l'aveugle avec réponses connues (2026-12-07)

2 testeurs (sous-agents Sonnet) : un visiteur pressé et à l'aise, un citoyen peu technique. Départ de l'accueil, aucune page nommée, aucune URL tapée, ~12 à 15 actions max par tâche. Bonnes réponses calculées d'avance sur les données du site.

| Tâche | Bonne réponse | Pressé | Novice |
|---|---|---|---|
| 1. Plus gros fournisseur de gré à gré de la SQI depuis 2022 | Bell Canada, 775 000 $ | ✅ 8 actions | ✅ ~14 actions (détour par /contrats) |
| 2. Autre nom de 9214-2025 Québec inc. | Trimoz Technologies | ✅ 4 | ✅ 6 (confiance 3 : « ancien » nom ?) |
| 3. Contrats de Deloitte Inc. chez Héma-Québec | 2, 36 877 500 $ | ✅ 3 | ✅ 5 |
| 4. Organisme qui a accordé le plus en 2025 | Curateur public, 1,07 G$ | ✅ 4 | ✅ 4 |
| 5. Lobbying visant Hydro-Québec avant un contrat | 23 réponses valides | ✅ 3 (CLEARESULT) | ✅ 6 (CLEARESULT, via le filtre) |
| 6. Part de gré à gré de Microsoft Canada inc. | 98 % (538/551) | ✅ 4 | ✅ 5 |

12 réussites sur 12, aucun abandon. Confiance moyenne 4,4 / 5.

### Frictions observées
- **Homonymes (2/2, tâches 3 et 6)** : 3 Deloitte, 3 Microsoft Canada ; le nom tapé correspond mot pour mot à la fiche sans NEQ (13 contrats), pas à la principale (551). Choix fait au nombre de contrats.
- **Classements découverts seulement par le menu (2/2)** : aucun lien contextuel depuis une fiche ; le novice a d'abord cherché un tri par montant sur /contrats, puis tout refait sur /classements.
- **Onglets Fournisseurs / Organismes publics** peu visibles (pressé).
- **Fiche organisme** : lobbying reçu et contrats récents dans deux tableaux à comparer à la main (pressé).
- **« Anciens noms »** laisse croire que le nom n'est plus utilisé alors que des contrats récents le portent (novice).
- **Deux « Oui » dans le filtre lobbying** compris seulement avec l'infobulle (novice) ; le novice a choisi le plus prudent.

### Ce qui a aidé
- Infobulles « i » (novice : « sans lui, gré à gré resterait incompréhensible »).
- Boutons-exemples de l'accueil, utilisés par réflexe.
- Tableau « Principaux organismes publics clients » : réponse directe sans calcul.
