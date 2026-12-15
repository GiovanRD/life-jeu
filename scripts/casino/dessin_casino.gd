class_name DessinCasino
extends RefCounted
## Toutes les images des jeux du casino, dessinées par le code : les cinq symboles de la machine à sous, les
## papillons, les cartes, les jetons, les pièces. Chaque dessin tient dans un carré de 1 de côté, centré en (0, 0).
##
## À l'écran : `DessinCasino.poser(ci, "chat", position, taille)`. En relief : `DessinCasino.trace("chat")`.
## `ci` est le CanvasItem en train de se dessiner.

const OR := Color("f4c55c")
const OR_CLAIR := Color("ffeeb0")
const OR_FONCE := Color("a8671a")
const ENCRE := Color("2b1220")
## Papillons des quatre familles de cartes : orange, violet, bleu, rose.
const FAMILLES: Array[Array] = [
	[Color("ffb52e"), Color("f0731a"), Color("6b2a06")],
	[Color("c084f5"), Color("7d2fc4"), Color("32094f")],
	[Color("7fd0f0"), Color("2b84bd"), Color("0c3554")],
	[Color("ff8fb4"), Color("dd2f6a"), Color("5c0b2a")],
]
const COULEUR_JETON := {1: Color("e8ddea"), 5: Color("d8436c"), 10: Color("ef7f2f"), 20: Color("5f3bb5"), 25: Color("5f3bb5"), 50: Color("2c8fb8"),
		100: Color("2a2030"), 500: Color("b8860b")}

static var _traces := {}
static var _maillages := {}
static var _verrou := Mutex.new()


## Le dessin `nom`, sans fondu de bord (pour les meubles) ou avec (pour les écrans).
static func trace(nom: String, plume := 0.0) -> TraceCasino:
	var cle := "%s:%.3f" % [nom, plume]
	_verrou.lock()
	var t: TraceCasino = _traces.get(cle)
	_verrou.unlock()
	if t == null:
		t = TraceCasino.new(plume)
		_dessiner(t, nom)
		_verrou.lock()
		_traces[cle] = t
		_verrou.unlock()
	return t


static func maillage(nom: String) -> ArrayMesh:
	if not _maillages.has(nom):
		_maillages[nom] = trace(nom, 0.009).maillage()
	return _maillages[nom]


## Dessine `nom` à l'écran, dans un carré de `taille` pixels centré en `centre`.
static func poser(ci: Variant, nom: String, centre: Vector2, taille: float, angle := 0.0, etirement := Vector2.ONE, teinte := Color.WHITE) -> void:
	ci.draw_mesh(maillage(nom), null, Transform2D(angle, etirement * taille, 0.0, centre), teinte)


## Texte centré sur `centre`, avec contour.
static func texte(ci: Variant, contenu: String, centre: Vector2, taille: int, couleur: Color, contour := Color.TRANSPARENT, titre := false, epaisseur := 6) -> void:
	var police := ThemeLife.police_titre() if titre else ThemeLife.police_grasse()
	var l := police.get_string_size(contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var p := centre + Vector2(-l * 0.5, (police.get_ascent(taille) - police.get_descent(taille)) * 0.5)
	if contour.a > 0.0:
		ci.draw_string_outline(police, p, contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, epaisseur, contour)
	ci.draw_string(police, p, contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)


## Jeton vu de dessus, avec sa valeur.
static func jeton(ci: Variant, centre: Vector2, rayon: float, valeur: int, teinte := Color.WHITE) -> void:
	poser(ci, "jeton_%d" % _type_jeton(valeur), centre, rayon * 2.0, 0.0, Vector2.ONE, teinte)
	texte(ci, str(valeur), centre, int(rayon * (0.78 if valeur < 100 else 0.62)), Color(OR_CLAIR, teinte.a), Color(ENCRE, teinte.a), false, 5)


## Petite pile de jetons vue de trois quarts, pour un total `montant`.
static func pile(ci: Variant, centre: Vector2, rayon: float, montant: int) -> void:
	var valeurs: Array[int] = []
	var reste := montant
	for v: int in [500, 100, 50, 25, 10, 5]:
		while reste >= v and valeurs.size() < 6:
			valeurs.append(v)
			reste -= v
	if valeurs.is_empty():
		valeurs.append(1)
	for i in valeurs.size():
		var v := valeurs[i]
		poser(ci, "jeton_%d" % _type_jeton(v), centre - Vector2(0, i * rayon * 0.2), rayon * 2.0)
	texte(ci, str(montant), centre - Vector2(0, (valeurs.size() - 1) * rayon * 0.2), int(rayon * (0.85 if montant < 100 else 0.68)), OR_CLAIR, ENCRE, false, 5)


static func _type_jeton(valeur: int) -> int:
	var t := 1
	for v: int in COULEUR_JETON:
		if v <= valeur:
			t = v
	return t


## Carte de `largeur` pixels centrée en `centre`. `retournement` : 1 = de face, 0 = de profil, négatif = dos.
static func carte(ci: Variant, centre: Vector2, largeur: float, valeur: int, retournement := 1.0, angle := 0.0, teinte := Color.WHITE) -> void:
	var repere := Transform2D(angle, Vector2(maxf(absf(retournement), 0.02), 1.0), 0.0, centre)
	ci.draw_set_transform_matrix(repere)
	if retournement <= 0.0:
		poser(ci, "dos_carte", Vector2.ZERO, largeur, 0.0, Vector2.ONE, teinte)
	else:
		poser(ci, "carte_%d" % ReglesBlackjack.famille(valeur), Vector2.ZERO, largeur, 0.0, Vector2.ONE, teinte)
		var couleur: Color = FAMILLES[ReglesBlackjack.famille(valeur)][1].darkened(0.15)
		var lettre := ReglesBlackjack.RANGS[ReglesBlackjack.rang(valeur)]
		texte(ci, lettre, Vector2(-largeur * 0.33, -largeur * 0.49), int(largeur * 0.34), Color(couleur, teinte.a))
	ci.draw_set_transform_matrix(Transform2D())


# ---------------------------------------------------------------- les dessins

static func _dessiner(t: TraceCasino, nom: String) -> void:
	if nom.begins_with("jeton_"):
		_jeton(t, COULEUR_JETON[nom.get_slice("_", 1).to_int()])
		return
	if nom.begins_with("carte_"):
		_face_carte(t, nom.get_slice("_", 1).to_int())
		return
	match nom:
		"papillon":
			_papillon(t, Color("ffb02a"), Color("f2650f"), Color("2a1008"))
		"papillon_or":
			_papillon(t, Color("fff2b8"), Color("eeb040"), Color("9c5f14"))
		"papillon_feu":       # celui des panneaux lumineux
			_papillon(t, Color("ffd873"), Color("ff7a1c"), Color("ffe9a0"))
		"papillon_0", "papillon_1", "papillon_2", "papillon_3":
			var f: Array = FAMILLES[nom.right(1).to_int()]
			_papillon(t, f[0], f[1], f[2])
		"palais":
			_palais(t)
		"chat":
			_chat(t)
		"fontaine":
			_fontaine(t)
		"fleur":
			_fleur(t)
		"piece":
			_piece(t)
		"dos_carte":
			_dos_carte(t)
		"halo":
			t.plume = 0.0
			t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.5, 0.5), 28), Color(1, 1, 1, 0), Color.WHITE, Vector2.ZERO)
		"eclat":
			var p := PackedVector2Array()
			for i in 8:
				p.append(Vector2.from_angle(TAU * i / 8.0) * (0.5 if i % 2 == 0 else 0.09))
			t.degrade(p, Color(1, 0.9, 0.6, 0.0), Color.WHITE, Vector2.ZERO)
		"filigrane":
			_filigrane(t, Color("f2c35e"))
		"roue":
			_roue(t)
		"roulette":
			_roulette(t)
		"bille":
			t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.5, 0.5), 22), Color("8d93ad"), Color("f5f6ff"), Vector2(-0.12, -0.16))
			t.ovale(Vector2(-0.17, -0.2), Vector2(0.11, 0.07), Color(1, 1, 1, 0.95), -0.7)


## Direction du milieu de la part `i` sur `n`, la part 0 en haut, dans le sens des aiguilles d'une montre.
static func direction(i: float, n: int) -> Vector2:
	return Vector2.from_angle(TAU * i / n - PI * 0.5)


## Part d'anneau entre les rayons `r1` et `r2`.
static func _part(t: TraceCasino, i: int, n: int, r1: float, r2: float, bord: Color, centre: Color) -> void:
	var p := PackedVector2Array()
	var pas := maxi(2, 48 / n)
	for k in pas + 1:
		p.append(direction(i - 0.5 + float(k) / pas, n) * r2)
	for k in pas + 1:
		p.append(direction(i + 0.5 - float(k) / pas, n) * r1)
	var plume := t.plume
	t.plume = 0.0
	if r1 < 0.01:
		t.degrade(p.slice(0, pas + 1) + PackedVector2Array([Vector2.ZERO]), bord, centre, direction(i, n) * r2 * 0.55)
	else:
		t.aplat(p, bord)
	t.plume = plume


## Disque de la roue de la fortune (sans les nombres).
static func _roue(t: TraceCasino) -> void:
	var n := ReglesRoue.PARTS.size()
	var teintes := [[Color("5b1f86"), Color("8a3fc0")], [Color("c03a86"), Color("e86fb0")], [Color("3a1560"), Color("6a35a0")]]
	for i in n:
		var c: Array = [Color("d98a1c"), Color("ffd160")] if i == 0 else teintes[i % 2 * 1 if i % 4 != 2 else 2]
		_part(t, i, n, 0.0, 0.47, c[0], c[1])
	for i in n:
		t.ligne(PackedVector2Array([direction(i + 0.5, n) * 0.1, direction(i + 0.5, n) * 0.47]), 0.006, OR, 0.010)
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.478, 0.478), 48), 0.036, OR)
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.478, 0.478), 48), 0.010, OR_CLAIR)
	for i in n:      # taquets
		t.disque(direction(i + 0.5, n) * 0.478, 0.013, Color("fff4d0"), 10)
	t.disque(Vector2.ZERO, 0.125, OR_FONCE, 28)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.115, 0.115), 28), Color("4a1873"), Color("8c48c4"))
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.112, 0.112), 28), 0.010, OR)
	var p := TraceCasino.new(t.plume)
	_papillon(p, Color("fff0b4"), Color("f0ae3c"), Color("9c5f14"))
	t.ajouter(p, Transform2D(0.0, Vector2(0.17, 0.17), 0.0, Vector2.ZERO))


## Plateau de la roulette (sans les numéros).
static func _roulette(t: TraceCasino) -> void:
	t.disque(Vector2.ZERO, 0.5, Color("3a1a10"), 64)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.49, 0.49), 64), Color("6b3218"), Color("a4602c"))
	t.disque(Vector2.ZERO, 0.425, OR, 64)
	var teintes := {"rouge": Color("b4232f"), "noir": Color("1c1620"), "vert": Color("14784a")}
	for i in 37:
		var c: Color = teintes[ReglesRoulette.couleur(ReglesRoulette.ROUE[i])]
		_part(t, i, 37, 0.315, 0.418, c, c)
		_part(t, i, 37, 0.235, 0.308, c.darkened(0.35), c)
	for i in 37:
		t.ligne(PackedVector2Array([direction(i + 0.5, 37) * 0.235, direction(i + 0.5, 37) * 0.418]), 0.005, OR_CLAIR, 0.005)
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.311, 0.311), 64), 0.008, OR_CLAIR)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.235, 0.235), 48), Color("54250f"), Color("c07a3a"))
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.232, 0.232), 48), 0.008, OR)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0)
		t.ligne(PackedVector2Array([d * 0.03, d * 0.135]), 0.030, OR, 0.014)
		t.disque(d * 0.142, 0.019, OR_CLAIR, 12)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.055, 0.055), 20), OR_FONCE, OR_CLAIR, Vector2(-0.012, -0.015))


static func _papillon(t: TraceCasino, clair: Color, vif: Color, trait_: Color) -> void:
	var fin := t.plume > 0.0        # à l'écran ; sur les meubles, une version plus légère
	var haute := TraceCasino.lisse([Vector2(0.02, -0.07), Vector2(0.12, -0.28), Vector2(0.27, -0.42), Vector2(0.42, -0.46), Vector2(0.485, -0.40),
			Vector2(0.45, -0.26), Vector2(0.41, -0.12), Vector2(0.29, 0.0), Vector2(0.12, 0.04)], 4 if fin else 2)
	var basse := TraceCasino.lisse([Vector2(0.02, 0.0), Vector2(0.13, 0.03), Vector2(0.29, 0.06), Vector2(0.365, 0.15), Vector2(0.33, 0.27),
			Vector2(0.265, 0.33), Vector2(0.25, 0.44), Vector2(0.20, 0.36), Vector2(0.12, 0.28), Vector2(0.05, 0.14)], 4 if fin else 2)
	for cote: float in [1.0, -1.0]:
		var m := Transform2D(Vector2(cote, 0), Vector2(0, 1), Vector2.ZERO)
		for aile: Array in [[basse, Vector2(0.06, 0.04), Vector2(0.20, 0.19)], [haute, Vector2(0.05, -0.04), Vector2(0.27, -0.22)]]:
			var bord: PackedVector2Array = m * (aile[0] as PackedVector2Array)
			var racine: Vector2 = m * (aile[1] as Vector2)
			var centre: Vector2 = m * (aile[2] as Vector2)
			t.degrade(bord, trait_, trait_, centre)
			var dedans := PackedVector2Array()
			for q in bord:
				dedans.append(centre.lerp(q, 0.83))
			t.degrade(dedans, vif, clair, racine.lerp(centre, 0.35))
			# Nervures, de la racine vers le bord.
			for k in 5:
				var bout := dedans[int((k + 1.2) * dedans.size() / 6.6)]
				t.ligne(PackedVector2Array([racine, racine.lerp(bout, 0.55) + (bout - racine).orthogonal() * 0.05 * cote, bout]), 0.006, trait_, 0.016)
	# Perles claires au bord des grandes ailes.
	for cote: float in [1.0, -1.0]:
		for p: Vector2 in [Vector2(0.435, -0.415), Vector2(0.455, -0.335), Vector2(0.43, -0.235), Vector2(0.385, -0.12), Vector2(0.33, 0.175)]:
			if fin:
				t.disque(Vector2(p.x * cote, p.y), 0.010, Color("fff3d2"), 8)
		t.ligne(TraceCasino.lisse([Vector2(0.0, -0.10), Vector2(0.04 * cote, -0.26), Vector2(0.11 * cote, -0.36)], 5 if fin else 2, false), 0.012, trait_, 0.007)
		t.disque(Vector2(0.112 * cote, -0.365), 0.013, trait_, 8)
	t.ovale(Vector2(0, 0.05), Vector2(0.026, 0.17), trait_)
	t.disque(Vector2(0, -0.12), 0.030, trait_, 12)


static func _chat(t: TraceCasino) -> void:
	var gris := Color("9a9aa8")
	var fonce := Color("6b6b7c")
	var clair := Color("d9d8e0")
	# Queue enroulée devant les pattes.
	t.ligne(TraceCasino.lisse([Vector2(0.20, 0.30), Vector2(0.33, 0.26), Vector2(0.36, 0.38), Vector2(0.22, 0.45), Vector2(0.04, 0.455)], 5, false), 0.10, fonce, 0.06, gris)
	t.degrade(TraceCasino.lisse([Vector2(0, -0.12), Vector2(0.16, -0.02), Vector2(0.25, 0.20), Vector2(0.25, 0.40), Vector2(0.12, 0.46), Vector2(-0.12, 0.46),
			Vector2(-0.23, 0.40), Vector2(-0.22, 0.18), Vector2(-0.15, -0.02)]), fonce, gris, Vector2(-0.03, 0.14))
	t.degrade(TraceCasino.lisse([Vector2(0, -0.06), Vector2(0.10, 0.06), Vector2(0.09, 0.24), Vector2(0, 0.31), Vector2(-0.09, 0.24), Vector2(-0.10, 0.06)]), gris, Color("f3f2f6"), Vector2(0, 0.10))
	for c: float in [-1.0, 1.0]:
		t.ligne(PackedVector2Array([Vector2(0.065 * c, 0.20), Vector2(0.075 * c, 0.42)]), 0.085, gris, 0.095, clair)
		t.ovale(Vector2(0.08 * c, 0.435), Vector2(0.065, 0.035), Color("eeedf2"))
		for k in 2:
			t.ligne(PackedVector2Array([Vector2(0.23 * c, 0.18 + k * 0.09), Vector2(0.13 * c, 0.21 + k * 0.09)]), 0.022, fonce.darkened(0.15), 0.006)
		# Oreilles.
		t.aplat(PackedVector2Array([Vector2(0.05 * c, -0.36), Vector2(0.17 * c, -0.50), Vector2(0.20 * c, -0.26)]), fonce)
		t.aplat(PackedVector2Array([Vector2(0.085 * c, -0.35), Vector2(0.16 * c, -0.445), Vector2(0.175 * c, -0.29)]), Color("e9a9ad"))
	t.degrade(TraceCasino.lisse([Vector2(0, -0.40), Vector2(0.13, -0.37), Vector2(0.21, -0.25), Vector2(0.17, -0.12), Vector2(0, -0.04), Vector2(-0.17, -0.12),
			Vector2(-0.21, -0.25), Vector2(-0.13, -0.37)]), fonce, gris.lightened(0.15), Vector2(0, -0.2))
	for c: float in [-1.0, 0.0, 1.0]:
		t.ligne(PackedVector2Array([Vector2(0.045 * c, -0.39), Vector2(0.03 * c, -0.31)]), 0.020, fonce.darkened(0.2), 0.006)
	for c: float in [-1.0, 1.0]:
		t.ovale(Vector2(0.05 * c, -0.13), Vector2(0.062, 0.046), Color("f6f5f9"))
		t.ovale(Vector2(0.085 * c, -0.225), Vector2(0.048, 0.044), Color("2a2230"))
		t.ovale(Vector2(0.085 * c, -0.225), Vector2(0.040, 0.037), Color("b9d66a"))
		t.ovale(Vector2(0.085 * c, -0.225), Vector2(0.015, 0.034), Color("171019"))
		t.disque(Vector2(0.085 * c + 0.014, -0.24), 0.009, Color.WHITE, 8)
		for k in 2:
			t.ligne(PackedVector2Array([Vector2(0.09 * c, -0.13 + k * 0.02), Vector2(0.27 * c, -0.155 + k * 0.05)]), 0.006, Color(1, 1, 1, 0.9), 0.003)
	t.aplat(PackedVector2Array([Vector2(-0.024, -0.172), Vector2(0.024, -0.172), Vector2(0, -0.145)]), Color("e58a92"))
	t.ligne(PackedVector2Array([Vector2(-0.035, -0.115), Vector2(0, -0.128), Vector2(0.035, -0.115)]), 0.008, fonce.darkened(0.4))


static func _fontaine(t: TraceCasino) -> void:
	var pierre := Color("e9d3a4")
	var ombre := Color("9b7a4b")
	var eau := Color("6fd0ff")
	var clair := Color("e2f7ff")
	t.plume = maxf(t.plume, 0.0)
	# Jets qui retombent, d'abord derrière.
	for c: float in [-1.0, 1.0]:
		for k in 3:
			var l := 0.10 + k * 0.045
			t.ligne(TraceCasino.lisse([Vector2(0.01 * c, -0.36), Vector2(l * 0.55 * c, -0.47 + k * 0.03), Vector2(l * c, -0.36), Vector2((l + 0.02) * c, -0.20)], 5, false),
					0.016, Color(clair, 0.95), 0.010, Color(eau, 0.7))
	var etages := [[-0.16, 0.16, 0.05], [0.08, 0.29, 0.07], [0.34, 0.46, 0.10]]
	for e: Array in etages:
		var y: float = e[0]
		var r: float = e[1]
		var h: float = e[2]
		# Pied, puis coupe.
		t.aplat(PackedVector2Array([Vector2(-0.05, y), Vector2(0.05, y), Vector2(0.075, y + 0.24 if y < 0.3 else 0.46), Vector2(-0.075, y + 0.24 if y < 0.3 else 0.46)]), ombre.lightened(0.2))
		var coupe := PackedVector2Array([Vector2(-r, y), Vector2(r, y)])
		for i in 9:
			var a := PI * i / 8.0
			coupe.append(Vector2(cos(a) * r * 0.92, y + h * 0.35 + sin(a) * h))
		t.degrade(coupe, ombre, pierre, Vector2(-r * 0.25, y + h * 0.4))
		t.ovale(Vector2(0, y), Vector2(r, h * 0.36), pierre)
		t.ovale(Vector2(0, y + 0.002), Vector2(r * 0.9, h * 0.26), Color("2f9fe0"))
		t.ovale(Vector2(-r * 0.2, y), Vector2(r * 0.45, h * 0.10), Color(clair, 0.8))
	# Filets d'eau d'un bassin à l'autre.
	for e: Array in [[-0.16, 0.155, 0.24], [0.08, 0.28, 0.26]]:
		for i in 7:
			var x := (i - 3) / 3.0 * float(e[1])
			if absf(x) < 0.05:
				continue
			t.ligne(TraceCasino.lisse([Vector2(x * 0.96, e[0] + 0.01), Vector2(x * 1.10, e[0] + 0.08), Vector2(x * 1.16, e[0] + e[2])], 3, false), 0.018, Color(clair, 0.95), 0.012, Color(eau, 0.65))
	t.ligne(PackedVector2Array([Vector2(0, -0.49), Vector2(0, -0.17)]), 0.014, clair, 0.034, eau)
	for i in 7:
		t.disque(Vector2((i - 3) * 0.12, 0.335 - absf(i - 3) * 0.006), 0.014, Color(1, 1, 1, 0.9), 8)


static func _palais(t: TraceCasino) -> void:
	var mur := Color("f0cf93")
	var ombre := Color("b98a4e")
	var toit := Color("6c5f9c")
	var toit_clair := Color("a394d6")
	var fenetre := Color("ffb22e")
	# Jardin et escalier.
	t.ovale(Vector2(0, 0.43), Vector2(0.48, 0.06), Color("5f8a45"))
	t.aplat(PackedVector2Array([Vector2(-0.07, 0.36), Vector2(0.07, 0.36), Vector2(0.17, 0.48), Vector2(-0.17, 0.48)]), Color("f7e6c2"))
	for k in 3:
		t.ligne(PackedVector2Array([Vector2(-0.09 - k * 0.03, 0.39 + k * 0.032), Vector2(0.09 + k * 0.03, 0.39 + k * 0.032)]), 0.008, ombre)
	# Tours : x, demi-largeur, haut du mur, pointe, bas.
	for tour: Array in [[-0.40, 0.050, 0.02, -0.16], [0.40, 0.050, 0.02, -0.16], [-0.21, 0.052, -0.14, -0.34], [0.21, 0.052, -0.14, -0.34], [0.0, 0.075, -0.24, -0.50]]:
		var x: float = tour[0]
		var l: float = tour[1]
		var h: float = tour[2]
		t.rectangle(Rect2(x - l, h, l * 2.0, 0.40 - h), mur.darkened(0.06))
		t.rectangle(Rect2(x + l * 0.35, h, l * 0.65, 0.40 - h), ombre)
		t.rectangle(Rect2(x - l * 1.2, h - 0.012, l * 2.4, 0.024), Color("fff0cf"))
		t.aplat(PackedVector2Array([Vector2(x - l * 1.25, h - 0.01), Vector2(x, tour[3]), Vector2(x + l * 1.25, h - 0.01)]), toit)
		t.aplat(PackedVector2Array([Vector2(x - l * 1.25, h - 0.01), Vector2(x, tour[3]), Vector2(x - l * 0.2, h - 0.01)]), toit_clair)
		t.disque(Vector2(x, tour[3]), 0.012, OR, 8)
		for k in 2:
			t.aplat(TraceCasino.pave(Rect2(x - 0.017, h + 0.05 + k * 0.11, 0.034, 0.06), 0.016, 3), fenetre)
	# Corps central et ailes.
	t.rectangle(Rect2(-0.36, 0.12, 0.72, 0.28), mur)
	t.rectangle(Rect2(-0.38, 0.10, 0.76, 0.028), Color("fff0cf"))
	t.rectangle(Rect2(-0.13, 0.02, 0.26, 0.38), mur.lightened(0.15))
	t.aplat(PackedVector2Array([Vector2(-0.16, 0.03), Vector2(0, -0.08), Vector2(0.16, 0.03)]), toit_clair)
	t.rectangle(Rect2(-0.16, 0.02, 0.32, 0.022), OR)
	for c: float in [-1.0, 1.0]:
		for k in 3:
			t.aplat(TraceCasino.pave(Rect2(c * (0.18 + k * 0.07) - 0.018, 0.17, 0.036, 0.075), 0.018, 3), fenetre)
			t.aplat(TraceCasino.pave(Rect2(c * (0.18 + k * 0.07) - 0.018, 0.29, 0.036, 0.075), 0.018, 3), fenetre)
		t.aplat(TraceCasino.pave(Rect2(c * 0.085 - 0.018, 0.08, 0.036, 0.085), 0.018, 3), fenetre)
	t.aplat(TraceCasino.pave(Rect2(-0.05, 0.20, 0.10, 0.22), 0.05, 5), ombre.darkened(0.35))
	t.aplat(TraceCasino.pave(Rect2(-0.036, 0.22, 0.072, 0.19), 0.036, 5), Color("ffd27a"))


static func _fleur(t: TraceCasino) -> void:
	for a: float in [0.55, 2.15, 3.9]:
		var f := Transform2D(a, Vector2.ZERO)
		t.degrade(f * TraceCasino.lisse([Vector2(0.12, 0), Vector2(0.30, -0.11), Vector2(0.49, 0.0), Vector2(0.30, 0.11)]), Color("24582c"), Color("6fae4a"))
		t.ligne(f * PackedVector2Array([Vector2(0.15, 0), Vector2(0.46, 0)]), 0.012, Color("1f4a26"), 0.004)
	for rang: Array in [[6, 0.46, 0.145, 0.0, Color("d9480a"), Color("ff9a35")], [6, 0.34, 0.115, 0.52, Color("f06a14"), Color("ffc766")]]:
		for i in rang[0]:
			var f := Transform2D(TAU * i / rang[0] + rang[3] - PI * 0.5, Vector2.ZERO)
			var r: float = rang[1]
			var l: float = rang[2]
			t.degrade(f * TraceCasino.lisse([Vector2(0.0, 0), Vector2(r * 0.5, -l), Vector2(r * 0.8, -l * 0.62), Vector2(r, 0.0), Vector2(r * 0.8, l * 0.62), Vector2(r * 0.5, l)]),
					rang[4], rang[5], f * Vector2(r * 0.5, 0))
			t.ligne(f * PackedVector2Array([Vector2(0.06, 0), Vector2(r * 0.86, 0)]), 0.014, Color(rang[4], 0.8), 0.004)
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		t.ligne(PackedVector2Array([d * 0.04, d * 0.125]), 0.012, Color("ffe08a"))
		t.disque(d * 0.13, 0.017, Color("fff0a8"), 8)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.07, 0.07), 14), Color("c9700c"), Color("ffe266"))


static func _piece(t: TraceCasino) -> void:
	t.disque(Vector2.ZERO, 0.49, Color("8f5513"), 32)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.465, 0.465), 32), Color("eca933"), Color("ffe58f"), Vector2(-0.12, -0.14))
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.395, 0.395), 32), 0.022, Color("b9761d"))
	var p := TraceCasino.new(t.plume)
	_papillon(p, Color("ffd468"), Color("c8831f"), Color("8a4f10"))
	t.ajouter(p, Transform2D(0.0, Vector2(0.66, 0.66), 0.0, Vector2(0, 0.0)))
	t.ovale(Vector2(-0.24, -0.27), Vector2(0.11, 0.04), Color(1, 1, 1, 0.65), -0.75)


static func _jeton(t: TraceCasino, couleur: Color) -> void:
	t.disque(Vector2(0, 0.035), 0.46, couleur.darkened(0.55), 32)
	t.disque(Vector2.ZERO, 0.46, couleur, 32)
	var blanc := Color("fff2dc") if couleur.get_luminance() < 0.7 else Color("8a6ab0")
	for i in 8:        # marques claires du bord
		var a := TAU * i / 8.0
		var p := PackedVector2Array()
		for k in 4:
			p.append(Vector2.from_angle(a - 0.16 + 0.32 * k / 3.0) * 0.452)
		for k in 4:
			p.append(Vector2.from_angle(a + 0.16 - 0.32 * k / 3.0) * 0.36)
		t.aplat(p, blanc)
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.345, 0.345), 28), 0.026, OR)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.325, 0.325), 28), couleur.darkened(0.25), couleur.lightened(0.12), Vector2(-0.05, -0.08))
	var pap := TraceCasino.new(0.0)
	_papillon(pap, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.0))
	t.ajouter(pap, Transform2D(0.0, Vector2(0.56, 0.56), 0.0, Vector2(0, 0.02)))


static func _face_carte(t: TraceCasino, famille: int) -> void:
	var r := Rect2(-0.5, -0.71, 1.0, 1.42)
	t.aplat(TraceCasino.pave(Rect2(r.position + Vector2(0.0, 0.03), r.size), 0.08), Color(0.05, 0.0, 0.08, 0.35))
	t.aplat(TraceCasino.pave(r, 0.08), Color("e6d6c4"))
	t.aplat(TraceCasino.pave(r.grow(-0.018), 0.07), Color("fffaf2"))
	var f: Array = FAMILLES[famille]
	var p := TraceCasino.new(t.plume)
	_papillon(p, f[0], f[1], f[2])
	t.ajouter(p, Transform2D(0.0, Vector2(0.80, 0.80), 0.0, Vector2(0.03, 0.06)))
	if t.plume == 0.0:
		return
	t.ajouter(p, Transform2D(PI, Vector2(0.24, 0.24), 0.0, Vector2(0.33, 0.54)))
	t.ajouter(p, Transform2D(0.0, Vector2(0.22, 0.22), 0.0, Vector2(-0.33, -0.24)))


static func _dos_carte(t: TraceCasino) -> void:
	var r := Rect2(-0.5, -0.71, 1.0, 1.42)
	t.aplat(TraceCasino.pave(Rect2(r.position + Vector2(0.0, 0.03), r.size), 0.08), Color(0.05, 0.0, 0.08, 0.35))
	t.aplat(TraceCasino.pave(r, 0.08), Color("fff3dc"))
	t.degrade(TraceCasino.pave(r.grow(-0.05), 0.05), Color("3a1560"), Color("7a3bb0"), Vector2.ZERO)
	t.contour(TraceCasino.pave(r.grow(-0.095), 0.04), 0.018, OR)
	var p := TraceCasino.new(t.plume)
	_papillon(p, Color("fff0b4"), Color("edb045"), Color("8d5412"))
	t.ajouter(p, Transform2D(0.0, Vector2(0.62, 0.62), 0.0, Vector2.ZERO))
	for c: Vector2 in [Vector2(-0.33, -0.54), Vector2(0.33, -0.54), Vector2(-0.33, 0.54), Vector2(0.33, 0.54)]:
		t.disque(c, 0.028, OR, 10)


## Volutes dorées symétriques (1 de large, environ 0,4 de haut), pour les frontons et les panneaux.
static func _filigrane(t: TraceCasino, couleur: Color) -> void:
	for c: float in [1.0, -1.0]:
		var m := Transform2D(Vector2(c, 0), Vector2(0, 1), Vector2.ZERO)
		for volute: Array in [
				[Vector2(0.0, 0.18), Vector2(0.14, 0.15), Vector2(0.27, 0.05), Vector2(0.40, 0.05), Vector2(0.47, 0.13), Vector2(0.42, 0.20), Vector2(0.35, 0.16), Vector2(0.38, 0.11)],
				[Vector2(0.10, 0.16), Vector2(0.16, 0.05), Vector2(0.25, -0.04), Vector2(0.33, -0.03), Vector2(0.33, 0.04), Vector2(0.27, 0.04)],
				[Vector2(0.27, 0.05), Vector2(0.38, -0.01), Vector2(0.48, -0.07), Vector2(0.49, -0.15), Vector2(0.43, -0.15)],
				[Vector2(0.0, 0.18), Vector2(0.05, 0.08), Vector2(0.03, 0.0), Vector2(0.0, -0.05)]]:
			t.ligne(m * TraceCasino.lisse(volute, 5, false), 0.022, couleur, 0.008)
		for p: Vector2 in [Vector2(0.38, 0.12), Vector2(0.28, 0.035), Vector2(0.43, -0.14), Vector2(0.20, 0.19), Vector2(0.45, 0.24)]:
			t.disque(Vector2(p.x * c, p.y), 0.013, couleur.lightened(0.3), 8)
