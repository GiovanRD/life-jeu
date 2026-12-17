# LIFE — refonte visuelle V4 : architecture procédurale et matériaux de secours

## Livrables de cette passe

### Grande Place et monument aux Ailes
- Le monument dispose maintenant d'un enrichissement architectural procédural lorsque le GLB de la cathédrale n'est pas disponible : contreforts à ressauts, pinacles, tours d'angle, corniches, nervures, rosace en relief et emblème papillon en verre/or.
- La fontaine de secours reçoit quatre colonnettes, des bagues en laiton et des papillons en vitrail au sommet.
- Les ajouts sont décoratifs : les volumes de collision existants, les animations d'éveil, les lumières pilotées et les points d'interaction restent inchangés.

### Cité
- Les maisons qui ne peuvent pas charger leur modèle GLB ne sont plus de simples parallélépipèdes : façade ivoire, toit prune à deux pans, soubassement, corniches, baies chaudes, porte en bois, lucarne et lanternes murales.
- Le Grand Hall dispose d'une version de secours architecturée : trois travées vitrées, portique, fronton, tours latérales, pinacles et emblème lumineux.
- Les collisions de maisons et du Grand Hall sont conservées/créées indépendamment de ces détails visuels.

### Matériaux et ciel
- Création de textures procédurales locales pour les marbres de la place : couleur, normal, ARM et displacement.
- Remplacement de plusieurs textures de terrain manquantes par des cartes locales couleur/hauteur et relief/rugosité, pour éviter des matériaux vides sur les zones qui les utilisent.
- Ajout d'un panorama de coucher de soleil de secours. `Ambiance` l'emploie si le panorama HDR externe n'est pas disponible.

## Fonctionnalités protégées

Aucun script de déplacement, interaction, réseau/multijoueur, monnaie, progression, sauvegarde, casino, arcade ou mini-jeu n'a été modifié dans cette passe. Les ajouts sont limités à `scripts/grande_place.gd`, `scripts/ville.gd`, `scripts/demo/ambiance.gd` et aux textures visuelles associées.

## Limites de livraison à connaître

L'archive V3 reçue contient encore des fichiers Git LFS sous forme de pointeurs texte (notamment des modèles GLB, des ressources Terrain3D, des personnages et certains binaires d'extension). Cette V4 ajoute des remplacements procéduraux pour les bâtiments majeurs listés ci-dessus et rematérialise les textures critiques de la place, mais ne reconstitue pas les 322 autres objets LFS. Pour retrouver les modèles, animations, terrains et binaires d'origine, il faut cloner le dépôt avec Git LFS puis exécuter `git lfs pull`.

Godot n'est pas installé dans l'environnement de préparation : aucune compilation, importation des ressources ni session de jeu n'a pu être exécutée. Ouvrir le projet avec la version déclarée dans `project.godot` après restauration des objets LFS, puis vérifier les quatre niveaux de qualité et les zones avec les profils mobile/desktop.
