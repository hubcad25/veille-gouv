# Architecture

Schémas techniques du projet, écrits en code (Graphviz) pour vivre dans git à côté de ce qu'ils décrivent.

| Flux | Schéma | Fiche (PDF) |
|---|---|---|
| SEAO | ![SEAO](seao.svg) | [seao.pdf](seao.pdf) |

## Règles

- **Source = `.dot`**, jamais une image éditée à la main. Le `.svg` et le `.pdf` sont générés et commités (GitHub affiche le SVG).
- **Un fichier par flux** (une source ou un pipeline), plus une vue d'ensemble quand il y en aura plusieurs.
- **Mis à jour dans le même commit** que le changement de pipeline ou de table qu'il décrit (définition de terminé, voir `docs/decisions.md`).
- **Trait plein = construit, pointillé = prévu.**
- **Une flèche suit les données** (de là où elles sont vers là où elles vont), pas « qui appelle qui ». Les étiquettes se lisent dans le sens de la flèche (« lu par », « COPY INTO »).
- Le détail des modèles dbt (étape 2) n'est pas dessiné ici : `dbt docs generate` produit le lignage automatiquement. Ici, on garde le niveau « d'où ça vient, où ça va ».

## Régénérer

```bash
cd docs/architecture
dot -Tsvg seao.dot -o seao.svg && typst compile seao.typ seao.pdf
```
