class_name EcranRoue
extends EcranCasino
## L'écran de la roue de la fortune : un tour gratuit par jour, puis un petit prix fixe. La part est tirée au
## lancement ; la roue ne fait que la rejoindre. Clavier : Espace ou Entrée.

const CENTRE := Vector2(640, 356)
const DIAMETRE := 500.0
const DUREE := 5.2

var part := -1

var _tourne := false
var _temps := 0.0
var _depart := 0.0
var _arrivee := 0.0
var _cran := 0
var _fleche_angle := 0.0
var _roue: ToileCasino
var _fleche: ToileCasino
var _lancer: Button
var _info: Label


func titre() -> String:
	return "Roue de la fortune"


func _monter() -> void:
	var halo := ToileCasino.new(func(ci: Variant) -> void:
		DessinCasino.poser(ci, "halo", CENTRE, DIAMETRE * 1.5, 0.0, Vector2.ONE, Color(0.75, 0.35, 0.95, 0.5))
		ci.draw_circle(CENTRE + Vector2(0, 5), DIAMETRE * 0.525, Color("2a0f38"))
		ci.draw_circle(CENTRE, DIAMETRE * 0.518, Color("b97c22"))
		for i in 36:
			ci.draw_circle(CENTRE + Vector2.from_angle(TAU * i / 36.0) * DIAMETRE * 0.508, 4.0, Color("fff0b8") if i % 2 else Color("ffb84d")))
	halo.size = TAILLE
	scene.add_child(halo)
	_roue = ToileCasino.new(func(ci: Variant) -> void:
		DessinCasino.poser(ci, "roue", Vector2.ZERO, DIAMETRE)
		var n := ReglesRoue.PARTS.size()
		for i in n:
			var d := DessinCasino.direction(i, n)
			ci.draw_set_transform_matrix(Transform2D(d.angle() + PI * 0.5, d * DIAMETRE * 0.375))
			DessinCasino.texte(ci, str(ReglesRoue.PARTS[i]), Vector2.ZERO, 40, Color("fff3d0"), DessinCasino.ENCRE, true, 8)
		ci.draw_set_transform_matrix(Transform2D()))
	_roue.position = CENTRE
	scene.add_child(_roue)
	_fleche = ToileCasino.new(func(ci: Variant) -> void:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-24, -14), Vector2(24, -14), Vector2(0, 46)]), Color("8a5518"))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-19, -11), Vector2(19, -11), Vector2(0, 38)]), Color("ffd267"))
		ci.draw_circle(Vector2(0, -8), 15.0, Color("b97c22"))
		ci.draw_circle(Vector2(0, -8), 11.0, Color("ff6fb5")))
	_fleche.position = CENTRE - Vector2(0, DIAMETRE * 0.5 + 8)
	scene.add_child(_fleche)
	_lancer = bouton("", Rect2(962, 420, 280, 84), lancer, true, 28)
	_info = ThemeLife.texte("", 22, Color(ThemeLife.BLANC, 0.85))
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.position = Vector2(962, 516)
	_info.size = Vector2(280, 80)
	scene.add_child(_info)
	placer_message(Rect2(30, 300, 330, 110))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _actualiser() -> void:
	if _lancer == null:
		return
	var gratuit := ReglesRoue.gratuit_disponible()
	_lancer.text = "Tour gratuit" if gratuit else "Tourner · %d" % ReglesRoue.PRIX
	_lancer.disabled = _tourne or (not gratuit and Monnaie.solde() < ReglesRoue.PRIX)
	_info.text = "Offert une fois par jour" if gratuit else "Prochain tour gratuit demain"


func lancer() -> void:
	if _tourne:
		return
	var t: TourCasino = null
	if ReglesRoue.gratuit_disponible():
		if ReglesRoue.prendre_gratuit():
			t = TourCasino.engager(0, "roue de la fortune")
	else:
		t = TourCasino.engager(ReglesRoue.PRIX, "roue de la fortune")
	if t == null:
		return
	tour = t
	part = ReglesRoue.tirer(hasard)
	tour.promettre(ReglesRoue.PARTS[part])
	_tourne = true
	_temps = 0.0
	_depart = _roue.rotation
	# La part choisie finit sous la flèche, pas toujours en plein milieu.
	var pas := TAU / ReglesRoue.PARTS.size()
	var but := -part * pas + randf_range(-0.32, 0.32) * pas
	_arrivee = _depart + fposmod(but - _depart, TAU) + TAU * 5.0
	_cran = 0
	geste.emit("tourne:%.3f:%.2f" % [TAU * 4.0 + part * -pas, DUREE])
	son("lancer")
	dire("")
	_actualiser()


func _process(delta: float) -> void:
	super(delta)
	if absf(_fleche_angle) > 0.001:
		_fleche_angle = lerpf(_fleche_angle, 0.0, 1.0 - exp(-14.0 * delta))
		_fleche.rotation = _fleche_angle
	if not _tourne:
		return
	_temps += delta
	var u := minf(_temps / DUREE, 1.0)
	_roue.rotation = lerpf(_depart, _arrivee, 1.0 - pow(1.0 - u, 3.2))
	var cran := int(floorf(_roue.rotation / (TAU / ReglesRoue.PARTS.size()) + 0.5))
	if cran != _cran:
		_cran = cran
		_fleche_angle = 0.45
		son("cran", 0.9 + 0.3 * (1.0 - u))
	if u >= 1.0:
		_tourne = false
		_roue.rotation = wrapf(_roue.rotation, -PI, PI)
		var gain := verser(CENTRE - Vector2(0, DIAMETRE * 0.38))
		tour = null
		dire("%d pièces !" % gain, ThemeLife.OR_CLAIR, 44)
		effets.eclats(CENTRE - Vector2(0, DIAMETRE * 0.38), 20)
		if gain >= 50:
			effets.papillons(CENTRE, 14)
		son("gros_gain" if gain >= 50 else "gain")
		_actualiser()


func _touche(event: InputEventKey) -> bool:
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		lancer()
		return true
	return false
