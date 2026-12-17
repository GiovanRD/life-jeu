class_name EcranFlipper
extends EcranCasino
## L'écran du flipper : la physique est dans PhysiqueFlipper, ici le dessin, les commandes et les sons.
## Gratuit ; les pièces viennent du score (une pour 400 points, 60 au plus), versées à la fin de la partie ou
## quand on ferme l'écran.
##
## Clavier : flèches, Q/A et D, ou Maj pour les batteurs ; Espace maintenu puis relâché pour lancer.
## Au doigt : moitié gauche et moitié droite de l'écran, et le bouton « Lancer ».

const ORIGINE := Vector2(420, 18)

var jeu: PhysiqueFlipper

var _plateau: ToileCasino
var _mobile: ToileCasino
var _tableau: ToileCasino
var _lancer: Button
var _rejouer: Button
var _force := 0.0
var _charge := false
var _doigts := {}                  # doigt (ou -1 pour la souris) -> côté
var _touches := {}
var _chocs: Array[float] = [0.0, 0.0, 0.0]
var _triangles: Array[float] = [0.0, 0.0]
var _trace: Array[Vector2] = []
var _secousse := 0.0
var _score_affiche := 0.0
var _dernier_son := 0.0


func titre() -> String:
	return "Flipper"


func _monter() -> void:
	_plateau = ToileCasino.new(_dessiner_plateau)
	_plateau.position = ORIGINE
	scene.add_child(_plateau)
	_mobile = ToileCasino.new(_dessiner_mobile)
	_mobile.position = ORIGINE
	scene.add_child(_mobile)
	_tableau = ToileCasino.new(_dessiner_tableau)
	_tableau.position = Vector2(28, 96)
	scene.add_child(_tableau)
	_lancer = bouton("Lancer", Rect2(960, 470, 250, 96), func() -> void: pass, true, 36)
	_lancer.focus_mode = Control.FOCUS_NONE
	_lancer.button_down.connect(func() -> void: _charger(true))
	_lancer.button_up.connect(func() -> void: _charger(false))
	_rejouer = bouton("Rejouer", Rect2(960, 470, 250, 96), _nouvelle, true, 34)
	placer_message(Rect2(884, 330, 372, 110))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nouvelle()


func _nouvelle() -> void:
	if tour:
		return
	jeu = PhysiqueFlipper.new()
	tour = TourCasino.engager(0, "flipper")
	_score_affiche = 0.0
	_trace.clear()
	dire("Maintenez Lancer, puis relâchez", ThemeLife.OR_CLAIR, 24)
	_plateau.queue_redraw()
	_actualiser()


func _actualiser() -> void:
	if _rejouer == null or jeu == null:
		return
	var finie := jeu.etat == PhysiqueFlipper.Etat.FINIE
	_rejouer.visible = finie
	# Caché pendant le jeu : le pouce droit se pose souvent là, il doit lever le batteur.
	_lancer.visible = jeu.etat == PhysiqueFlipper.Etat.PRETE


## Partie quittée en cours : le score déjà fait est payé.
func _cloturer() -> void:
	if tour and jeu:
		tour.promettre(PhysiqueFlipper.pieces(jeu.score))


# ---------------------------------------------------------------- commandes

func _charger(oui: bool) -> void:
	if jeu.etat != PhysiqueFlipper.Etat.PRETE:
		_charge = false
		return
	if oui:
		_charge = true
		_force = 0.0
	elif _charge:
		_charge = false
		jeu.lancer(_force)
		dire("")
		_actualiser()


func _appuis() -> void:
	for i in 2:
		var leve: bool = _doigts.values().has(i) or _touches.values().has(i)
		if leve and not jeu.appuis[i]:
			son("batteur", randf_range(0.95, 1.05))
		jeu.appuis[i] = leve


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_doigt(event.index, event.position, event.pressed)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# À la souris : bouton gauche = batteur gauche, bouton droit = batteur droit.
		if event.pressed:
			_doigts[-event.button_index] = 0 if event.button_index == MOUSE_BUTTON_LEFT else 1
		else:
			_doigts.erase(-event.button_index)
		_appuis()


func _doigt(index: int, position_doigt: Vector2, appuye: bool) -> void:
	if appuye:
		_doigts[index] = 0 if position_doigt.x < size.x * 0.5 else 1
	else:
		_doigts.erase(index)
	_appuis()


func _input(event: InputEvent) -> void:
	# Le relâchement peut arriver au-dessus d'un bouton : on l'écoute ici pour ne pas laisser un batteur levé.
	if event is InputEventScreenTouch and not event.pressed:
		_doigts.erase(event.index)
		_appuis()
	elif event is InputEventMouseButton and not event.pressed:
		_doigts.erase(-event.button_index)
		_appuis()
	elif event is InputEventKey and not event.echo:
		var cote := -1
		match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
			KEY_LEFT, KEY_A, KEY_Q:
				cote = 0
			KEY_RIGHT, KEY_D, KEY_P:
				cote = 1
			KEY_SHIFT:
				cote = 1 if event.location == KEY_LOCATION_RIGHT else 0
			KEY_SPACE, KEY_DOWN:
				if jeu.etat == PhysiqueFlipper.Etat.FINIE:
					return       # le bouton Rejouer s'en charge
				_charger(event.pressed)
				get_viewport().set_input_as_handled()
				return
			_:
				return
		var cle := "%d:%d" % [event.keycode, event.location]
		if event.pressed:
			_touches[cle] = cote
		else:
			_touches.erase(cle)
		_appuis()
		get_viewport().set_input_as_handled()


func _notification(quoi: int) -> void:
	super(quoi)
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT and jeu:
		_touches.clear()
		_doigts.clear()
		_appuis()


func _touche(event: InputEventKey) -> bool:
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and jeu.etat == PhysiqueFlipper.Etat.FINIE:
		_nouvelle()
		return true
	return false


# ---------------------------------------------------------------- le temps qui passe

func _process(delta: float) -> void:
	super(delta)
	if _charge:
		_force = minf(_force + delta * 1.1, 1.0)
	jeu.avancer(delta)
	_trace.push_front(jeu.bille)
	if _trace.size() > 9:
		_trace.pop_back()
	for i in 3:
		_chocs[i] = maxf(_chocs[i] - delta * 4.0, 0.0)
	for i in 2:
		_triangles[i] = maxf(_triangles[i] - delta * 5.0, 0.0)
	_dernier_son -= delta
	for e: Array in jeu.evenements:
		_evenement(e[0], e[1])
	jeu.evenements.clear()
	_secousse = maxf(_secousse - delta * 22.0, 0.0)
	_plateau.position = ORIGINE + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _secousse
	_mobile.position = _plateau.position
	if roundi(_score_affiche) != jeu.score:
		_score_affiche = minf(lerpf(_score_affiche, jeu.score, 1.0 - exp(-10.0 * delta)) + 1.0, jeu.score)
		_tableau.queue_redraw()
	_mobile.queue_redraw()


func _evenement(genre: String, ou: Vector2) -> void:
	var p := ORIGINE + ou
	match genre:
		"lancer":
			son("lancer")
		"mur":
			if _dernier_son <= 0.0:
				_dernier_son = 0.07
				son("bille", randf_range(0.8, 1.1))
		"frappe":
			effets.eclats(p, 3, Color("ffe6a3"), 90.0)
		"bumper":
			_chocs[PhysiqueFlipper.BUMPERS.find(ou)] = 1.0
			_secousse = minf(_secousse + 2.5, 5.0)
			son("bumper", randf_range(0.95, 1.15))
			effets.eclats(p, 7)
		"triangle":
			_triangles[0 if ou.x < 205.0 else 1] = 1.0
			son("bumper", 1.35, -5.0)
		"cible", "lettre":
			son("cible", 1.0 if genre == "cible" else 1.25)
			effets.eclats(p, 6, Color("d9a8ff"))
			_plateau.queue_redraw()
		"cibles":
			son("gain")
			effets.annonce(p.clamp(ORIGINE + Vector2(90, 0), ORIGINE + Vector2(330, 600)), "+%d" % (2000 * jeu.multiplicateur))
			_plateau.queue_redraw()
		"life":
			son("gros_gain")
			effets.papillons(ORIGINE + Vector2(205, 200), 12)
			effets.annonce(ORIGINE + Vector2(205, 150), "LIFE ! × %d" % jeu.multiplicateur, Color("ffe6a3"), 44)
			_plateau.queue_redraw()
			_tableau.queue_redraw()
		"rendue":
			dire("Bille rendue", ThemeLife.OR_CLAIR, 28)
			_bille_partie()
		"perdue":
			son("perdu")
			_bille_partie()
			if jeu.etat == PhysiqueFlipper.Etat.FINIE:
				_fin()
			else:
				dire("Bille %d sur %d" % [PhysiqueFlipper.BILLES - jeu.billes_restantes + 1, PhysiqueFlipper.BILLES], ThemeLife.BLANC, 28)
		"secousse":
			_secousse = 5.0


func _bille_partie() -> void:
	_trace.clear()
	_tableau.queue_redraw()
	_actualiser()


func _fin() -> void:
	tour.promettre(PhysiqueFlipper.pieces(jeu.score))
	var gain := verser(ORIGINE + Vector2(205, 500))
	tour = null
	_score_affiche = jeu.score
	dire("Partie finie\n%s points, %d pièces" % [ThemeLife.nombre(jeu.score), gain], ThemeLife.OR_CLAIR, 28)
	if gain > 0:
		son("gain")
	_tableau.queue_redraw()
	_actualiser()


# ---------------------------------------------------------------- dessin

func _dessiner_plateau(ci: Variant) -> void:
	var t := TraceCasino.new(1.0)
	var arche := PhysiqueFlipper.contour_haut()
	var forme := arche.duplicate()
	forme.append_array([Vector2(430, 610), Vector2(10, 610)])
	var bord := PackedVector2Array()
	for q in forme:
		bord.append(Vector2(220, 305) + (q - Vector2(220, 305)) * Vector2(1.052, 1.012))
	t.degrade(bord, Color("8a5518"), Color("ffdf94"), Vector2(220, 305))
	t.degrade(forme, Color("1e0a38"), Color("5d2796"), Vector2(205, 290))
	t.aplat(PackedVector2Array([Vector2(400, PhysiqueFlipper.HAUT_COULOIR), Vector2(430, 170), Vector2(430, 610), Vector2(400, 610)]), Color(0, 0, 0, 0.28))
	t.plume = 0.0
	t.ajouter(DessinCasino.trace("papillon_feu"), Transform2D(0.0, Vector2(190, 190), 0.0, Vector2(205, 395)), Color(1, 1, 1, 0.16))
	t.plume = 1.0
	for i in 26:      # étoiles
		var g := Vector2(30.0 + fposmod(i * 137.5, 350.0), 60.0 + fposmod(i * 89.3, 480.0))
		t.disque(g, 1.0 + i % 3 * 0.6, Color("ffe7b0", 0.55), 6)
	var murs := PhysiqueFlipper.murs()
	for m in murs:
		if absf(m[0].x - m[1].x) + absf(m[0].y - m[1].y) > 0.1:
			t.ligne(m, 7.0, Color("b97c22"))
	for m in murs:
		t.ligne(m, 2.6, Color("ffeaa8"))
	ci.draw_mesh(t.maillage(), null)
	for i in 4:
		var p := PhysiqueFlipper.LETTRES[i]
		var on := jeu != null and jeu.lettres[i]
		ci.draw_circle(p, PhysiqueFlipper.RAYON_LETTRE, Color("ffcf5e") if on else Color(0.2, 0.08, 0.32, 0.9))
		ci.draw_arc(p, PhysiqueFlipper.RAYON_LETTRE, 0, TAU, 28, Color("e9bf62"), 2.0, true)
		DessinCasino.texte(ci, "LIFE"[i], p, 20, Color("3a1560") if on else Color("ffdf94"), Color.TRANSPARENT, true)
	for i in 6:
		var c := PhysiqueFlipper.CIBLES[i]
		var on := jeu != null and jeu.cibles[i]
		ci.draw_rect(Rect2(c - Vector2(4, PhysiqueFlipper.DEMI_CIBLE), Vector2(8, PhysiqueFlipper.DEMI_CIBLE * 2.0)), Color("ffcf5e") if on else Color("a05be0"))


func _dessiner_mobile(ci: Variant) -> void:
	if jeu == null:
		return
	var teintes := [["ff7a2a", "ffc07a"], ["a24dff", "dcb0ff"], ["ff4fa0", "ffb0d4"]]
	for i in 3:
		var c := PhysiqueFlipper.BUMPERS[i]
		var r := PhysiqueFlipper.RAYON_BUMPER * (1.0 + _chocs[i] * 0.16)
		if _chocs[i] > 0.0:
			DessinCasino.poser(ci, "halo", c, r * 4.2, 0.0, Vector2.ONE, Color(Color(teintes[i][1]), _chocs[i] * 0.8))
		ci.draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.35))
		ci.draw_circle(c, r, Color("d99a35"))
		ci.draw_circle(c, r - 3.5, Color(teintes[i][0]).lerp(Color.WHITE, _chocs[i] * 0.6))
		DessinCasino.poser(ci, "papillon_or", c, r * 1.35)
	for i in 2:
		var t := PhysiqueFlipper.TRIANGLES[i]
		ci.draw_colored_polygon(t, Color("8a3fc0").lerp(Color("ffe6a3"), _triangles[i]))
		ci.draw_line(t[0], t[2], Color("ff9ad0").lerp(Color.WHITE, _triangles[i]), 5.0, true)
	for i in 2:
		var a := PhysiqueFlipper.PIVOTS[i]
		var b := jeu.extremite(i)
		for passe: Array in [[8.5, Color("7a4510")], [7.0, Color("ffb43c")], [3.0, Color("fff0b8")]]:
			ci.draw_line(a, b, passe[1], float(passe[0]) * 2.0, true)
			ci.draw_circle(a, passe[0], passe[1])
			ci.draw_circle(b, passe[0], passe[1])
		ci.draw_circle(a, 4.0, Color("7a4510"))
	# Lanceur : le ressort se tasse avec la force.
	var y := PhysiqueFlipper.DEPART.y + PhysiqueFlipper.RAYON + 2.0 + (_force * 18.0 if _charge else 0.0)
	ci.draw_rect(Rect2(404, y, 22, 6), Color("ffcf5e"))
	ci.draw_rect(Rect2(411, y + 6, 8, 604 - y), Color("b97c22"))
	if _charge:
		ci.draw_rect(Rect2(436, 590 - 150 * _force, 8, 150 * _force), Color("ffcf5e").lerp(Color("ff5a3c"), _force))
	if jeu.etat == PhysiqueFlipper.Etat.FINIE:
		return
	for i in range(_trace.size() - 1, 0, -1):
		ci.draw_circle(_trace[i], PhysiqueFlipper.RAYON * (1.0 - i * 0.09), Color(0.85, 0.75, 1.0, 0.16 * (1.0 - i / 9.0)))
	var bille := jeu.bille + (Vector2(0, _force * 18.0) if _charge else Vector2.ZERO)
	ci.draw_circle(bille + Vector2(2, 4), PhysiqueFlipper.RAYON, Color(0, 0, 0, 0.35))
	DessinCasino.poser(ci, "bille", bille, PhysiqueFlipper.RAYON * 2.0)


func _dessiner_tableau(ci: Variant) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color(0.10, 0.04, 0.17, 0.93), 22, 3, 0.0), Rect2(0, 0, 350, 300))
	DessinCasino.texte(ci, "SCORE", Vector2(175, 34), 22, Color(ThemeLife.BLANC, 0.75))
	DessinCasino.texte(ci, ThemeLife.nombre(roundi(_score_affiche)), Vector2(175, 82), 48, ThemeLife.OR_CLAIR, DessinCasino.ENCRE, true)
	if jeu == null:
		return
	for i in PhysiqueFlipper.BILLES:
		DessinCasino.poser(ci, "bille", Vector2(123 + i * 52, 140), 34, 0.0, Vector2.ONE, Color.WHITE if i < jeu.billes_restantes else Color(1, 1, 1, 0.18))
	DessinCasino.texte(ci, "Multiplicateur × %d" % jeu.multiplicateur, Vector2(175, 190), 24, ThemeLife.BLANC)
	DessinCasino.poser(ci, "piece", Vector2(96, 244), 46)
	DessinCasino.texte(ci, "%d pièces" % PhysiqueFlipper.pieces(jeu.score), Vector2(196, 244), 30, ThemeLife.OR_CLAIR)
