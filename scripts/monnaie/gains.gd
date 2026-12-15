class_name Gains
extends Node
## Ce que le jeu rapporte en pièces papillon (voir Monnaie) : captures, fin de partie, lieux découverts.
##
## Équilibre : une partie complète (8 à 12 minutes, environ 470 captures en solo : 400 dorés, 65 irisés, 5 à 7
## légendaires) rapporte autour de 700 pièces, plus 100 à 200 à la fin. À 10 pièces la mise, cela fait
## 80 à 90 tours de jeu au casino : largement de quoi s'amuser un moment, sans que les mises deviennent
## indifférentes. À plusieurs, chacun attrape moins de papillons mais la partie va plus vite.
## Une partie quittée en route garde ses pièces de captures ; seule la prime de fin est perdue.

const CAPTURE := {"dore": 1, "irise": 3, "legendaire": 15}
## Prime de fin : PAR_CAPTURE pièces par papillon attrapé, jusqu'à EVEIL (on l'a donc presque toujours en
## entier, sauf si l'on arrive chez un ami juste pour le final).
const EVEIL := 100
const PAR_CAPTURE := 5
## Une pièce par capture du meilleur combo, jusqu'à COMBO_MAX ; et une prime si un record est battu.
const COMBO_MAX := 50
const RECORD := 50
const DECOUVERTE := 40

var partie: Partie
## Pièces gagnées par les captures de la partie en cours.
var captures := 0
var nombre := 0


func _ready() -> void:
	if partie:
		partie.capture.connect(_sur_capture)
		partie.etat_change.connect(func(e: int) -> void:
			if e == Partie.Etat.TITRE:
				captures = 0
				nombre = 0)


func _sur_capture(type: String, _position: Vector3, _combo: int, _points: int, par_moi: bool) -> void:
	if not par_moi:
		return
	var n := int(CAPTURE.get(type, 1))
	captures += n
	nombre += 1
	Monnaie.gagner(n, "capture")


## Verse la prime de fin de partie. Renvoie le détail pour l'écran de résultats.
func fin_de_partie(stats: Dictionary) -> Dictionary:
	var eveil := mini(nombre * PAR_CAPTURE, EVEIL)
	var combo := mini(int(stats.get("meilleur_combo", 0)), COMBO_MAX)
	var record := RECORD if bool(stats.get("nouveau_record", false)) and nombre > 0 else 0
	var prime := eveil + combo + record
	Monnaie.gagner(prime, "fin de partie")
	return {"captures": captures, "eveil": eveil, "combo": combo, "record": record, "total": captures + prime}


## Le joueur entre dans un lieu : renvoie les pièces gagnées (0 s'il le connaissait déjà).
func decouverte(id: String) -> int:
	if not Monnaie.decouvrir(id):
		return 0
	Monnaie.gagner(DECOUVERTE, "découverte")
	return DECOUVERTE
