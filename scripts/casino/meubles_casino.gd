class_name MeublesCasino
extends RefCounted
## Les maillages des meubles de jeu, construits une seule fois puis partagés par tous les meubles du même type.
## Origine au sol, au centre ; le joueur est du côté +Z.

const ROUGE := Color("b4232f")
const VERT := Color("14784a")
const ENCRE := Color("1c1620")
const BOIS := Color("5a2a1c")

## Centre et échelle de pièces mobiles, par rapport au meuble.
const ROULETTE_ROUE := Vector3(-1.32, 0.955, 0.0)
const MACHINE_LEVIER := Vector3(0.555, 1.06, 0.18)
const ROUE_CENTRE := Vector3(0, 1.52, 0.10)

static var _maillages := {}
static var _verrou := Mutex.new()


static func maillage(nom: String) -> ArrayMesh:
	_verrou.lock()
	var m: ArrayMesh = _maillages.get(nom)
	if m == null:
		var a := AtelierCasino.new()
		match nom:
			"roulette": _roulette(a)
			"roulette_roue": _roulette_roue(a)
			"blackjack": _blackjack(a)
			"machine": _machine(a)
			"machine_levier": _machine_levier(a)
			"flipper": _flipper(a)
			"roue": _roue(a)
			"roue_disque": _roue_disque(a)
		m = a.maillage()
		_maillages[nom] = m
	_verrou.unlock()
	return m


# ---------------------------------------------------------------- outils communs

## Repère couché sur une table : X à droite, le haut du dessin vers le croupier, visible d'en haut.
static func _couche(p: Vector3, taille := 1.0, angle := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP) * Basis.from_scale(Vector3.ONE * taille), p)


static func _debout(p: Vector3, taille := 1.0) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * taille), p)


static func _pose(p: Vector3) -> Transform3D:
	return Transform3D(Basis(), p)


static func _rond(centre: Vector3, rayon: float, n: int, u := Vector3.RIGHT, v := Vector3.BACK) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in n:
		p.append(centre + (u * cos(TAU * i / n) + v * sin(TAU * i / n)) * rayon)
	return p


## Pile de jetons : `couleurs` une par jeton.
static func _pile(a: AtelierCasino, pied: Vector3, couleur: Color, nombre: int) -> void:
	var h := 0.013
	var profil := PackedVector2Array()
	var c := []
	for i in nombre:
		var teinte := couleur if i % 2 == 0 else Color("f6ead6")
		for y: float in [i * h, (i + 1) * h]:
			profil.append(Vector2(0.042, y))
			c.append(teinte)
	a._tour("laque", profil, _pose(pied), c, 8, Vector2.ONE)
	a.disque("laque", Vector2(0.042, 0.042), _pose(pied + Vector3(0, nombre * h, 0)), couleur.lightened(0.2), couleur, 8)


static func _assiette(a: AtelierCasino, p: Vector3) -> void:
	a.tour("or", PackedVector2Array([Vector2(0.125, 0.0), Vector2(0.135, 0.012), Vector2(0.10, 0.006), Vector2(0.0, 0.006)]), _pose(p), [AtelierCasino.OR], 20)


## Corps commun des tables : feutrine, bourrelet, bandeau d'or et ses ampoules, jupe, pied, liserés lumineux.
static func _table(a: AtelierCasino, axes: Vector2, carrure: float) -> void:
	a.carrure = carrure
	a.disque("tissu", axes - Vector2(0.17, 0.17), _pose(Vector3(0, 0.90, 0)), Color("17714b"), Color("0c3f2b"), 72)
	a.ovale("or", axes, PackedVector2Array([Vector2(-0.205, 0.898), Vector2(-0.195, 0.925), Vector2(-0.165, 0.925)]), [AtelierCasino.OR], 72)
	a.ovale("laque", axes, PackedVector2Array([Vector2(-0.175, 0.91), Vector2(-0.15, 0.955), Vector2(-0.10, 0.972), Vector2(-0.05, 0.955), Vector2(-0.025, 0.91)]),
			[Color("2a1430"), Color("43204a"), Color("5a2c5e"), Color("43204a"), Color("2a1430")], 72)
	a.ovale("or", axes, PackedVector2Array([Vector2(-0.04, 0.925), Vector2(-0.01, 0.925), Vector2(0.0, 0.905), Vector2(0.0, 0.905), Vector2(0.0, 0.815), Vector2(0.0, 0.815),
			Vector2(-0.015, 0.80), Vector2(-0.05, 0.80)]), [AtelierCasino.OR], 72)
	a.ovale("lueur", axes, PackedVector2Array([Vector2(-0.045, 0.798), Vector2(-0.05, 0.776)]), [Color("ffb347")], 72)
	a.ovale("laque", axes, PackedVector2Array([Vector2(-0.055, 0.78), Vector2(-0.10, 0.60), Vector2(-0.30, 0.44), Vector2(-0.52, 0.36)]),
			[Color("3a1740"), Color("2a1230"), Color("190a1e"), Color("120716")], 56)
	a.ovale("or", axes, PackedVector2Array([Vector2(-0.065, 0.735), Vector2(-0.05, 0.72), Vector2(-0.068, 0.705)]), [AtelierCasino.OR], 56)
	# Pied.
	var pied := axes - Vector2(0.50, 0.50)
	a.ovale("laque", pied, PackedVector2Array([Vector2(-0.06, 0.40), Vector2(-0.14, 0.22), Vector2(-0.06, 0.10)]), [Color("3a1740"), Color("241028"), Color("3a1740")], 48)
	a.ovale("or", pied, PackedVector2Array([Vector2(-0.07, 0.115), Vector2(0.04, 0.085), Vector2(0.06, 0.05), Vector2(0.06, 0.0)]), [AtelierCasino.OR], 48)
	a.ovale("lueur", pied, PackedVector2Array([Vector2(0.063, 0.022), Vector2(0.063, 0.008)]), [Color("ffb347")], 48)
	# Ampoules sur le bandeau d'or.
	var bord := PackedVector3Array()
	for i in 72:
		var p := a.bord(axes, TAU * i / 72.0)
		bord.append(Vector3(p.x * (1.0 + 0.004 / axes.x), 0.86, p.y * (1.0 + 0.004 / axes.y)))
	for i in 72:
		if i % 2 == 0:
			var d := bord[i]
			a.boule("lueur", 0.015, d, Color("ffd98a", 0.25 + 0.25 * (i / 2 % 3)), 4)


# ---------------------------------------------------------------- blackjack

static func _blackjack(a: AtelierCasino) -> void:
	_table(a, Vector2(1.68, 1.18), 1.0)
	a.carrure = 1.0
	var y := 0.902
	# Marques dorées de la feutrine : grand arc, texte, papillon, places de mise.
	var t := TraceCasino.new()
	for r: Vector2 in [Vector2(1.36, 0.86), Vector2(1.02, 0.56)]:
		var arc := PackedVector2Array()
		for i in 49:
			var angle := lerpf(-0.12, PI + 0.12, i / 48.0)
			arc.append(Vector2(cos(angle) * r.x, sin(angle) * r.y))
		t.ligne(arc, 0.012, Color("d9ab50"))
	for i in 5:
		var angle := PI * (0.14 + 0.18 * i)
		t.contour(TraceCasino.cercle(Vector2(cos(angle) * 1.19, sin(angle) * 0.71), Vector2(0.10, 0.085), 24), 0.010, Color("f0c766"))
	a.dessin("laque", t, _couche(Vector3(0, y, 0)))
	a.texte("laque", "BLACKJACK", 0.11, _couche(Vector3(0, y, 0.13)), Color("f0c766"))
	a.texte("laque", "LIFE", 0.085, _couche(Vector3(0, y, 0.27)), Color("f0c766"), true)
	a.dessin("lueur", DessinCasino.trace("papillon_or"), _couche(Vector3(0, y + 0.001, 0.42), 0.24), Color(0.85, 0.75, 0.6))
	# Bac à jetons du croupier.
	a.boite("or", Vector3(0.74, 0.05, 0.24), _pose(Vector3(0, 0.922, -0.66)), AtelierCasino.OR)
	a.boite("laque", Vector3(0.70, 0.052, 0.20), _pose(Vector3(0, 0.923, -0.66)), Color("2a1218"))
	var rangs := [Color("ef7f2f"), Color("5f3bb5"), Color("d8436c"), Color("2c8fb8"), Color("ef7f2f"), Color("5f3bb5"), Color("2a2030"), Color("d8436c")]
	for i in 8:
		var couche := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.30 + i * 0.0855, 0.945, -0.75))
		var c := []
		var profil := PackedVector2Array()
		for k in 5:
			for z: float in [k * 0.0364, (k + 1) * 0.0364]:
				profil.append(Vector2(0.038, z))
				c.append(rangs[i] if k % 2 == 0 else Color("f6ead6"))
		a._tour("laque", profil, couche, c, 6, Vector2.ONE)
	# Sabot de cartes.
	a.boite("laque", Vector3(0.17, 0.12, 0.26), Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.78, 0.96, -0.46)), Color("2a1230"))
	a.boite("or", Vector3(0.18, 0.018, 0.27), Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.78, 1.025, -0.46)), AtelierCasino.OR)
	a.dessin("laque", DessinCasino.trace("dos_carte"), Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.5) * Basis.from_scale(Vector3.ONE * 0.10), Vector3(-0.71, 0.965, -0.335)))
	# Cartes posées : As, roi et dame devant le croupier, une carte à deux places.
	var cartes := [[Vector3(-0.22, 0, -0.30), 0, "A", 0.12], [Vector3(0.0, 0, -0.32), 1, "K", 0.0], [Vector3(0.20, 0, -0.31), 2, "Q", -0.05],
			[Vector3(-0.66, 0, 0.18), 3, "K", 0.5], [Vector3(0.70, 0, 0.16), 1, "J", -0.5]]
	for c: Array in cartes:
		var p: Vector3 = c[0] + Vector3(0, y + 0.003, 0)
		a.dessin("laque", DessinCasino.trace("carte_%d" % c[1]), _couche(p, 0.145, c[3]))
		a.texte("laque", c[2], 0.048, _couche(p + Basis(Vector3.UP, c[3]) * Vector3(-0.046, 0.001, -0.070), 1.0, c[3]), (DessinCasino.FAMILLES[c[1]][1] as Color).darkened(0.1))
	# Assiettes dorées et piles de jetons.
	for i in 4:
		var angle: float = [0.18, 0.38, 0.62, 0.82][i] * PI
		var p := Vector3(cos(angle) * 1.22, y, sin(angle) * 0.78)
		_assiette(a, p)
		_pile(a, p + Vector3(-0.05, 0.006, 0), Color("ef7f2f"), 7 + i % 3)
		_pile(a, p + Vector3(0.05, 0.006, 0.01), Color("5f3bb5"), 9 - i % 2 * 3)


# ---------------------------------------------------------------- roulette

static func _roulette(a: AtelierCasino) -> void:
	_table(a, Vector2(2.28, 1.28), 0.62)
	a.carrure = 1.0
	var y := 0.902
	# Cuvette de la roue : bois, or, pente intérieure.
	var c := Vector3(ROULETTE_ROUE.x, 0, 0)
	a.tour("laque", PackedVector2Array([Vector2(0.80, 0.90), Vector2(0.80, 0.985), Vector2(0.765, 1.02)]), _pose(c), [BOIS.darkened(0.3), BOIS, BOIS.lightened(0.25)], 56)
	a.tour("or", PackedVector2Array([Vector2(0.768, 1.015), Vector2(0.75, 1.035), Vector2(0.725, 1.03)]), _pose(c), [AtelierCasino.OR], 56)
	a.tour("laque", PackedVector2Array([Vector2(0.728, 1.032), Vector2(0.62, 0.965), Vector2(0.59, 0.925)]), _pose(c), [BOIS.lightened(0.3), BOIS.lightened(0.1), BOIS.darkened(0.3)], 56)
	for i in 8:       # petits losanges d'or dans la pente
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		a.boule("or", 0.022, c + d * 0.675 + Vector3(0, 1.005, 0), AtelierCasino.OR, 4)
	# Tapis : 0, trente-six numéros, colonnes, douzaines, chances simples.
	var w := 0.142
	var h := 0.205
	var x0 := -0.36
	var z0 := -0.56
	var t := TraceCasino.new()
	var orr := Color("e9bf62")
	var case_ := func(x: float, z: float, lx: float, lz: float, couleur: Color) -> void:
		t.rectangle(Rect2(x, z, lx, lz), orr)
		t.rectangle(Rect2(x + 0.005, z + 0.005, lx - 0.010, lz - 0.010), couleur)
	var feutre := Color("126044")
	case_.call(x0 - w, z0, w, h * 3.0, VERT)
	a.texte("laque", "0", 0.11, _couche(Vector3(x0 - w * 0.5, y + 0.0085, z0 + h * 1.5)), Color("fff3d8"))
	for i in 36:
		var n := i + 1
		var x := x0 + (i / 3) * w
		var z := z0 + (2 - i % 3) * h
		case_.call(x, z, w, h, ROUGE if ReglesRoulette.couleur(n) == "rouge" else ENCRE)
		a.texte("laque", str(n), 0.074, _couche(Vector3(x + w * 0.5, y + 0.0085, z + h * 0.5)), Color("fff3d8"))
	for i in 3:
		case_.call(x0 + 12 * w, z0 + i * h, w, h, feutre)
		a.texte("laque", "2:1", 0.055, _couche(Vector3(x0 + 12.5 * w, y + 0.0085, z0 + (i + 0.5) * h)), orr)
		case_.call(x0 + i * 4 * w, z0 + 3 * h, 4 * w, 0.17, feutre)
		a.texte("laque", ["1 À 12", "13 À 24", "25 À 36"][i], 0.065, _couche(Vector3(x0 + (i * 4 + 2) * w, y + 0.0085, z0 + 3 * h + 0.085)), orr)
	for i in 6:
		case_.call(x0 + i * 2 * w, z0 + 3 * h + 0.17, 2 * w, 0.17, [feutre, feutre, ROUGE, ENCRE, feutre, feutre][i])
		if i != 2 and i != 3:
			a.texte("laque", ["1-18", "PAIR", "", "", "IMPAIR", "19-36"][i], 0.052, _couche(Vector3(x0 + (i * 2 + 1) * w, y + 0.0085, z0 + 3 * h + 0.255)), orr)
	a.dessin("laque", t, _couche(Vector3(0, y + 0.002, 0)))
	a.dessin("lueur", DessinCasino.trace("papillon_or"), _couche(Vector3(0.55, y + 0.002, 0.68), 0.22), Color(0.85, 0.75, 0.6))
	# Jetons du croupier et quelques mises.
	for i in 10:
		_pile(a, Vector3(-0.30 + i * 0.098, y, -0.80 + 0.02 * (i % 2)), [Color("ef7f2f"), Color("5f3bb5"), Color("d8436c"), Color("2c8fb8")][i % 4], 6 + (i * 5) % 4)
	for p: Array in [[2.5, 1.5, 0], [7.5, 0.5, 1], [5.0, 3.4, 2], [9.5, 2.5, 3], [4.0, 4.2, 1]]:
		_pile(a, Vector3(x0 + p[0] * w, y + 0.0085, z0 + p[1] * h), [Color("ef7f2f"), Color("5f3bb5"), Color("d8436c"), Color("2c8fb8")][p[2]], 3)


static func _roulette_roue(a: AtelierCasino) -> void:
	# Même dessin qu'à l'écran, posé sur un plateau légèrement creux ; seules les parts tournent.
	var r := 1.36
	var t := TraceCasino.new()
	t.ajouter(DessinCasino.trace("roulette"))
	a.dessin("laque", t, _couche(Vector3.ZERO), Color.WHITE, func(q: Vector2) -> Vector3:
		var l := q.length()
		return Vector3(q.x * r, -0.03 * smoothstep(0.43, 0.5, l), q.y * r))
	for i in 37:
		var d := DessinCasino.direction(i, 37)
		var p := Vector3(d.x, 0, d.y) * 0.372 * r + Vector3(0, 0.009, 0)
		a.texte("laque", str(ReglesRoulette.ROUE[i]), 0.046, _couche(p, 1.0, -(d.angle() + PI * 0.5)), Color("fff3d8"))
	# Tourelle dorée et bille posée dans une case.
	a.tour("or", PackedVector2Array([Vector2(0.10, 0.04), Vector2(0.085, 0.07), Vector2(0.03, 0.085), Vector2(0.026, 0.15), Vector2(0.05, 0.17), Vector2(0.04, 0.20), Vector2(0.0, 0.22)]),
			_pose(Vector3.ZERO), [AtelierCasino.OR], 16)
	for i in 4:
		var d := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0))
		a.tube("or", PackedVector3Array([d * 0.03 + Vector3(0, 0.10, 0), d * 0.15 + Vector3(0, 0.115, 0)]), 0.011, AtelierCasino.OR, 5)
		a.boule("or", 0.024, d * 0.165 + Vector3(0, 0.117, 0), AtelierCasino.OR, 8)
	a.boule("laque", 0.024, Vector3(0, 0.026, -0.272 * r), Color("fbf8ff"), 10)


# ---------------------------------------------------------------- machine à sous

static func _machine(a: AtelierCasino) -> void:
	var l := 0.49          # demi-largeur intérieure
	var profil := PackedVector2Array([Vector2(-0.50, 0.05), Vector2(0.47, 0.05), Vector2(0.47, 0.12), Vector2(0.40, 0.17), Vector2(0.39, 0.70), Vector2(0.46, 0.83),
			Vector2(0.50, 0.90), Vector2(0.49, 0.97), Vector2(0.24, 1.10), Vector2(0.20, 1.16), Vector2(0.11, 1.72), Vector2(0.12, 1.78), Vector2(-0.50, 1.78)])
	var cote := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)       # contour (z, y), épaisseur selon x
	for s: float in [-1.0, 1.0]:
		a.decoupe("marbre", profil, 0.055, Transform3D(cote, Vector3(s * (l + 0.03), 0, 0)), Color.WHITE)
		for dx: float in [0.004, 0.058]:
			var bord := PackedVector3Array()
			for i in range(1, 12):
				bord.append(Vector3(s * (l + dx), profil[i].y, profil[i].x))
			a.tube("or", bord, 0.016, AtelierCasino.OR, 6)
	# Dos, dessus, socle doré.
	a.boite("marbre", Vector3(l * 2.0, 1.7, 0.04), _pose(Vector3(0, 0.9, -0.48)), Color(0.8, 0.78, 0.8))
	a.boite("or", Vector3(1.16, 0.05, 1.04), _pose(Vector3(0, 0.025, 0)), AtelierCasino.OR)
	a.boite("or", Vector3(l * 2.0, 0.07, 0.06), _pose(Vector3(0, 0.085, 0.43)), AtelierCasino.OR)
	a.boite("lueur", Vector3(l * 2.0, 0.012, 0.01), _pose(Vector3(0, 0.135, 0.455)), Color("ffc060"))
	# Panneau du bas : ciel violet, cadre à pans coupés, papillon de feu et volutes.
	a.quad("marbre", Vector3(-l, 0.14, 0.385), Vector3(l, 0.14, 0.385), Vector3(l, 0.74, 0.385), Vector3(-l, 0.74, 0.385), Vector3.BACK, Color.WHITE)
	var cadre := PackedVector2Array([Vector2(-0.43, 0.19), Vector2(0.43, 0.19), Vector2(0.43, 0.56), Vector2(0.35, 0.64), Vector2(0.18, 0.69), Vector2(-0.18, 0.69), Vector2(-0.35, 0.64), Vector2(-0.43, 0.56)])
	_panneau_nuit(a, cadre, Transform3D(Basis(), Vector3(0, 0, 0.392)), 0.014)
	a.dessin("lueur", DessinCasino.trace("papillon_feu"), _debout(Vector3(0, 0.455, 0.402), 0.46))
	a.dessin("or", DessinCasino.trace("filigrane"), _debout(Vector3(0, 0.36, 0.398), 0.82))
	# Pupitre : marbre, nez doré, quatre boutons.
	a.quad("marbre", Vector3(-l, 0.97, 0.485), Vector3(l, 0.97, 0.485), Vector3(l, 1.10, 0.235), Vector3(-l, 1.10, 0.235), Vector3(0, 1, 0.5), Color.WHITE)
	a.quad("or", Vector3(-l, 0.71, 0.392), Vector3(l, 0.71, 0.392), Vector3(l, 0.83, 0.455), Vector3(-l, 0.83, 0.455), Vector3(0, -0.3, 1), AtelierCasino.OR.darkened(0.1))
	a.quad("marbre", Vector3(-l, 0.83, 0.455), Vector3(l, 0.83, 0.455), Vector3(l, 0.90, 0.495), Vector3(-l, 0.90, 0.495), Vector3(0, -0.3, 1), Color.WHITE)
	a.tube("or", PackedVector3Array([Vector3(-l, 0.935, 0.50), Vector3(l, 0.935, 0.50)]), 0.034, AtelierCasino.OR, 8)
	a.tube("or", PackedVector3Array([Vector3(-l, 0.83, 0.458), Vector3(l, 0.83, 0.458)]), 0.014, AtelierCasino.OR, 6)
	var pente := Basis(Vector3.RIGHT, atan2(0.13, 0.25))
	for i in 4:
		var p := Vector3(-0.285 + i * 0.19, 1.036, 0.365)
		a.boite("or", Vector3(0.135, 0.030, 0.105), Transform3D(pente, p), AtelierCasino.OR)
		a.boite("lueur", Vector3(0.100, 0.022, 0.072), Transform3D(pente, p + pente * Vector3(0, 0.012, 0)), Color("b45cff") if i % 3 == 0 else Color("ffd45e"))
	# Façade penchée : repère dont Y monte le long de la façade et Z sort vers le joueur.
	var bas := Vector3(0, 1.14, 0.205)
	var haut := Vector3(0, 1.735, 0.108)
	var v := (haut - bas).normalized()
	var facade := Transform3D(Basis(Vector3.RIGHT, v, Vector3.RIGHT.cross(v)), bas)
	var hf := bas.distance_to(haut)
	_panneau_nuit(a, PackedVector2Array([Vector2(-l, 0), Vector2(l, 0), Vector2(l, hf), Vector2(-l, hf)]), facade, 0.0)
	_rouleaux(a, facade, hf * 0.5)
	for s: float in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for k in 2:
			points.append(facade * Vector3(-0.47 if k == 0 else 0.47, hf * 0.5 + s * 0.245, 0.02))
		a.tube("or", points, 0.018, AtelierCasino.OR, 6)
		a.ampoules(PackedVector3Array([facade * Vector3(-0.45, hf * 0.5 + s * 0.245, 0.034), facade * Vector3(0.45, hf * 0.5 + s * 0.245, 0.034)]), 0.10, 0.012, facade.basis.z)
		a.tube("or", PackedVector3Array([facade * Vector3(s * 0.465, hf * 0.5 - 0.245, 0.02), facade * Vector3(s * 0.465, hf * 0.5 + 0.245, 0.02)]), 0.018, AtelierCasino.OR, 6)
	# Corniche et fronton en arc trilobé.
	a.boite("or", Vector3(l * 2.0 + 0.16, 0.045, 0.66), _pose(Vector3(0, 1.755, -0.17)), AtelierCasino.OR)
	var fronton := TraceCasino.lisse([Vector2(0.54, 0.0), Vector2(0.54, 0.10), Vector2(0.49, 0.20), Vector2(0.38, 0.245), Vector2(0.33, 0.27), Vector2(0.27, 0.38), Vector2(0.14, 0.46), Vector2(0.0, 0.485),
			Vector2(-0.14, 0.46), Vector2(-0.27, 0.38), Vector2(-0.33, 0.27), Vector2(-0.38, 0.245), Vector2(-0.49, 0.20), Vector2(-0.54, 0.10), Vector2(-0.54, 0.0)], 3, false)
	var tf := Transform3D(Basis(), Vector3(0, 1.775, -0.16))
	a.decoupe("marbre", fronton, 0.50, tf, Color.WHITE)
	var petit := PackedVector2Array()
	for q in fronton:
		petit.append(Vector2(q.x * 0.90, 0.028 + q.y * 0.88))
	_panneau_nuit(a, petit, tf.translated_local(Vector3(0, 0, 0.253)), 0.013)
	var arc := PackedVector3Array()
	for q in fronton:
		arc.append(tf * Vector3(q.x, q.y, 0.25))
	a.tube("or", arc, 0.026, AtelierCasino.OR, 7)
	for i in arc.size():
		arc[i] += Vector3(0, 0, 0.024)
	a.ampoules(arc, 0.085, 0.013, Vector3.BACK)
	a.dessin("lueur", DessinCasino.trace("papillon_feu"), _debout(tf * Vector3(0, 0.265, 0.268), 0.34))
	a.dessin("or", DessinCasino.trace("filigrane"), _debout(tf * Vector3(0, 0.14, 0.262), 0.88))
	# Palmette du sommet.
	for i in 5:
		var d := Vector2.from_angle(PI * 0.5 + (i - 2) * 0.48)
		var sommet := tf * Vector3(0, 0.455, 0.24)
		a.boule("or", 0.05, sommet + Vector3(d.x, d.y, 0) * 0.045, AtelierCasino.OR, 5, Vector3(0.55, 0.9, 0.5))
	# Pivot du levier, et piles de pièces au pied.
	a.tour("or", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.03), Vector2(0.05, 0.045), Vector2(0.0, 0.045)]),
			Transform3D(Basis(Vector3.BACK, -PI * 0.5), MACHINE_LEVIER + Vector3(-0.035, 0, 0)), [AtelierCasino.OR], 14)
	for p: Array in [[Vector3(-0.44, 0.05, 0.50), 6], [Vector3(-0.34, 0.05, 0.51), 3]]:
		var profil_pile := PackedVector2Array()
		for k in p[1]:
			profil_pile.append_array([Vector2(0.044, k * 0.014), Vector2(0.048, k * 0.014 + 0.007)])
		a.tour("or", profil_pile, _pose(p[0]), [AtelierCasino.OR_VIF], 10)
		a.dessin("or", DessinCasino.trace("piece"), _couche((p[0] as Vector3) + Vector3(0, float(p[1]) * 0.014, 0), 0.10))


## Panneau de nuit étoilée découpé selon `contour`, bordé d'un tube d'or (si `cadre` > 0).
static func _panneau_nuit(a: AtelierCasino, contour: PackedVector2Array, t: Transform3D, cadre: float) -> void:
	var p := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var boite := Rect2(contour[0], Vector2.ZERO)
	for q in contour:
		boite = boite.expand(q)
	for q in contour:
		p.append(t * Vector3(q.x, q.y, 0))
		c.append(Color("2a0d4e").lerp(Color("5a2290"), (q.y - boite.position.y) / maxf(boite.size.y, 0.01)))
		uv.append(q)
	a._polygone("nuit", p, Geometry2D.triangulate_polygon(contour), t.basis.z, c, uv)
	if cadre > 0.0:
		var bord := PackedVector3Array()
		for q in contour:
			bord.append(t * Vector3(q.x, q.y, cadre * 0.4))
		a.tube("or", bord, cadre, AtelierCasino.OR, 6, true)


## Les cinq rouleaux bombés et leurs symboles, sur la façade.
static func _rouleaux(a: AtelierCasino, facade: Transform3D, milieu: float) -> void:
	var r := 0.34
	var demi := 0.72       # demi-angle visible
	var largeur := 0.182
	for i in 5:
		var x := (i - 2) * (largeur + 0.006)
		var sur := func(q: Vector2, saillie: float) -> Vector3:
			var angle := clampf(-q.y / r, -demi, demi)
			return facade * Vector3(x + q.x, milieu + sin(angle) * (r + saillie), cos(angle) * (r + saillie) - r + 0.050)
		var p := PackedVector3Array()
		var c := PackedColorArray()
		for j in 11:
			var angle := lerpf(-demi, demi, j / 10.0)
			for k in 2:
				p.append(sur.call(Vector2((k - 0.5) * largeur, -angle * r), 0.0))
				c.append(Color("fff8ec").lerp(Color("a98f78"), pow(absf(angle) / demi, 2.5)))
		a.grille("laque", p, 2, c, PackedVector2Array(), facade.basis.z - facade.basis.y)
		a.dessin("lueur", DessinCasino.trace(ReglesMachine.SYMBOLES[i]), facade, Color(0.70, 0.70, 0.70), func(q: Vector2) -> Vector3: return sur.call(q * 0.172, 0.004))
		# Reflets dorés en haut et en bas du rouleau, et séparation.
		for s: float in [-1.0, 1.0]:
			var halo := TraceCasino.new()
			halo.ovale(Vector2(0, s * 0.165), Vector2(0.055, 0.012), Color("ffc24a"), 0.0, 12)
			a.dessin("lueur", halo, facade, Color.WHITE, func(q: Vector2) -> Vector3: return sur.call(q, 0.003))
		if i > 0:
			var barre := PackedVector3Array()
			for j in 7:
				barre.append(sur.call(Vector2(-largeur * 0.5 - 0.003, lerpf(-demi, demi, j / 6.0) * r), 0.004))
			a.tube("or", barre, 0.0075, AtelierCasino.OR, 5)


static func _machine_levier(a: AtelierCasino) -> void:
	a.tube("or", PackedVector3Array([Vector3(0.012, 0, 0), Vector3(0.012, 0.30, 0.03), Vector3(0.012, 0.52, 0.05)]), 0.017, AtelierCasino.OR, 8)
	a.tour("or", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.035, 0.01), Vector2(0.028, 0.04), Vector2(0.0, 0.05)]), _pose(Vector3(0.012, 0.49, 0.048)), [AtelierCasino.OR], 12)
	a.boule("or", 0.067, Vector3(0.012, 0.587, 0.053), AtelierCasino.OR_VIF, 12)


# ---------------------------------------------------------------- flipper

static func _flipper(a: AtelierCasino) -> void:
	var violet := Color("4b1d78")
	# Pieds, caisse inclinée.
	for s: float in [-1.0, 1.0]:
		for z: float in [0.70, -0.62]:
			a.tour("or", PackedVector2Array([Vector2(0.045, 0.0), Vector2(0.030, 0.03), Vector2(0.026, 0.60), Vector2(0.034, 0.80)]), _pose(Vector3(s * 0.36, 0, z)), [AtelierCasino.OR], 8)
	var profil := PackedVector2Array([Vector2(0.78, 0.66), Vector2(0.78, 0.955), Vector2(-0.52, 1.165), Vector2(-0.78, 1.165), Vector2(-0.78, 0.66)])
	var cote := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	a.decoupe("laque", profil, 0.82, Transform3D(cote, Vector3.ZERO), violet)
	for s: float in [-1.0, 1.0]:
		a.tube("or", PackedVector3Array([Vector3(s * 0.41, 0.70, 0.785), Vector3(s * 0.41, 0.985, 0.785), Vector3(s * 0.41, 1.195, -0.52)]), 0.020, AtelierCasino.OR, 7)
		a.dessin("lueur", DessinCasino.trace("papillon_feu"), Transform3D(Basis(Vector3.UP, s * PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.36), Vector3(s * 0.414, 0.87, 0.20)), Color(0.9, 0.9, 0.9))
		a.dessin("or", DessinCasino.trace("filigrane"), Transform3D(Basis(Vector3.UP, s * PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.95), Vector3(s * 0.412, 0.76, 0.05)))
		a.boule("lueur", 0.026, Vector3(s * 0.42, 0.90, 0.68), Color("ffb03a"), 8)
	a.tube("or", PackedVector3Array([Vector3(-0.41, 0.985, 0.785), Vector3(0.41, 0.985, 0.785)]), 0.022, AtelierCasino.OR, 7)
	# Face avant : monnayeur et lanceur.
	_panneau_nuit(a, TraceCasino.pave(Rect2(-0.24, 0.71, 0.48, 0.20), 0.04), Transform3D(Basis(), Vector3(0, 0, 0.784)), 0.010)
	a.texte("lueur", "LIFE", 0.12, _debout(Vector3(0, 0.81, 0.790)), Color("ffcf6b"), true)
	a.tour("or", PackedVector2Array([Vector2(0.018, 0.0), Vector2(0.018, 0.05), Vector2(0.030, 0.055), Vector2(0.030, 0.08), Vector2(0.0, 0.085)]),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.33, 0.85, 0.78)), [AtelierCasino.OR], 10)
	# Plateau de jeu : le même plan que la vraie physique (PhysiqueFlipper).
	var avant := Vector3(0, 0.972, 0.76)
	var fond := Vector3(0, 1.175, -0.50)
	var v := (fond - avant).normalized()
	var echelle := 0.76 / PhysiqueFlipper.LARGEUR
	var pente := Basis(Vector3.RIGHT, v, Vector3.RIGHT.cross(v))
	var sur := func(p: Vector2, haut := 0.0) -> Vector3:
		return avant + pente * Vector3((p.x - 220.0) * echelle, (PhysiqueFlipper.HAUTEUR - p.y) * avant.distance_to(fond) / PhysiqueFlipper.HAUTEUR, haut)
	_panneau_nuit(a, PackedVector2Array([Vector2(-0.39, 0), Vector2(0.39, 0), Vector2(0.39, avant.distance_to(fond)), Vector2(-0.39, avant.distance_to(fond))]), Transform3D(pente, avant), 0.0)
	a.dessin("lueur", DessinCasino.trace("papillon_0"), Transform3D(pente * Basis.from_scale(Vector3.ONE * 0.30), sur.call(Vector2(205, 400), 0.004)), Color(0.55, 0.5, 0.55))
	var arche := PackedVector3Array()
	for q in PhysiqueFlipper.contour_haut():
		arche.append(sur.call(q, 0.015))
	a.tube("or", arche, 0.012, AtelierCasino.OR, 5)
	var ps := PhysiqueFlipper.murs()
	for i in range(PhysiqueFlipper.SEGMENTS_ARCHE, ps.size()):
		a.tube("or", PackedVector3Array([sur.call(ps[i][0], 0.015), sur.call(ps[i][1], 0.015)]), 0.010, AtelierCasino.OR, 5)
	for i in 3:
		var t := Transform3D(pente * Basis(Vector3.RIGHT, PI * 0.5), sur.call(PhysiqueFlipper.BUMPERS[i], 0.0))
		var c: Color = [Color("ff7a2a"), Color("b45cff"), Color("ff5fa8")][i]
		a.tour("or", PackedVector2Array([Vector2(0.034, 0.0), Vector2(0.030, 0.030)]), t, [AtelierCasino.OR], 12)
		a.tour("lueur", PackedVector2Array([Vector2(0.046, 0.030), Vector2(0.040, 0.044), Vector2(0.0, 0.050)]), t, [c, c, c.lightened(0.5)], 14)
	for i in 4:
		var t := Transform3D(pente, sur.call(PhysiqueFlipper.LETTRES[i], 0.004))
		a.texte("lueur", "LIFE"[i], 0.052, t, Color("ffd66b"), true)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var pivot := PhysiqueFlipper.PIVOTS[i]
		a.tube("lueur", PackedVector3Array([sur.call(pivot, 0.02), sur.call(pivot + Vector2(cos(PhysiqueFlipper.ANGLE_REPOS) * s, sin(PhysiqueFlipper.ANGLE_REPOS)) * 66.0, 0.02)]), 0.013, Color("ffb43c"), 6)
	a.boule("or", 0.016, sur.call(PhysiqueFlipper.DEPART, 0.016), Color("e8ecff"), 8)
	# Fronton lumineux.
	a.decoupe("laque", TraceCasino.pave(Rect2(-0.42, 1.16, 0.84, 0.72), 0.12, 5), 0.18, Transform3D(Basis(), Vector3(0, 0, -0.67)), violet)
	var cadre := TraceCasino.pave(Rect2(-0.37, 1.21, 0.74, 0.62), 0.09, 5)
	_panneau_nuit(a, cadre, Transform3D(Basis(), Vector3(0, 0, -0.574)), 0.014)
	a.dessin("lueur", DessinCasino.trace("papillon_feu"), _debout(Vector3(0, 1.60, -0.566), 0.42))
	a.dessin("or", DessinCasino.trace("filigrane"), _debout(Vector3(0, 1.47, -0.569), 0.66))
	a.texte("lueur", "FLIPPER", 0.095, _debout(Vector3(0, 1.30, -0.565)), Color("ffcf6b"), true)
	var tour := PackedVector3Array()
	for q in TraceCasino.pave(Rect2(-0.405, 1.175, 0.81, 0.69), 0.11, 5):
		tour.append(Vector3(q.x, q.y, -0.572))
	a.ampoules(tour, 0.075, 0.014, Vector3.BACK, AtelierCasino.OR_VIF, true)


# ---------------------------------------------------------------- roue de la fortune

static func _roue(a: AtelierCasino) -> void:
	var noir := Color("1b0f24")
	a.boite("laque", Vector3(2.0, 0.16, 0.74), _pose(Vector3(0, 0.08, 0)), noir)
	a.boite("laque", Vector3(1.7, 0.16, 0.60), _pose(Vector3(0, 0.24, 0)), Color("2c1638"))
	for y: float in [0.16, 0.32]:
		var l := 2.02 if y < 0.2 else 1.72
		a.boite("or", Vector3(l, 0.025, 0.76 if y < 0.2 else 0.62), _pose(Vector3(0, y, 0)), AtelierCasino.OR)
	a.boite("lueur", Vector3(1.9, 0.014, 0.01), _pose(Vector3(0, 0.06, 0.375)), Color("ffb347"))
	a.texte("lueur", "FORTUNE", 0.085, _debout(Vector3(0, 0.24, 0.306)), Color("ffcf6b"), true)
	# Montants et arche derrière la roue.
	for s: float in [-1.0, 1.0]:
		a.tube("or", PackedVector3Array([Vector3(s * 0.74, 0.32, -0.14), Vector3(s * 0.55, 0.9, -0.14), Vector3(s * 0.12, ROUE_CENTRE.y, -0.12)]), 0.045, AtelierCasino.OR, 8)
		for y: float in [0.36, 0.42]:
			a.boule("or", 0.07, Vector3(s * 0.74, y, -0.14), AtelierCasino.OR, 10, Vector3(1, 0.5, 1))
	var axe := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, ROUE_CENTRE.y, 0))
	a.tour("laque", PackedVector2Array([Vector2(0.0, -0.10), Vector2(1.04, -0.10), Vector2(1.04, -0.10), Vector2(1.06, 0.06)]), axe, [noir], 48)
	a.tour("or", PackedVector2Array([Vector2(1.06, 0.03), Vector2(1.085, 0.07), Vector2(1.06, 0.125), Vector2(1.0, 0.125), Vector2(0.985, 0.08)]), axe, [AtelierCasino.OR], 56)
	a.ampoules(_rond(Vector3(0, ROUE_CENTRE.y, 0.126), 1.03, 48, Vector3.RIGHT, Vector3.UP), 0.135, 0.020, Vector3.BACK, AtelierCasino.OR_VIF, true)
	# Couronne au papillon et flèche.
	var haut := Vector3(0, ROUE_CENTRE.y + 1.07, 0.06)
	a.dessin("lueur", DessinCasino.trace("papillon_feu"), _debout(haut + Vector3(0, 0.10, 0.10), 0.36))
	a.decoupe("or", PackedVector2Array([Vector2(-0.075, 0.04), Vector2(0.075, 0.04), Vector2(0.0, -0.20)]), 0.03, _pose(haut + Vector3(0, -0.02, 0.12)), AtelierCasino.OR_VIF)
	a.boule("lueur", 0.026, haut + Vector3(0, -0.02, 0.135), Color("ff5fa8"), 8)


static func _roue_disque(a: AtelierCasino) -> void:
	var d := 2.03
	a.dessin("laque", DessinCasino.trace("roue"), _debout(Vector3.ZERO, d))
	var n := ReglesRoue.PARTS.size()
	for i in n:
		var u := DessinCasino.direction(i, n)
		a.texte("lueur", str(ReglesRoue.PARTS[i]), 0.15, Transform3D(Basis(Vector3.BACK, -(u.angle() + PI * 0.5)), Vector3(u.x * 0.375 * d, -u.y * 0.375 * d, 0.006)), Color("fff0c4"), true)
		var k := DessinCasino.direction(i + 0.5, n)
		a.tube("or", PackedVector3Array([Vector3(k.x * 0.478 * d, -k.y * 0.478 * d, 0.0), Vector3(k.x * 0.478 * d, -k.y * 0.478 * d, 0.045)]), 0.012, AtelierCasino.OR, 5)
	a.tour("or", PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.085, 0.05), Vector2(0.04, 0.075), Vector2(0.0, 0.08)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [AtelierCasino.OR], 18)
