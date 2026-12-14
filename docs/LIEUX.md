# Les cinq lieux autour de la Cité : règles communes

Demande de l'utilisateur (14/12/2026) : intégrer au jeu les cinq lieux de ses visuels, avec une carte
**cohérente** et un résultat **juicy**. Une image de référence par lieu, dans `../documents/visuels/lieux/`
si elle y est, sinon décrite dans la consigne de l'agent.

## La carte (source : `scripts/lieux/plan_lieux.gd`, propriété du chef de projet, ne pas modifier)

On sort de la Cité par la nouvelle Porte de l'Est (100, 13). La promenade fait tout le tour :

| Lieu | Centre (x, z) | Rayon | Fichier | Classe |
|---|---|---|---|---|
| Jardin des Glycines | (138, -104) | 36 | `scripts/lieux/jardin_glycines.gd` | `JardinGlycines` |
| Lac des Papillons | (156, -22) | 44 | `scripts/lieux/lac_papillons.gd` | `LacPapillons` |
| Grande Roue | (146, 64) | 36 | `scripts/lieux/grande_roue.gd` | `GrandeRoue` |
| Sentier des Gardiens | (58, 150) | 46 | `scripts/lieux/sentier_gardiens.gd` | `SentierGardiens` |
| Bibliothèque des Souvenirs | (-42, 154) | 32 | `scripts/lieux/bibliotheque.gd` | `Bibliotheque` |

Repère : mètres, +X = est, -Z = nord. Sol des lieux à y = 0, eau à `PlanLieux.EAU` (-0,5), fond à -1,5.
Le soleil couchant éclaire depuis le sud-est (direction (0.55, 0.83) en x, z). La cathédrale-papillon
(0, -60), haute, se voit de loin : en tenir compte dans les points de vue.
`PlanLieux.PROMENADE` donne le tracé des chemins déjà construits : s'y raccorder exactement, ne rien poser
dessus (`PlanLieux.distance_promenade(p)` doit rester > 3,5 m pour tout ce qui est solide, sauf un portail dont
on passe dessous). Ne pas sortir de son cercle. Ne rien mettre dans l'eau qui n'y a pas sa place
(`PlanLieux.distance_rive(p)` : négatif = dans l'eau).

## Le code

- La classe étend `Lieu` (`scripts/lieux/lieu.gd`, qui étend `Batisseur`) : **lire ces deux fichiers en entier
  d'abord** et se servir de leurs outils (`_papillon`, `_lanterne_papillon`, `_lanterne_suspendue`, `_etendard`,
  `_drapeau`, `_hortensia`, `_guirlande`, `_grappe`, `_kiosque`, `_canape`, `_tenture`, `_nenuphars`, `_rocher`,
  `_cascade`, `_plan_eau`, `_chemin`, `_lueur`, `Lieu.tourner`, `_chene`, `_cerisier`, `_nature`…). C'est ce qui
  donne la même patte partout. Ne pas les modifier : signaler au chef de projet ce qui manque ou ce qui a un bogue.
- `construire()` tourne dans un autre fil, hors de l'arbre : pas de `get_tree()`, `global_*`, `create_tween()`.
  Les textes : `Label3D` avec `res://polices/Cinzel.ttf`.
- Objets répétés : toujours en lots (`_lot`, `_lot_detail`, `_bloc`…). Objets mobiles : leur propre nœud.
- `_process` est coupé quand le joueur est à plus de 170 m. Ce qui bouge seul se cale sur `PlanLieux.horloge()`
  (même position chez tous les joueurs).
- Plates-formes mobiles où l'on monte : `AnimatableBody3D` avec `sync_to_physics = false`, déplacées dans
  `_physics_process` ; le joueur (`CharacterBody3D`, 1,9 m) est porté par elles.
- Nouveau shader : dans `shaders/lieux/`, préfixé par le nom du lieu. GDScript typé, français, tabulations,
  `class_name` + en-tête `##`. Pas de nouveau modèle ni de téléchargement.

## Budget (par lieu)

Moins de 350 000 triangles, 160 appels de dessin, 12 lumières (`_lueur`), 4 émetteurs de particules, 350
collisions, construit en moins de 1,5 s.

## Juicy : obligatoire

- Le lieu vit : eau, tissus, lanternes, papillons, pétales.
- Au moins deux choses **réagissent au joueur** (quand il s'approche, marche dessus, saute, arrive) avec une
  animation souple (`Tween` TRANS_BACK / TRANS_ELASTIC), une `_envolee(...)`, un `_son(...)` et un changement
  de lumière. Rien qui se répète en boucle de façon agaçante : délai de repos entre deux déclenchements.
- Une chose à **découvrir** ou à faire, propre au lieu.
- Aucun nouveau bouton : tout se déclenche en marchant, en s'arrêtant ou en sautant.

## Vérifier sans fenêtre (obligatoire, aucune autre façon)

Une commande à la fois, courte. Un seul Godot à la fois (le script attend son tour, les autres agents s'en
servent aussi : patienter). Depuis le dossier `projet` :

1. après la création d'une classe : `powershell -NoProfile -File outils\tester.ps1 -Import`
2. `powershell -NoProfile -File outils\tester.ps1 -Script "res://outils/voir_lieu.gd -- lac"` : bilan et export
3. `py outils\voir_lieu.py lac C:\…\lac.png "x,y,z,cx,cy,cz" "…"` puis **regarder l'image** (Read). Couleurs
   simplifiées, pas d'ombres ni de halo ; les textes, les particules et le relief n'y sont pas. Superposer la
   promenade : `lac+promenade`.

Regarder au moins à hauteur d'yeux (y = 1,8) depuis l'arrivée, depuis le cadrage de l'image de référence, et
d'en haut. Recommencer jusqu'à ce que la composition ressemble vraiment à la référence.

## Antivirus : impératif

PC professionnel surveillé par Cortex XDR. Écrire et modifier les fichiers **uniquement** avec les outils Write
et Edit, jamais en PowerShell ou Python. Une commande courte et lisible à la fois, jamais enchaînées. Pas de
processus caché, pas de code encodé, pas de boucle d'attente. Si une commande est coupée ou refusée : s'arrêter et le
dire, ne pas contourner. Ne jamais ouvrir de fenêtre (`-Capture` est bloqué exprès). Ne pas commiter, ne pas pousser.

## Compte rendu

1. Ce qui a été fait. 2. Les essais et leurs chiffres exacts. 3. Ce qui n'est pas vérifié ou manque.
