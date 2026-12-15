class_name ReglesSlitherlink
extends ReglesArcade
## Slitherlink : tout le monde reçoit la même grille ; le premier qui ferme la boucle gagne, et le dernier encore en
## train de chercher perd. « chrono » : cinq minutes pour enchaîner les grilles, chacun à son rythme.
##
## Les grilles viennent du générateur du bot Méphisto (une seule solution, voir GrillesSlitherlink) ; l'une des huit
## symétries est appliquée au hasard. L'hôte vérifie chaque solution.
##
## Actions : {"type": "solution", "numero", "traits"}, {"type": "passer"} (chrono) et {"type": "direct", "avance"}.
## Les arêtes sont numérotées : d'abord les horizontales (n + 1 lignes de n), puis les verticales (n lignes de n + 1).

const JOUE := 0
const FINI := 1
const PARTI := 2
const DUREE := 300.0
const BONUS_TEMPS := 10.0
const PASSER := 15.0
## Contre la montre : points de base et temps de référence de chaque taille.
const CHRONO := {"c5": [100, 45.0], "c6": [250, 80.0], "c8": [600, 160.0]}
const PIECES := {"facile": 5, "moyen": 10, "difficile": 25, "expert": 60}

var mode := "facile"
var etats: Array[int] = []
var ecoule := 0.0
var temps: Array[float] = []
var avances: Array[int] = []
var ordre: Array[int] = []
var scores: Array[int] = []
var resolues: Array[int] = []
var restes: Array[float] = []
var numeros: Array[int] = []
var debuts: Array[float] = []       # quand chacun a reçu sa grille
var grilles: Array[String] = []     # les grilles déjà tirées, les mêmes pour tous


func _preparer() -> void:
	mode = options.get("difficulte", "facile")
	for i in nombre:
		etats.append(JOUE)
		temps.append(0.0)
		avances.append(0)
		scores.append(0)
		resolues.append(0)
		restes.append(DUREE)
		numeros.append(0)
		debuts.append(0.0)
	_tirer(0)


static func niveau_chrono(k: int) -> String:
	return "c5" if k < 2 else ("c6" if k < 4 else "c8")


func _tirer(k: int) -> void:
	while grilles.size() <= k:
		var banque: Array = GrillesSlitherlink.GRILLES[niveau_chrono(grilles.size()) if mode == "chrono" else mode]
		var g := ""
		for essai in 20:
			g = tourner(banque[hasard.randi() % banque.size()], hasard.randi() % 8)
			if not grilles.has(g):
				break
		grilles.append(g)


## Une des huit symétries du carré.
static func tourner(g: String, sens: int) -> String:
	var n := cote(g)
	var r := ""
	for y in n:
		for x in n:
			var a := x
			var b := y
			if sens & 1:
				a = n - 1 - a
			if sens & 2:
				b = n - 1 - b
			r += g[a * n + b] if sens & 4 else g[b * n + a]
	return r


static func cote(g: String) -> int:
	return roundi(sqrt(g.length()))


static func aretes(n: int) -> int:
	return 2 * n * (n + 1)


static func horizontale(n: int, ligne: int, colonne: int) -> int:
	return ligne * n + colonne


static func verticale(n: int, ligne: int, colonne: int) -> int:
	return (n + 1) * n + ligne * (n + 1) + colonne


## Nombre de traits autour d'une case.
static func autour(n: int, traits: PackedByteArray, ligne: int, colonne: int) -> int:
	return int(traits[horizontale(n, ligne, colonne)] == 1) + int(traits[horizontale(n, ligne + 1, colonne)] == 1) \
			+ int(traits[verticale(n, ligne, colonne)] == 1) + int(traits[verticale(n, ligne, colonne + 1)] == 1)


## Les arêtes qui touchent un point (de 2 à 4).
static func du_point(n: int, ligne: int, colonne: int) -> Array[int]:
	var r: Array[int] = []
	if colonne > 0:
		r.append(horizontale(n, ligne, colonne - 1))
	if colonne < n:
		r.append(horizontale(n, ligne, colonne))
	if ligne > 0:
		r.append(verticale(n, ligne - 1, colonne))
	if ligne < n:
		r.append(verticale(n, ligne, colonne))
	return r


## Les deux points d'une arête (x = colonne, y = ligne).
static func bouts(n: int, arete: int) -> Array[Vector2i]:
	var nh := (n + 1) * n
	if arete < nh:
		return [Vector2i(arete % n, arete / n), Vector2i(arete % n + 1, arete / n)]
	var v := arete - nh
	return [Vector2i(v % (n + 1), v / (n + 1)), Vector2i(v % (n + 1), v / (n + 1) + 1)]


## Vrai si les traits (valeur 1) forment une seule boucle qui respecte tous les chiffres.
static func resolue(g: String, traits: PackedByteArray) -> bool:
	var n := cote(g)
	if traits.size() != aretes(n):
		return false
	for i in n * n:
		if g[i] != "." and autour(n, traits, i / n, i % n) != int(g[i]):
			return false
	var total := traits.count(1)
	var depart := traits.find(1)
	if depart < 0:
		return false
	for y in n + 1:
		for x in n + 1:
			var d := 0
			for a in du_point(n, y, x):
				d += int(traits[a] == 1)
			if d != 0 and d != 2:
				return false
	# On suit la boucle depuis un trait : elle doit passer par tous les autres.
	var point: Vector2i = bouts(n, depart)[1]
	var arete := depart
	var longueur := 1
	while longueur <= total:
		var suivante := -1
		for a in du_point(n, point.y, point.x):
			if a != arete and traits[a] == 1:
				suivante = a
		if suivante == depart:
			return longueur == total
		var b := bouts(n, suivante)
		point = b[1] if b[0] == point else b[0]
		arete = suivante
		longueur += 1
	return false


func patience() -> float:
	return INF


func attendus() -> Array[int]:
	var r: Array[int] = []
	if not termine:
		for i in nombre:
			if etats[i] == JOUE:
				r.append(i)
	return r


func avancer(delta: float) -> bool:
	ecoule += delta
	if mode != "chrono":
		return false
	var bouge := false
	for i in nombre:
		if etats[i] == JOUE:
			restes[i] -= delta
			if restes[i] <= 0.0:
				_arreter(i, FINI)
				bouge = true
	return bouge


func agir(action: Dictionary, place: int) -> String:
	if etats[place] != JOUE:
		return "Votre partie est finie."
	match action["type"]:
		"direct":
			if not action.get("avance") is int:
				return "Action inconnue."
			avances[place] = clampi(action["avance"], 0, 100)
		"passer":
			if mode != "chrono":
				return "Impossible de passer cette grille."
			restes[place] -= PASSER
			if restes[place] <= 0.0:
				_arreter(place, FINI)
			else:
				_suivante(place)
		"solution":
			if action.get("numero") != numeros[place]:
				return ""                    # une réponse à la grille précédente
			if not action.get("traits") is PackedByteArray or not resolue(grilles[numeros[place]], action["traits"]):
				return "Cette boucle n'est pas la bonne."
			resolues[place] += 1
			if mode == "chrono":
				var c: Array = CHRONO[niveau_chrono(numeros[place])]
				scores[place] += c[0] + roundi(c[0] * maxf(0.0, 1.0 - (ecoule - debuts[place]) / c[1]))
				restes[place] += BONUS_TEMPS
				_suivante(place)
			else:
				ordre.append(place)
				avances[place] = 100
				_arreter(place, FINI)
		_:
			return "Action inconnue."
	seq += 1
	return ""


func _suivante(place: int) -> void:
	numeros[place] += 1
	debuts[place] = ecoule
	_tirer(numeros[place])


func abandonner(place: int) -> void:
	if not termine and etats[place] == JOUE:
		_arreter(place, PARTI)
		seq += 1


func _arreter(place: int, etat: int) -> void:
	etats[place] = etat
	temps[place] = ecoule
	restes[place] = 0.0
	var reste := etats.count(JOUE)
	if mode == "chrono":
		if reste == 0:
			var mieux := -1
			for i in nombre:
				if etats[i] == FINI:
					mieux = maxi(mieux, scores[i])
			var g: Array[int] = []
			for i in nombre:
				if etats[i] == FINI and scores[i] == mieux:
					g.append(i)
			_finir(g, "chrono")
	elif reste == 0 or (reste == 1 and nombre > 1):
		var g: Array[int] = []
		if not ordre.is_empty():
			g.append(ordre[0])
		elif reste == 1:
			g.append(etats.find(JOUE))
		_finir(g, "boucle" if not ordre.is_empty() else "abandon")


func gain(place: int) -> int:
	if etats[place] == PARTI:
		return 0
	if mode == "chrono":
		return clampi(scores[place] / 60, 0, 60) + (10 if nombre > 1 and gagnants == [place] and scores[place] > 0 else 0)
	if not ordre.has(place):
		return 2 if not ordre.is_empty() else 5
	return int(PIECES[mode]) + (10 if nombre > 1 and gagnants.has(place) else 0)


func vue(place: int) -> Dictionary:
	var v := super(place)
	var moi := maxi(place, 0)
	v.merge({"mode": mode, "grille": grilles[numeros[moi]], "numero": numeros[moi], "etats": etats.duplicate(), "ecoule": ecoule, "temps": temps.duplicate(),
			"avances": avances.duplicate(), "ordre": ordre.duplicate(), "scores": scores.duplicate(), "resolues": resolues.duplicate(), "reste": restes[moi]})
	return v


## Remet une partie seul enregistrée (voir EcranSlitherlink).
func reprendre(grille: String, secondes: float) -> void:
	grilles = [grille]
	ecoule = secondes
	seq += 1
