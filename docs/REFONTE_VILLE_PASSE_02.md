# LIFE — Refonte de la ville, passe 02

## Périmètre

Cette passe travaille sur la Cité intérieure pilotée par `scripts/ville.gd`, sans toucher au plan des rues,
aux positions des lieux, aux scripts réseau, aux interactions, aux scènes des mini-jeux ni aux données de jeu.

## Changements

- Ajout d'une signature architecturale commune aux maisons générées par `MaisonKit` : corniches ivoire,
  filets dorés, pilastres, bandeaux d'étage, appuis et linteaux de fenêtres, médaillon lumineux.
- Ajout de petits salons urbains aux carrefours : jardinières fleuries, lanternes chaudes et étendards violets.
- Renforcement visuel des deux portes avec colonnettes et pinacles dorés.
- Ajout de deux guirlandes lumineuses hautes sur la Grande-Rue.
- Les détails sont décoratifs et passent par les lots de `Batisseur` ; aucune nouvelle collision n'est créée.

## Limites de validation

- Le plan de ville et les points d'intérêt n'ont pas été modifiés.
- Les tests Godot ne sont pas exécutables dans cet environnement : aucun binaire Godot n'est installé ici.
- La scène doit être importée et lancée sous Godot 4.7.2 pour valider l'apparence, les avertissements GDScript et le budget de rendu.
