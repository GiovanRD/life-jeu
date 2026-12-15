class_name DessinArcade
extends RefCounted
## Les pièces des jeux de la salle d'arcade, dessinées par le code dans un carré de 1 de côté centré en (0, 0) :
## jetons de Rubis, Topaze et Saphir, capsules et bouteilles de TopCap, fruits et tête de Snake, doublon, crâne.
## À l'écran : `DessinArcade.poser(ci, "rubis", centre, taille)`. En relief : `DessinArcade.trace("rubis")`.

const GEMMES := {
	"rubis": [Color("ff8aa0"), Color("d3204a"), Color("6c0822")],
	"topaze": [Color("fff0a8"), Color("f0a51e"), Color("8a4b06")],
	"saphir": [Color("a5dcff"), Color("2a78d8"), Color("0b2c6b")],
}

static var _traces := {}
static var _maillages := {}
static var _verrou := Mutex.new()


static func trace(nom: String, plume := 0.0) -> TraceCasino:
	var cle := "%s:%.3f" % [nom, plume]
	_verrou.lock()
	var t: TraceCasino = _traces.get(cle)
	if t == null:
		t = TraceCasino.new(plume)
		_dessiner(t, nom)
		_traces[cle] = t
	_verrou.unlock()
	return t


static func poser(ci: Variant, nom: String, centre: Vector2, taille: float, angle := 0.0, teinte := Color.WHITE, etirement := Vector2.ONE) -> void:
	if not _maillages.has(nom):
		_maillages[nom] = trace(nom, 0.012).maillage()
	ci.draw_mesh(_maillages[nom], null, Transform2D(angle, etirement * taille, 0.0, centre), teinte)


static func _dessiner(t: TraceCasino, nom: String) -> void:
	match nom:
		"rubis", "topaze", "saphir":
			_gemme(t, GEMMES[nom])
		"capsule_0":
			_capsule(t, Color("fff3d8"), Color("e2c48e"), Color("8a6430"))
		"capsule_1":
			_capsule(t, Color("8ec8ff"), Color("2f72c4"), Color("123260"))
		"bouteille_0":
			_bouteille(t, Color("b77a2c"), Color("f2c67a"))
		"bouteille_1":
			_bouteille(t, Color("2a66b8"), Color("8ec8ff"))
		"fruit":
			_fruit(t, Color("e5304f"), Color("ff9aa8"))
		"fruit_or":
			t.plume = 0.0
			t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.5, 0.5), 24), Color(1, 0.85, 0.4, 0.0), Color(1, 0.9, 0.5, 0.7), Vector2.ZERO)
			t.plume = 0.012
			_fruit(t, Color("f0a51e"), Color("fff0a8"))
		"crane":
			_crane(t, Color("f4ead2"))
		"doublon":
			t.disque(Vector2.ZERO, 0.49, Color("7a4a0c"), 28)
			t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.45, 0.45), 28), Color("d9962c"), Color("fff0b4"), Vector2(-0.12, -0.14))
			t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.34, 0.34), 24), 0.04, Color("9c6414"))
			var c := TraceCasino.new(t.plume)
			_crane(c, Color("8a5510"))
			t.ajouter(c, Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2(0, 0.0)))
		"tete_serpent":
			t.degrade(TraceCasino.lisse([Vector2(0.5, 0.0), Vector2(0.34, 0.34), Vector2(-0.1, 0.42), Vector2(-0.5, 0.36), Vector2(-0.5, -0.36), Vector2(-0.1, -0.42), Vector2(0.34, -0.34)]),
					Color("1f8f52"), Color("9ff0b0"), Vector2(0.05, 0.0))
			for s: float in [-1.0, 1.0]:
				t.disque(Vector2(0.16, 0.22 * s), 0.13, Color.WHITE, 14)
				t.disque(Vector2(0.20, 0.22 * s), 0.065, Color("10261a"), 10)


## Un jeton taillé comme une pierre : huit facettes dans un anneau d'or.
static func _gemme(t: TraceCasino, c: Array) -> void:
	t.disque(Vector2(0, 0.03), 0.49, Color(0.04, 0, 0.07, 0.45), 28)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.48, 0.48), 32), Color("a8671a"), Color("ffe7a0"), Vector2(-0.1, -0.2))
	t.disque(Vector2.ZERO, 0.42, c[2], 32)
	var garde := t.plume
	t.plume = 0.0
	for i in 8:
		var a := Vector2.from_angle(TAU * i / 8.0 + PI / 8.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 8.0 + PI / 8.0)
		var clair := clampf((a + b).normalized().dot(Vector2(-0.5, -0.86)) * 0.5 + 0.5, 0.0, 1.0)
		t.aplat(PackedVector2Array([a * 0.4, b * 0.4, b * 0.24, a * 0.24]), (c[2] as Color).lerp(c[1], 0.45 + clair * 0.55).lerp(c[0], clair * 0.45))
	var table := TraceCasino.cercle(Vector2.ZERO, Vector2(0.24, 0.24), 8, 0.0)
	var tournee := PackedVector2Array()
	for p in table:
		tournee.append(p.rotated(PI / 8.0))
	t.degrade(tournee, c[1], c[0], Vector2(-0.07, -0.09))
	t.plume = garde
	t.ovale(Vector2(-0.15, -0.2), Vector2(0.09, 0.035), Color(1, 1, 1, 0.7), -0.7)


## Capsule de bouteille : un disque à 21 crans.
static func _capsule(t: TraceCasino, clair: Color, vif: Color, sombre: Color) -> void:
	var bord := PackedVector2Array()
	for i in 42:
		bord.append(Vector2.from_angle(TAU * i / 42.0) * (0.485 if i % 2 == 0 else 0.44))
	var ombre := PackedVector2Array()
	for p in bord:
		ombre.append(p + Vector2(0, 0.035))
	t.degrade(ombre, Color(0.04, 0, 0.07, 0.5), Color(0.04, 0, 0.07, 0.5), Vector2(0, 0.035))
	t.degrade(bord, sombre, vif, Vector2.ZERO)
	t.degrade(TraceCasino.cercle(Vector2.ZERO, Vector2(0.37, 0.37), 28), vif, clair, Vector2(-0.08, -0.12))
	t.contour(TraceCasino.cercle(Vector2.ZERO, Vector2(0.33, 0.33), 28), 0.022, Color(sombre, 0.55))


static func _bouteille(t: TraceCasino, vif: Color, clair: Color) -> void:
	var c := PackedVector2Array([Vector2(-0.075, -0.42), Vector2(0.075, -0.42), Vector2(0.08, -0.16), Vector2(0.17, -0.02), Vector2(0.185, 0.1), Vector2(0.185, 0.42),
			Vector2(0.14, 0.46), Vector2(-0.14, 0.46), Vector2(-0.185, 0.42), Vector2(-0.185, 0.1), Vector2(-0.17, -0.02), Vector2(-0.08, -0.16)])
	t.aplat(c, vif.darkened(0.15))
	t.aplat(PackedVector2Array([Vector2(-0.05, -0.16), Vector2(0.0, -0.16), Vector2(-0.03, 0.02), Vector2(-0.04, 0.42), Vector2(-0.13, 0.42), Vector2(-0.14, 0.06)]), Color(clair, 0.75))
	t.rectangle(Rect2(-0.185, 0.12, 0.37, 0.2), Color("fff3d8"))
	t.disque(Vector2(0, 0.22), 0.07, vif, 16)
	t.aplat(TraceCasino.pave(Rect2(-0.095, -0.48, 0.19, 0.09), 0.03, 3), Color("e9c060"))


static func _fruit(t: TraceCasino, vif: Color, clair: Color) -> void:
	for s: float in [-1.0, 1.0]:
		t.degrade(TraceCasino.cercle(Vector2(0.13 * s, 0.08), Vector2(0.24, 0.28), 20), vif.darkened(0.2), vif, Vector2(0.1 * s, 0.04))
	t.degrade(TraceCasino.cercle(Vector2(-0.08, 0.02), Vector2(0.17, 0.17), 18), Color(clair, 0.0), clair)
	t.ligne(PackedVector2Array([Vector2(0, -0.16), Vector2(0.03, -0.3), Vector2(0.1, -0.4)]), 0.05, Color("5b3413"))
	t.aplat(TraceCasino.lisse([Vector2(0.05, -0.28), Vector2(0.2, -0.42), Vector2(0.36, -0.34), Vector2(0.22, -0.22)]), Color("57b04a"))


static func _crane(t: TraceCasino, os: Color) -> void:
	var noir := Color("1a1018")
	for s: float in [-1.0, 1.0]:      # os croisés
		t.ligne(PackedVector2Array([Vector2(-0.4 * s, 0.14), Vector2(0.4 * s, 0.44)]), 0.085, os.darkened(0.15))
		for q: Vector2 in [Vector2(-0.4 * s, 0.1), Vector2(-0.42 * s, 0.18), Vector2(0.4 * s, 0.48), Vector2(0.43 * s, 0.4)]:
			t.disque(q, 0.055, os.darkened(0.15), 10)
	t.degrade(TraceCasino.lisse([Vector2(0, -0.46), Vector2(0.25, -0.38), Vector2(0.33, -0.16), Vector2(0.27, 0.02), Vector2(0.17, 0.08), Vector2(0.16, 0.22), Vector2(0, 0.25),
			Vector2(-0.16, 0.22), Vector2(-0.17, 0.08), Vector2(-0.27, 0.02), Vector2(-0.33, -0.16), Vector2(-0.25, -0.38)]), os.darkened(0.12), os, Vector2(0, -0.12))
	for s: float in [-1.0, 1.0]:
		t.ovale(Vector2(0.135 * s, -0.1), Vector2(0.085, 0.095), noir, 0.2 * s)
		t.ligne(PackedVector2Array([Vector2(0.05 * s, 0.12), Vector2(0.05 * s, 0.22)]), 0.02, noir)
	t.aplat(PackedVector2Array([Vector2(0, -0.02), Vector2(0.04, 0.06), Vector2(-0.04, 0.06)]), noir)
