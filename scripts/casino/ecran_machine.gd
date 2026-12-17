class_name EcranMachine
extends EcranCasino
## L'écran de la machine à sous : cinq rouleaux, la ligne du milieu, la table des gains toujours affichée.
## Les cinq arrêts sont tirés quand on appuie ; les rouleaux ne font que les rejoindre.
##
## Clavier : Espace ou Entrée pour tourner, flèches gauche et droite pour la mise.

const CADRE := Rect2(150, 150, 690, 330)
const LARGEUR := 130.0
const CASE := 106.0
const VITESSE := 17.0             # cases par seconde

var mise := 5
var arrets := PackedInt32Array([0, 0, 0, 0, 0])

var _positions: Array[float] = []      # position de la bande sous la ligne, en cases
var _depart: Array[float] = []
var _tourne := false
var _temps := 0.0
var _arretes := 0
var _gagnants: Array[bool] = [false, false, false, false, false]
var _ligne := {}                       # dernier résultat
var _rouleaux: Array[ToileCasino] = []
var _table: ToileCasino
var _facade: ToileCasino
var _levier: ToileCasino
var _bascule := 0.0
var _jetons: Array[JetonCasino] = []
var _tourner: Button
var _battement := 0.0


func titre() -> String:
	return "Machine à sous"


func _monter() -> void:
	var b := ReglesMachine.bande()
	for i in 5:       # au départ, les cinq symboles de la façade
		_positions.append(float(b.find(i)))
		_depart.append(0.0)
	var fond := ToileCasino.new(_dessiner_fond)
	fond.size = TAILLE
	scene.add_child(fond)
	for i in 5:
		var r := ToileCasino.new(_dessiner_rouleau.bind(i))
		r.clip_contents = true
		r.position = CADRE.position + Vector2(14 + i * 133.0, 14)
		r.size = Vector2(LARGEUR, CADRE.size.y - 28)
		scene.add_child(r)
		_rouleaux.append(r)
	_facade = ToileCasino.new(_dessiner_facade)
	_facade.size = TAILLE
	scene.add_child(_facade)
	_levier = ToileCasino.new(_dessiner_levier)
	_levier.position = Vector2(870, 330)
	_levier.size = Vector2(70, 200)
	scene.add_child(_levier)
	_table = ToileCasino.new(_dessiner_table)
	_table.position = Vector2(960, 92)
	_table.size = Vector2(292, 430)
	scene.add_child(_table)
	_jetons = rangee_jetons(ReglesMachine.MISES, Vector2(186, 550), func(v: int) -> void:
		mise = v
		_table.queue_redraw()
		_actualiser())
	_tourner = bouton("Tourner", Rect2(560, 550, 280, 76), tourner, true, 36)
	placer_message(Rect2(150, 506, 690, 42))


func _actualiser() -> void:
	if _tourner == null:
		return
	for j in _jetons:
		j.griser(_tourne or j.valeur > Monnaie.solde())
	_tourner.disabled = _tourne or mise > Monnaie.solde()


func tourner() -> void:
	if _tourne:
		return
	var t := TourCasino.engager(mise, "machine à sous")
	if t == null:
		dire("Solde insuffisant pour cette mise", Color("e9d8f5"), 26)
		return
	tour = t
	arrets = ReglesMachine.tirer(hasard)
	_ligne = ReglesMachine.resultat(ReglesMachine.symboles(arrets))
	tour.promettre(mise * int(_ligne["fois"]))
	for i in 5:
		_depart[i] = fposmod(_positions[i], 50.0)
	_gagnants.fill(false)
	_tourne = true
	_temps = 0.0
	_arretes = 0
	geste.emit("levier")
	son("levier")
	var b := create_tween()
	b.tween_property(self, "_bascule", 1.0, 0.16).set_ease(Tween.EASE_IN)
	b.tween_property(self, "_bascule", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	dire("")
	_actualiser()


## Durée et nombre de cases du rouleau `i` : un nombre entier de tours plus l'écart jusqu'à l'arrêt.
func _duree(i: int) -> float:
	return 1.0 + 0.32 * i


func _process(delta: float) -> void:
	super(delta)
	if _bascule != 0.0:
		_levier.queue_redraw()
	if _gagnants.has(true):
		_battement += delta
		_facade.queue_redraw()
		for r in _rouleaux:
			r.queue_redraw()
	if not _tourne:
		return
	_temps += delta
	for i in 5:
		var u := clampf(_temps / _duree(i), 0.0, 1.0)
		# La bande descend : la position diminue jusqu'à l'arrêt, avec un petit dépassement élastique.
		var chemin := fposmod(_depart[i] - arrets[i], 50.0)
		if chemin < _duree(i) * VITESSE:
			chemin += 50.0      # un tour complet de plus, pour que chaque rouleau tourne vraiment
		var e := 1.0 - pow(1.0 - minf(u / 0.9, 1.0), 2.0)
		if u > 0.9:
			e += sin((u - 0.9) / 0.1 * PI) * 0.16 / chemin
		_positions[i] = _depart[i] - chemin * e
		_rouleaux[i].queue_redraw()
		if u >= 1.0 and _arretes == i:
			_arretes += 1
			_positions[i] = float(arrets[i])
			son("rouleau", 0.92 + i * 0.05)
	if _arretes >= 5:
		_arriver()


func _arriver() -> void:
	_tourne = false
	var payee := tour.mise
	var gain := verser(CADRE.get_center())
	tour = null
	if gain > 0:
		var ligne := ReglesMachine.symboles(arrets)
		for i in 5:
			_gagnants[i] = ligne[i] == _ligne["symbole"]
			if _gagnants[i]:
				effets.eclats(_centre(i), 8)
		var nom := "%d × %s" % [_ligne["nombre"], ReglesMachine.NOMS[_ligne["symbole"]]]
		if gain == payee:
			dire("%s : mise rendue" % nom, ThemeLife.BLANC, 28)
			son("jeton")
		else:
			dire("%s : %d pièces" % [nom, gain], ThemeLife.OR_CLAIR, 32)
			son_gain(gain, payee)
			if gain >= payee * 8:
				effets.papillons(CADRE.get_center(), 16)
	else:
		dire("Pas cette fois", Color("e9d8f5"), 26)
	_facade.queue_redraw()
	_table.queue_redraw()
	_actualiser()


func _centre(i: int) -> Vector2:
	return CADRE.position + Vector2(14 + i * 133.0 + LARGEUR * 0.5, CADRE.size.y * 0.5)


func _touche(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			tourner()
		KEY_LEFT, KEY_RIGHT:
			var i := clampi(ReglesMachine.MISES.find(mise) + (1 if event.keycode == KEY_RIGHT else -1), 0, 3)
			if not _jetons[i].disabled:
				_jetons[i].pressed.emit()
		_:
			return false
	return true


# ---------------------------------------------------------------- dessin

func _dessiner_fond(ci: Variant) -> void:
	var t := TraceCasino.new(1.2)
	var r := CADRE
	# Fronton, marbre, or, nuit violette.
	var arc := PackedVector2Array([Vector2(r.position.x - 26, r.end.y + 22), Vector2(r.position.x - 26, r.position.y - 10)])
	arc.append_array(TraceCasino.lisse([Vector2(r.position.x - 26, r.position.y - 12), Vector2(r.position.x + 70, r.position.y - 34), Vector2(330, 92), Vector2(495, 74), Vector2(660, 92),
			Vector2(r.end.x - 70, r.position.y - 34), Vector2(r.end.x + 26, r.position.y - 12)], 6, false).slice(1))
	arc.append(Vector2(r.end.x + 26, r.end.y + 22))
	t.aplat(arc, Color("fbf2ea"))
	t.contour(arc, 7.0, Color("e0a63f"))
	t.contour(arc, 2.0, Color("fff0b8"))
	t.aplat(TraceCasino.pave(r.grow(6), 18), Color("e0a63f"))
	t.aplat(TraceCasino.pave(r.grow(1), 14), Color("2a0d4e"))
	t.plume = 0.0
	t.ajouter(DessinCasino.trace("papillon_feu"), Transform2D(0.0, Vector2(58, 58), 0.0, Vector2(495, 112)))
	ci.draw_mesh(t.maillage(), null)


func _dessiner_rouleau(ci: Variant, i: int) -> void:
	var h := _rouleaux[i].size.y if i < _rouleaux.size() else CADRE.size.y - 28
	ci.draw_rect(Rect2(0, 0, LARGEUR, h), Color("fff8ec"))
	var b := ReglesMachine.bande()
	var base := floori(_positions[i])
	for k in range(-2, 4):
		var c := base + k
		var y := h * 0.5 + (c - _positions[i]) * CASE
		if y < -CASE * 0.6 or y > h + CASE * 0.6:
			continue
		# Tambour : les cases du haut et du bas s'aplatissent.
		var u := clampf((y - h * 0.5) / (h * 0.5), -1.0, 1.0)
		var t := 94.0
		if _gagnants[i] and k == 0 and not _tourne:
			t *= 1.06 + 0.05 * sin(_battement * 7.0)
		DessinCasino.poser(ci, ReglesMachine.SYMBOLES[b[posmod(c, 50)]], Vector2(LARGEUR * 0.5, y), t, 0.0, Vector2(1.0, 1.0 - 0.22 * u * u))
	# Ombre du tambour en haut et en bas.
	for s: float in [0.0, 1.0]:
		var y0 := 0.0 if s == 0.0 else h
		var y1 := h * 0.30 if s == 0.0 else h * 0.70
		ci.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(LARGEUR, y0), Vector2(LARGEUR, y1), Vector2(0, y1)]),
				PackedColorArray([Color(0.25, 0.1, 0.2, 0.72), Color(0.25, 0.1, 0.2, 0.72), Color(0.25, 0.1, 0.2, 0.0), Color(0.25, 0.1, 0.2, 0.0)]))


func _dessiner_facade(ci: Variant) -> void:
	var y := CADRE.get_center().y
	var gagne := _gagnants.has(true)
	var lueur := Color("ffcf5e", (0.75 + 0.25 * sin(_battement * 7.0)) if gagne else 0.8)
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(CADRE.position.x + 12, y + s * CASE * 0.5), Vector2(CADRE.end.x - 12, y + s * CASE * 0.5), lueur, 4.0 if gagne else 2.0, true)
		var x := CADRE.get_center().x + s * (CADRE.size.x * 0.5 - 3)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x + s * 8, y - 15), Vector2(x + s * 8, y + 15), Vector2(x - s * 14, y)]), Color("ffcf5e"))
	for i in 5:
		if _gagnants[i]:
			ci.draw_rect(Rect2(_centre(i) - Vector2(LARGEUR, CASE) * 0.5, Vector2(LARGEUR, CASE)).grow(-3), lueur, false, 5.0)


func _dessiner_levier(ci: Variant) -> void:
	var angle := lerpf(-0.12, 1.0, _bascule)
	var bout := Vector2(26, 60) + Vector2(sin(angle * 0.25) * 20.0, -cos(angle * 1.35) * 150.0)
	ci.draw_line(Vector2(0, 60), Vector2(26, 60), Color("a8671a"), 22.0)
	ci.draw_line(Vector2(26, 60), bout, Color("8a5518"), 14.0, true)
	ci.draw_line(Vector2(24, 60), bout - Vector2(2, 0), Color("ffe08a"), 6.0, true)
	ci.draw_circle(Vector2(26, 60), 17.0, Color("d99a35"))
	ci.draw_circle(bout, 25.0, Color("a35f12"))
	ci.draw_circle(bout + Vector2(-1, -2), 22.5, Color("f5b13c"))
	ci.draw_circle(bout + Vector2(-7, -8), 9.0, Color("fff3c4"))


func _dessiner_table(ci: Variant) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color(0.10, 0.04, 0.17, 0.93), 20, 3, 0.0), Rect2(0, 0, 292, 430))
	DessinCasino.texte(ci, "GAINS POUR %d" % mise, Vector2(146, 26), 20, ThemeLife.OR_CLAIR)
	for k in 3:
		DessinCasino.texte(ci, "× %d" % (k + 3), Vector2(114 + k * 66, 58), 19, Color(ThemeLife.BLANC, 0.75))
	for s in 5:
		var y := 106.0 + s * 66.0
		DessinCasino.poser(ci, ReglesMachine.SYMBOLES[s], Vector2(44, y), 58)
		for k in 3:
			var actif: bool = not _tourne and _ligne.get("symbole", -1) == s and _ligne["nombre"] == k + 3
			if actif:
				ci.draw_style_box(ThemeLife.cadre(Color("8a3fc0"), 14, 2, 0.0), Rect2(84 + k * 66, y - 20, 62, 40))
			var g: int = mise * int(ReglesMachine.GAINS[s][k])
			DessinCasino.texte(ci, ThemeLife.nombre(g), Vector2(115 + k * 66, y), 22 if g < 10000 else 18, ThemeLife.OR_CLAIR if actif else ThemeLife.BLANC)
	DessinCasino.texte(ci, "Symboles pareils, ligne du milieu", Vector2(146, 411), 15, Color(ThemeLife.BLANC, 0.7))
