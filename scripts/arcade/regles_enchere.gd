class_name ReglesEnchere
extends ReglesArcade
## Enchère royale, reprise du bot Méphisto. Plateau 11 × 11 ; à tour de rôle un joueur désigne trois cases vides
## alignées, les deux misent dessus en secret (1 point au moins par case), la plus forte mise prend la case, et
## l'égalité va à celui qui n'a pas choisi. Aligner exactement cinq jetons gagne.
##
## Case = rangée × 11 + colonne. Valeur : 0 vide, sinon place + 1.

const N := 11
const NB := N * N
const POINTS_DEPART := 10
const GAIN := 10
const POINTS_MAX := 16
const CHOISIR := "choisir"
const MISER := "miser"
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]      # (colonne, rangée)
const POIDS: Array[int] = [1, 6, 30, 160, 3000]

static var _par_case := []
static var _verrou := Mutex.new()

var plateau := PackedByteArray()
var tour := 1
var choisit := 0
var phase := CHOISIR
var points: Array[int] = [POINTS_DEPART, POINTS_DEPART]
var cases: Array[int] = []
var mises := {}                     # place -> trois mises ; secret
var dernier := {}                   # le tour précédent : {tour, cases, choisit, mises: [a, b], pris: [place…]}
var ligne: Array[int] = []


func _preparer() -> void:
	plateau.resize(NB)
	plateau.fill(0)
	choisit = hasard.randi() % 2


static func nom_case(i: int) -> String:
	return "ABCDEFGHIJK"[i % N] + str(i / N + 1)


## Les trois cases triées si elles sont vides et se suivent en ligne droite, sinon une liste vide.
static func segment(b: PackedByteArray, choix: Array[int]) -> Array[int]:
	if choix.size() != 3:
		return []
	var t := choix.duplicate()
	t.sort()
	for i in t:
		if i < 0 or i >= NB or b[i] != 0:
			return []
	var p := t.map(func(i: int) -> Vector2i: return Vector2i(i % N, i / N))
	if p[1] - p[0] != p[2] - p[1] or not DIRS.has(p[1] - p[0]):
		return []
	return t


static func segments_libres(b: PackedByteArray) -> Array:
	var r := []
	for y in N:
		for x in N:
			if b[y * N + x] != 0:
				continue
			for d in DIRS:
				var f := Vector2i(x, y) + d * 2
				if f.x < 0 or f.x >= N or f.y >= N:
					continue
				var m := Vector2i(x, y) + d
				if b[m.y * N + m.x] == 0 and b[f.y * N + f.x] == 0:
					r.append([y * N + x, m.y * N + m.x, f.y * N + f.x] as Array[int])
	return r


## Une ligne d'exactement cinq jetons de la place `s`, sinon une liste vide.
static func cinq(b: PackedByteArray, s: int) -> Array[int]:
	var v := s + 1
	for y in N:
		for x in N:
			if b[y * N + x] != v:
				continue
			for d in DIRS:
				var avant := Vector2i(x, y) - d
				if avant.x >= 0 and avant.x < N and avant.y >= 0 and b[avant.y * N + avant.x] == v:
					continue
				var l: Array[int] = []
				var p := Vector2i(x, y)
				while p.x >= 0 and p.x < N and p.y < N and b[p.y * N + p.x] == v:
					l.append(p.y * N + p.x)
					p += d
				if l.size() == 5:
					return l
	return []


func attendus() -> Array[int]:
	var r: Array[int] = []
	if termine:
		return r
	if phase == CHOISIR:
		r.append(choisit)
	else:
		for i in 2:
			if not mises.has(i):
				r.append(i)
	return r


func agir(action: Dictionary, place: int) -> String:
	if not attendus().has(place):
		return "Attendez votre adversaire."
	match action["type"]:
		"choisir":
			if phase != CHOISIR:
				return "Les cases sont déjà choisies."
			var s := segment(plateau, entiers(action.get("cases"), 3, 0, NB - 1))
			if s.is_empty():
				return "Il faut trois cases vides qui se touchent en ligne droite."
			cases = s
			phase = MISER
			seq += 1
			return ""
		"miser":
			if phase != MISER:
				return "Les cases ne sont pas encore choisies."
			var m := entiers(action.get("mises"), 3, 1, POINTS_MAX)
			if m.is_empty() or m[0] + m[1] + m[2] > points[place]:
				return "Misez au moins 1 point par case, sans dépasser vos points."
			mises[place] = m
			seq += 1
			if mises.size() == 2:
				_resoudre()
			return ""
	return "Action inconnue."


func _resoudre() -> void:
	var autre := 1 - choisit
	var pris: Array[int] = []
	for k in 3:
		var w := 0 if mises[0][k] > mises[1][k] else (1 if mises[1][k] > mises[0][k] else autre)
		plateau[cases[k]] = w + 1
		pris.append(w)
	dernier = {"tour": tour, "cases": cases.duplicate(), "choisit": choisit, "mises": [mises[0], mises[1]], "pris": pris}
	var l0 := cinq(plateau, 0)
	var l1 := cinq(plateau, 1)
	if not l0.is_empty() or not l1.is_empty():
		var g := autre if not l0.is_empty() and not l1.is_empty() else (0 if not l0.is_empty() else 1)
		ligne = l0 if g == 0 else l1
		_finir([g], "cinq")
		return
	for i in 2:
		points[i] = mini(POINTS_MAX, points[i] - mises[i][0] - mises[i][1] - mises[i][2] + GAIN)
	mises = {}
	cases = []
	if segments_libres(plateau).is_empty():
		_finir([], "plein")
		return
	tour += 1
	choisit = autre
	phase = CHOISIR


func vue(place: int) -> Dictionary:
	var v := super(place)
	v.merge({"plateau": plateau, "tour": tour, "choisit": choisit, "phase": phase, "points": points.duplicate(), "cases": cases.duplicate(),
			"dernier": dernier.duplicate(true), "ligne": ligne.duplicate(), "ma_mise": mises.get(place, [])})
	return v


# ---------------------------------------------------------------- l'automate

## Pour chaque case, les alignements de cinq cases qui passent par elle.
static func _alignements() -> Array:
	_verrou.lock()
	if _par_case.is_empty():
		var tout := []
		for i in NB:
			tout.append([])
		for y in N:
			for x in N:
				for d in DIRS:
					var f := Vector2i(x, y) + d * 4
					if f.x < 0 or f.x >= N or f.y >= N:
						continue
					var l := PackedInt32Array()
					for k in 5:
						l.append((y + d.y * k) * N + x + d.x * k)
					for i in l:
						tout[i].append(l)
		_par_case = tout
	_verrou.unlock()
	return _par_case


static func valeur(b: PackedByteArray, i: int, s: int) -> int:
	var moi := s + 1
	var v := 0
	for l: PackedInt32Array in _alignements()[i]:
		var n := 0
		for k in l:
			if b[k] == moi:
				n += 1
			elif b[k] != 0:
				n = -1
				break
		if n >= 0:
			v += POIDS[mini(n, 4)]
	return v


static func importance(b: PackedByteArray, i: int, s: int) -> float:
	return valeur(b, i, s) + 0.85 * valeur(b, i, 1 - s)


## Facile : choix et mises au petit bonheur une fois sur deux ; moyen : le bot de Méphisto.
func bot(place: int, niveau: int) -> Dictionary:
	var etourdi := niveau == 1 and hasard.randf() < 0.5
	if phase == CHOISIR:
		var segs := segments_libres(plateau)
		if etourdi:
			return {"type": "choisir", "cases": segs[hasard.randi() % segs.size()]}
		var notes := PackedFloat64Array()
		for i in NB:
			notes.append(importance(plateau, i, place) if plateau[i] == 0 else 0.0)
		var classes := segs.map(func(s: Array) -> Array: return [notes[s[0]] + notes[s[1]] + notes[s[2]], s])
		classes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		return {"type": "choisir", "cases": classes[hasard.randi() % mini(3, classes.size())][1]}
	var w: Array[float] = []
	for i in cases:
		w.append(1.0 if etourdi else importance(plateau, i, place))
	# Au niveau difficile, il concentre ses points sur la case qui compte (cinq parties gagnées sur six contre le moyen).
	var mises_choisies := repartir(w, points[place], hasard.randi() % 3, 9, 2.0) if niveau == 3 else repartir(w, points[place], hasard.randi() % 6)
	return {"type": "miser", "mises": mises_choisies}


## Répartit les points selon l'importance des cases ; tout est misé si l'une d'elles peut décider de la partie.
static func repartir(w: Array[float], pts: int, alea: int, base := 7, exposant := 1.15) -> Array[int]:
	var critique: bool = w.max() >= 2500.0
	var total := pts if critique else mini(pts, base + alea)
	var m: Array[int] = [1, 1, 1]
	var reste := total - 3
	var poids := w.map(func(x: float) -> float: return pow(x + 1.0, exposant))
	var somme: float = poids[0] + poids[1] + poids[2]
	var parts := poids.map(func(x: float) -> float: return (total - 3) * x / somme)
	var ordre := [0, 1, 2]
	for k in 3:
		m[k] += int(parts[k])
		reste -= int(parts[k])
	ordre.sort_custom(func(a: int, b: int) -> bool:
		var fa: float = fmod(parts[a], 1.0)
		var fb: float = fmod(parts[b], 1.0)
		return a < b if fa == fb else fa > fb)
	for k: int in ordre:
		if reste > 0:
			m[k] += 1
			reste -= 1
	return m
