# LIFE — refonte visuelle V3 (passe intégrée)

## Objectif

Aligner les lieux existants sur les références artistiques fournies : royaume-jardin fantastique, pierre ivoire, ferronnerie or chaud, vitraux ambre et violet, bois acajou, végétation profonde et éclairage de crépuscule. Les références sont conservées dans `references/artistique/`.

## Modifications intégrées au projet

- `scripts/batisseur.gd` : nouvelle palette commune pour le marbre ivoire, la pierre calcaire chaude, la roche, les toitures prune, les bois acajou, les glycines et les feuillages ; or et verre des lanternes plus chauds et plus lisibles. Cette palette est partagée par les lieux qui héritent de `Batisseur`.
- `scripts/demo/ambiance.gd` : coucher de soleil plus ambré, saturation et contraste mieux maîtrisés, bloom légèrement renforcé, brume de profondeur teintée prune/rose et brume volumétrique plus chaude. Les quatre niveaux de qualité et le mode Auto restent en place.
- `scripts/lieux/bibliotheque.gd` : calcaire plus ivoire, acajou plus profond, cuirs et tapis prune, incrustations dorées du sol renforcées, vitrage plus ambré.
- `scripts/lieux/casino.gd` : identité plus cohérente avec les images de référence : prune profond, velours bordeaux/prune, laiton et vitraux magenta-or ; machines et tables interactives ne sont pas remplacées.
- `scripts/lieux/grande_roue.gd` : ailes-vitraux plus ambrées et violettes, plombs et contours dorés plus chauds.
- `scripts/lieux/sentier_gardiens.gd` : pierre des statues réchauffée, canopée un peu plus dorée, eau des bassins plus réfléchissante et chaude.
- `scripts/demo/ui/theme_life.gd` : harmonisation légère de l'or et des violets de l'interface.

La Grande Place, le Jardin des Glycines, le Lac des Papillons et les autres zones conservent leurs constructeurs 3D, leurs animations et leur géométrie procédurale ; ils profitent de la nouvelle palette commune sans réécriture de leurs règles.

## Fonctionnalités préservées

Aucun script de déplacement, d'interaction, de réseau/multijoueur, de progression, de monnaie, de casino, d'arcade, de mini-jeu, de bestiaire ou de sauvegarde n'a été modifié. Les scènes et les points d'entrée restent inchangés.

## Limites de validation

Le projet est préparé pour Godot 4.7.2, mais Godot n'est pas installé dans l'environnement de préparation. La compilation, l'ouverture des scènes, les captures en jeu et les mesures FPS n'ont donc pas pu être exécutées ici. Vérifier les profils Bas/Moyen/Haut/Ultra, le mode Auto, les transparences des vitraux et les reflets sur les appareils cibles avant publication.

## Étape suivante recommandée

Remplacer progressivement les silhouettes architecturales et certains accessoires par des modèles 3D PBR dédiés (cathédrale-papillon, portails, verrières, fontaine, statues, mobilier du casino), en conservant les mêmes nœuds d'interaction et volumes de collision. Les références de ce dossier servent de guide visuel, pas de textures plaquées sur les bâtiments.
