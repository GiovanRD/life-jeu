# LIFE — Grande Place, passe 01

## Ajout réalisé
- Emblème papillon 3D dédié au portail d'entrée : ailes en volumes de vitrail améthyste/rose, nervures métalliques, corps doré, cabochons saphir et auréoles.
- Ressource Godot : `modeles/ville/embleme_papillon_portail.glb`.
- Source Blender éditable : `modeles/ville/embleme_papillon_portail.blend` (à générer avec le script Blender fourni).
- Script de génération : `outils/creer_embleme_blender.py`.
- Intégration dans `scripts/grande_place.gd`, au-dessus du passage du portail d'entrée. Le vitrail procédural existant reste en secours si le GLB est absent.

## Préservation du jeu
Cette passe ne modifie aucun script de déplacement, d'interaction, de réseau, d'économie, de sauvegarde, de casino, d'arcade ou de mini-jeu. L'emblème est un ajout décoratif sans collision.

## Contrôles effectués ici
- GLB généré et relu comme scène multi-maillages avec trimesh.
- Dimensions vérifiées : modèle frontal, largeur d'environ 9 m, hauteur d'environ 8 m.
- Le projet n'a pas pu être lancé dans cet environnement : Godot et Blender ne sont pas installés ici. La compilation/importation finale doit donc être confirmée sur Godot 4.7.2.

## Génération du fichier .blend sur Windows
Dans un terminal ouvert à la racine du projet :

```powershell
& "C:\Program Files\Blender Foundation\Blender 4.5\blender.exe" --background --python .\outils\creer_embleme_blender.py
```

Adapter le chemin de Blender si une autre version est installée. Le script sauvegarde le `.blend` et réexporte le GLB dans `modeles/ville/`.
