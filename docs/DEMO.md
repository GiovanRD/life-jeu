# Démo « Le Réveil de la Chrysalide » — cahier des charges

But : une démo courte (8 à 12 minutes), **ultra qualitative et « juicy »** (chaque action procure de la
satisfaction), sur la Grande Place seulement. Rendu visé : **qualité « triple A »**, en Forward+.
Références visuelles (à regarder) : `../documents/visuels/grande_place.jpg` et
`../documents/fiche_projet/reference_intention.webp` (violet, or, vitraux orangés lumineux, marbre clair
brillant, glycines mauves, lanternes dorées, lumière dorée de fin de journée, papillons d'or).

## L'histoire en une phrase

La Grande Place est endormie (lumière éteinte, vitraux gris, fontaine arrêtée). Des papillons de lumière
virevoltent ; chaque papillon attrapé envoie sa lumière au monument. Au bout de 5 paliers, les ailes de
vitrail s'illuminent et s'ouvrent, et la place entière s'éveille en fête.

## Boucle de jeu

1. **Écran titre** : la caméra survole lentement la place endormie, le titre « LIFE — Le Réveil de la
   Chrysalide » ; « Touche l'écran pour commencer ». La caméra plonge vers le joueur.
2. **Attraper** (bouton « Attraper », clic gauche ou E) : saisit le papillon le plus proche devant soi
   (portée ~2,6 m, cône ~70°), avec un geste du personnage. Toucher un papillon pendant un **élan** l'attrape aussi.
   Le papillon éclate en lumière, une traînée part vers le monument (`PlaceEveil.cible_monument()`).
3. **Combo** : enchaîner les captures (moins de 2,5 s entre deux) augmente le combo ; multiplicateur
   x1, x2 (5), x3 (12), x4 (25). Chaque capture joue une note de plus en plus aiguë (gamme pentatonique).
   Le combo retombe après 2,5 s sans capture (avec un petit son « perdu »).
4. **Papillons** :
   - `dore` : commun, lent, 1 point d'énergie ;
   - `irise` : rare, vif, zigzague et s'esquive, 3 points ;
   - `legendaire` : un seul à la fois, plane haut puis descend ; seul, on le fait **fuir** ; il faut l'encercler
     à 2 joueurs ou plus, OU, en solo, réussir 3 attrapés de suite sur lui en moins de 4 s (il ralentit à chaque
     fois). 15 points, ralenti et grosse explosion.
5. **Mouvements** : élan (dash, bouton « Élan », clic droit ou Ctrl), 0,25 s, ~11 m/s, recharge 0,9 s, traînée
   lumineuse ; double saut, puis **planer** en maintenant le saut (descente lente, petites ailes de lumière).
6. **Énergie et paliers** : 0 à 100 points. Paliers à 15, 35, 55, 78 et 100.
   - 1 : les lanternes s'allument une à une ;
   - 2 : la fontaine repart (jets, eau qui chante) ;
   - 3 : les glycines fleurissent et les pétales tombent ;
   - 4 : les vitraux du monument s'illuminent ;
   - 5 : **final** : cinématique (ailes qui s'illuminent et s'ouvrent, nuée de papillons, feu d'artifice,
     lumière qui passe du crépuscule gris au coucher de soleil doré éclatant), puis écran de résultats
     (score, meilleur combo, temps, papillons par type, records) et « Rejouer ».
7. **Multijoueur** : même partie pour tous (l'hôte décide des papillons, de l'énergie et des paliers) ;
   chacun garde son score et son combo.

## Juice (obligatoire, partout)

Micro-arrêt (40 à 80 ms) à chaque capture ; secousse de caméra courte ; vibration du téléphone ;
éclat de particules ; chiffres qui s'envolent ; compteurs qui « sautent » ; FOV qui s'ouvre pendant l'élan ;
personnage qui s'écrase/s'étire au saut et à la réception ; poussière dorée à l'atterrissage ; pétales soulevés
sur le passage ; ralenti sur les légendaires et le final ; bannière à chaque palier ; tout est animé avec des
courbes douces (Tween, TRANS_BACK / TRANS_ELASTIC pour les apparitions).

## Architecture et propriétaires

Tout le code de la démo est dans `scripts/demo/`. La scène principale est `scenes/demo.tscn` (script
`scripts/demo/demo.gd`). L'ancien monde (`monde_test.tscn`) reste dans le projet mais n'est plus lancé.

| Fichier | Classe | Propriétaire | Rôle |
|---|---|---|---|
| `demo.gd` | `Demo` | chef de projet | assemble tout, branche les signaux |
| `ambiance.gd` | `Ambiance` | monde | WorldEnvironment, soleil, ciel, brouillard volumétrique, réglages de qualité, étalonnage selon l'éveil |
| `place_eveil.gd` | `PlaceEveil` | monde | ce qui s'éveille sur la place à chaque palier, et le final |
| `grande_place.gd` (existant) | `GrandePlace` | monde | la place elle-même (à embellir) |
| `partie.gd` | `Partie` | gameplay | états, score, combo, énergie, paliers, records |
| `nuee.gd` | `Nuee` | gameplay (puis reseau pour la synchro) | apparition et vie des papillons |
| `papillon_lumiere.gd` | `PapillonLumiere` | gameplay | un papillon de lumière |
| `juice.gd` | `Juice` | gameplay | micro-arrêt, secousse, vibration, ralenti, coup de FOV |
| `joueur.gd` (existant) | `Joueur` | gameplay | + élan, double saut, planer, écrasement/étirement, geste d'attraper |
| `son.gd` | `Son` | chef de projet | effets sonores et musique adaptative (fichiers dans `audio/demo/`) |
| `hud.gd` | `Hud` | interface | titre, score, combo, ailes de progression, bannières, résultats, pause et qualité |
| `entrees.gd`, `controles_tactiles.gd` | | interface | actions `attraper`, `elan` (+ boutons tactiles) |

## Contrats entre les parties (à respecter à la lettre)

```gdscript
# Partie (gameplay)
enum Etat { TITRE, JEU, FINAL, RESULTATS }
signal etat_change(etat: int)
signal capture(type: String, position: Vector3, combo: int, points: int, par_moi: bool)
signal combo_change(combo: int, multiplicateur: int)
signal combo_perdu(combo: int)
signal energie_change(energie: float, palier: int)      # energie 0..100
signal palier_atteint(palier: int)                      # 1..5 (5 = final)
signal resultats(stats: Dictionary)   # score, meilleur_combo, temps, par_type{dore,irise,legendaire}, record_score, record_combo, nouveau_record
func montrer_titre() -> void          # état TITRE
func commencer() -> void              # TITRE -> JEU (énergie = energie_depart)
func rejouer() -> void                # RESULTATS -> TITRE ou JEU
func fin_du_final() -> void           # appelé quand PlaceEveil.final_termine : FINAL -> RESULTATS
func forcer_final() -> void ; func forcer_resultats() -> void   # outils de test (captures)
func enregistrer_capture(type: String, position: Vector3, par: int) -> void   # appelé par Nuee (par = id réseau du joueur, 1 en solo)
var reseau: Reseau ; var energie_depart := 0.0
var etat: int ; var score: int ; var combo: int ; var energie: float ; var palier: int

# Nuee (gameplay) : vars posées par Demo avant add_child
var partie: Partie ; var place_eveil: PlaceEveil ; var joueur: Joueur ; var reseau: Reseau
func attraper(depuis: Vector3, direction: Vector3, elan: bool) -> bool   # appelé par Joueur

# Hud (interface) : vars posées par Demo
var partie: Partie ; var joueur: Joueur ; var reseau: Reseau ; var place_eveil: PlaceEveil ; var ambiance: Ambiance

# PlaceEveil (monde) : vars posées par Demo
var place: GrandePlace ; var ambiance: Ambiance
func palier(n: int) -> void            # 0 = endormie ; 1..4 ; appelé aussi au démarrage avec 0
func lancer_final() -> void            # cinématique visuelle ; émet `final_termine` à la fin (≈ 12 s)
signal final_termine
func cible_monument() -> Vector3       # où vont les lumières des papillons
func zone_de_vol() -> AABB             # où les papillons peuvent voler (en coordonnées globales)
func camera_titre() -> Array[Transform3D]   # points de passage de la caméra de l'écran titre

# Ambiance (monde)
func eveil(t: float) -> void           # 0 = crépuscule gris endormi … 1 = coucher de soleil doré éclatant
func qualite(niveau: int) -> void      # 0 bas, 1 moyen, 2 haut, 3 ultra

# Juice (gameplay), nœud enfant de Demo, accessible par Juice.instance
func micro_arret(duree: float) ; func secousse(force: float) ; func vibrer(ms: int)
func ralenti(facteur: float, duree: float) ; func coup_fov(degres: float, duree: float)

# Son (chef de projet), accessible par Son.instance
func jouer(nom: String, position = null, hauteur := 1.0, volume_db := 0.0) -> void
func note_combo(combo: int) -> void ; func combo_perdu() -> void
func musique_palier(palier: int) -> void ; func musique_final() -> void ; func musique_titre() -> void
```

Noms de sons disponibles pour `Son.jouer` : `attraper`, `attraper_irise`, `attraper_legendaire`, `elan`,
`saut`, `double_saut`, `planer`, `atterrir`, `pas`, `palier`, `lumiere_vers_monument`, `ui_clic`,
`ui_apparition`, `banniere`, `feu_artifice`, `eclaboussure`, `combo_perdu`, `record`.

## Qualité exigée

- Rien de « gris » ni de plat : matériaux PBR (marbre poli qui reflète, or métallique, vitraux émissifs),
  lumière chaude et contrastée, ombres douces, occlusion ambiante, reflets à l'écran, brouillard volumétrique
  avec rayons de lumière, bloom maîtrisé, étalonnage soigné.
- Textures téléchargées (CC0, Poly Haven) : `textures/place/marble_tiles_*` (dallage), `textures/place/marble_01_*`
  (pierre polie), `textures/ciel/belfast_sunset_puresky_4k.hdr` (ciel, lumière, reflets).
- Fluide : viser 60 i/s sur PC au réglage « haut ». Mesurer avant/après.
- Code propre, dans le style du projet (voir `CLAUDE.md`).

## Tests

- Test de logique sans fenêtre : voir `CLAUDE.md`.
- **Aucune fenêtre pendant les tests** (demande de l'utilisateur, 14/12/2026) : `-Capture` est bloqué dans `tester.ps1`.
- Captures d'écran (bloquées, seulement si l'utilisateur les autorise de nouveau) : `powershell -File outils/tester.ps1 -Capture <fichier.png> [-Delai 6] [-Vue "x,y,z,cx,cy,cz"] [-Etat jeu|titre|final] [-Energie 40]`.
  Toujours passer par `outils/tester.ps1` : il garantit qu'un seul Godot tourne à la fois.
