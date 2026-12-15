class_name Promenade
extends Lieu
## La promenade qui fait le tour de la Cité et relie les cinq lieux : dalles claires bordées de lumière
## (chemin de terre dans la forêt), lanternes, hortensias, étendards, poteaux indicateurs et arbres d'alignement.

const ARBRES_TOUS_LES := 15.0
## Là où la bordure s'ouvre sur une allée : [centre, rayon].
const OUVERTURES := [
	[Vector2(111.2, 12.3), 4.2],      # carrefour de la Porte de l'Est
	[Vector2(114.6, 3.0), 1.7],       # tour du lac, au sud
	[Vector2(114.6, -22.0), 2.3],     # passerelle du quai
	[Vector2(114.6, -51.0), 1.7],     # tour du lac, au nord
	[Vector2(118.4, -95.4), 2.2],     # Jardin des Glycines, allée du pont
	[Vector2(115.2, -105.4), 2.2],    # Jardin des Glycines, allée du kiosque
	[Vector2(115.6, 50.8), 3.6],      # Grande Roue
	[Vector2(-42.0, 140.0), 9.7],     # parvis de la Bibliothèque
	[Vector2(20.0, -128.5), 2.6],     # tapis rouge du Casino
]


func construire() -> void:
	_preparer(515)
	decoupe = 48.0
	var tours := 0
	for troncon: Array in PlanLieux.PROMENADE:
		var points := PackedVector2Array(troncon[2])
		var foret: bool = troncon[1] == "terre"
		_chemin(points, 3.4 if foret else PlanLieux.LARGEUR_PROMENADE, troncon[1], false)
		if not foret:
			_bordures(lisser(points))
		_bord(lisser(points), foret, tours)
		tours += 1
	_poteaux()
	_terminer()


## Bordures de marbre et filets de lumière, interrompus là où part une allée (voir OUVERTURES).
func _bordures(courbe: PackedVector2Array) -> void:
	var n := courbe.size()
	for s: float in [-1.0, 1.0]:
		var a := s * PlanLieux.LARGEUR_PROMENADE * 0.5
		var morceau := PackedVector2Array()
		for i in n + 1:
			var ouvert := i == n
			if not ouvert:
				var d := (courbe[mini(i + 1, n - 1)] - courbe[maxi(i - 1, 0)]).normalized()
				var p := courbe[i] + Vector2(-d.y, d.x) * a
				for o: Array in OUVERTURES:
					ouvert = ouvert or p.distance_to(o[0]) < o[1]
			if not ouvert:
				morceau.append(courbe[i])
				continue
			if morceau.size() > 1:
				_ruban(morceau, minf(a, a + s * 0.3), maxf(a, a + s * 0.3), 0.16, "marbre")
				_ruban(morceau, a - 0.03 - s * 0.03, a + 0.03 - s * 0.03, 0.10, "liseuse")
			morceau = PackedVector2Array()


## Ce qui borde le chemin, en quinconce. Dans un lieu, c'est le lieu qui décore ses abords.
func _bord(courbe: PackedVector2Array, foret: bool, graine: int) -> void:
	var fait := 0.0
	var rang := graine
	for i in range(1, courbe.size()):
		fait += courbe[i].distance_to(courbe[i - 1])
		if fait < ARBRES_TOUS_LES * 0.5:
			continue
		fait = 0.0
		rang += 1
		var d := (courbe[i] - courbe[i - 1]).normalized()
		var cote := Vector2(-d.y, d.x) * (1.0 if rang % 2 == 0 else -1.0)
		var bord := courbe[i] + cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 0.9)
		if _libre(bord, 1.0):
			_lanterne_papillon(_v3(bord, _sol(bord.x, bord.y)), 1.15, atan2(cote.x, cote.y), rang % 4 == 0)
		var face := courbe[i] - cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 1.2)
		if _libre(face, 1.0):
			_hortensia(_v3(face, _sol(face.x, face.y)), _hasard.randf_range(1.0, 1.4), BLANCS if foret else ROSES)
		if rang % 2 == 0:
			var arbre := courbe[i] + cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 4.2)
			if _libre(arbre, 2.5) and maxf(absf(arbre.x), absf(arbre.y)) > 106.0:
				var pied := _v3(arbre, _sol(arbre.x, arbre.y) - 0.1)
				if foret:
					_chene(pied, _hasard.randf_range(1.2, 1.7))
				else:
					_cerisier(pied, _hasard.randf_range(0.9, 1.2))
		elif rang % 6 == 1 and not foret and _libre(face, 1.0):
			_etendard(_v3(courbe[i] - cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 2.4), _sol(face.x, face.y)), _ry(atan2(-d.x, -d.y)))


## Hors de l'eau, des lieux et des autres tronçons.
func _libre(p: Vector2, marge: float) -> bool:
	return PlanLieux.distance_rive(p) > marge and PlanLieux.lieu(p) == "" \
			and PlanLieux.distance_promenade(p) > PlanLieux.LARGEUR_PROMENADE * 0.5 + 0.5 and Relief.distance_routes(p.x, p.y) > 5.0


func _poteaux() -> void:
	var c := func(id: String) -> Vector2: return PlanLieux.centre(id)
	_poteau(Vector3(107, 0, 18.5), [["Lac des Papillons", c.call("lac")], ["Grande Roue", c.call("roue")], ["Cité de la Chrysalide", Vector2(90, 13)]])
	_poteau(Vector3(110, 0, -78), [["Jardin des Glycines", c.call("jardin")], ["Lac des Papillons", c.call("lac")]])
	_poteau(Vector3(97, 0, 112), [["Sentier des Gardiens", Vector2(76, 136)], ["Grande Roue", c.call("roue")]])
	_poteau(Vector3(-12, 0, 130), [["Bibliothèque des Souvenirs", c.call("bibliotheque")], ["Sentier des Gardiens", c.call("gardiens")]])
	_poteau(Vector3(-108, 0, 24), [["Bibliothèque des Souvenirs", Vector2(-114, 60)], ["Cité de la Chrysalide", Vector2(-100, 13)]])


## Poteau indicateur : une planche-flèche par destination [texte, point visé].
func _poteau(pied: Vector3, destinations: Array) -> void:
	_colonne(0.22, 3.9, pied + Vector3(0, 1.95, 0), "bois_sombre", true)
	_papillon(pied + Vector3(0, 4.25, 0), Basis(), 0.9, 0.3)
	var h := 3.5
	for d: Array in destinations:
		var dir := (_v3(d[1]) - pied) * Vector3(1, 0, 1)
		dir = dir.normalized()
		var base := Basis.looking_at(dir, Vector3.UP)
		var centre := pied + Vector3(0, h, 0) + dir * 1.35
		_bloc(Vector3(0.1, 0.5, 2.5), centre, "bois_sombre", false, base)
		_bloc(Vector3(0.12, 0.05, 2.5), centre + Vector3(0, 0.25, 0), "or", false, base)
		for cote: float in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = d[0]
			l.font = load("res://polices/Cinzel.ttf")
			l.font_size = 40
			l.pixel_size = 0.004
			l.outline_size = 8
			l.modulate = Color("ffdf9e")
			l.outline_modulate = Color("2a1208")
			l.double_sided = false
			l.visibility_range_end = 60.0
			var normale := base.x * cote
			l.transform = Transform3D(Basis.looking_at(-normale, Vector3.UP), centre + normale * 0.07)
			add_child(l)
		h -= 0.65
