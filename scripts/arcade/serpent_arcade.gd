class_name SerpentArcade
extends RefCounted
## Le Snake du bot Méphisto, sans affichage : grille 23 × 21, fruits à 10 points × niveau, un fruit d'or tous les
## sept fruits (50 × niveau, pendant 6 secondes), de plus en plus vite.
##
## Tout dépend de la graine et des virages : une partie se rejoue à l'identique (`rejouer`), ce qui permet à l'hôte
## de vérifier un score.

const NX := 23
const NY := 21
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const RIEN := Vector2i(-1, -1)
const DUREE_OR := 6.0
const PAS_MAX := 60000

var corps: Array[Vector2i] = []
var direction := Vector2i(1, 0)
var fruit := RIEN
var dore := RIEN
var dore_reste := 0.0
var score := 0
var manges := 0
var pas := 0
var vivant := true
## Ce qui s'est passé au dernier pas : "", "fruit", "or" ou "mort".
var evenement := ""
## Chaque virage demandé : numéro du pas × 4 + direction.
var virages := PackedInt32Array()

var _file: Array[Vector2i] = []
var _hasard := RandomNumberGenerator.new()


func _init(graine := 0) -> void:
	_hasard.seed = graine
	var m := Vector2i(NX / 2, NY / 2)
	corps = [m, m - Vector2i(1, 0), m - Vector2i(2, 0)]
	fruit = _case_libre()


func niveau() -> int:
	return 1 + manges / 5


## Cases par seconde.
func vitesse() -> float:
	return minf(17.0, 7.0 + manges * 0.25)


func _case_libre() -> Vector2i:
	for k in 500:
		var c := Vector2i(_hasard.randi() % NX, _hasard.randi() % NY)
		if not corps.has(c) and c != fruit and c != dore:
			return c
	return Vector2i.ZERO


## Demande un virage (deux au plus d'avance, jamais de demi-tour).
func tourner(d: int) -> void:
	var v := DIRECTIONS[d]
	var ref: Vector2i = _file.back() if not _file.is_empty() else direction
	if not vivant or _file.size() >= 2 or ref == v or ref == -v:
		return
	_file.append(v)
	virages.append(pas * 4 + d)


func avancer() -> void:
	if not vivant:
		return
	evenement = ""
	var duree := 1.0 / vitesse()
	pas += 1
	if not _file.is_empty():
		direction = _file.pop_front()
	var tete := corps[0] + direction
	var touche := corps.find(tete)
	if tete.x < 0 or tete.y < 0 or tete.x >= NX or tete.y >= NY or (touche >= 0 and touche < corps.size() - 1) or pas >= PAS_MAX:
		vivant = false
		evenement = "mort"
		return
	corps.push_front(tete)
	dore_reste -= duree
	if tete == fruit:
		evenement = "fruit"
		manges += 1
		score += 10 * niveau()
		fruit = _case_libre()
		if manges % 7 == 0:
			dore = _case_libre()
			dore_reste = DUREE_OR
	elif tete == dore:
		evenement = "or"
		score += 50 * niveau()
		dore = RIEN
	else:
		corps.pop_back()
	if dore_reste <= 0.0:
		dore = RIEN


## Le score obtenu avec ces virages, arrêté au pas `fin` ; -1 si la liste est impossible.
static func rejouer(graine: int, liste: PackedInt32Array, fin: int) -> int:
	if fin < 0 or fin > PAS_MAX:
		return -1
	var s := SerpentArcade.new(graine)
	var i := 0
	while s.vivant and s.pas < fin:
		while i < liste.size() and liste[i] / 4 <= s.pas:
			if liste[i] < 0 or liste[i] / 4 < s.pas:
				return -1
			s.tourner(liste[i] % 4)
			i += 1
		s.avancer()
	return s.score
