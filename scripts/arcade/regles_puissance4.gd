class_name ReglesPuissance4
extends ReglesArcade
## Puissance 4, repris du bot Méphisto : 7 colonnes, 6 rangées, quatre jetons alignés gagnent, le plateau plein est
## un match nul. Le premier joueur est tiré au sort.
##
## Case = rangée × 7 + colonne, la rangée 0 en haut. Valeur : 0 vide, sinon place + 1.

const C := 7
const R := 6
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]      # (colonne, rangée)
const ORDRE: Array[int] = [3, 2, 4, 1, 5, 0, 6]
const PROFONDEUR: Array[int] = [0, 2, 5, 8]
const VICTOIRE := 100000
## Temps de réflexion au plus (ms) : au-delà, l'automate joue ce qu'il a trouvé de mieux en cherchant moins loin.
const DELAI := 2500

static var _fenetres := PackedInt64Array()

var plateau := PackedByteArray()
var tour := 0
var coups := 0
var dernier := -1
var ligne: Array[int] = []

var _fin_reflexion := 0
var _trop_long := false


func _preparer() -> void:
	plateau.resize(C * R)
	plateau.fill(0)
	tour = hasard.randi() % 2


static func libre(b: PackedByteArray, c: int) -> int:
	for r in range(R - 1, -1, -1):
		if b[r * C + c] == 0:
			return r
	return -1


## Les cases alignées avec `i` si elles sont au moins quatre, sinon une liste vide.
static func quatre(b: PackedByteArray, i: int) -> Array[int]:
	var s := b[i]
	for d in DIRS:
		var l: Array[int] = [i]
		for k: int in [1, -1]:
			var p := Vector2i(i % C, i / C) + d * k
			while p.x >= 0 and p.x < C and p.y >= 0 and p.y < R and b[p.y * C + p.x] == s:
				l.append(p.y * C + p.x)
				p += d * k
		if l.size() >= 4:
			return l
	return []


func attendus() -> Array[int]:
	var r: Array[int] = []
	if not termine:
		r.append(tour)
	return r


func agir(action: Dictionary, place: int) -> String:
	if action["type"] != "jouer" or not action.get("colonne") is int:
		return "Action inconnue."
	if place != tour:
		return "Ce n'est pas votre tour."
	var c: int = action["colonne"]
	if c < 0 or c >= C:
		return "Cette colonne n'existe pas."
	var r := libre(plateau, c)
	if r < 0:
		return "Cette colonne est pleine."
	dernier = r * C + c
	plateau[dernier] = place + 1
	coups += 1
	seq += 1
	ligne = quatre(plateau, dernier)
	if not ligne.is_empty():
		_finir([place], "quatre")
	elif coups >= C * R:
		_finir([], "plein")
	else:
		tour = 1 - tour
	return ""


func vue(place: int) -> Dictionary:
	var v := super(place)
	v.merge({"plateau": plateau, "tour": tour, "dernier": dernier, "ligne": ligne.duplicate()})
	return v


# ---------------------------------------------------------------- l'automate (negamax, plateau en bits)

## Bit d'une case : colonne × 7 + hauteur depuis le bas ; le septième bit de chaque colonne reste vide.
static func _bits(b: PackedByteArray, joueur: int) -> int:
	var m := 0
	for i in b.size():
		if b[i] == joueur:
			m |= 1 << ((i % C) * 7 + R - 1 - i / C)
	return m


static func _gagne(m: int) -> bool:
	for d: int in [1, 7, 6, 8]:
		var x := m & (m >> d)
		if x & (x >> (2 * d)):
			return true
	return false


static func _preparer_fenetres() -> void:
	if not _fenetres.is_empty():
		return
	var f := PackedInt64Array()
	for c in C:
		for h in R:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var bout := Vector2i(c, h) + d * 3
				if bout.x < 0 or bout.x >= C or bout.y < 0 or bout.y >= R:
					continue
				var m := 0
				for k in 4:
					m |= 1 << ((c + d.x * k) * 7 + h + d.y * k)
				f.append(m)
	_fenetres = f


static func _evaluer(moi: int, lui: int) -> int:
	var v := 0
	for f in _fenetres:
		var m := moi & f
		var t := lui & f
		if m:
			if t:
				continue
			m &= m - 1
			v += 1 if m == 0 else (8 if m & (m - 1) == 0 else 60)
		elif t:
			t &= t - 1
			v -= 1 if t == 0 else (9 if t & (t - 1) == 0 else 70)
	var centre := 63 << 21
	var a := moi & centre
	while a:
		a &= a - 1
		v += 3
	a = lui & centre
	while a:
		a &= a - 1
		v -= 3
	return v


func _negamax(moi: int, lui: int, prof: int, alpha: int, beta: int, n: int) -> int:
	if n >= C * R:
		return 0
	var tout := moi | lui
	var bits: Array[int] = []
	for c in ORDRE:
		var col := (tout >> (c * 7)) & 63
		if col == 63:
			continue
		var b := (col + 1) << (c * 7)
		if _gagne(moi | b):
			return VICTOIRE + prof
		bits.append(b)
	if prof == 0:
		return _evaluer(moi, lui)
	if prof >= 3 and Time.get_ticks_msec() > _fin_reflexion:
		_trop_long = true
	if _trop_long:
		return 0
	var mieux := -VICTOIRE * 10
	for b in bits:
		var v := -_negamax(lui, moi | b, prof - 1, -beta, -alpha, n + 1)
		if v > mieux:
			mieux = v
		if v > alpha:
			alpha = v
		if alpha >= beta:
			break
	return mieux


## Les meilleures colonnes en cherchant `prof` coups plus loin.
func meilleures(place: int, prof: int) -> Array[int]:
	_preparer_fenetres()
	var moi := _bits(plateau, place + 1)
	var lui := _bits(plateau, 2 - place)
	var mieux := -VICTOIRE * 10
	var choix: Array[int] = []
	for c in ORDRE:
		var col := ((moi | lui) >> (c * 7)) & 63
		if col == 63:
			continue
		var b := (col + 1) << (c * 7)
		var v := VICTOIRE * 9 if _gagne(moi | b) else -_negamax(lui, moi | b, prof - 1, -VICTOIRE * 10, VICTOIRE * 10, coups + 1)
		if v > mieux:
			mieux = v
			choix = [c]
		elif v == mieux:
			choix.append(c)
	return choix


func bot(place: int, niveau: int) -> Dictionary:
	if niveau == 1 and hasard.randf() < 0.35:
		var libres := ORDRE.filter(func(c: int) -> bool: return libre(plateau, c) >= 0)
		return {"type": "jouer", "colonne": libres[hasard.randi() % libres.size()]}
	_fin_reflexion = Time.get_ticks_msec() + DELAI
	_trop_long = false
	var choix: Array[int] = []
	for prof in range(mini(PROFONDEUR[niveau], 4 if niveau == 3 else 9), PROFONDEUR[niveau] + 1, 2):
		var essai := meilleures(place, prof)
		if _trop_long and not choix.is_empty():
			break
		choix = essai
	return {"type": "jouer", "colonne": choix[hasard.randi() % choix.size()]}
