class_name DessinRegicide
extends RefCounted
## Les cartes de Régicide, dessinées par le code : quatre familles bien distinctes, des Valets, Dames et Rois
## papillons couronnés, et le Bouffon. Mêmes outils que DessinCasino (TraceCasino).
##
## Écran : `DessinRegicide.carte(ci, centre, largeur, carte)` et `symbole(...)`. Relief : `trace("figure_10")`.

const R := preload("res://scripts/regicide/regles_regicide.gd")
## Cœur, Carreau, Trèfle, Pique : [clair, vif, foncé].
const COULEURS: Array[Array] = [
	[Color("ff7a96"), Color("d3234f"), Color("5c0820")],
	[Color("ffc060"), Color("e2701a"), Color("642604")],
	[Color("6fe0a4"), Color("1b8f5c"), Color("06351f")],
	[Color("b79bff"), Color("5b36c0"), Color("1c0b4d")],
]
const HAUTEUR := 1.42               # d'une carte, pour 1 de large

static var _traces := {}
static var _maillages := {}
static var _verrou := Mutex.new()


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


static func poser(ci: Variant, nom: String, centre: Vector2, taille: float, teinte := Color.WHITE) -> void:
	if not _maillages.has(nom):
		_maillages[nom] = trace(nom, 0.009).maillage()
	ci.draw_mesh(_maillages[nom], null, Transform2D(0.0, Vector2.ONE * taille, 0.0, centre), teinte)


static func symbole(ci: Variant, famille: int, centre: Vector2, taille: float, teinte := Color.WHITE) -> void:
	poser(ci, "famille_%d" % famille, centre, taille, teinte)


## Carte centrée en `centre`. `retournement` : 1 = de face, 0 = de profil, négatif = dos.
static func carte(ci: Variant, centre: Vector2, largeur: float, c: int, retournement := 1.0, angle := 0.0, teinte := Color.WHITE) -> void:
	var repere := Transform2D(angle, Vector2(maxf(absf(retournement), 0.02), 1.0), 0.0, centre)
	ci.draw_set_transform_matrix(repere)
	if retournement <= 0.0 or c < 0:
		DessinCasino.poser(ci, "dos_carte", Vector2.ZERO, largeur, 0.0, Vector2.ONE, teinte)
		ci.draw_set_transform_matrix(Transform2D())
		return
	var figure := R.est_figure(c)
	var sombre := figure or R.est_bouffon(c)
	poser(ci, "fond_sombre" if sombre else "fond_clair", Vector2.ZERO, largeur, teinte)
	if R.est_bouffon(c):
		poser(ci, "bouffon", Vector2(0, -0.04) * largeur, largeur * 0.86, teinte)
		DessinCasino.texte(ci, "BOUFFON", Vector2(0, 0.53) * largeur, maxi(8, int(largeur * 0.135)), Color(DessinCasino.OR_CLAIR, teinte.a), Color.TRANSPARENT, true)
		ci.draw_set_transform_matrix(Transform2D())
		return
	var f := R.famille(c)
	var encre: Color = DessinCasino.OR_CLAIR if figure else COULEURS[f][1].darkened(0.1)
	if figure:
		poser(ci, "figure_%d" % c, Vector2(0.02, 0.02) * largeur, largeur, teinte)
		DessinCasino.texte(ci, R.NOMS_FIGURES[R.rang(c) - 10].to_upper(), Vector2(0, 0.55) * largeur, maxi(8, int(largeur * 0.14)), Color(encre, teinte.a), Color.TRANSPARENT, true)
	else:
		symbole(ci, f, Vector2(0.06, 0.10) * largeur, largeur * 0.58, teinte)
	DessinCasino.texte(ci, R.RANGS[R.rang(c)], Vector2(-0.31, -0.50) * largeur, int(largeur * 0.33), Color(encre, teinte.a))
	symbole(ci, f, Vector2(-0.31, -0.245) * largeur, largeur * 0.19, teinte)
	ci.draw_set_transform_matrix(Transform2D())


# ---------------------------------------------------------------- les dessins

static func _dessiner(t: TraceCasino, nom: String) -> void:
	if nom.begins_with("famille_"):
		var f := nom.get_slice("_", 1).to_int()
		_famille(t, f, COULEURS[f][0], COULEURS[f][1])
	elif nom.begins_with("figure_"):
		_figure(t, nom.get_slice("_", 1).to_int())
	elif nom == "bouffon":
		_bouffon(t)
	elif nom == "fond_clair":
		_fond(t, Color("fffaf2"), Color("f3e6d6"), Color("d9c3a4"))
	elif nom == "fond_sombre":
		_fond(t, Color("57297f"), Color("1d0b30"), DessinCasino.OR)
	elif nom == "couronne":
		_couronne(t, 2)


static func _fond(t: TraceCasino, coeur: Color, bord: Color, filet: Color) -> void:
	var r := Rect2(-0.5, -0.71, 1.0, HAUTEUR)
	t.aplat(TraceCasino.pave(Rect2(r.position + Vector2(0.0, 0.03), r.size), 0.08), Color(0.05, 0.0, 0.08, 0.35))
	t.aplat(TraceCasino.pave(r, 0.08), filet)
	t.degrade(TraceCasino.pave(r.grow(-0.022), 0.065), bord, coeur, Vector2(0, -0.05))


static func _famille(t: TraceCasino, f: int, clair: Color, vif: Color) -> void:
	match f:
		R.COEUR:
			t.degrade(_coeur(1.0), vif, clair, Vector2(-0.06, -0.12))
		R.CARREAU:
			var p := PackedVector2Array()
			for i in 4:
				var a := Vector2.from_angle(TAU * i / 4.0 - PI * 0.5) * Vector2(0.38, 0.49)
				var b := Vector2.from_angle(TAU * (i + 1) / 4.0 - PI * 0.5) * Vector2(0.38, 0.49)
				for k in 5:
					var u := k / 5.0
					p.append(a.lerp(b, u) * (1.0 - 0.16 * sin(u * PI)))
			t.degrade(p, vif, clair, Vector2(-0.04, -0.08))
		R.TREFLE:
			_pied(t, vif)
			for c: Vector2 in [Vector2(0, -0.22), Vector2(-0.22, 0.08), Vector2(0.22, 0.08)]:
				t.degrade(TraceCasino.cercle(c, Vector2(0.215, 0.215), 22), vif, clair, c + Vector2(-0.05, -0.06))
			t.disque(Vector2(0, 0.0), 0.12, vif, 14)
		R.PIQUE:
			_pied(t, vif)
			t.degrade(_coeur(-0.86), vif, clair, Vector2(-0.05, 0.0))


static func _coeur(sens: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 34.0 - 0.06
		p.append(Vector2(16.0 * pow(sin(a), 3.0) / 34.0 * absf(sens), y * sens - (0.06 if sens < 0.0 else 0.0)))
	return p


static func _pied(t: TraceCasino, couleur: Color) -> void:
	t.aplat(PackedVector2Array([Vector2(-0.035, 0.0), Vector2(0.035, 0.0), Vector2(0.06, 0.30), Vector2(0.17, 0.46), Vector2(-0.17, 0.46), Vector2(-0.06, 0.30)]), couleur)


## Couronne de largeur 1 posée sur y = 0.25. Valet : 3 pointes, Dame : 3 arrondis à perles, Roi : 5 pointes et velours.
static func _couronne(t: TraceCasino, figure: int) -> void:
	var n: int = [3, 3, 5][figure]
	var p := PackedVector2Array([Vector2(-0.40, 0.25)])
	var sommets: Array[Vector2] = []
	for i in n:
		var u := i / float(n - 1)
		var s := Vector2(lerpf(-0.5, 0.5, u), -0.30 + absf(u - 0.5) * 0.28)
		sommets.append(s)
		p.append(s)
		if i < n - 1:
			p.append(Vector2(lerpf(-0.5, 0.5, u + 0.5 / (n - 1)), 0.06))
	p.append(Vector2(0.40, 0.25))
	if figure == 2:
		t.ovale(Vector2(0, 0.02), Vector2(0.34, 0.24), Color("9c1f3f"))
	t.aplat(p, DessinCasino.OR)
	t.aplat(TraceCasino.pave(Rect2(-0.42, 0.15, 0.84, 0.15), 0.04), Color("d8902c"))
	for i in 5:
		t.disque(Vector2((i - 2) * 0.16, 0.225), 0.035, [Color("ff6f9a"), Color("8fe0ff"), Color("b88cff"), Color("8fe0ff"), Color("ff6f9a")][i], 10)
	for s in sommets:
		t.disque(s, 0.07 if figure == 1 else 0.05, Color("fff6dc") if figure == 1 else DessinCasino.OR_CLAIR, 12)


static func _figure(t: TraceCasino, c: int) -> void:
	var f := R.famille(c)
	var figure := R.rang(c) - 10
	var teintes: Array = COULEURS[f]
	if t.plume > 0.0:
		var halo := TraceCasino.new(0.0)
		halo.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.5, 0.5), 28), Color(teintes[1], 0.0), Color(teintes[0], 0.55), Vector2.ZERO)
		t.ajouter(halo, Transform2D(0.0, Vector2(0.95, 0.95), 0.0, Vector2(0, 0.06)))
	if figure != 1:
		# Épées croisées derrière les ailes.
		for s: float in [-1.0, 1.0]:
			var haut := Vector2(0.33 * s, -0.36)
			var bas := Vector2(-0.30 * s, 0.42)
			t.ligne(PackedVector2Array([bas, haut]), 0.045, Color("e6e9f5"), 0.012)
			var garde := bas.lerp(haut, 0.17)
			var travers := (haut - bas).normalized().orthogonal() * 0.085
			t.ligne(PackedVector2Array([garde - travers, garde + travers]), 0.034, DessinCasino.OR)
			t.disque(bas, 0.035, DessinCasino.OR, 10)
	var p := TraceCasino.new(t.plume)
	DessinCasino._papillon(p, teintes[0], teintes[1], teintes[2])
	t.ajouter(p, Transform2D(0.0, Vector2.ONE * [0.62, 0.70, 0.78][figure], 0.0, Vector2(0, 0.10)))
	var couronne := TraceCasino.new(t.plume)
	_couronne(couronne, figure)
	t.ajouter(couronne, Transform2D(0.0, Vector2.ONE * [0.26, 0.31, 0.40][figure], 0.0, Vector2(0.04, -0.37)))


static func _bouffon(t: TraceCasino) -> void:
	var cornes := [
		[[Vector2(-0.25, 0.18), Vector2(-0.29, -0.05), Vector2(-0.37, -0.10), Vector2(-0.43, 0.02), Vector2(-0.50, 0.02), Vector2(-0.47, -0.20), Vector2(-0.32, -0.33), Vector2(-0.13, -0.22), Vector2(-0.02, 0.18)], Color("8a3fd1"), Vector2(-0.465, 0.05)],
		[[Vector2(0.25, 0.18), Vector2(0.29, -0.05), Vector2(0.37, -0.10), Vector2(0.43, 0.02), Vector2(0.50, 0.02), Vector2(0.47, -0.20), Vector2(0.32, -0.33), Vector2(0.13, -0.22), Vector2(0.02, 0.18)], Color("f0731a"), Vector2(0.465, 0.05)],
		[[Vector2(-0.15, 0.18), Vector2(-0.13, -0.20), Vector2(0.0, -0.50), Vector2(0.13, -0.20), Vector2(0.15, 0.18)], Color("e0367a"), Vector2(0.0, -0.50)],
	]
	for e: Array in cornes:
		t.aplat(TraceCasino.lisse(e[0], 5), e[1])
	for e: Array in cornes:
		t.disque(e[2], 0.06, DessinCasino.OR, 14)
		t.disque(e[2] + Vector2(-0.015, -0.02), 0.022, DessinCasino.OR_CLAIR, 8)
	t.aplat(TraceCasino.pave(Rect2(-0.28, 0.13, 0.56, 0.12), 0.05), DessinCasino.OR)
	for i in 5:
		t.disque(Vector2((i - 2) * 0.105, 0.19), 0.028, Color("7a2fb8") if i % 2 == 0 else Color("e0367a"), 10)
