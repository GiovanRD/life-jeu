# La salle d'arcade de Méphisto

Les jeux du bot Discord Méphisto, refaits pour LIFE. Cinq bornes sur le parvis de la Grande Roue
(`GrandeRoue._construire_arcade`), tournées vers la place : s'approcher et appuyer sur E.

| Jeu | Joueurs | Contre Méphisto | Seul |
|---|---|---|---|
| Puissance 4 | 2 | 3 niveaux | – |
| Enchère royale | 2 | 3 niveaux | – |
| TopCap | 2 | 3 niveaux, record | – |
| Snake | 1 à 4 | – | record |
| Slitherlink (5 × 5 à 20 × 20, contre la montre) | 1 à 4 | – | records, grille gardée |

## Le code (`scripts/arcade/`)

- `CatalogueArcade.JEUX` : une fiche par jeu. Ajouter un jeu = une fiche, un `ReglesArcade`, un `EcranArcade`
  (et un emblème dans `JeuArcade._embleme`). La borne et la table partagée se créent toutes seules.
- `ReglesArcade` : les règles, sans affichage. Ne vit que chez l'hôte ; chaque joueur reçoit sa `vue`.
- `TableArcade` : qui est assis, la partie, le réseau. Une table partagée par jeu, enfant de Demo ; l'écran en crée une
  petite, sans réseau, pour jouer seul ou contre l'ordinateur. Toute demande reçue est vérifiée.
- `EcranArcade` : menu, salon, joueurs, résultat, règles. `EcranDefi` : base des jeux au score.
- Snake : chacun joue chez soi avec la même graine ; l'hôte rejoue la liste des virages pour vérifier le score.
- Slitherlink : `GrillesSlitherlink` contient 900 grilles à solution unique, calculées avec le générateur d'origine
  (`webapps/slitherlink/js/gen.js`) ; le jeu y ajoute les huit symétries. L'hôte vérifie chaque solution.
- Records : `RecordsArcade`, dans `user://arcade.cfg`.

Pièces : monnaie du jeu seulement, gagnées à la fin d'une partie, jamais misées.

## Commencé puis mis de côté le 15/12/2026, à la demande de l'utilisateur

- Flippers Royal et Pirate : `physique_flipper_arcade.gd`, `ecran_flipper_*.gd` et `textures/arcade/` sont sur le PC, non
  publiés et **jamais essayés**. Il manque leurs fiches dans le catalogue et leurs emblèmes. Dans l'image du Flipper
  Royal, les batteurs peints sont à recouvrir.
- Mot Maudit, mot du jour et Duel de précision : il faut les vecteurs de mots du bot (environ 30 Mo, sur son serveur).
