class_name EcranSlitherlink
extends EcranArcade
## L'écran de Slitherlink. Toucher une arête : trait, croix, vide. Clic droit ou appui long : croix. Les traits ne
## vivent que sur cet écran jusqu'à ce que la boucle soit fermée ; seul, une grille commencée est gardée.

const COTE := 452.0
const COIN := Vector2(414, 95)
const APPUI_LONG := 0.45
const NOMS := {"facile": "5 × 5", "moyen": "7 × 7", "difficile": "10 × 10", "expert": "20 × 20", "chrono": "Contre la montre"}

## Ce qui était tracé dans une partie partagée quand l'écran s'est fermé : [partie, numéro, traits].
static var _brouillon := []

var _traits := PackedByteArray()    # 0 vide, 1 trait, 2 croix
var _n := 5
var _numero := -1
var _annuler: Array[PackedByteArray] = []
var _refaire: Array[PackedByteArray] = []
var _croix := false
var _envoyee := false
var _depuis := 0.0                  # secondes depuis la dernière vue
var _appui := -1                    # arête sous le doigt
var _duree_appui := 0.0
var _survol := -1
var _envoi := 0.0
var _avance := 0
var _grille: ToileCasino


func _init() -> void:
	jeu_id = "slitherlink"


func _monter_jeu() -> void:
	_grille = ToileCasino.new(_dessiner_grille)
	_grille.size = TAILLE
	scene.add_child(_grille)
	var noms := {"annuler": ["Annuler", _defaire], "refaire": ["Refaire", _remettre], "croix": ["Croix", _basculer_croix],
			"effacer": ["Effacer", _effacer], "passer": ["Passer −15 s", func() -> void: agir({"type": "passer"})]}
	var i := 0
	for cle: String in noms:
		_b[cle] = bouton(noms[cle][0], Rect2(282 + i * 144, 576, 136, 58), noms[cle][1], false, 18)
		i += 1
	_b["reprendre"] = bouton("Reprendre", Rect2(650, 330, 280, 64), _reprendre, true, 28)


func _partie_gardee() -> Dictionary:
	return RecordsArcade.lire(jeu_id, "en_cours", {})


func _boutons_jeu() -> void:
	var gardee := not _partie_gardee().is_empty()
	_b["reprendre"].visible = mode == Mode.MENU and gardee
	_b["seul"].position.x = 350.0 if gardee else 500.0
	_grille.visible = mode == Mode.TABLE and not jeu.is_empty() and place >= 0
	var joue := _je_joue()
	for cle: String in ["annuler", "refaire", "croix", "effacer"]:
		_b[cle].visible = joue
	_b["annuler"].disabled = _annuler.is_empty()
	_b["refaire"].disabled = _refaire.is_empty()
	_b["croix"].modulate = Color("ffe08a") if _croix else Color.WHITE
	_b["passer"].visible = joue and jeu["mode"] == "chrono"


func _je_joue() -> bool:
	return mode == Mode.TABLE and not jeu.is_empty() and place >= 0 and not jeu["fini"] and jeu["etats"][place] == ReglesSlitherlink.JOUE


func _vue_changee(avant: Dictionary, meme: bool) -> void:
	_depuis = 0.0
	if jeu.is_empty():
		_numero = -1
		return
	if not meme or jeu["numero"] != _numero:
		if meme:
			var points: int = jeu["scores"][place] - avant["scores"][place]
			if points > 0:
				effets.annonce(ZONE.get_center(), "+%d" % points, ThemeLife.OR_CLAIR, 56)
				effets.papillons(ZONE.get_center(), 8)
				son("gain")
		_numero = jeu["numero"]
		_n = ReglesSlitherlink.cote(jeu["grille"])
		_traits = PackedByteArray()
		_traits.resize(ReglesSlitherlink.aretes(_n))
		if _brouillon.size() == 3 and _brouillon[0] == _partie and _brouillon[1] == _numero and not en_local():
			_traits = _brouillon[2]
		_annuler.clear()
		_refaire.clear()
		_avance = 0
	_envoyee = false
	_appui = -1
	_grille.queue_redraw()
	if jeu["fini"]:
		dire_si_change("")
		if not avant.is_empty() and meme and not avant["fini"] and place >= 0:
			_retenir_record()
	elif place < 0:
		dire_si_change("Partie en cours…")
	elif not _je_joue():
		dire_si_change("En attente des autres joueurs…")
	else:
		dire_si_change("Grille %d · %d × %d" % [_numero + 1, _n, _n] if jeu["mode"] == "chrono" else "Fermez une seule boucle")


func _retenir_record() -> void:
	if jeu["mode"] == "chrono":
		_record_battu = RecordsArcade.proposer(jeu_id, jeu["scores"][place], "chrono")
	elif (jeu["ordre"] as Array).has(place):
		_record_battu = RecordsArcade.proposer(jeu_id, maxi(1, roundi(jeu["temps"][place])), jeu["mode"], true)


# ---------------------------------------------------------------- garder et reprendre

func _laisser_table(quitter: bool) -> void:
	if _je_joue() and _traits.count(0) < _traits.size():
		if not en_local():
			_brouillon = [_partie, _numero, _traits.duplicate()]
		elif jeu["mode"] != "chrono":
			RecordsArcade.ecrire(jeu_id, "en_cours", {"mode": jeu["mode"], "grille": jeu["grille"], "traits": _traits.duplicate(), "temps": float(jeu["ecoule"]) + _depuis})
	super(quitter)


func _reprendre() -> void:
	var g := _partie_gardee()
	RecordsArcade.ecrire(jeu_id, "en_cours", {})
	if not g.get("grille") is String or not g.get("traits") is PackedByteArray or not g.get("temps") is float or not ReglesSlitherlink.PIECES.has(g.get("mode")) \
			or g["traits"].size() != ReglesSlitherlink.aretes(ReglesSlitherlink.cote(g["grille"])):
		_actualiser()
		return
	_options["difficulte"] = g["mode"]
	_jouer_local(0)
	(table._jeu as ReglesSlitherlink).reprendre(g["grille"], g["temps"])
	_partie = -1
	table._diffuser()
	_traits = g["traits"]
	_grille.queue_redraw()


# ---------------------------------------------------------------- tracer

func _retenir() -> void:
	_annuler.append(_traits.duplicate())
	if _annuler.size() > 400:
		_annuler.pop_front()
	_refaire.clear()


func _apres() -> void:
	_grille.queue_redraw()
	_actualiser()
	var bons := 0
	var chiffres := 0
	for i in _n * _n:
		if jeu["grille"][i] != ".":
			chiffres += 1
			bons += int(ReglesSlitherlink.autour(_n, _traits, i / _n, i % _n) == int(jeu["grille"][i]))
	_avance = mini(99, bons * 100 / maxi(1, chiffres))
	if not _envoyee and bons == chiffres and ReglesSlitherlink.resolue(jeu["grille"], _traits):
		_envoyee = true
		agir({"type": "solution", "numero": _numero, "traits": _traits.duplicate()})


func _changer(arete: int, croix: bool) -> void:
	if not _je_joue() or _envoyee:
		return
	_retenir()
	if croix:
		_traits[arete] = 0 if _traits[arete] == 2 else 2
	else:
		_traits[arete] = (_traits[arete] + 1) % 3
	son("jeton" if _traits[arete] == 1 else "clic", 1.2)
	_apres()


func _defaire() -> void:
	if _je_joue() and not _annuler.is_empty():
		_refaire.append(_traits)
		_traits = _annuler.pop_back()
		_apres()


func _remettre() -> void:
	if _je_joue() and not _refaire.is_empty():
		_annuler.append(_traits)
		_traits = _refaire.pop_back()
		_apres()


func _effacer() -> void:
	if _je_joue() and _traits.count(0) < _traits.size():
		_retenir()
		_traits.fill(0)
		_apres()


func _basculer_croix() -> void:
	_croix = not _croix
	_actualiser()


func _pas() -> float:
	return COTE / _n


func milieu(arete: int) -> Vector2:
	var b := ReglesSlitherlink.bouts(_n, arete)
	return COIN + (Vector2(b[0]) + Vector2(b[1])) * 0.5 * _pas()


## L'arête la plus proche d'un point, ou -1 s'il est hors de la grille.
func arete_en(p: Vector2) -> int:
	var u := (p - COIN) / _pas()
	if u.x < -0.5 or u.y < -0.5 or u.x > _n + 0.5 or u.y > _n + 0.5:
		return -1
	var hl := clampi(roundi(u.y), 0, _n)
	var hc := clampi(floori(u.x), 0, _n - 1)
	var vc := clampi(roundi(u.x), 0, _n)
	var vl := clampi(floori(u.y), 0, _n - 1)
	var h := u.distance_squared_to(Vector2(clampf(u.x, hc, hc + 1), hl))
	var v := u.distance_squared_to(Vector2(vc, clampf(u.y, vl, vl + 1)))
	return ReglesSlitherlink.horizontale(_n, hl, hc) if h < v else ReglesSlitherlink.verticale(_n, vl, vc)


func _sur_plateau(event: InputEvent, p: Vector2) -> void:
	if not _je_joue():
		return
	var a := arete_en(p)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and a >= 0:
			_changer(a, true)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_appui = a
				_duree_appui = 0.0
			else:
				if _appui >= 0 and a == _appui:
					_changer(a, _croix)
				_appui = -1
	elif event is InputEventMouseMotion and a != _survol:
		_survol = a


func _avancer_jeu(delta: float) -> bool:
	_depuis += delta
	if _appui >= 0:
		_duree_appui += delta
		if _duree_appui > APPUI_LONG:
			_changer(_appui, true)
			_appui = -1
	_envoi -= delta
	if _je_joue() and nombre_joueurs() > 1 and jeu["mode"] != "chrono" and _envoi <= 0.0 and not _envoyee and _avance != jeu["avances"][place]:
		_envoi = 2.0
		agir({"type": "direct", "avance": _avance})
	return false


func _touche_jeu(event: InputEventKey) -> bool:
	if not _je_joue():
		return false
	match event.keycode:
		KEY_Z when event.ctrl_pressed:
			_defaire()
		KEY_Y when event.ctrl_pressed:
			_remettre()
		KEY_X:
			_basculer_croix()
		_:
			return false
	return true


# ---------------------------------------------------------------- dessin

static func duree(secondes: float) -> String:
	var s := maxi(0, int(secondes))
	return "%d:%02d" % [s / 60, s % 60]


func _dessiner_grille(ci: Variant) -> void:
	if jeu.is_empty() or place < 0 or _traits.is_empty():
		return
	var pas := _pas()
	var t := TraceCasino.new(1.0)
	t.aplat(TraceCasino.pave(Rect2(COIN - Vector2(16, 16), Vector2(COTE + 32, COTE + 32)), 18, 6), Color("1c0c30"))
	var fini: bool = jeu["fini"] or not _je_joue() or _envoyee
	var gros := clampf(pas * 0.11, 3.0, 8.0)
	for a in _traits.size():
		var b := ReglesSlitherlink.bouts(_n, a)
		var p := COIN + Vector2(b[0]) * pas
		var q := COIN + Vector2(b[1]) * pas
		if _traits[a] == 1:
			t.ligne(PackedVector2Array([p, q]), gros, Color("ffd25e") if fini else Color("5fe3ff"))
		else:
			t.ligne(PackedVector2Array([p.lerp(q, 0.14), p.lerp(q, 0.86)]), 1.0, Color(1, 1, 1, 0.09))
			if _traits[a] == 2:
				var m := (p + q) * 0.5
				var d := clampf(pas * 0.09, 2.5, 6.0)
				for s: float in [-1.0, 1.0]:
					t.ligne(PackedVector2Array([m + Vector2(-d, -d * s), m + Vector2(d, d * s)]), 2.0, Color("ff7f9a", 0.75))
	for y in _n + 1:
		for x in _n + 1:
			t.disque(COIN + Vector2(x, y) * pas, clampf(pas * 0.06, 2.0, 4.5), Color("f0e2ff"), 8)
	ci.draw_mesh(t.maillage(), null)
	for i in _n * _n:
		var c: String = jeu["grille"][i]
		if c == ".":
			continue
		var l := ReglesSlitherlink.autour(_n, _traits, i / _n, i % _n)
		var teinte := ThemeLife.BLANC
		if l > int(c):
			teinte = Color("ff5f78")
		elif l == int(c):
			teinte = Color("9f8bbd")
		DessinCasino.texte(ci, c, COIN + (Vector2(i % _n, i / _n) + Vector2(0.5, 0.5)) * pas, int(clampf(pas * 0.52, 13, 38)), teinte, Color.TRANSPARENT)


func _dessiner_jeu(ci: Variant) -> void:
	if place < 0:
		DessinCasino.texte(ci, "Les joueurs cherchent chacun sur leur écran", ZONE.get_center(), 22, ThemeLife.BLANC)
	var chrono: bool = jeu["mode"] == "chrono"
	pastille(ci, Rect2(1010, 84, 246, 190 if chrono else 150))
	var s: float = jeu["reste"] if chrono else (jeu["temps"][place] if place >= 0 and not _je_joue() else jeu["ecoule"])
	if not jeu["fini"] and (chrono or _je_joue()):
		s += -_depuis if chrono else _depuis
	DessinCasino.texte(ci, "Temps restant" if chrono else "Temps", Vector2(1133, 108), 18, DOUX)
	DessinCasino.texte(ci, duree(s), Vector2(1133, 146), 42, Color("ff8f9f") if chrono and s < 30.0 else ThemeLife.OR_CLAIR, DessinCasino.ENCRE, true)
	if chrono and place >= 0:
		DessinCasino.texte(ci, "%s points" % ThemeLife.nombre(jeu["scores"][place]), Vector2(1133, 190), 23, ThemeLife.BLANC)
	DessinCasino.texte(ci, _record_de(jeu["mode"]), Vector2(1133, 238 if chrono else 204), 17, DOUX)


func _record_de(m: String) -> String:
	var r: int = RecordsArcade.lire(jeu_id, m)
	if r <= 0:
		return NOMS[m]
	return "Record : %s" % ("%s points" % ThemeLife.nombre(r) if m == "chrono" else duree(r))


func texte_record() -> String:
	var m: String = _options["difficulte"]
	return _record_de(m) if RecordsArcade.lire(jeu_id, m) > 0 else ""


func note_place(i: int) -> String:
	if jeu["etats"][i] == ReglesSlitherlink.PARTI:
		return "a abandonné"
	if jeu["mode"] == "chrono":
		return "%s points%s" % [ThemeLife.nombre(jeu["scores"][i]), " · fini" if jeu["etats"][i] == ReglesSlitherlink.FINI else ""]
	if jeu["etats"][i] == ReglesSlitherlink.FINI:
		return "fini en " + duree(jeu["temps"][i])
	return "%d %% des chiffres" % (_avance if i == place else jeu["avances"][i])


func phrase_fin() -> String:
	var moi := place if place >= 0 else 0
	if jeu["mode"] == "chrono":
		var k: int = jeu["resolues"][moi]
		return "%s points\n%d grille%s résolue%s" % [ThemeLife.nombre(jeu["scores"][moi]), k, "s" if k > 1 else "", "s" if k > 1 else ""]
	if jeu["raison"] == "abandon":
		return "Les autres ont abandonné."
	if (jeu["ordre"] as Array).has(moi):
		return "Boucle fermée en %s" % duree(jeu["temps"][moi])
	return "Tous les autres ont fini avant vous."


func texte_regles() -> String:
	return """Reliez les points pour tracer [b]une seule boucle fermée[/b], sans croisement ni embranchement. Chaque chiffre indique [b]combien de côtés[/b] de sa case font partie de la boucle. Une case vide peut en avoir n'importe quel nombre.

[color=#ffe6a3][b]Commandes[/b][/color]
Toucher une arête : trait, puis croix, puis vide. Clic droit ou appui long : croix (« la boucle ne passe pas ici »). Le bouton Croix fait poser des croix au toucher. Un chiffre devient rouge s'il a trop de traits.

[color=#ffe6a3][b]Astuces[/b][/color]
Un [b]0[/b] : des croix sur ses quatre côtés. Un [b]3[/b] dans un coin : les deux côtés du coin sont tracés. Un point a toujours 0 ou 2 traits.

[color=#ffe6a3][b]Contre la montre[/b][/color]
Cinq minutes pour enchaîner les grilles. Plus vous êtes rapide, plus elles rapportent. Chaque grille résolue rend 10 secondes, en passer une en coûte 15.

[color=#ffe6a3][b]À plusieurs[/b][/color]
Tout le monde reçoit la même grille. Le premier qui ferme la boucle gagne, le dernier encore en train de chercher perd."""
