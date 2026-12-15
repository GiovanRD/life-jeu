class_name ReglesTopcap
extends ReglesArcade
## TopCap, repris de l'application de la taverne : plateau 6 × 6, quatre capsules chacun. Une capsule avance en ligne
## droite d'exactement autant de cases qu'elle a de voisines (des deux couleurs, sur les huit cases autour).
## Poser une capsule sur la bouteille adverse gagne ; ne plus pouvoir bouger perd.
##
## Case = rangée × 6 + colonne. Valeur : 0 vide, sinon place + 1.

const N := 6
const NB := 36
const DEPART := "..B......B..A...B..A...B..A......A.."
const BOUTEILLES: Array[int] = [30, 5]      # place 0 en bas à gauche, place 1 en haut à droite
const DIRS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const VICTOIRE := 100000
const DELAI := 1500

var plateau := PackedByteArray()
var tour := 0
var coups := 0
var dernier := {}                   # {de, vers, place}

var _fin_reflexion := 0
var _trop_long := false


func _preparer() -> void:
	plateau.resize(NB)
	for i in NB:
		plateau[i] = {".": 0, "A": 1, "B": 2}[DEPART[i]]
	tour = hasard.randi() % 2


static func voisines(b: PackedByteArray, i: int) -> int:
	var n := 0
	var x := i % N
	var y := i / N
	for d in DIRS:
		var c := x + d.x
		var r := y + d.y
		if c >= 0 and c < N and r >= 0 and r < N and b[r * N + c] != 0:
			n += 1
	return n


## Les cases où la capsule `i` peut se poser.
static func arrivees(b: PackedByteArray, i: int) -> Array[int]:
	var l: Array[int] = []
	if b[i] == 0:
		return l
	var n := voisines(b, i)
	if n == 0 or n >= N:
		return l
	var x := i % N
	var y := i / N
	for d in DIRS:
		var fx := x + d.x * n
		var fy := y + d.y * n
		if fx < 0 or fx >= N or fy < 0 or fy >= N:
			continue
		var pas := d.y * N + d.x
		var ok := true
		for k in range(1, n + 1):
			if b[i + pas * k] != 0:
				ok = false
				break
		if ok and i + pas * n != BOUTEILLES[b[i] - 1]:
			l.append(i + pas * n)
	return l


## Tous les coups d'une place : Vector2i(départ, arrivée).
static func coups_de(b: PackedByteArray, place: int) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	for i in NB:
		if b[i] == place + 1:
			for f in arrivees(b, i):
				l.append(Vector2i(i, f))
	return l


func attendus() -> Array[int]:
	var r: Array[int] = []
	if not termine:
		r.append(tour)
	return r


func agir(action: Dictionary, place: int) -> String:
	if action["type"] != "jouer" or not action.get("de") is int or not action.get("vers") is int:
		return "Action inconnue."
	if place != tour:
		return "Ce n'est pas votre tour."
	var de: int = action["de"]
	var vers: int = action["vers"]
	if de < 0 or de >= NB or plateau[de] != place + 1:
		return "Choisissez une de vos capsules."
	if not arrivees(plateau, de).has(vers):
		return "Cette capsule ne peut pas aller là."
	plateau[vers] = plateau[de]
	plateau[de] = 0
	dernier = {"de": de, "vers": vers, "place": place}
	coups += 1
	seq += 1
	if vers == BOUTEILLES[1 - place]:
		_finir([place], "bouteille")
	elif coups_de(plateau, 1 - place).is_empty():
		_finir([place], "bloque")
	else:
		tour = 1 - tour
	return ""


func vue(place: int) -> Dictionary:
	var v := super(place)
	v.merge({"plateau": plateau, "tour": tour, "dernier": dernier.duplicate(), "coups": coups})
	return v


# ---------------------------------------------------------------- l'automate

static func _evaluer_cote(b: PackedByteArray, place: int) -> int:
	var but := BOUTEILLES[1 - place]
	var s := 0
	var mieux := 9
	for i in NB:
		if b[i] == place + 1:
			var d := maxi(absi(i / N - but / N), absi(i % N - but % N))
			s += (6 - d) * 10
			mieux = mini(mieux, d)
	return s + (6 - mieux) * 15 + coups_de(b, place).size() * 2


static func evaluer(b: PackedByteArray, place: int) -> int:
	return _evaluer_cote(b, place) - _evaluer_cote(b, 1 - place)


static func _apres(b: PackedByteArray, c: Vector2i) -> PackedByteArray:
	var a := b.duplicate()
	a[c.y] = a[c.x]
	a[c.x] = 0
	return a


func _negamax(b: PackedByteArray, place: int, prof: int, alpha: int, beta: int) -> int:
	if prof & 1 == 0 and Time.get_ticks_msec() > _fin_reflexion:
		_trop_long = true
		return 0
	var l := coups_de(b, place)
	if l.is_empty():
		return -VICTOIRE - prof
	for c in l:
		if c.y == BOUTEILLES[1 - place]:
			return VICTOIRE + prof
	if prof == 0:
		return evaluer(b, place)
	var mieux := -VICTOIRE * 10
	for c in l:
		var v := -_negamax(_apres(b, c), 1 - place, prof - 1, -beta, -alpha)
		if _trop_long:
			return 0
		mieux = maxi(mieux, v)
		alpha = maxi(alpha, v)
		if alpha >= beta:
			break
	return mieux


## Chaque coup et sa note, du meilleur au moins bon : [[coup, note]…].
func noter(place: int, prof: int) -> Array:
	var l := []
	for c in coups_de(plateau, place):
		l.append([c, VICTOIRE * 2 if c.y == BOUTEILLES[1 - place] else -_negamax(_apres(plateau, c), 1 - place, prof - 1, -VICTOIRE * 10, VICTOIRE * 10)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return l


func bot(place: int, niveau: int) -> Dictionary:
	var c := _choisir(place, niveau)
	return {"type": "jouer", "de": c.x, "vers": c.y}


func _choisir(place: int, niveau: int) -> Vector2i:
	var l := coups_de(plateau, place)
	var gagnant := l.filter(func(c: Vector2i) -> bool: return c.y == BOUTEILLES[1 - place])
	_trop_long = false
	_fin_reflexion = Time.get_ticks_msec() + 60000
	if niveau == 1:
		if not gagnant.is_empty() and hasard.randf() < 0.6:
			return gagnant[0]
		if hasard.randf() < 0.5:
			return l[hasard.randi() % l.size()]
		var n := noter(place, 1)
		return n[hasard.randi() % mini(n.size(), maxi(2, ceili(n.size() / 2.0)))][0]
	if not gagnant.is_empty():
		return gagnant[0]
	if niveau == 2:
		var n := noter(place, 2)
		var bons := n.filter(func(s: Array) -> bool: return s[1] >= n[0][1] - 12 and s[1] > -VICTOIRE / 2)
		if bons.is_empty():
			bons = n
		return bons[hasard.randi() % bons.size()][0]
	var mieux := l[0]
	_fin_reflexion = Time.get_ticks_msec() + DELAI
	for prof in range(2, 11):
		var n := noter(place, prof)
		if _trop_long:
			break
		var egaux := n.filter(func(s: Array) -> bool: return s[1] == n[0][1])
		mieux = egaux[hasard.randi() % egaux.size()][0]
		if n[0][1] > VICTOIRE / 2:
			break
	return mieux
