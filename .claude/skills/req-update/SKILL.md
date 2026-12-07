---
name: req-update
description: Télécharge le ZIP des données ouvertes du Registre des entreprises (REQ) dans Chrome, le charge dans Snowflake (RAW.REQ_*) avec scripts/req_load.py, puis ferme l'issue « REQ à jour » et lance dbt_build.yml. À utiliser quand l'utilisateur tape /req-update ou demande de mettre à jour le REQ.
---

# /req-update : nouveau snapshot REQ

Pourquoi Chrome : le site du Registraire est protégé par Cloudflare, qui bloque les scripts mais laisse passer un vrai navigateur. On passe donc par le Chrome de l'utilisateur (outils `mcp__claude-in-chrome__*`, voir le skill `claude-in-chrome`), avec l'utilisateur présent. Taper `/req-update` vaut accord pour télécharger ce fichier précis (ZIP du Registre des entreprises, environ 270 Mo, depuis le lien officiel de Données Québec).

## Règles
- **Ne jamais contourner une vérification Cloudflare** (case à cocher, CAPTCHA, page « Vérification… »). Si elle apparaît : s'arrêter, demander à l'utilisateur de la passer lui-même dans l'onglet, puis reprendre.
- Ne télécharger que la ressource « Registre des entreprises » (ZIP) de la fiche Données Québec ci-dessous, rien d'autre.
- Fermer les onglets ouverts à la fin.

## Étapes

1. **Vérifier qu'il y a du nouveau** : lire la date de publication.
   ```bash
   curl -s "https://www.donneesquebec.ca/recherche/api/3/action/package_show?id=registre-des-entreprises" \
     | jq -r '.result.resources[] | select(.format=="ZIP") | .last_modified'
   ```
   Comparer avec le dernier snapshot chargé (`SELECT MAX(source_modified_utc) FROM VEILLE_GOUV.RAW.INGESTION_LOG WHERE source = 'REQ' AND status = 'OK'`). Si rien de plus récent : le dire et demander si on recharge quand même.

2. **Télécharger dans Chrome**
   1. `tabs_context_mcp` (createIfEmpty), puis naviguer vers
      `https://www.donneesquebec.ca/recherche/dataset/registre-des-entreprises`.
   2. Ouvrir la ressource « Registre des entreprises » (ZIP), directement :
      `https://www.donneesquebec.ca/recherche/dataset/registre-des-entreprises/resource/eac1b5f1-d8c0-4690-9c51-316d44ed9d94`,
      puis cliquer **Télécharger** (environ 15 s ; le fichier s'appelle `JeuDonnees.zip`, ou `JeuDonnees (1).zip` s'il existe déjà).
   3. Capture d'écran : si une vérification Cloudflare s'affiche, appliquer la règle ci-dessus.
   4. Attendre la fin dans `~/Downloads` (plus de fichier `*.crdownload`, un nouveau `.zip` d'environ 270 Mo) :
      ```bash
      until ! ls ~/Downloads/*.crdownload >/dev/null 2>&1; do sleep 10; done; ls -t ~/Downloads/*.zip | head -1
      ```
   5. Vérifier le ZIP : `unzip -l <zip>` doit lister les 6 CSV : `Entreprise.csv`, `Nom.csv`, `Etablissements.csv`, `FusionScissions.csv`, `ContinuationsTransformations.csv`, `DomaineValeur.csv`.

3. **Charger** : `uv run scripts/req_load.py <zip> --source-modified <last_modified de l'étape 1>`
   (un seul snapshot, les 6 CSV en une transaction, journal dans INGESTION_LOG ; environ 6 min).
   `SKIPPED` = ce snapshot est déjà chargé : normal si le Registraire n'a rien publié de nouveau.

4. **Contrôler** : `uv run scripts/ingestion_checks.py --since <heure UTC du début de l'étape 3>` doit tout passer.

5. **Fermer l'issue** « REQ à jour » si elle est ouverte :
   ```bash
   gh issue list --label pipeline --search "REQ in:title" --state open --json number -q '.[].number' \
     | xargs -r -I{} gh issue close {} -c "Snapshot REQ chargé par /req-update."
   ```

6. **Lancer dbt** : `gh workflow run dbt_build.yml`, puis `gh run watch "$(gh run list --workflow dbt_build.yml --limit 1 --json databaseId -q '.[0].databaseId')" --exit-status` (environ 5 min). Un échec ouvre l'issue « Pipeline en échec : dbt build ».

7. **Ranger** : mettre les ZIP `~/Downloads/JeuDonnees*.zip` à la corbeille (`gio trash`) ; les CSV sont conservés compressés dans le stage `REQ_FILES`. Fermer les onglets.

8. **Rapport** (court) : date du snapshot, lignes par table, contrôles OK ou non, issue fermée, dbt build OK ou non.
