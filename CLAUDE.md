# LIFE — règles du projet (pour Claude et ses agents)

Jeu 3D Godot 4.7.2 (rendu Mobile, cible iPhone) pour la communauté LIFE : un monde ouvert où l'on attrape
des animaux en coopération. La difficulté d'un animal (1 à 4) est le nombre de joueurs qui doivent
l'encercler. Il y a un carnet des animaux (façon encyclopédie) et un multijoueur en réseau local où l'hôte
décide des animaux et des captures.

## Qui touche à quoi

Chaque fichier a un seul propriétaire. Un agent qui a besoin d'un changement hors de ses fichiers
l'écrit dans son compte rendu (« à faire par Interface : … ») au lieu de le faire lui-même.

| Agent | Fichiers |
|---|---|
| gameplay | `scripts/faune/` (sauf `carnet_ecran.gd`), `scripts/joueur.gd`, `scripts/chat.gd` |
| monde | `scripts/zones/`, `scripts/vie/`, `scripts/relief.gd`, `scripts/monde_test.gd`, `scripts/intro.gd`, `scripts/ville.gd`, `scripts/grande_place.gd`, `scripts/paysage.gd`, `scripts/passages.gd`, `scripts/batisseur.gd`, `scripts/maison_kit.gd`, `scripts/formes.gd`, `scripts/gestion_zones.gd`, `shaders/`, `textures/`, `scenes/` |
| interface | `scripts/interface.gd`, `scripts/controles_tactiles.gd`, `scripts/carte.gd`, `scripts/camera_photo.gd`, `scripts/entrees.gd`, `scripts/faune/carnet_ecran.gd` |
| reseau | `scripts/reseau/` et, plus tard, le lien avec le bot Discord Méphisto |
| relecteur | ne modifie rien : relit, teste, donne son avis |

Les modèles 3D (`modeles/`), l'audio et `project.godot` : on demande d'abord au chef de projet
(la session principale).

## Style du code

- GDScript typé, noms et commentaires **en français** (comme le code existant), indentation par tabulations.
- Chaque fichier commence par `class_name` et un commentaire `##` qui explique à quoi il sert.
- Les modèles regardent vers +Z : orientation `atan2(d.x, d.z)`.
- Tout doit tourner avec le rendu Mobile sur iPhone : pas de lumières dynamiques en masse, peu de particules,
  matériaux partagés quand c'est possible.
- Multijoueur : l'hôte fait foi. Les invités affichent ce que l'hôte envoie, et tout ce qui arrive du réseau
  est vérifié (valeurs finies, identifiants connus).

## Tester (sans fenêtre)

Godot : `..\outils\godot\Godot_v4.7.2-stable_win64_console.exe` (depuis ce dossier).

- Après l'ajout d'une `class_name` : `--headless --path . --import`.
- Un test ponctuel : écrire `outils/_x.gd` (`extends SceneTree`, `_initialize` → `_t.call_deferred()`,
  `quit(0)` à la fin), lancer `--headless --path . --script res://outils/_x.gd`, puis supprimer `_x.gd` et `_x.gd.uid`.
- Le jeu complet : `--headless --path . --quit-after 1200 -- --sans-intro`. Il ne doit sortir aucune erreur ;
  l'avertissement « ObjectDB instances leaked » est ancien et connu.
- PowerShell : `Start-Process ... -RedirectStandardOutput ... -NoNewWindow -Wait`, et lire les sorties avec
  `Get-Content -Encoding UTF8`.
- **Un seul test Godot à la fois** : l'antivirus du PC (Cortex XDR) a déjà bloqué l'app. Ne jamais chercher à
  le contourner : prévenir l'utilisateur.

## Publier (session principale seulement)

L'utilisateur a demandé le 14/12/2026 que chaque modification du jeu soit envoyée sur GitHub pour les testeurs.
Une fois une modification finie et vérifiée, sans redemander :

- dans le terminal de l'app (là où la connexion GitHub est retenue), depuis ce dossier :
  `powershell -NoProfile -ExecutionPolicy Bypass -File outils\publier.ps1 -Message "Ce qui change pour les joueurs"` ;
- le script refuse les secrets et les gros fichiers hors LFS, récupère le travail des autres, puis envoie sur `main` ;
- GitHub (`.github/workflows/version-testeurs.yml`) vérifie que le jeu démarre, fabrique la version Windows et
  remplace <https://github.com/GiovanRD/life-jeu/releases/tag/derniere-version>. En cas d'échec, l'ancienne version reste ;
- regarder l'onglet Actions avant d'annoncer que la version est prête.

Le message d'enregistrement est affiché aux testeurs : l'écrire en français simple. Ne pas publier un travail à moitié fini.

## Interdits

- Ne jamais lancer le jeu en fenêtre sans que l'utilisateur le demande.
- Les agents ne commitent et ne poussent jamais : seule la session principale publie (voir « Publier »).
- Ne jamais commiter `.env`, `.godot/` ou `.claude/settings.local.json`.
- Ne rien télécharger sans demander (nom du fichier, source, taille).
- Bot Méphisto : le `bot.py` du serveur Google Cloud fait foi. Ne jamais y envoyer une copie locale ; passer
  par un script de mise à jour, comme les `maj*_arcade.py`.
- Visages et voix des membres de LIFE : uniquement avec leur accord.

## Compte rendu attendu de chaque agent

1. Ce qui a été fait (fichiers et fonctions).
2. Comment ça a été testé, et le résultat exact.
3. Ce qui n'a pas été vérifié, et ce qui est à faire par un autre agent.
