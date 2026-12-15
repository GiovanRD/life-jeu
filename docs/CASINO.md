# Casino LIFE, jeux, monnaie, carte et tenues : règles communes

Demande de l'utilisateur (15/12/2026) : un casino comme sur ses visuels (`../documents/visuels/casino/`), des jeux
(roulette, blackjack avec croupier, machine à sous, flipper…), la carte qu'on peut ouvrir, la gestion de la
monnaie, et des tenues de personnages qui brillent un peu plus. Tout doit être **beau, juicy et fluide**.

Lire d'abord : `CLAUDE.md`, `docs/LIEUX.md` (code des lieux, essais, antivirus, compte rendu : tout s'applique ici).

## Qui touche à quoi (quatre agents en même temps : ne jamais modifier le fichier d'un autre)

| Agent | Fichiers |
|---|---|
| casino | `scripts/lieux/casino.gd` (`class_name Casino extends Lieu`), `shaders/lieux/casino_*.gdshader` |
| jeux | `scripts/casino/` (tout), `shaders/casino/`, `audio/casino/`, `outils/composer_casino.py` |
| interface | `scripts/demo/hud.gd`, `scripts/demo/demo.gd`, `scripts/demo/ui/` (sauf `ecran_personnages.gd`), `scripts/carte.gd`, `scripts/monnaie/`, `scripts/interaction.gd`, `scripts/controles_tactiles.gd`, `scripts/entrees.gd`, `scripts/demo/partie.gd` |
| tenues | `scripts/personnages/`, `modeles/personnages/`, `modeles/yuston.glb`, `shaders/personnages/`, `scripts/demo/ui/ecran_personnages.gd`, `outils/preparer_personnages.py`, `outils/preparer_tenues.py`, `outils/voir_personnage.*` |
| chef de projet | tout le reste (`lieu.gd`, `batisseur.gd`, `portee.gd`, `plan_lieux.gd`, `lieux.gd`, `joueur.gd`, `ambiance.gd`, terrain) |

Besoin d'un changement chez un autre : l'écrire dans le compte rendu. Des fichiers non enregistrés traînent dans le
dépôt (`audio/demo/*`, `scripts/demo/effets/`, `chiffres_volants.gd`, `outils/_juicy*`, `_modeles*`, `_rendu*`…) :
travail mis de côté, ne pas y toucher ni s'en servir. Exception : `scripts/demo/ui/compteur_pieces.gd` est donné à
l'agent interface (il dépend de `Ressort`, dans `effets/` : le rendre indépendant).

## Le socle (déjà écrit par le chef de projet)

- `Monnaie` (`scripts/monnaie/monnaie.gd`) : `Monnaie.solde()`, `Monnaie.gagner(n, raison)`,
  `Monnaie.depenser(n, raison) -> bool`, signal `Monnaie.instance.change(solde, montant, raison)`. On la nomme « pièces »
  (pièces papillon) à l'écran. **Monnaie de jeu seulement** : jamais d'achat en argent réel, jamais de gain réel, et
  aucun texte qui pousse à miser davantage ou à « se refaire ». Les essais ne doivent pas toucher au vrai solde
  (`monnaie.fichier = "user://essai_monnaie.cfg"` avant d'ajouter le nœud, fichier effacé à la fin).
- `Interaction` (`scripts/interaction.gd`) : objets du groupe `Interaction.GROUPE`, texte « E : … », écrans de jeu
  plein écran avec `Interaction.ouvrir(ecran, camera)` / `Interaction.fermer()`. Lire l'en-tête du fichier.

- `Gains` (`scripts/monnaie/gains.gd`) : tout ce que le jeu rapporte (captures, fin de partie, lieux découverts).
- `BulleAction` et `RepereJeu` (`scripts/demo/ui/`) : la bulle « E : … » et le repère posé sur la carte (touche M).
- Fermeture d'office (fin de partie, retour au titre) : `Interaction.fermer(true)` appelle `abandonner()` sur l'écran, qui
  paie le résultat déjà tiré ou rend la mise.

## Le bâtiment et les jeux s'emboîtent ainsi

Casino : centre `PlanLieux.centre("casino")` = (20, -157), sol à y = 0, rayon 29 m. Entrée au sud, face à la Promenade du
Nord, qui passe en (20, -126). Bâtiment d'environ 44 m (est-ouest) sur 34 m (nord-sud), z de -175 à -141.

L'agent **jeux** modélise les tables et les machines ; l'agent **casino** fait la salle et les place. Contrat :

```gdscript
# scripts/casino/jeu_casino.gd, écrit EN PREMIER par l'agent jeux, dans les premières minutes
class_name JeuCasino extends Node3D
static func creer(type: String) -> JeuCasino   # "roulette", "blackjack", "machine", "flipper", "roue" ; null si inconnu
```

`creer` est appelé dans `construire()`, donc dans un autre fil et hors de l'arbre : ni `get_tree()`, ni `global_*`, ni
Tween avant `_ready()`. Le nœud a son origine au sol, au centre du meuble, et le joueur se place du côté **+Z**. Il
contient ses collisions, ses lumières propres (une au plus, petite) et son interaction. Encombrement (x × z) :

| Type | Encombrement | Nombre dans la salle |
|---|---|---|
| `roulette` | 4,6 × 2,6 m (croupier compris derrière : + 1,2 m côté -Z) | 1 |
| `blackjack` | 3,4 × 2,4 m (croupier : + 1,2 m côté -Z) | 2 |
| `machine` (à sous) | 1,2 × 1,1 m, 2,3 m de haut | 6 |
| `flipper` | 0,9 × 1,6 m | 2 |
| `roue` (de la fortune) | 2,2 × 0,8 m, 2,8 m de haut | 1 |

Tant que `jeu_casino.gd` n'existe pas, l'agent casino réserve les emplacements avec des blocs de la bonne taille
(`ResourceLoader.exists`), puis branche `creer`. Sièges autour des tables : agent casino.

## Fluidité (impératif : PC portables sans carte graphique, et téléphones)

Salle + jeux ensemble : moins de 320 000 triangles, 260 appels de dessin, 12 lumières, 3 émetteurs. Dont jeux : 120 000
triangles et 110 appels (les six machines partagent leurs maillages et leurs matériaux). Jamais de SubViewport allumé en
permanence, pas de vraies réflexions planes : le sol brillant se fait par la rugosité et le lustre. Rien ne s'anime quand le
joueur est loin. Les murs et le toit portent des `OccluderInstance3D` (voir `Ville._occulteur`). Le décor passe par
`Portee.automatique`, qui fait disparaître les petits objets au loin selon leur taille : rien à faire de plus.

## Interface

Style `ThemeLife` (violet, or, polices). Tout doit marcher à la souris, au clavier et au doigt (boutons de 56 px au
moins, rien sous l'encoche). Textes courts, en français, avec accents. Échap ferme.
