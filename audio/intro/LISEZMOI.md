# Voix et musique de l'intro

| Fichier | Contenu |
|---|---|
| `narration_intro.mp3` | La partie 1 (63 s), voix « Stella – French Narration » d'ElevenLabs. |
| `narration_intro_fin.mp3` | Facultatif : la partie 2. S'il existe, il est joué pendant que le papillon se pose. |
| `musique_intro.wav` | La musique, composée par `outils/composer_musique_intro.py`. Relancer `py outils/composer_musique_intro.py` la régénère. |

`scripts/intro.gd` est calé à la main sur la voix actuelle :
- l'instant où passe le papillon à chaque phrase ;
- les sous-titres, à la phrase près ;
- les moments magiques : la gerbe d'or sur « les LIFE », la nuée de papillons sur « papillon d'or », les couleurs qui se fanent sur « l'Oubli » ;
- la pose du papillon, à 66,5 s.

Si la voix change de longueur, tout est étiré en proportion. Si son texte ou son rythme changent, il faut refaire les repères de `TRAJET` et `RECIT` dans `scripts/intro.gd`.

Le paragraphe ci-dessous est la consigne d'origine.

Le jeu cherche la voix ici : `audio/intro/narration_intro.mp3`. Il accepte aussi `.ogg` ou `.wav`.
Sans fichier, l'intro garde les mêmes repères, avec les sous-titres seuls.

## Réglages conseillés

- **Modèle :** Eleven v3. Les balises entre crochets ne marchent qu'avec lui.
- **Stabilité :** « Creative » ou « Natural ». « Robust » ignore presque toutes les balises.
- **Voix :** narratrice ou narrateur posé et chaleureux, plutôt grave, avec du souffle. Une voix de conte, pas de bande-annonce.
- **Rythme :** lent. Les « … » et les retours à la ligne font les pauses. La balise `[pause]` n'est pas garantie en v3, donc je ne m'en sers pas.
- **Export :** MP3 44,1 kHz, un fichier par partie (voir les noms plus haut).
- Si une phrase sort mal, regénère-la seule et recolle-la dans un petit logiciel audio (Audacity, gratuit).

## Le texte (à coller tel quel)

### Partie 1 : le vol du papillon (≈ 85 s)

```
[softly] Il existe des royaumes… qu'on ne trouve sur aucune carte.

[warmly] Ils naissent d'un rire partagé tard dans la nuit. D'une voix familière, au bout d'un écran. D'une main tendue… à quelqu'un qu'on ne connaissait pas encore.

[softly] Le nôtre s'appelle Aurélia.

En son cœur s'élève la Cité de la Chrysalide, sous un ciel qui n'en finit jamais de rougir. Et chaque soir, sur sa Grande Place, ils se retrouvent. Ceux qu'on appelle… [whispers] les LIFE.

[nostalgic] Au début, ce n'étaient que des inconnus. Des pseudos, des messages, des voix qui se croisaient par hasard. Puis les soirées se sont allongées. Les fous rires sont devenus des souvenirs… [softly] et les souvenirs, une famille.

[warmly] Car ici, rien de ce qu'on partage ne se perd jamais tout à fait. Chaque instant vécu ensemble devient un papillon d'or… qui garde en lui un éclat de lumière. Pour toujours.

Cela fait un an que les LIFE écrivent leur histoire. Un an de rencontres, de nuits blanches… et de promesses.

[serious] Mais au nord, au-delà des Jardins du Crépuscule, quelque chose s'éveille. Une ombre, née de tous les moments que personne n'a pris le temps de partager.

[whispers] On l'appelle… l'Oubli.
```

### Partie 2 : le papillon se pose, la caméra recule jusqu'à toi (≈ 13 s)

```
[softly] Ce soir, la Cité fête sa première année. Les lanternes s'allument… le papillon se pose…

[warmly] et quelque part sur la place, une histoire attend qu'on vienne l'écrire.

[whispers] La tienne.
```

## La partie 2

Exporte-la dans un fichier à part, `narration_intro_fin.mp3`. Elle démarre 2 s avant que le papillon se pose ; ses sous-titres viennent de `RECIT_FIN`.
