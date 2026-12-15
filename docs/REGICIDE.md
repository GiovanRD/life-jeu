# Régicide, à plusieurs dans le jeu

Le jeu de cartes coopératif de la web app (`webapps/regicide`), sur la table ronde de la Bibliothèque des Souvenirs.
De 1 à 4 joueurs, les places vides peuvent être prises par des alliés automatiques. Pas de mise : la partie rapporte
2 pièces par figure abattue et 40 de plus pour une victoire.

| Fichier (`scripts/regicide/`) | Rôle |
|---|---|
| `regles_regicide.gd` | les règles, reprises de `engine.js` ; `vue(place)` = ce qu'un joueur a le droit de voir |
| `allie_regicide.gd` | les alliés et le bouton Conseil, repris de `bot.js` |
| `table_regicide.gd` | la table partagée (nœud `TableRegicide` de Demo, même chemin chez tous) : l'hôte décide |
| `ecran_regicide.gd` | l'écran (sur `EcranCasino`), n'envoie que des demandes |
| `dessin_regicide.gd` | les cartes et les symboles |
| `jeu_regicide.gd` | les cartes posées sur la table et l'interaction E |

## Réseau

- Les invités envoient `_demande(quoi, detail)` ; l'hôte vérifie la place, le type et les cartes, puis renvoie à
  chacun sa vue. Les mains des autres et l'ordre de la pioche ne quittent jamais la machine de l'hôte.
- Écran fermé, déconnexion ou 90 s sans jouer : un allié joue à la place du joueur. En rouvrant l'écran, on
  reprend sa place (sauf après une déconnexion ou « Quitter »).
- Plus personne devant la table : la bataille attend, et un autre joueur peut lancer une nouvelle partie.
- Si l'hôte quitte, sa bataille s'arrête.

## Vérifier après une modification des règles

Comparer avec la web app : faire jouer `engine.js` et `bot.js` avec Node, enregistrer l'état avant et après chaque
coup, et rejouer les mêmes coups avec `ReglesRegicide`. Fait le 15/12/2026 sur 8 362 coups : seule différence, le
mélange au hasard de la Défausse.
