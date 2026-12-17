# LIFE — première livraison de refonte (V1)

Date de préparation : 17 décembre 2026

## Périmètre de cette livraison

Cette V1 est une première passe technique non destructive sur le projet Godot existant.
Elle ne remplace pas les scènes ni les mécaniques déjà présentes.

### Modifications effectuées

1. **Réglages de démarrage moins coûteux** dans `project.godot` :
   - atlas d'ombres directionnelles ramené de 8192 à 2048 ;
   - qualité des filtres d'ombres réduite à un niveau de base modéré ;
   - qualité SSAO / SSIL et réflexions d'écran ramenée à un niveau de base léger ;
   - volume du brouillard volumétrique réduit de 128×96 à 64×48.

2. **Profil mobile Auto équilibré** dans `scripts/demo/demo.gd` :
   - le mode Auto démarre désormais au niveau Moyen (1) sur mobile au lieu de Bas (0) ;
   - le mécanisme de mesure des FPS existant reste actif et peut réduire le niveau si nécessaire ;
   - sur PC, la détection existante (GPU intégré ou dédié) est conservée.

3. **Documentation de livraison** : ce fichier décrit précisément les changements et les limites de validation.

## Éléments volontairement conservés

- Scène principale `scenes/demo.tscn` et assemblage du monde dans `scripts/demo/demo.gd`.
- Grande Place construite par `scripts/grande_place.gd`, ses matériaux, fontaine, monument, vitraux, lanternes et végétation.
- Système de qualité graphique à quatre niveaux et mode Auto dans `scripts/demo/ambiance.gd`.
- Joueur troisième personne, réseau, monnaie, lieux, casino et catalogue des jeux d'arcade.
- Extension Terrain3D, ressources, shaders et modèles existants.

## Vérifications et limites

- Les archives ont été ouvertes et la structure du projet inspectée.
- Les changements ont été appliqués aux fichiers texte du projet.
- **Le projet n'a pas été lancé dans l'éditeur Godot ni exporté** dans cet environnement. Cette livraison n'est donc pas certifiée compilable ou testée sur appareil.
- Les exports Android et iOS ne sont pas ajoutés automatiquement : ils nécessitent les SDK/outils locaux, les identifiants d'application et, pour iOS, macOS avec Xcode et la signature Apple.
- La qualité visuelle finale doit être vérifiée dans Godot sur un PC et au moins un appareil Android et iOS. Si Terrain3D ou un shader montre une incompatibilité avec le profil de rendu d'un appareil, il faudra ajuster cette cible sans supprimer le contenu.

## Prochaine étape recommandée

Ouvrir `project.godot` dans Godot 4.7.2, laisser l'importation des ressources se terminer, puis lancer la scène principale. Faire une capture de la Grande Place depuis la troisième personne et une seconde capture du bâtiment principal. Ces captures permettront de cibler la prochaine passe artistique : façade, matériaux pierre/verre/or, éclairage et papillons.
