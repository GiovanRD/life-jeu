# LIFE — le jeu

Jeu 3D de la communauté Discord **LIFE**, fait avec **Godot 4**.
Un monde ouvert autour de la Cité de la Chrysalide, une histoire solo en 5 chapitres (un membre par chapitre),
puis du multijoueur. Cibles : iPhone, PC et navigateur web.

## Tester le jeu (sans rien installer)

1. Se connecter à GitHub avec un compte invité sur ce dépôt.
2. Ouvrir la page **[Dernière version à tester](https://github.com/GiovanRD/life-jeu/releases/tag/derniere-version)**
   et télécharger `LIFE_Windows.zip` (pas « Source code »).
3. Dézipper tout le dossier, puis lancer `LIFE.exe` (PC Windows).

Cette page est mise à jour toute seule à chaque envoi sur `main` : GitHub vérifie que le jeu démarre, puis fabrique
la version Windows (`.github/workflows/version-testeurs.yml`). Pour jouer ensemble, tout le monde doit avoir la même version.
Un problème ? Le signaler dans l'onglet **Issues**, avec le numéro de version écrit sur la page.

Pour envoyer une modification : `outils/publier.ps1 -Message "Ce qui change"`.

## Ouvrir le projet

1. Installer **Godot 4.7.2 stable** (version « Standard », pas .NET) : <https://godotengine.org/download/archive/4.7.2-stable/>
   Prendre exactement cette version pour que tout le monde ait les mêmes fichiers.
2. Installer **Git** et **Git LFS**. Le plus simple : **GitHub Desktop** (<https://desktop.github.com>), qui inclut les deux.
3. Cloner le dépôt (GitHub Desktop : *File › Clone repository*).
4. Dans Godot : *Importer* → choisir le fichier `project.godot` du dossier cloné.
   La première ouverture prend quelques minutes (Godot importe les modèles et les textures).
5. Lancer le jeu avec **F5**.

Commandes au clavier : ZQSD / flèches pour bouger, souris pour la caméra, Espace = saut, Maj = courir,
V = vue 1re / 3e personne, M = carte, P = mode photo (Entrée = photo).

## Organisation des dossiers

| Dossier | Contenu |
|---|---|
| `scenes/` | Scènes Godot (`monde_test.tscn` = le monde actuel) |
| `scripts/` | Le code (GDScript). `ville.gd` = la Cité, `grande_place.gd`, `joueur.gd`, `chat.gd`, `carte.gd`… |
| `scripts/zones/` | Les régions du monde (Forêt des Murmures, Jardins du Crépuscule…) |
| `modeles/` | Modèles 3D allégés pour le jeu (`ville/`, `nature/`, `personnages/`, `kit_village/`) |
| `shaders/` | Effets visuels (eau, ciel…) |
| `donnees_terrain/` | Le relief (Terrain3D) |
| `outils/` | Scripts d'aide lancés sans fenêtre (allègement des modèles, vérifications) |
| `addons/` | Extensions : Terrain3D |

Les **fichiers sources lourds** (modèles 3D d'origine, images de référence, documents) ne sont pas sur GitHub :
ils sont sur le Drive partagé. Ne mettez dans `modeles/` que des versions allégées
(voir `outils/alleger_modeles.gd`).

## Travailler à plusieurs

- **Avant de commencer** : *Fetch / Pull* pour récupérer le travail des autres.
- **Petits envois fréquents** : un *commit* = une modification claire (« Ajoute la boutique de la rue des Lanternes »).
- **Une scène = une personne à la fois.** Deux personnes qui modifient le même fichier `.tscn` en même temps
  créent des conflits difficiles à fusionner. Annoncez sur le Discord sur quoi vous travaillez.
- Les scripts `.gd` se fusionnent bien ; les modèles et textures non (fichiers binaires).
- Travaillez sur une **branche** pour les gros changements, puis ouvrez une *Pull Request*.
- **Jamais de clé d'API, de mot de passe ou de fichier `.env`** dans le dépôt.

## Membres et consentement

Les personnages, visages et voix des membres de LIFE ne sont ajoutés qu'avec leur accord explicite.
Le dépôt est **privé** : ne partagez pas son contenu en dehors de l'équipe.

## Licences des ressources

- **Medieval Village MegaKit** (maisons de la Cité) — Quaternius, CC0 (domaine public). Voir `modeles/kit_village/License_Standard.txt`.
- **Stylized Nature MegaKit**, **Animated Animal Pack**, **Farm Animals** et personnages animés
  (arbres, herbes, rochers de `modeles/nature_kit/`, `modeles/animaux/`, `modeles/habitants/`) —
  Quaternius, CC0, récupérés via poly.pizza. Conversion : `outils/importer_modeles_libres.gd`
  (lancement headless, sources dans `jeu_life/telechargements/`, hors dépôt).
- **Terrain3D** — licence MIT. Voir `addons/terrain_3d/LICENSE.txt`.
- Modèles générés avec Meshy AI pour LIFE (cathédrale, fontaine, chat, monuments…) — leur usage dépend
  des conditions de l'offre Meshy utilisée pour les créer (à vérifier avant une diffusion publique du jeu).
