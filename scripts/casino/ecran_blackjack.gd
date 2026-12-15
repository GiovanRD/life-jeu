class_name EcranBlackjack
extends EcranCasino
## L'écran du blackjack : la table au premier plan, le croupier en relief derrière. Les règles sont dans
## ReglesBlackjack ; ici, seulement l'argent (TourCasino), les boutons et les cartes qui volent.
##
## Clavier : T tirer, R rester, D doubler, P partager, Entrée distribuer, O / N pour l'assurance.

const SABOT := Vector2(1120, 205)
const LARGEUR_CARTE := 78.0

class Visuel:
	extends RefCounted
	var valeur := 0
	var pos := Vector2.ZERO
	var retournement := -1.0
	var angle := 0.0
	var alpha := 1.0

var regles := ReglesBlackjack.new()
var mise := 20

var _croupier: Array[Visuel] = []
var _mains: Array = []            # une liste de Visuel par main
var _mains_vues: Array = []       # la main (ReglesBlackjack.Main) de chaque liste
var _occupe := false
var _devoile := false             # la carte cachée est retournée
var _resultats := false
var _cartes: ToileCasino
var _jetons: Array[JetonCasino] = []
var _boutons := {}
var _bouge := 0.0
var _serie := 0                   # change à chaque étape : une animation dépassée ne fait plus rien


func titre() -> String:
	return "Blackjack"


func _monter() -> void:
	var table := ToileCasino.new(_dessiner_table)
	table.size = TAILLE
	scene.add_child(table)
	_cartes = ToileCasino.new(_dessiner_cartes)
	_cartes.size = TAILLE
	scene.add_child(_cartes)
	_jetons = rangee_jetons(ReglesBlackjack.JETONS, Vector2(300, 546), _ajouter_mise, 88.0, false)
	_boutons["effacer"] = bouton("Effacer", Rect2(668, 552, 130, 64), func() -> void: _changer_mise(0))
	_boutons["distribuer"] = bouton("Distribuer", Rect2(812, 552, 200, 64), distribuer, true, 28)
	_boutons["tirer"] = bouton("Tirer", Rect2(268, 552, 170, 64), _agir.bind("tirer"), true, 28)
	_boutons["rester"] = bouton("Rester", Rect2(454, 552, 170, 64), _agir.bind("rester"), true, 28)
	_boutons["doubler"] = bouton("Doubler", Rect2(640, 552, 170, 64), _agir.bind("doubler"))
	_boutons["partager"] = bouton("Partager", Rect2(826, 552, 170, 64), _agir.bind("partager"))
	_boutons["assurer"] = bouton("Assurance", Rect2(380, 552, 260, 64), _assurer.bind(true))
	_boutons["refuser"] = bouton("Non merci", Rect2(656, 552, 220, 64), _assurer.bind(false), true)
	placer_message(Rect2(290, 352, 700, 40))
	_changer_mise(mini(mise, Monnaie.solde() / 10 * 10))


func _phase_mise() -> bool:
	return not _occupe and regles.phase in [ReglesBlackjack.Phase.MISE, ReglesBlackjack.Phase.FINI]


func _actualiser() -> void:
	if _boutons.is_empty():
		return
	var s := Monnaie.solde()
	var miser := regles.phase in [ReglesBlackjack.Phase.MISE, ReglesBlackjack.Phase.FINI] and not _occupe
	var jouer := regles.phase == ReglesBlackjack.Phase.JOUEUR
	var assurance := regles.phase == ReglesBlackjack.Phase.ASSURANCE and not _occupe
	for j in _jetons:
		j.visible = miser
		j.griser(mise + j.valeur > mini(s, ReglesBlackjack.MISE_MAX))
	for nom: String in ["effacer", "distribuer"]:
		_boutons[nom].visible = miser
	_boutons["effacer"].disabled = mise == 0
	_boutons["distribuer"].disabled = mise <= 0 or mise > s
	for nom: String in ["tirer", "rester", "doubler", "partager"]:
		_boutons[nom].visible = jouer
		_boutons[nom].disabled = _occupe
	if jouer:
		var cout := regles.main_active().mise
		_boutons["doubler"].disabled = _occupe or not regles.peut_doubler() or s < cout
		_boutons["partager"].disabled = _occupe or not regles.peut_partager() or s < cout
	_boutons["assurer"].visible = assurance
	_boutons["refuser"].visible = assurance
	if assurance:
		_boutons["assurer"].text = "Assurance : %d" % regles.cout_assurance()
		_boutons["assurer"].disabled = s < regles.cout_assurance()


func _ajouter_mise(valeur: int) -> void:
	_changer_mise(mise + valeur)


func _changer_mise(valeur: int) -> void:
	if not _phase_mise():
		return
	mise = clampi(valeur, 0, ReglesBlackjack.MISE_MAX)
	if _resultats:
		_ranger()
	if mise == 0:
		dire("Posez vos jetons" if Monnaie.solde() >= 10 else "Il faut 10 pièces pour jouer ici", ThemeLife.OR_CLAIR, 26)
	else:
		dire("")
	_actualiser()
	_cartes.queue_redraw()


func _ranger() -> void:
	_resultats = false
	_devoile = false
	_croupier.clear()
	_mains.clear()
	_mains_vues.clear()


func distribuer() -> void:
	if not _phase_mise() or mise <= 0:
		return
	var t := TourCasino.engager(mise, "blackjack")
	if t == null:
		return
	tour = t
	_ranger()
	regles.distribuer(mise)
	_verifier_fin()
	dire("")
	geste.emit("donne")
	_suite()


func _assurer(oui: bool) -> void:
	if _occupe or regles.phase != ReglesBlackjack.Phase.ASSURANCE:
		return
	if oui and not tour.ajouter(regles.cout_assurance()):
		return
	regles.assurer(oui)
	_verifier_fin()
	_suite()


func _agir(quoi: String) -> void:
	if _occupe or regles.phase != ReglesBlackjack.Phase.JOUEUR:
		return
	match quoi:
		"tirer":
			regles.tirer()
		"rester":
			regles.rester()
		"doubler":
			if not regles.peut_doubler() or not tour.ajouter(regles.main_active().mise):
				return
			regles.doubler()
			son("jeton")
		"partager":
			if not regles.peut_partager() or not tour.ajouter(regles.main_active().mise):
				return
			regles.partager()
			son("jeton")
	_verifier_fin()
	if quoi != "rester":
		geste.emit("donne")
	_suite()


## Dès que l'issue est connue, le gain est promis : il sera versé quoi qu'il arrive.
func _verifier_fin() -> void:
	if regles.phase == ReglesBlackjack.Phase.FINI and tour:
		tour.promettre(regles.paiement())


func _cloturer() -> void:
	if tour and regles.phase in [ReglesBlackjack.Phase.JOUEUR, ReglesBlackjack.Phase.ASSURANCE]:
		regles.terminer()
		_verifier_fin()


# ---------------------------------------------------------------- les cartes à l'écran

## Amène à l'écran les cartes nouvelles, retourne celle du croupier à la fin, puis annonce le résultat.
func _suite() -> void:
	_occupe = true
	_serie += 1
	_actualiser()
	var delai := 0.0
	# Après un partage, la seconde carte change de main : on retrouve chaque visuel par sa valeur.
	var libres: Array = []
	for i in _mains_vues.size():
		for v: Visuel in _mains[i]:
			libres.append(v)
	var nouvelles: Array = []
	for m in regles.mains:
		var liste: Array = []
		for c in m.cartes:
			var trouve: Visuel = null
			for v: Visuel in libres:
				if v.valeur == c:
					trouve = v
					break
			if trouve:
				libres.erase(trouve)
			liste.append(trouve)
		nouvelles.append(liste)
	_mains = nouvelles
	_mains_vues = regles.mains.duplicate()
	var premiere := _croupier.is_empty()
	var rangs := 2 if premiere else 1
	for r in rangs:
		for i in _mains.size():
			for k in _mains[i].size():
				if premiere and k != r:
					continue
				var but := _place_main(i, k)
				if _mains[i][k] == null:
					_mains[i][k] = _nouvelle(regles.mains[i].cartes[k], but, delai, true)
					delai += 0.22
				else:
					_glisser(_mains[i][k], but, 0.25)
		if premiere:
			_croupier.append(_nouvelle(regles.croupier[r], _place_croupier(r, 2), delai, r == 0))
			delai += 0.22
	if regles.phase == ReglesBlackjack.Phase.FINI:
		delai += 0.35
		_etape(delai, _devoiler)
		if not regles.mains.all(func(m: ReglesBlackjack.Main) -> bool: return m.brulee()):
			delai += 0.5
			for k in range(2, regles.croupier.size()):
				_etape(delai, _tirer_croupier.bind(k))
				delai += 0.6
		_etape(delai + 0.25, _annoncer)
	else:
		_etape(delai + 0.25, func() -> void:
			_occupe = false
			_actualiser()
			if regles.phase == ReglesBlackjack.Phase.ASSURANCE:
				dire("Le croupier montre un as. Assurance ?", ThemeLife.OR_CLAIR, 26)
			elif regles.mains.size() > 1:
				dire("Main %d sur %d" % [regles.active + 1, regles.mains.size()], ThemeLife.OR_CLAIR, 26)
			else:
				dire("")
			_cartes.queue_redraw())
	_bouge = delai + 1.0


func _etape(delai: float, action: Callable) -> void:
	var serie := _serie
	_plus_tard(delai, func() -> void:
		if serie == _serie:
			action.call())


func _place_main(i: int, k: int) -> Vector2:
	var n := _mains.size()
	var nombre: int = _mains[i].size()
	var ecart := minf(40.0 if n == 1 else 30.0, 190.0 / maxi(nombre - 1, 1))
	return Vector2(640 + (i - (n - 1) * 0.5) * 290.0 + (k - (nombre - 1) * 0.5) * ecart, 462)


func _place_croupier(k: int, nombre: int) -> Vector2:
	var ecart := minf(88.0, 480.0 / maxi(nombre - 1, 1))
	return Vector2(640 + (k - (nombre - 1) * 0.5) * ecart, 288)


func _nouvelle(valeur: int, but: Vector2, delai: float, visible_de_face: bool) -> Visuel:
	var v := Visuel.new()
	v.valeur = valeur
	v.pos = SABOT
	v.angle = 0.9
	v.alpha = 0.0
	var t := create_tween()
	t.tween_interval(maxf(delai, 0.001))
	t.tween_callback(func() -> void:
		v.alpha = 1.0
		son("carte", randf_range(0.92, 1.08)))
	t.tween_property(v, "pos", but, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(v, "angle", randf_range(-0.04, 0.04), 0.32)
	if visible_de_face:
		t.parallel().tween_property(v, "retournement", 1.0, 0.26).set_delay(0.10)
	return v


func _glisser(v: Visuel, but: Vector2, duree: float) -> void:
	create_tween().tween_property(v, "pos", but, duree).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _devoiler() -> void:
	_devoile = true
	son("carte", 0.85)
	create_tween().tween_property(_croupier[1], "retournement", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tirer_croupier(k: int) -> void:
	geste.emit("donne")
	for i in k:
		_glisser(_croupier[i], _place_croupier(i, k + 1), 0.25)
	_croupier.append(_nouvelle(regles.croupier[k], _place_croupier(k, k + 1), 0.0, true))


func _annoncer() -> void:
	_resultats = true
	_occupe = false
	var total := tour.mise
	var gain := verser(Vector2(640, 450))
	tour = null
	var net := gain - total
	if regles.mains.size() == 1 and regles.mains[0].blackjack() and gain > total:
		dire("Blackjack ! +%d" % net, ThemeLife.OR_CLAIR, 36)
		effets.papillons(Vector2(640, 430), 14)
		son("gros_gain")
	elif net > 0:
		dire("Gagné ! +%d" % net, ThemeLife.OR_CLAIR, 34)
		effets.eclats(Vector2(640, 440), 18)
		son_gain(gain, total)
	elif net == 0:
		dire("Égalité, mise rendue", ThemeLife.BLANC, 28)
		son("jeton")
	else:
		var brulee := regles.mains.size() == 1 and regles.mains[0].brulee()
		dire("Plus de 21" if brulee else "Le croupier l'emporte", Color("e9d8f5"), 28)
		son("perdu")
	mise = regles.mise_base
	if mise > Monnaie.solde():
		mise = 0
	_actualiser()
	_cartes.queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if _bouge > 0.0:
		_bouge -= delta
		_cartes.queue_redraw()


func _touche(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_T:
			_agir("tirer")
		KEY_R:
			_agir("rester")
		KEY_D:
			_agir("doubler")
		KEY_P:
			_agir("partager")
		KEY_O:
			_assurer(true)
		KEY_N:
			_assurer(false)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			distribuer()
		_:
			return false
	return true


# ---------------------------------------------------------------- dessin

func _dessiner_table(ci: Variant) -> void:
	var t := TraceCasino.new(1.2)
	var c := Vector2(640, 480)
	t.degrade(TraceCasino.cercle(c, Vector2(632, 296), 96), Color("1c0c22"), Color("5a2c5e"), c)
	t.degrade(TraceCasino.cercle(c, Vector2(620, 284), 96), Color("a8671a"), Color("ffd98a"), c)
	t.degrade(TraceCasino.cercle(c, Vector2(608, 272), 96), Color("2a1430"), Color("43204a"), c)
	t.degrade(TraceCasino.cercle(c, Vector2(590, 256), 96), Color("0a3a27"), Color("1b7d54"), c)
	for r: Vector2 in [Vector2(560, 232), Vector2(552, 225)]:
		t.contour(TraceCasino.cercle(c, r, 96), 1.6, Color("e0b45a", 0.55))
	for i in 40:
		var a := PI + PI * i / 39.0
		t.disque(c + Vector2(cos(a) * 614, sin(a) * 278), 4.0, Color("fff0b8"), 8)
	var pap := TraceCasino.new(0.0)
	pap.ajouter(DessinCasino.trace("papillon_or"))
	t.plume = 0.0
	t.ajouter(pap, Transform2D(0.0, Vector2(150, 150), 0.0, Vector2(640, 405)), Color(1, 1, 1, 0.16))
	ci.draw_mesh(t.maillage(), null)
	DessinCasino.texte(ci, "LE CROUPIER RESTE À 17  ·  BLACKJACK PAYÉ 3 POUR 2", Vector2(640, 524 + 12), 15, Color("e8c777", 0.8))
	for i in 3:
		DessinCasino.carte(ci, SABOT + Vector2(i * 3, 30 - i * 3), 66, 0, -1.0, 0.5)


func _dessiner_cartes(ci: Variant) -> void:
	for v in _croupier:
		DessinCasino.carte(ci, v.pos, LARGEUR_CARTE, v.valeur, v.retournement, v.angle, Color(1, 1, 1, v.alpha))
	for i in _mains.size():
		for v: Visuel in _mains[i]:
			if v:
				DessinCasino.carte(ci, v.pos, LARGEUR_CARTE, v.valeur, v.retournement, v.angle, Color(1, 1, 1, v.alpha))
	# Totaux.
	if not _croupier.is_empty():
		var vues: Array[int] = []
		for k in _croupier.size():
			if _croupier[k].retournement > 0.5:
				vues.append(_croupier[k].valeur)
		if not vues.is_empty():
			_etiquette(ci, Vector2(_croupier[0].pos.x - 78, 288), str(ReglesBlackjack.valeur(vues)), ThemeLife.OR)
	for i in _mains.size():
		var vues: Array[int] = []
		var gauche := 9999.0
		for v: Visuel in _mains[i]:
			if v and v.retournement > 0.5:
				vues.append(v.valeur)
				gauche = minf(gauche, v.pos.x)
		if vues.is_empty():
			continue
		var m := _mains_vues[i] as ReglesBlackjack.Main
		var actif := regles.phase == ReglesBlackjack.Phase.JOUEUR and regles.active == i and not _occupe
		var teinte := ThemeLife.OR_CLAIR if actif else ThemeLife.OR
		var texte := str(ReglesBlackjack.valeur(vues))
		if _resultats:
			var issue := regles.issue(m)
			teinte = {"blackjack": Color("ffe27a"), "gagne": Color("8ff0a8"), "egalite": Color("e9dcff")}.get(issue, Color("ff9fb0"))
		_etiquette(ci, Vector2(gauche - 70, 436), texte, teinte, actif)
		DessinCasino.pile(ci, Vector2(gauche - 70, 492), 23, m.mise)
	if _mains.is_empty() and mise > 0:
		DessinCasino.pile(ci, Vector2(640, 470), 34, mise)


func _etiquette(ci: Variant, centre: Vector2, texte: String, teinte: Color, plein := false) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color(0.12, 0.05, 0.2, 0.92) if not plein else Color("6a35a0"), 17, 2, 0.0), Rect2(centre - Vector2(27, 18), Vector2(54, 36)))
	DessinCasino.texte(ci, texte, centre, 23, teinte)
