# Registraire des entreprises du Québec (REQ) — évaluation comme pivot du graphe

Statut : recherche web + lecture des documents officiels. **Échantillon de données réel NON obtenu**
(voir `data/samples/req/NOTE.md` — téléchargement bloqué par Cloudflare, pas de navigateur disponible
dans cet environnement). Tout ce qui suit distingue **[Vérifié]** (lu dans une source primaire citée) de
**[Supposé]** (déduction raisonnable, non confirmée directement).

## 1. Verdict rapide (voir aussi résumé en fin de réponse de l'agent)

Le REQ est un pivot **partiel**. Le NEQ relie parfaitement SEAO et le lobbying (entreprises). Mais le
**jeu de données ouvertes ne contient aucune information sur les administrateurs, dirigeants ou
actionnaires** — ces personnes en sont explicitement exclues par anonymisation. Le lien entreprise→personne
nécessaire pour joindre Élections Québec existe, mais seulement via la **consultation gratuite du registre
en ligne** (un NEQ ou un nom à la fois, interface web, CAPTCHA/anti-bot probable) ou via un **produit payant
officiel** — pas via un fichier de masse réutilisable commercialement.

## 2. Modes d'accès, licence, fréquence

| Aspect | Détail | Statut |
|---|---|---|
| Jeu de données ouvertes | « Registre des entreprises », donneesquebec.ca, 6 fichiers CSV, format ZIP | [Vérifié] |
| Lien dataset | https://www.donneesquebec.ca/recherche/dataset/registre-des-entreprises | [Vérifié] |
| Lien téléchargement réel | https://www.registreentreprises.gouv.qc.ca/RQAnonymeGR/GR/GR03/GR03A2_22A_PIU_RecupDonnPub_PC/FichierDonneesOuvertes.aspx | [Vérifié, mais protégé par Cloudflare] |
| Taille | ~225 Mo (ZIP) | [Supposé, chiffre vu dans un résumé de recherche, non confirmé en relisant la page HTML directement] |
| Licence | **CC BY-NC-SA 4.0** (Attribution – Pas d'utilisation commerciale – Partage dans les mêmes conditions) | [Vérifié, via API CKAN `package_show` et guide d'utilisation PDF, section 2] |
| Fréquence de mise à jour | Bimensuelle (2x/mois) ; **aucune version antérieure archivée** | [Vérifié, guide PDF §2 + métadonnées] |
| Historique | Le registre en ligne (Québec.ca) est à jour en temps quasi réel ; le jeu de données ouvertes, lui, ne l'est pas et n'a pas d'archives | [Vérifié, guide PDF] |
| Personnes physiques | **Absentes du jeu de données** (noms, prénoms, adresses des administrateurs/fondés de pouvoir/personnes liées) — anonymisation explicite pour protection des renseignements personnels | [Vérifié, métadonnées CKAN `methodologie` + guide PDF] |
| robots.txt du site transactionnel | `Disallow: /` sauf `Allow: /RQAnonymeGR/GR/` (le chemin de téléchargement des données ouvertes) | [Vérifié, `curl https://www.registreentreprises.gouv.qc.ca/robots.txt`] |
| Téléchargement automatisé | Bloqué par Cloudflare (403, `Cf-Mitigated: challenge`) jusqu'au début de décembre 2026 ; **passe depuis le 2026-12-11** (poste et GitHub Actions, 200, `JeuDonnees.zip`) | [Vérifié par test direct] |
| Conditions d'utilisation du site (recherche en ligne / scraping) | Depuis **mars 2016**, le Registraire a modifié ses conditions pour **interdire la compilation et la diffusion des données du Registre à des fins commerciales**. Un tribunal a confirmé la validité de cette clause contre OpenCorporates (qui a pu garder les données collectées *avant* 2016, mais pas continuer à récolter après) | [Vérifié via résumé secondaire de l'article BLG, « When is it legal to repurpose publicly available information for commercial purposes », 2019 — https://www.blg.com/fr/insights/2019/10/when-is-it-legal-to-repurpose-publicly-available-information-for-commercial-purposes ; **texte intégral des CGU non relu directement**] |

**Implication directe pour veille-gouv** : la licence CC-BY-NC-SA du jeu de données ouvertes interdit
en théorie un usage commercial du fichier ZIP tel quel pour un produit B2B payant. De même, les CGU du
site de recherche interdisent la compilation/diffusion commerciale des résultats de recherche. Ce sont
deux obstacles juridiques distincts du jeu de données lui-même, à faire trancher par un juriste avant
construction — **risque principal identifié**.

## 2 bis. Constaté au premier chargement (2026-12-04)

Téléchargé dans Chrome sans vérification visible : Cloudflare laissait passer un vrai navigateur, bloquait `curl` (403). Depuis le 2026-12-11, `curl` passe aussi (voir 2 quinquies).

| Fichier dans le ZIP | Taille | Lignes | Colonnes | Table RAW |
|---|---|---|---|---|
| `Entreprise.csv` | 651 Mo | 2 976 049 | 37 | `REQ_COMPANY` |
| `Nom.csv` | 291 Mo | 4 680 989 | 7 | `REQ_NAME` |
| `Etablissements.csv` | 36 Mo | 257 728 | 17 | `REQ_ESTABLISHMENT` |
| `FusionScissions.csv` | 15 Mo | 134 079 | 10 | `REQ_MERGER_SPLIT` |
| `ContinuationsTransformations.csv` | 1 Mo | 30 477 | 6 | `REQ_CONTINUATION_TRANSFORMATION` |
| `DomaineValeur.csv` | 0,1 Mo | 1 587 | 3 | `REQ_CODE_VALUE` |

- ZIP : `JeuDonnees.zip`, 270 Mo (pas 225 comme annoncé) ; ~1 Go décompressé. Fichiers datés du **2026-11-16** dans le ZIP alors que Données Québec indique une modification le **2026-12-02** : la date de publication suit l'extraction de ~2 semaines. `snapshot_date` = date des fichiers dans le ZIP.
- Noms de fichiers au pluriel (`Etablissements`, `FusionScissions`, `ContinuationsTransformations`), sans accent, contrairement au guide.
- UTF-8 **avec BOM**, séparateur virgule, guillemets doubles optionnels, en-tête sur 1 ligne, aucun saut de ligne dans les champs, nombre de colonnes constant. Les en-têtes correspondent au guide.
- `Entreprise.csv` contient **toutes** les entreprises (2,98 M), radiées comprises, pas seulement les ~1 M actives : filtrer sur `COD_STAT_IMMAT` en staging.
- Couverture : sur 5 362 NEQ de fournisseurs SEAO (contrats des 90 derniers jours), **6 seulement** (0,11 %) sont absents du snapshot ; 1 fournisseur sans NEQ. Le REQ suffit donc à relier presque tous les fournisseurs SEAO par NEQ.
- Chargement : ~5 min 30 depuis un poste personnel (surtout l'envoi des fichiers vers le stage), entrepôt XS.

## 2 ter. Constaté au staging (2026-12-06, `stg_req__*`)

- **Lignes décalées** : 2 lignes sur 7,6 M ont une colonne de moins après un champ qui finit par une virgule (`REQ_NAME` NEQ 2242128397 « INFO STATION C:, », `REQ_COMPANY` NEQ 3362746466, `OBJET_SOC` « …RÉNOVATIONS, »). Le reste de la ligne glisse d'une colonne à gauche (une date dans `TYP_NOM_ASSUJ`, une rue dans `ADR_DOMCL_ADR_DISP`). RAW reste tel quel ; le staging réaligne ces lignes (détectées par ces deux symptômes).
- **Doublons exacts** dans `Nom.csv` : 172 lignes (232 NEQ ont le même nom en vigueur 2 ou 3 fois). Retirés par `DISTINCT`.
- **Pas de nom légal pour les entreprises individuelles** (`IND`, 1 017 503 NEQ) : le nom de la personne est retiré des données ouvertes. Seul leur « autre nom » existe, et environ 228 000 n'en ont aucun. Donc `legal_name` est rempli pour 1,96 M NEQ et `display_name` (nom légal, sinon autre nom) pour 2,75 M sur 2,98 M.
- **Statuts** : 1,09 M immatriculées (`IM`) ; le reste est radié (`RO`, `RD`, `RX`), non immatriculé (`NI`) ou en avis d'intention (`AI`). `is_active` = `IM`.
- `IND_FAIL` (faillite) est vide pour 1,5 M NEQ : `is_bankrupt` reste nul, pas faux.
- `INTVAL_EMPLO_QUE` a deux codes « Non déclaré » (`N` et `P`).
- Tous les codes (`ACT_ECON`, `REGIM_JURI`, etc.) trouvent leur libellé dans `DomaineValeur.csv` ; toutes les dates se lisent en `DATE`.

## 2 ter bis. Constaté aux marts (2026-12-07, `dim_organisation`)

- `dim_organisation` ne part pas du REQ : une ligne par organisation vue dans une source (fournisseurs SEAO ; lobby à l'étape 4), complétée par le REQ (`req_*`). 63 791 organisations : 43 921 avec NEQ, dont 43 706 au REQ et 36 220 immatriculées.
- Les 215 NEQ absents du dernier ZIP restent, avec les champs `req_*` nuls. Quand l'API alimentera `stg_req__entreprises`, ils se rempliront sans changer le modèle.

## 2 ter ter. Constaté à la résolution d'entités (2026-12-07, `stg_req__noms` × noms SEAO)

- **Les « autres noms » ne suffisent pas pour un lien exact** : sur 3 571 fiches SEAO sans NEQ dont le nom normalisé égale celui d'un seul NEQ, 847 n'égalent qu'un « Autre nom » (pas le nom légal). Sur 40 tirées au hasard, environ un tiers sont fausses : anciennes marques ou noms commerciaux d'entreprises radiées (« Asana » → Aliments Ultima, ancien nom de produit), entreprises individuelles au nom d'une personne (« Yvon Larouche » → un OBNL), logiciels étrangers homonymes d'une petite entreprise (« TomTec », « Articulate », « Bertec »). La passe exacte n'utilise donc que les noms légaux (« Nom », « Dénomination sociale », actuels ou anciens) ; les autres noms comptent seulement pour détecter une ambiguïté. Ces 847 fiches restent `NAME:` ; elles seront reprises plus tard avec une confirmation (code postal).
- **Noms légaux** : sur 40 liens tirés au hasard, aucun faux. Les anciens noms légaux servent (ex. « Commission scolaire des Navigateurs » → Centre de services scolaire des Navigateurs ; « SIEMENS - TECHNOLOGIES DU BÂTIMENT LTÉE », ancien nom légal de 7587724 CANADA LTD.).
- **Entreprises individuelles** : leur nom légal est anonymisé dans les données ouvertes, elles ne peuvent être trouvées que par un autre nom : aucune n'est liée en passe exacte.
- **Consortiums inscrits** : les SEP et « Groupements de personnes » ont leur propre NEQ et leur nom légal est celui publié au SEAO. Certaines firmes inscrivent aussi des noms de consortiums comme autres noms (Stantec : « Consortium Stantec / Cima + »…) : non liés (autre nom), à trancher en 3.2b.

## 2 quater. Constaté au départage et à la confirmation par code postal (3.2c, 2026-12-07, `int_req__postal_codes`)

- **Codes postaux** : siège (`ADR_DOMCL_LIGN2..4_ADR`) et établissements (`REQ_ESTABLISHMENT.LIGN2..4_ADR`), le code est en fin de ligne, souvent sans espace (`H1J1Z1`), parfois après la ville sur la même ligne (« Markham, (Ontario) L3R0T5 ») ; 2,1 M paires NEQ × code pour 2,0 M NEQ (1,94 M du siège, 0,25 M des établissements). Les établissements comptent : « Sintra inc. - région Estrie » n'est retrouvé (Groupe Colas Québec) que par l'adresse d'un établissement.
- **Organismes publics « Non immatriculée »** : Hydro-Québec, les villes (Lévis, Gatineau), les cégeps, les MRC, la Société canadienne des postes ont un NEQ mais le statut « Non immatriculée » (ni immatriculée ni radiée). Le départage « nom légal actuel + immatriculée » les rate ; le code postal les trouve. Le statut actif n'est donc jamais exigé pour un lien par code postal.
- **Même nom réimmatriculé après radiation** : une même entreprise réapparaît sous un nouveau NEQ avec le même nom légal (« Mosaic 3D inc. » 2007–2014 puis 2014– ; « BMT Canada Ltd. » 1997–2018 puis 2018– ; « Claude Miville inc. » : 4 NEQ successifs). 49 fiches SEAO tombent sur deux NEQ différents selon la règle (statut ou code postal) ; tranché par les dates d'immatriculation et de radiation (`DAT_IMMAT`, `DAT_STAT_IMMAT`) face aux dates d'adjudication (41), sinon pas de lien (8).
- **Autres noms anciens d'une entreprise radiée ou renommée** : « Dessau inc. » est aujourd'hui l'ancien nom légal de « 9186-7705 Québec inc. » (radiée 2013) ; « Teknika HBA » est un nom des Services EXP, qui l'a absorbée. Le lien est juste au sens du REQ, mais l'organisation affichée porte le nom actuel.


## 2 quater. Réponse du Registraire et plan ZIP + API (2026-12-07)

- Demande du 2026-12-04 (`groupe.pilotage@req.gouv.qc.ca`) : déposer le ZIP sur Données Québec, ou une adresse accessible par script.
- Réponse (Diffusion-Massive@req.gouv.qc.ca) : **le ZIP ne sera pas déposé sur Données Québec, « pour une raison juridique »** ; rien sur l'accès par script. Ils proposent deux API : dossier d'une entreprise **par NEQ**, et **recherche par nom**, et une rencontre pour les présenter.
- Le ZIP reste donc téléchargé à la main (`/req-update`, Chrome).
- Besoin réel mesuré (RAW, juin–nov. 2026) : ~2 200 NEQ fournisseurs SEAO par semaine, dont 70 à 180 nouveaux et **0 à 5 absents du dernier ZIP**.
- Plan (prévu, en attente de l'accès) : ZIP comme base, API par NEQ pour les seuls NEQ absents + ~20 NEQ témoins par exécution (ping et mesure de l'écart ZIP ↔ API). Détail des tables et des contrôles : `docs/architecture/README.md`, section REQ.
- À demander à la rencontre : coût, limite d'appels, licence des réponses de l'API (le ZIP est en CC BY-NC-SA).

## 2 quinquies. ZIP téléchargé par script, API abandonnée (2026-12-11)

- Le Registraire (Diffusion massive) a demandé les dates et IP des blocages pour vérifier leur pare-feu (WAF). Nouvel essai : **plus de blocage**, depuis le poste (IP 198.16.248.96, 15 h 23 HNE) et depuis GitHub Actions (IP Azure 52.248.45.173, 15 h 27 HNE) : 200, `JeuDonnees.zip`, **541 Mo** (et non 270), en-tête `PK` vérifié. Cause du 403 antérieur inconnue (IP de centre de données, ou pare-feu assoupli). Réponse : `docs/courriel_req_2026-12-11.md`.
- Engagement annoncé : au plus deux téléchargements par mois, chaque requête identifiée par `User-Agent: veille-gouv/1.0 (hubertcadieux@gmail.com)`.
- Le skill `/req-update` (Chrome) est retiré : `req_sync.yml` télécharge et charge chaque nouvelle publication (voir `docs/architecture/README.md`, section REQ).
- **API par NEQ abandonnée** : elle demande un certificat payant. Le ZIP seul suffit (0 à 5 NEQ fournisseurs absents par semaine, comblés au ZIP suivant).

## 3. Schéma détaillé (6 fichiers CSV, séparateur `,`, encodage UTF-8)

Source : guide d'utilisation officiel PDF (`in-5372025-11.pdf`, téléchargé avec succès depuis
donneesquebec.ca). [Vérifié — champs lus directement dans le PDF]

Clé commune à tous les fichiers : **NEQ** (numéro d'entreprise du Québec, 10 chiffres, les deux premiers
= forme juridique : 11/22/33).

### 3.1 `Entreprise` (37 champs) — infos générales
Champs clés : `NEQ`, `IND_FAIL` (faillite), `DAT_IMMAT`, `COD_REGIM_JURI`, `COD_INTVAL_EMPLO_QUE` (tranche
du nombre d'employés — pas un nombre exact), `COD_STAT_IMMAT` (statut : immatriculée / radiée d'office /
radiée sur demande), `COD_FORME_JURI`, `COD_ACT_ECON_CAE` + `COD_ACT_ECON_CAE2` (codes d'activité
économique, 1er et 2e), `NOM_LOCLT_CONSTI`, `DAT_CONSTI`, `IND_CONVEN_UNMN_ACTNR`, `IND_LIMIT_RESP`,
`OBJET_SOC`, et **adresse du domicile en 4 lignes** (`ADR_DOMCL_LIGN1_ADR` à `LIGN4_ADR`, avec indicateur
de dispense `ADR_DOMCL_ADR_DISP`).
⚠️ Cette adresse de domicile est celle de l'**entreprise** (siège), pas d'une personne physique.

### 3.2 `Nom` (7 champs) — noms et autres noms
`NEQ`, `NOM_ASSUJ` (nom légal ou autre nom utilisé au Québec), `NOM_ASSUJ_LANG_ETRNG` (version dans une
autre langue que le français), `STAT_NOM`, `TYP_NOM_ASSUJ`, `DAT_INIT_NOM_ASSUJ`, `DAT_FIN_NOM_ASSUJ`.
**C'est le fichier clé pour relier les noms d'emprunt / raisons sociales anglaises aux fournisseurs SEAO et
clients de lobbying** — une entreprise peut avoir plusieurs noms simultanément (ex. nom légal + nom
commercial « faisant affaire sous »).

### 3.3 `Établissement` (17 champs) — lieux d'exercice
`NEQ`, `NO_SUF_ETAB`, `IND_ETAB_PRINC` (établissement principal), indicateurs spécifiques (salon de
bronzage, vente de tabac), adresse en 4 lignes, codes d'activité économique (1er/2e), `NOM_ETAB`.
Utile pour géolocaliser une entreprise par région/municipalité (adresses d'établissements, pas seulement
le siège).

### 3.4 `FusionScission` (10 champs)
`NEQ` (entreprise résultante), `NEQ_ASSUJ_REL` (entreprise composante), `DENOMN_SOC`, `COD_RELA_ASSUJ`,
`DAT_EFCTVT`, adresse. Permet de suivre la continuité d'un NEQ à travers une fusion/scission —
important pour ne pas perdre le fil d'une entreprise qui change de NEQ.

### 3.5 `ContinuationTransformation` (6 champs)
`NEQ`, `COD_TYP_CHANG`, `COD_REGIM_JURI`, `AUTR_REGIM_JURI`, `NOM_LOCLT`, `DAT_EFCTVT`. Changement de
régime juridique sans interruption d'existence.

### 3.6 `DomaineValeur` (table de référence, 3 champs)
`TYP_DOM_VAL`, `COD_DOM_VAL`, `VAL_DOM_FRAN` — table de correspondance code→libellé pour tous les champs
codés des 5 autres fichiers (ex. `COD_FORME_JURI`, `COD_STAT_IMMAT`, `COD_ACT_ECON`, etc.).

**Aucun fichier `Administrateur`, `Dirigeant` ou `Actionnaire` n'existe dans le jeu de données ouvertes.**
Le lexique du guide définit ces termes (ils existent dans le registre lui-même) mais aucun fichier CSV ne
les expose — confirmation que l'exclusion des personnes physiques est totale, pas juste une anonymisation
partielle de certains champs. [Vérifié, table des matières §3 et §4 du guide — seuls les 6 fichiers
ci-dessus sont listés]

## 4. Pouvoir de liaison — analyse par cible

| Cible à relier | Clé/champ disponible | Dans l'open data ? | Alternative |
|---|---|---|---|
| **SEAO** (fournisseurs, NEQ parfois absent des données SEAO) | NEQ (si SEAO le fournit) sinon nom d'entreprise / nom d'emprunt via `Nom` | Oui pour nom/NEQ entreprise | — |
| **Carrefour Lobby Québec** (clients de lobbying, souvent une entreprise) | NEQ, nom légal, autre nom (`Nom`) | Oui | — |
| **Élections Québec** (donateurs = personnes physiques, électeurs) | Nom + prénom + adresse d'un administrateur/actionnaire/dirigeant d'une entreprise | **Non, absent de l'open data** | Recherche en ligne gratuite du registre (voir §5) ou produit payant |

Format et unicité du NEQ : 10 chiffres, assigné à l'immatriculation, ne change jamais (même après
fusion simplifiée où le NEQ de la société résultante est conservé). [Vérifié, lexique guide PDF]

## 5. L'alternative : recherche en ligne du registre (Québec.ca) — où sont vraiment les personnes

**[Vérifié via recherche web, pages officielles non entièrement relues en détail — à confirmer par
inspection manuelle de l'outil]** :

- Depuis l'entrée en vigueur de la **Loi sur la transparence des entreprises** (31 mars 2023), le Québec
  exige la déclaration des **bénéficiaires ultimes** (personnes physiques détenant ≥25 % des droits de
  vote ou de la valeur des actions, ou exerçant un contrôle de fait) de la plupart des entreprises, et rend
  cette information **publique**.
- Depuis **mars 2024**, l'outil de recherche en ligne (https://www.quebec.ca/entreprises-et-travailleurs-autonomes/obtenir-renseignements-entreprise/recherche-registre-entreprises)
  permet trois types de recherche : par entreprise, **par nom et prénom d'une personne physique**, et par
  NEQ pour une personne. La recherche par personne retourne la liste des entreprises auxquelles elle est
  liée (rôle : administrateur, dirigeant, actionnaire, bénéficiaire ultime...).
- Confidentialité : **date de naissance et adresse résidentielle restent confidentielles** sauf si la
  personne n'a déclaré qu'une adresse professionnelle (auquel cas celle-ci est visible). Le nom complet et
  le rôle, eux, sont publics.
- Cette recherche semble gratuite à l'unité, mais **les CGU de 2016 (confirmées en cour) interdisent la
  compilation et diffusion commerciale** des résultats — donc automatiser cette recherche à grande échelle
  pour un produit B2B payant est un **risque juridique direct**, même si techniquement faisable.
- Il existe également un produit payant officiel, le **« regroupement d'informations »**
  (https://cdn-contenu.quebec.ca/.../IN-535_Guide_reference_regroupement_information.pdf, guide lu —
  mais ce PDF ne décrit que le lexique commun, pas le contenu exact ni le prix du produit lui-même). Un
  tarif de **134 $ de base + 0,20 $/dossier au-delà de 500 (support papier)** a été vu dans un résultat de
  recherche pour un service connexe de copies groupées — **[Supposé/à confirmer]**, le contenu exact
  (inclut-il administrateurs/actionnaires en masse ?) n'a pas pu être vérifié directement dans le temps
  imparti. Piste à approfondir : contacter `groupe.pilotage@req.gouv.qc.ca` (courriel officiel du guide
  d'utilisation) pour clarifier les usages commerciaux autorisés.

## 6. Volume et qualité

- **~1 024 273 entreprises actives** au Québec en décembre 2025 (dont 27,2 % avec au moins un employé),
  selon les tableaux du Registre diffusés par Statistique Canada. [Vérifié via statistique.quebec.ca]
- Le total d'enregistrements dans le jeu de données ouvertes (incluant radiées, historiques) est
  vraisemblablement **plusieurs fois ce chiffre** mais n'a pas pu être confirmé directement. [Supposé]
- Qualité déclarative : **« les entreprises sont responsables de l'exactitude des renseignements
  qu'elles déclarent »** — pas de validation centrale, le registre peut être en retard par rapport à la
  réalité (mise à jour légale au moment du changement sur Québec.ca, mais le ZIP open data n'est
  rafraîchi que 2x/mois). [Vérifié, guide PDF §2 « Mise en garde »]

## 7. Pièges identifiés

- **Entreprises radiées** : le statut (`COD_STAT_IMMAT`) distingue immatriculée / radiée d'office / radiée
  sur demande — il faut filtrer/segmenter plutôt que supposer que tout NEQ du fichier est actif.
- **Historique des administrateurs** : impossible à construire depuis l'open data (aucune donnée sur les
  administrateurs du tout, encore moins de dates d'entrée/sortie). La seule fenêtre temporelle disponible
  dans l'open data concerne les noms d'entreprise (`DAT_INIT_NOM_ASSUJ`/`DAT_FIN_NOM_ASSUJ`) et les statuts,
  pas les personnes.
- **Vie privée / Loi 25** : le registre exclut déjà volontairement les renseignements personnels de l'open
  data pour cette raison. Si veille-gouv construit son propre pipeline de collecte de noms
  d'administrateurs (via scraping de la recherche en ligne ou du produit payant), il traite des
  renseignements personnels concernant des individus (noms, rôles, parfois adresses professionnelles) —
  cela tombe sous la loi 25 même si la source est un registre public, et s'ajoute au risque contractuel
  des CGU (§2). Les deux risques (vie privée + CGU anti-scraping commercial) sont cumulatifs, pas
  alternatifs.
- **Pas d'archives** : le ZIP n'a pas de versions historiques — pour construire un historique propre, il
  faut soit archiver soi-même chaque extraction bimensuelle dès le départ, soit accepter de n'avoir
  qu'un état courant.
- **Licence NC** : toute réutilisation commerciale du fichier ZIP tel quel viole la licence CC-BY-NC-SA —
  distinct du risque CGU sur la recherche en ligne, mais même conclusion : **l'avis d'un juriste est un
  prérequis avant d'ingérer cette source dans un produit payant**, quel que soit le canal choisi (ZIP ou
  recherche en ligne).

## 8. Effort estimé et approche recommandée

| Étape | Effort | Commentaire |
|---|---|---|
| Ingestion des 6 CSV (entreprises, noms, établissements) | **Faible-moyen** (quelques jours) | Format simple, documenté, clé NEQ unique. Le vrai obstacle n'est pas technique mais le téléchargement (Cloudflare) et la licence NC. |
| Résolution entreprise SEAO/lobbying ↔ NEQ | **Moyen** | Fuzzy matching nom + NEQ quand disponible ; `Nom` (autres noms) aide beaucoup. |
| Lien personne physique (admin/bénéficiaire ultime) ↔ Élections Québec | **Élevé** | Pas de fichier de masse ; nécessite soit (a) négociation/clarification du statut commercial du « regroupement d'informations » payant auprès du Registraire, soit (b) recherches unitaires via l'outil en ligne (lent, à la limite des CGU), soit (c) acheter l'accès via un revendeur tiers (OpenCorporates a un historique pré-2016, couverture Québec à vérifier séparément). |
| Clarification juridique (licence NC + CGU anti-scraping + Loi 25) | **Bloquant avant tout usage commercial** | À faire *avant* d'investir dans le pipeline — pas un simple détail technique. |

**Recommandation** : utiliser le jeu de données ouvertes (NEQ + noms + établissements) sans problème pour
la résolution entreprise↔entreprise entre SEAO et le lobbying — c'est solide et peu coûteux. Pour le lien
vers les personnes/Élections Québec, **ne pas bâtir un scraper de masse avant d'avoir une réponse écrite du
Registraire sur l'usage commercial autorisé** (contact : `groupe.pilotage@req.gouv.qc.ca`), et évaluer en
parallèle le coût réel du « regroupement d'informations » officiel comme source légitime.

## Sources citées

- https://www.donneesquebec.ca/recherche/fr/dataset/registre-des-entreprises
- https://www.donneesquebec.ca/recherche/dataset/6f710997-b5f9-4347-893b-1a47ddb61437 (API CKAN `package_show`)
- Guide d'utilisation (PDF) : https://www.donneesquebec.ca/recherche/dataset/6f710997-b5f9-4347-893b-1a47ddb61437/resource/09008d3a-2e0e-4613-ab43-bd833f381929/download/in-5372025-11.pdf
- https://www.registreentreprises.gouv.qc.ca/robots.txt
- https://www.blg.com/fr/insights/2019/10/when-is-it-legal-to-repurpose-publicly-available-information-for-commercial-purposes
- https://gowlingwlg.com/fr/insights-resources/articles/2023/quebec-at-the-forefront-of-corporate-transparency
- https://www.quebec.ca/entreprises-et-travailleurs-autonomes/obtenir-renseignements-entreprise/recherche-registre-entreprises
- https://statistique.quebec.ca/fr/document/nombre-entreprises-actives-quebec
- Guide de référence du regroupement d'informations (PDF) : https://cdn-contenu.quebec.ca/cdn-contenu/adm/min/emploi-solidarite-sociale/registraire_entreprises/IN-535_Guide_reference_regroupement_information.pdf
