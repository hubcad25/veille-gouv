# Échantillon REQ — non obtenu

Tentative de téléchargement du fichier ZIP officiel (lien de ressource donneesquebec.ca) :

```
https://www.registreentreprises.gouv.qc.ca/RQAnonymeGR/GR/GR03/GR03A2_22A_PIU_RecupDonnPub_PC/FichierDonneesOuvertes.aspx
```

Résultat : **HTTP 403**, protection Cloudflare (`Cf-Mitigated: challenge`) qui bloque tout client non-navigateur
(testé avec `curl`, plusieurs User-Agents).

Le `robots.txt` du site autorise explicitement ce chemin (`Allow: /RQAnonymeGR/GR/`), donc le blocage est
un mécanisme anti-bot (Cloudflare), pas une interdiction robots.txt — mais en pratique il empêche un
téléchargement scripté simple.

Le schéma détaillé des 6 fichiers CSV (Entreprise, Nom, Établissement, FusionScission,
ContinuationTransformation, DomaineValeur) est documenté dans `docs/sources/req.md`, extrait du guide
d'utilisation officiel (PDF téléchargé avec succès, lui, car hébergé sur donneesquebec.ca sans
Cloudflare).

**Prochaine étape recommandée** : télécharger le ZIP manuellement dans un navigateur pour obtenir un échantillon réel du ZIP
(~225 Mo annoncé) et valider les en-têtes/types réels contre le guide.
