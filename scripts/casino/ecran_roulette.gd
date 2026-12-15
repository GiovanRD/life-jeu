class_name EcranRoulette
extends EcranCasino
## L'écran de la roulette : le tapis, la roue et sa bille. Le numéro est tiré au lancement ; la bille ne fait
## que le rejoindre. Les mises ne sont payées qu'au lancement (on peut donc les reprendre librement).
##
## Clavier : 1 à 4 choisir un jeton, flèches et Entrée sur le tapis, Espace lancer.

const JETONS: Array[int] = [5, 10, 25, 100]
const CENTRE := Vector2(196, 330)
const DIAMETRE := 356.0
const DUREE := 4.6

var mises := {}
var numero := -1
var derniers: Array[int] = []

var _jeton := 5
var _precedentes := {}
var _pile: Array = []             # ordre des poses, pour annuler
var _tourne := false
var _temps := 0.0
var _depart_roue := 0.0
var _angle_roue := 0.0
var _depart_bille := 0.0
var _arrivee_bille := 0.0         # relative à la roue : la case du numéro
var _cran := 0
var _tapis: TapisRoulette
var _roue: ToileCasino
var _bille: ToileCasino
var _historique: ToileCasino
var _jetons: Array[JetonCasino] = []
var _boutons := {}


func titre() -> String:
	return "Roulette"


func _monter() -> void:
	_roue = ToileCasino.new(func(ci: Variant) -> void:
		DessinCasino.poser(ci, "roulette", Vector2.ZERO, DIAMETRE)
		for i in 37:
			var d := DessinCasino.direction(i, 37)
			ci.draw_set_transform_matrix(Transform2D(d.angle() + PI * 0.5, d * DIAMETRE * 0.372))
			DessinCasino.texte(ci, str(ReglesRoulette.ROUE[i]), Vector2.ZERO, 14, Color("fff3d8"))
		ci.draw_set_transform_matrix(Transform2D()))
	_roue.position = CENTRE
	scene.add_child(_roue)
	_bille = ToileCasino.new(_dessiner_bille)
	_bille.position = CENTRE
	scene.add_child(_bille)
	_historique = ToileCasino.new(func(ci: Variant) -> void:
		for i in derniers.size():
			var c := Vector2(20 + i * 42, 20)
			ci.draw_circle(c, 19, Color("e9bf62"))
			ci.draw_circle(c, 17, {"rouge": TapisRoulette.ROUGE, "noir": TapisRoulette.NOIR, "vert": TapisRoulette.VERT}[ReglesRoulette.couleur(derniers[i])])
			DessinCasino.texte(ci, str(derniers[i]), c, 18, Color("fff3d8")))
	_historique.position = Vector2(32, 540)
	_historique.size = Vector2(340, 40)
	scene.add_child(_historique)
	_tapis = TapisRoulette.new()
	_tapis.position = Vector2(412, 178)
	_tapis.mises = mises
	_tapis.pose.connect(_poser)
	_tapis.reprise.connect(_reprendre)
	scene.add_child(_tapis)
	_jetons = rangee_jetons(JETONS, Vector2(412, 532), func(v: int) -> void: _jeton = v)
	_boutons["annuler"] = bouton("Annuler", Rect2(762, 538, 130, 64), annuler, false, 24)
	_boutons["rejouer"] = bouton("Remettre", Rect2(902, 538, 140, 64), remettre, false, 24)
	_boutons["lancer"] = bouton("Lancer", Rect2(1056, 534, 196, 72), lancer, true, 32)
	placer_message(Rect2(412, 112, 840, 48))
	dire("Touchez le tapis pour miser", ThemeLife.OR_CLAIR, 26)


func _actualiser() -> void:
	if _boutons.is_empty():
		return
	var total := ReglesRoulette.total(mises)
	var s := Monnaie.solde()
	for j in _jetons:
		j.griser(_tourne or total + j.valeur > s)
	_boutons["annuler"].disabled = _tourne or _pile.is_empty()
	_boutons["rejouer"].disabled = _tourne or not mises.is_empty() or _precedentes.is_empty() or ReglesRoulette.total(_precedentes) > s
	_boutons["lancer"].disabled = _tourne or total <= 0 or total > s
	_boutons["lancer"].text = "Lancer" if total == 0 else "Lancer · %d" % total
	_tapis.bloque = _tourne
	_tapis.queue_redraw()


func _poser(pari: String) -> void:
	if _tourne or not ReglesRoulette.valide(pari):
		return
	if _tapis.gagnant >= 0:
		_tapis.gagnant = -1
	var total := ReglesRoulette.total(mises)
	if total + _jeton > Monnaie.solde():
		dire("Solde insuffisant pour ce jeton", Color("e9d8f5"), 26)
		return
	if int(mises.get(pari, 0)) + _jeton > ReglesRoulette.MISE_MAX_CASE:
		dire("%d pièces au plus par case" % ReglesRoulette.MISE_MAX_CASE, Color("e9d8f5"), 26)
		return
	mises[pari] = int(mises.get(pari, 0)) + _jeton
	_pile.append([pari, _jeton])
	son("jeton", randf_range(0.95, 1.1))
	effets.eclats(_tapis.centre(pari), 5, Color("ffd98a"), 90.0)
	dire("")
	_actualiser()


func _reprendre(pari: String) -> void:
	for i in range(_pile.size() - 1, -1, -1):
		if _pile[i][0] == pari:
			_retirer(i)
			return


func annuler() -> void:
	if not _tourne and not _pile.is_empty():
		_retirer(_pile.size() - 1)


func _retirer(i: int) -> void:
	var p: Array = _pile.pop_at(i)
	mises[p[0]] = int(mises[p[0]]) - int(p[1])
	if mises[p[0]] <= 0:
		mises.erase(p[0])
	_actualiser()


func remettre() -> void:
	if _tourne or not mises.is_empty() or ReglesRoulette.total(_precedentes) > Monnaie.solde():
		return
	_tapis.gagnant = -1
	for pari: String in _precedentes:
		mises[pari] = _precedentes[pari]
		_pile.append([pari, _precedentes[pari]])
	son("jeton")
	dire("")
	_actualiser()


func lancer() -> void:
	var total := ReglesRoulette.total(mises)
	if _tourne or total <= 0:
		return
	var t := TourCasino.engager(total, "roulette")
	if t == null:
		return
	tour = t
	numero = ReglesRoulette.tirer(hasard)
	tour.promettre(ReglesRoulette.paiement(mises, numero))
	_precedentes = mises.duplicate()
	_tapis.gagnant = -1
	_tourne = true
	_temps = 0.0
	_depart_roue = _roue.rotation
	_arrivee_bille = TAU * ReglesRoulette.ROUE.find(numero) / 37.0
	_depart_bille = randf() * TAU
	_cran = 0
	son("lancer")
	geste.emit("tourne:%.3f:%.2f" % [TAU * 2.0 + _arrivee_bille, DUREE])
	dire("Rien ne va plus", ThemeLife.OR_CLAIR, 30)
	_actualiser()


func _process(delta: float) -> void:
	super(delta)
	if not _tourne:
		_roue.rotation = wrapf(_roue.rotation + delta * 0.25, 0.0, TAU)
		if numero >= 0:
			_bille.queue_redraw()
		return
	_temps += delta
	var u := minf(_temps / DUREE, 1.0)
	_roue.rotation = _depart_roue + TAU * 1.6 * (1.0 - pow(1.0 - u, 2.2))
	var cran := int(_angle_bille() / (TAU / 37.0))
	if cran != _cran and u > 0.45:
		_cran = cran
		son("bille", randf_range(0.9, 1.15), -6.0 * (1.0 - u))
	_bille.queue_redraw()
	if u >= 1.0:
		_arriver()


## La bille tourne à l'envers de la roue, et finit dans la case (angle de la roue + angle de la case).
func _angle_bille() -> float:
	var u := clampf(_temps / DUREE, 0.0, 1.0)
	var fin := _roue.rotation + _arrivee_bille
	var ecart := fposmod(_depart_bille - fin, TAU) + TAU * 5.0
	return fin + ecart * pow(1.0 - u, 2.4)


func _dessiner_bille(ci: Variant) -> void:
	if numero < 0:
		return
	var u := clampf(_temps / DUREE, 0.0, 1.0) if _tourne else 1.0
	var a := (_angle_bille() if _tourne else _roue.rotation + _arrivee_bille) - PI * 0.5
	# Elle court sur le bord, puis tombe en rebondissant.
	var chute := clampf((u - 0.62) / 0.33, 0.0, 1.0)
	var r := lerpf(0.455, 0.272, chute) + absf(sin(chute * PI * 3.0)) * 0.045 * (1.0 - chute)
	var p := Vector2.from_angle(a) * r * DIAMETRE
	ci.draw_circle(p + Vector2(2, 4), 8.0, Color(0, 0, 0, 0.35))
	DessinCasino.poser(ci, "bille", p, 18.0)


func _arriver() -> void:
	_tourne = false
	_tapis.gagnant = numero
	derniers.push_front(numero)
	if derniers.size() > 8:
		derniers.pop_back()
	_historique.queue_redraw()
	var mise := tour.mise
	var gain := verser(_tapis.centre(str(numero)))
	tour = null
	var nom := "%d %s" % [numero, {"rouge": "rouge", "noir": "noir", "vert": ""}[ReglesRoulette.couleur(numero)]]
	if gain > mise:
		dire("%s : +%d" % [nom.strip_edges(), gain - mise], ThemeLife.OR_CLAIR, 36)
		effets.eclats(_tapis.centre(str(numero)), 16)
		if gain >= mise * 5:
			effets.papillons(_tapis.centre(str(numero)), 12)
		son_gain(gain, mise)
	elif gain > 0:
		dire("%s : %d pièces rendues" % [nom.strip_edges(), gain], ThemeLife.BLANC, 30)
		son("jeton")
	else:
		dire(nom.strip_edges(), Color("e9d8f5"), 32)
		son("perdu")
	mises.clear()
	_pile.clear()
	_actualiser()


func _touche(event: InputEventKey) -> bool:
	if event.keycode == KEY_SPACE:
		lancer()
		return true
	var i := event.keycode - KEY_1
	if i >= 0 and i < _jetons.size() and not _jetons[i].disabled:
		_jetons[i].pressed.emit()
		return true
	return false
