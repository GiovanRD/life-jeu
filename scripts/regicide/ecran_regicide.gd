class_name EcranRegicide
extends EcranCasino
## L'écran de Régicide : la table où l'on s'assoit, puis la bataille. Il ne décide de rien : il montre la `vue`
## de TableRegicide et lui envoie des demandes. Les règles sont dans ReglesRegicide.
##
## Clavier : 1 à 8 choisir une carte, Entrée jouer ou défausser, P passer, B Bouffon de secours, C conseil, R règles.

const REGLES := preload("res://scripts/regicide/regles_regicide.gd")
const COULEURS_PLACES: Array[Color] = [Color("e2496b"), Color("3f8fd6"), Color("3fb27a"), Color("e89a35")]

const LARGEUR_MAIN := 84.0
const LARGEUR_JOUEE := 50.0
const LARGEUR_ENNEMI := 150.0
const CHATEAU := Vector2(1046, 138)
const TAVERNE := Vector2(1131, 138)
const DEFAUSSE := Vector2(1216, 138)
const ENNEMI := Vector2(476, 192)
const ZONE_MAIN := Rect2(290, 420, 700, 156)

## Une carte à l'écran : elle glisse toute seule vers son but.
class Visuel:
	extends RefCounted
	var carte := 0
	var pos := Vector2.ZERO
	var but := Vector2.ZERO
	var largeur := 60.0
	var but_largeur := 60.0
	var angle := 0.0
	var but_angle := 0.0
	var alpha := 1.0
	var but_alpha := 1.0
	var attente := 0.0

	## Vrai tant qu'elle bouge.
	func avancer(delta: float) -> bool:
		if attente > 0.0:
			attente -= delta
			return true
		var k := 1.0 - exp(-11.0 * delta)
		pos = pos.lerp(but, k)
		largeur = lerpf(largeur, but_largeur, k)
		angle = lerpf(angle, but_angle, k)
		alpha = move_toward(alpha, but_alpha, delta * 4.0)
		if pos.distance_to(but) < 0.4 and absf(largeur - but_largeur) < 0.3 and is_equal_approx(alpha, but_alpha):
			pos = but
			largeur = but_largeur
			angle = but_angle
			return false
		return true

var table: TableRegicide
var jeu: ReglesRegicide             # la partie vue d'ici (null au salon)
var choix: Array[int] = []

var _place := -1
var _partie := -1
var _seq := -1
var _main: Array[Visuel] = []       # dans l'ordre affiché
var _jouees: Array[Visuel] = []
var _partants: Array[Visuel] = []
var _ennemi: Visuel
var _vie := 0.0                     # barre de vie affichée
var _choc := 0.0
var _horloge := 0.0
var _redessiner := 0.5
var _bulles := {}                   # place -> [texte, âge]
var _boutons := {}
var _choix_joueur: Array[Button] = []
var _renvois: Array[Button] = []
var _reactions: Array[Button] = []
var _toile: ToileCasino
var _journal: Label
var _regles: Control


func titre() -> String:
	return "Régicide"


func _monter() -> void:
	table = TableRegicide.instance
	var fond := ToileCasino.new(_dessiner_fond)
	fond.size = TAILLE
	scene.add_child(fond)
	_toile = ToileCasino.new(_dessiner)
	_toile.size = TAILLE
	scene.add_child(_toile)
	var zone := Control.new()
	zone.position = ZONE_MAIN.position
	zone.size = ZONE_MAIN.size
	zone.gui_input.connect(_clic_main)
	scene.add_child(zone)

	_journal = ThemeLife.texte("", 16, Color("e9dcff"))
	_journal.position = Vector2(1018, 248)
	_journal.size = Vector2(228, 246)
	_journal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_journal.clip_text = true
	scene.add_child(_journal)

	_boutons["attaquer"] = bouton("Attaquer", Rect2(400, 578, 230, 58), _valider, true, 26)
	_boutons["passer"] = bouton("Passer", Rect2(646, 578, 160, 58), _demander_action.bind({"type": "passer"}), false, 24)
	_boutons["secours"] = bouton("", Rect2(646, 578, 160, 58), _demander_action.bind({"type": "secours"}), false, 22)
	_boutons["conseil"] = bouton("Conseil", Rect2(822, 578, 150, 58), _conseil, false, 24)
	_boutons["regles"] = bouton("Règles", Rect2(1006, 510, 120, 58), _montrer_regles, false, 22)
	_boutons["quitter"] = bouton("Quitter", Rect2(1136, 510, 120, 58), _quitter, false, 22)
	_boutons["quitter"].tooltip_text = "Laisser sa place à un allié automatique. Pour revenir plus tard, fermez plutôt l'écran."
	for i in REGLES.PLACES:
		_choix_joueur.append(bouton("", Rect2(296 + i * 174, 578, 166, 58), _designer.bind(i), true, 20))
		_renvois.append(bouton("Renvoyer", Rect2(_siege(i).x - 65, 402, 130, 56), _renvoyer.bind(i), false, 18))
	for i in TableRegicide.REACTIONS.size():
		_reactions.append(bouton(TableRegicide.REACTIONS[i], Rect2(24 + (i % 2) * 127, 374 + (i / 2) * 64, 119, 56), _reagir.bind(i), false, 17))
	# Le salon.
	_boutons["allie"] = bouton("Ajouter un allié", Rect2(384, 486, 240, 64), func() -> void: table.demander("allie"), false, 24)
	_boutons["commencer"] = bouton("Commencer", Rect2(656, 486, 240, 64), func() -> void: table.demander("commencer"), true, 28)
	_boutons["asseoir"] = bouton("S'asseoir", Rect2(520, 486, 240, 64), func() -> void: table.demander("asseoir"), true, 28)
	# Fin de bataille, ou table laissée à l'abandon.
	_boutons["rejouer"] = bouton("Rejouer", Rect2(520, 326, 240, 64), func() -> void: table.demander("recommencer"), true, 28)
	_boutons["liberer"] = bouton("Nouvelle partie", Rect2(500, 578, 280, 58), func() -> void: table.demander("liberer"), true, 26)

	if table == null:
		return
	table.change.connect(_sur_change)
	table.reaction.connect(_sur_reaction)
	table.refus.connect(_sur_refus)
	_sur_change()
	table.regarder(true)


func _exit_tree() -> void:
	super()
	if table and is_instance_valid(table):
		table.regarder(false)


# ---------------------------------------------------------------- la vue change

func _places() -> Array:
	return table.vue.get("places", []) if table else []


func _mon_tour() -> bool:
	return jeu != null and _place >= 0 and jeu.tour == _place and not jeu.finie()


func _sur_change() -> void:
	var v: Dictionary = table.vue.get("jeu", {})
	var meme: bool = not v.is_empty() and jeu != null and _partie == table.vue["partie"] and _place == table.vue["ma_place"]
	var avant := jeu
	var ancien_tour := jeu.tour if jeu else -1
	_place = table.vue.get("ma_place", -1)
	_partie = table.vue.get("partie", -1)
	jeu = ReglesRegicide.depuis_vue(v) if not v.is_empty() else null
	if not meme:
		_main.clear()
		_jouees.clear()
		_partants.clear()
		_ennemi = null
		choix.clear()
		_seq = -1
	if jeu:
		var nouveau := jeu.seq != _seq
		if nouveau and meme and jeu.seq == _seq + 1:
			_animer(avant)
		if nouveau:
			if not _mon_tour() or not meme:
				choix.clear()
			_seq = jeu.seq
		for c in choix.duplicate():
			if not jeu.mains[_place].has(c):
				choix.erase(c)
		_ranger()
		if nouveau and _mon_tour() and (ancien_tour != _place or not meme):
			son("cran", 1.3, 6.0)
		_journal.text = "\n".join(jeu.journal.slice(maxi(0, jeu.journal.size() - 4)))
	else:
		_journal.text = ""
	_redessiner = 0.6
	_actualiser()


## Ce qui vient de se passer : cartes qui partent, dégâts, figure vaincue.
func _animer(avant: ReglesRegicide) -> void:
	var d := jeu.dernier
	var place := int(d.get("place", 0))
	var ici := _jeton_place(place).get_center()
	match d.get("type"):
		"jouer":
			son("carte", randf_range(0.95, 1.05))
			for c: int in d["cartes"]:
				var depart := ici
				for m in _main:
					if m.carte == c:
						depart = m.pos
				# Elle passe par la rangée des cartes jouées, même si la figure vient de tomber.
				var j := _nouveau(c, depart, LARGEUR_MAIN if place == _place else 30.0)
				j.but_largeur = LARGEUR_JOUEE
				_jouees.append(j)
			if d.has("bouffon"):
				dire("Le Bouffon lève l'immunité !", ThemeLife.OR_CLAIR, 26)
				effets.eclats(ENNEMI, 16, Color("c79bff"))
				son("gain", 1.2)
			else:
				_choc = 1.0
				son("cible", 0.8 + minf(int(d["degats"]), 30) * 0.01)
				effets.annonce(ENNEMI + Vector2(0, -20), "-%d" % d["degats"], Color("ff8f8f"), 46)
				effets.eclats(ENNEMI, 8 + mini(int(d["degats"]), 20), Color("ffb08f"))
				if int(d.get("pioche", 0)) > 0:
					effets.annonce(TAVERNE + Vector2(0, 30), "+%s" % REGLES.pluriel(d["pioche"], "carte"), Color("ffd08a"), 22)
				if int(d.get("soin", 0)) > 0:
					effets.annonce(TAVERNE + Vector2(0, -10), "Soin +%d" % d["soin"], Color("ff9fb8"), 22)
				if int(d.get("bouclier", 0)) > 0:
					effets.annonce(Vector2(790, 190), "Bouclier +%d" % d["bouclier"], Color("c3adff"), 26)
			if d.has("vaincu"):
				var but := TAVERNE if d["pile"] else DEFAUSSE
				if _ennemi:
					_faire_partir(_ennemi, but, 0.35)
					_ennemi = null
				effets.papillons(ENNEMI, 12 if d["pile"] else 7)
				son("gros_gain" if d["pile"] else "gain")
				effets.annonce(ENNEMI + Vector2(120, 60), "Il se rallie !" if d["pile"] else "Vaincu !", DessinCasino.OR_CLAIR, 40)
				for j in _jouees:
					_faire_partir(j, DEFAUSSE, 0.45)
				_jouees.clear()
		"defausser":
			son("perdu", 1.3, -4.0)
			effets.annonce(ici + Vector2(20, 0), "-%d" % d["besoin"], Color("ff9fb0"), 30)
			if place != _place:
				for i in (d["cartes"] as Array).size():
					var p := _nouveau(d["cartes"][i], ici, 40.0)
					p.attente = i * 0.06
					_faire_partir(p, DEFAUSSE, 0.0)
		"passer":
			effets.annonce(ici + Vector2(20, 0), "Passe", ThemeLife.BLANC, 26)
		"secours":
			dire("Bouffon de secours : nouvelle main", ThemeLife.OR_CLAIR, 26)
			son("gain", 1.2)
	if jeu.finie() and not avant.finie():
		if jeu.phase == REGLES.GAGNE:
			effets.papillons(Vector2(640, 300), 30)
			_plus_tard(0.4, func() -> void: son("gros_gain"))
		else:
			_plus_tard(0.3, func() -> void: son("perdu"))


func _nouveau(c: int, pos: Vector2, largeur: float) -> Visuel:
	var v := Visuel.new()
	v.carte = c
	v.pos = pos
	v.but = pos
	v.largeur = largeur
	v.but_largeur = largeur
	return v


func _faire_partir(v: Visuel, vers: Vector2, delai: float) -> void:
	v.but = vers
	v.but_largeur = 44.0
	v.but_angle = randf_range(-0.3, 0.3)
	v.but_alpha = 0.0
	v.attente = maxf(v.attente, delai)
	_partants.append(v)


## Donne à chaque carte sa place : la main en bas, les cartes jouées au milieu, la figure à gauche.
func _ranger() -> void:
	var cartes: Array = jeu.mains[_place].duplicate() if _place >= 0 else []
	cartes.sort_custom(func(a: int, b: int) -> bool:
		return REGLES.famille(a) < REGLES.famille(b) if REGLES.valeur(a) == REGLES.valeur(b) else REGLES.valeur(a) < REGLES.valeur(b))
	var connues := {}
	for v in _main:
		connues[v.carte] = v
	var jouees_avant := {}
	for v in _jouees:
		jouees_avant[v.carte] = v
	var liste: Array[Visuel] = []
	var arrivees := 0
	for c: int in cartes:
		var v: Visuel = connues.get(c)
		if v == null:
			v = _nouveau(c, TAVERNE, 44.0)
			v.attente = arrivees * 0.07
			arrivees += 1
		connues.erase(c)
		liste.append(v)
	if arrivees > 0 and is_inside_tree():
		for i in mini(arrivees, 8):
			_plus_tard(0.01 + i * 0.07, func() -> void: son("carte", 1.0 + i * 0.03, -5.0))
	var enjeu: Array = jeu.ennemi.get("jouees", [])
	for c: int in connues:       # parties de la main : jouées (déjà reprises par `_animer`) ou défaussées
		if not jouees_avant.has(c) and not _partants.any(func(p: Visuel) -> bool: return p.carte == c):
			_faire_partir(connues[c], DEFAUSSE, 0.0)
	_main = liste
	for i in _main.size():
		_main[i].but = _place_main(i)
		_main[i].but_largeur = LARGEUR_MAIN
		_main[i].but_angle = (i - (_main.size() - 1) * 0.5) * 0.012
	var rangee: Array[Visuel] = []
	for i in enjeu.size():
		var v: Visuel = jouees_avant.get(enjeu[i])
		if v == null:
			v = _nouveau(enjeu[i], ENNEMI, LARGEUR_JOUEE)
		v.but = Vector2(640 + (i - (enjeu.size() - 1) * 0.5) * minf(54.0, 640.0 / maxi(enjeu.size(), 1)), 342)
		v.but_largeur = LARGEUR_JOUEE
		rangee.append(v)
	_jouees = rangee
	if jeu.ennemi.is_empty():
		_ennemi = null
	elif _ennemi == null or _ennemi.carte != jeu.ennemi["carte"]:
		_ennemi = _nouveau(jeu.ennemi["carte"], CHATEAU, 44.0)
		_ennemi.but = ENNEMI
		_ennemi.but_largeur = LARGEUR_ENNEMI
		_ennemi.attente = 0.6 if _seq > 0 else 0.0
		_vie = jeu.etat_ennemi()["vie"]


func _place_main(i: int) -> Vector2:
	var n := _main.size()
	var ecart := minf(LARGEUR_MAIN + 6.0, 610.0 / maxi(n - 1, 1))
	var leve := 22.0 if choix.has(_main[i].carte) else 0.0
	return Vector2(640 + (i - (n - 1) * 0.5) * ecart, 512 - leve)


func _sur_reaction(place: int, numero: int) -> void:
	_bulles[place] = [TableRegicide.REACTIONS[numero], 0.0]
	_redessiner = 2.6
	son("clic", 1.4)


func _sur_refus(message: String) -> void:
	dire(message, Color("ffb3bd"), 22)


# ---------------------------------------------------------------- ce que fait le joueur

func _clic_main(event: InputEvent) -> void:
	var clic := event as InputEventMouseButton
	if clic == null or not clic.pressed or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := ZONE_MAIN.position + clic.position
	for i in range(_main.size() - 1, -1, -1):
		var r := Rect2(_main[i].but - Vector2(LARGEUR_MAIN, LARGEUR_MAIN * 1.42) * 0.5, Vector2(LARGEUR_MAIN, LARGEUR_MAIN * 1.42 + 22.0))
		if r.has_point(p):
			_choisir(i)
			return


func _choisir(i: int) -> void:
	if i >= _main.size() or not _mon_tour() or not jeu.phase in [REGLES.JOUER, REGLES.DEFAUSSER]:
		return
	var c := _main[i].carte
	if choix.has(c):
		choix.erase(c)
	else:
		choix.append(c)
	son("carte", 1.25, -6.0)
	_apres_choix()


func _apres_choix() -> void:
	for i in _main.size():
		_main[i].but = _place_main(i)
	_redessiner = 0.6
	_actualiser()


func _demander_action(action: Dictionary) -> void:
	if _mon_tour():
		table.demander("agir", action)


func _valider() -> void:
	if not _mon_tour() or _boutons["attaquer"].disabled or not _boutons["attaquer"].visible:
		return
	_demander_action({"type": "jouer" if jeu.phase == REGLES.JOUER else "defausser", "cartes": choix.duplicate()})


func _designer(i: int) -> void:
	_demander_action({"type": "designer", "joueur": i})


func _renvoyer(i: int) -> void:
	table.demander("renvoyer", i)


func _reagir(i: int) -> void:
	table.demander("reagir", i)


func _quitter() -> void:
	table.demander("quitter")
	fermer()


## Le coup que jouerait un allié, d'après ce qu'on voit (la pioche et les autres mains restent inconnues).
func _conseil() -> void:
	if not _mon_tour():
		return
	var a := AllieRegicide.action(jeu, _place)
	match a["type"]:
		"passer":
			dire("Conseil : passez votre tour", ThemeLife.OR_CLAIR, 24)
		"secours":
			dire("Conseil : prenez un Bouffon de secours", ThemeLife.OR_CLAIR, 24)
		"designer":
			dire("Conseil : désignez %s" % jeu.noms[a["joueur"]], ThemeLife.OR_CLAIR, 24)
		_:
			choix.assign(a["cartes"])
			_apres_choix()


func _touche(event: InputEventKey) -> bool:
	if _regles:
		return false
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if jeu:
				_valider()
			elif _boutons["commencer"].visible:
				table.demander("commencer")
		KEY_P:
			_demander_action({"type": "passer"})
		KEY_B:
			_demander_action({"type": "secours"})
		KEY_C:
			_conseil()
		KEY_R:
			_montrer_regles()
		_:
			# `physical` : la rangée des chiffres marche aussi sur un clavier AZERTY.
			var i := event.physical_keycode - KEY_1
			if i < 0 or i > 7:
				i = event.keycode - KEY_KP_1
			if i < 0 or i > 7:
				return false
			_choisir(i)
	return true


func fermer() -> void:
	if _regles:
		_regles.queue_free()
		_regles = null
		return
	super()


# ---------------------------------------------------------------- boutons et messages

func _actualiser() -> void:
	if not _boutons.has("liberer") or table == null:
		return
	for nom: String in _boutons:
		_boutons[nom].visible = false
	_boutons["regles"].visible = true
	_boutons["quitter"].visible = _place >= 0
	var places := _places()
	var maitre: bool = _place >= 0 and places[_place]["id"] == table.vue["maitre"]
	for i in REGLES.PLACES:
		_choix_joueur[i].visible = false
		_renvois[i].visible = jeu == null and maitre and i < places.size() and places[i]["allie"]
	for b in _reactions:
		b.visible = jeu != null and _place >= 0 and places.size() > 1
	if jeu == null:
		placer_message(Rect2(290, 108, 700, 40))
		_boutons["asseoir"].visible = _place < 0 and places.size() < REGLES.PLACES
		_boutons["allie"].visible = maitre
		_boutons["allie"].disabled = places.size() >= REGLES.PLACES
		_boutons["commencer"].visible = maitre
		_dire_si_change("Seul, avec des alliés ou avec vos amis : à vous de commencer" if maitre \
				else ("En attente de %s, qui lance la bataille" % _nom_maitre() if _place >= 0 else "La table est pleine" if places.size() >= REGLES.PLACES else "Prenez place à la table"), 22)
		return
	placer_message(Rect2(290, 378, 700, 30))
	if jeu.finie():
		_boutons["rejouer"].visible = maitre
		_dire_si_change("", 22)
		return
	if not table.quelqu_un():
		_boutons["liberer"].visible = _place < 0
	var nom := jeu.noms[jeu.tour]
	if not _mon_tour():
		_dire_si_change({REGLES.JOUER: "Au tour de %s…", REGLES.DEFAUSSER: "%s encaisse la riposte…", REGLES.DESIGNER: "%s choisit qui joue ensuite…"}[jeu.phase] % nom, 22)
		return
	var attaquer: Button = _boutons["attaquer"]
	match jeu.phase:
		REGLES.JOUER:
			attaquer.visible = true
			attaquer.text = "Attaquer"
			attaquer.disabled = REGLES.verifier(choix) != ""
			_dire_si_change("À vous ! Choisissez une carte ou un combo" if not _main.is_empty() else "Plus de cartes : il faut passer", 22)
		REGLES.DEFAUSSER:
			attaquer.visible = true
			attaquer.text = "Défausser %d/%d" % [REGLES.total(choix), jeu.besoin]
			attaquer.disabled = REGLES.total(choix) < jeu.besoin
			_dire_si_change("Riposte ! Défaussez au moins %d" % jeu.besoin, 22)
		REGLES.DESIGNER:
			_dire_si_change("Bouffon ! Qui joue ensuite ?", 22)
			for i in jeu.nombre():
				_choix_joueur[i].visible = true
				_choix_joueur[i].text = "Moi" if i == _place else jeu.noms[i]
			return
	_boutons["conseil"].visible = true
	if jeu.nombre() > 1:
		_boutons["passer"].visible = true
		_boutons["passer"].disabled = jeu.phase != REGLES.JOUER or not jeu.peut_passer()
	else:
		_boutons["secours"].visible = true
		_boutons["secours"].text = "Bouffon (%d)" % jeu.secours
		_boutons["secours"].disabled = jeu.secours <= 0


func _dire_si_change(texte: String, taille: int) -> void:
	if _message.text != texte:
		dire(texte, ThemeLife.BLANC, taille)


func _nom_maitre() -> String:
	for p: Dictionary in _places():
		if not p["allie"] and p["id"] == table.vue["maitre"]:
			return p["nom"]
	return "quelqu'un"


func _process(delta: float) -> void:
	super(delta)
	_horloge += delta
	var bouge := false
	for liste: Array[Visuel] in [_main, _jouees, _partants]:
		for v in liste:
			bouge = v.avancer(delta) or bouge
	_partants = _partants.filter(func(v: Visuel) -> bool: return v.alpha > 0.01)
	if _ennemi:
		bouge = _ennemi.avancer(delta) or bouge
		var reste := float(jeu.etat_ennemi()["reste"]) if jeu and not jeu.ennemi.is_empty() else 0.0
		if not is_equal_approx(_vie, reste):
			_vie = move_toward(lerpf(_vie, reste, 1.0 - exp(-6.0 * delta)), reste, delta * 2.0)
			bouge = true
	_choc = move_toward(_choc, 0.0, delta * 2.5)
	for place: int in _bulles.keys():
		_bulles[place][1] += delta
		if _bulles[place][1] > 2.4:
			_bulles.erase(place)
	_redessiner = maxf(_redessiner - delta, 0.0)
	if bouge or _choc > 0.0 or _redessiner > 0.0 or not _bulles.is_empty() or _mon_tour():
		_toile.queue_redraw()


# ---------------------------------------------------------------- dessin

func _siege(i: int) -> Vector2:
	return Vector2(640 + (i - 1.5) * 168, 290)


func _jeton_place(i: int) -> Rect2:
	return Rect2(24, 84 + i * 70, 246, 62)


func _dessiner_fond(ci: Variant) -> void:
	var t := TraceCasino.new(1.2)
	var r := Rect2(282, 72, 716, 510)
	t.aplat(TraceCasino.pave(r.grow(9), 40, 10), Color("a8671a"))
	t.degrade(TraceCasino.pave(r.grow(6), 38, 10), Color("7a4a14"), Color("ffd98a"), r.get_center())
	t.degrade(TraceCasino.pave(r, 34, 10), Color("160822"), Color("43205f"), r.get_center() - Vector2(0, 60))
	t.contour(TraceCasino.pave(r.grow(-9), 28, 10), 1.6, Color("e0b45a", 0.45))
	var filigrane := TraceCasino.new(0.0)
	filigrane.ajouter(DessinCasino.trace("papillon_or"))
	t.plume = 0.0
	t.ajouter(filigrane, Transform2D(0.0, Vector2(420, 420), 0.0, Vector2(640, 320)), Color(1, 1, 1, 0.05))
	ci.draw_mesh(t.maillage(), null)


func _dessiner(ci: Variant) -> void:
	if jeu == null:
		_dessiner_salon(ci)
		return
	_dessiner_joueurs(ci)
	_dessiner_piles(ci)
	if not jeu.finie():
		_dessiner_ennemi(ci)
	for v in _jouees:
		_poser(ci, v)
	if _mon_tour() and not choix.is_empty() and jeu.phase == REGLES.JOUER:
		_dessiner_apercu(ci)
	for v in _main:
		var dehors := jeu.phase in [REGLES.JOUER, REGLES.DEFAUSSER] and _mon_tour()
		_poser(ci, v, Color.WHITE if dehors else Color(0.72, 0.68, 0.8))
		if choix.has(v.carte):
			var cadre := ThemeLife.cadre(Color(1, 0.9, 0.5, 0.10), 9, 3, 0.0)
			var h := v.largeur * 1.42
			ci.draw_style_box(cadre, Rect2(v.pos - Vector2(v.largeur, h) * 0.5 - Vector2(2, 2), Vector2(v.largeur, h) + Vector2(4, 4)))
	for v in _partants:
		if v.attente <= 0.0 or v.alpha > 0.0:
			_poser(ci, v)
	if jeu.finie():
		_dessiner_fin(ci)


func _poser(ci: Variant, v: Visuel, teinte := Color.WHITE) -> void:
	if v.attente > 0.0 and v.largeur <= 44.0:
		return
	DessinRegicide.carte(ci, v.pos, v.largeur, v.carte, 1.0, v.angle, Color(teinte, v.alpha))


func _texte_gauche(ci: Variant, texte: String, p: Vector2, taille: int, couleur: Color) -> float:
	var police := ThemeLife.police_grasse()
	ci.draw_string(police, p + Vector2(0, (police.get_ascent(taille) - police.get_descent(taille)) * 0.5), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


func _dessiner_joueurs(ci: Variant) -> void:
	var places := _places()
	for i in jeu.nombre():
		var r := _jeton_place(i)
		var actif := jeu.tour == i and not jeu.finie()
		ci.draw_style_box(ThemeLife.cadre(Color("5b2d8a") if actif else Color(0.12, 0.05, 0.2, 0.88), 18, 3 if actif else 1, 0.0), r)
		var c := r.position + Vector2(32, 31)
		var teinte: Color = COULEURS_PLACES[i]
		ci.draw_circle(c, 20.0 + (sin(_horloge * 5.0) * 1.5 if actif else 0.0), teinte)
		DessinCasino.texte(ci, jeu.noms[i].left(1).to_upper(), c, 22, ThemeLife.BLANC, Color(DessinCasino.ENCRE, 0.6))
		_texte_gauche(ci, _court(jeu.noms[i], 168, 19), r.position + Vector2(62, 21), 19, ThemeLife.OR_CLAIR if i == _place else ThemeLife.BLANC)
		var note := REGLES.pluriel(jeu.mains[i].size(), "carte")
		if i == _place:
			note += " · vous"
		elif i < places.size() and not places[i]["allie"] and not places[i]["present"]:
			note += " · un allié joue"
		_texte_gauche(ci, note, r.position + Vector2(62, 44), 15, Color("cdb7e6"))
		if _bulles.has(i):
			var u: float = _bulles[i][1]
			var a := clampf(minf(u * 8.0, (2.4 - u) * 3.0), 0.0, 1.0)
			var b := Rect2(r.end.x - 12, r.position.y + 8 - a * 4.0, 130, 42)
			ci.draw_style_box(ThemeLife.cadre(Color(1, 0.97, 0.9, a), 16, 0, 0.0), b)
			DessinCasino.texte(ci, _bulles[i][0], b.get_center(), 19, Color(DessinCasino.ENCRE, a))


func _court(texte: String, largeur: float, taille: int) -> String:
	var police := ThemeLife.police_grasse()
	var t := texte
	while t.length() > 3 and police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
		t = t.left(-2) + "…" if not t.ends_with("…") else t.left(-2) + "…"
	return t


func _dessiner_piles(ci: Variant) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color(0.12, 0.05, 0.2, 0.88), 18, 1, 0.0), Rect2(1006, 240, 250, 262))
	for e: Array in [[CHATEAU, "Château", jeu.chateau.size()], [TAVERNE, "Taverne", jeu.taverne.size()], [DEFAUSSE, "Défausse", jeu.defausse.size()]]:
		var p: Vector2 = e[0]
		var n: int = e[2]
		if n == 0:
			ci.draw_style_box(ThemeLife.cadre(Color(0, 0, 0, 0.25), 6, 1, 0.0), Rect2(p - Vector2(31, 44), Vector2(62, 88)))
		for i in mini(3, ceili(n / 6.0)):
			DessinCasino.carte(ci, p - Vector2(0, i * 3), 62, 0, -1.0, 0.0, Color.WHITE if e[1] != "Défausse" else Color(0.75, 0.7, 0.75))
		if n > 0:
			DessinCasino.texte(ci, str(n), p - Vector2(0, 4), 28, ThemeLife.BLANC, DessinCasino.ENCRE, false, 9)
		DessinCasino.texte(ci, e[1], p + Vector2(0, 62), 16, Color("e9dcff"))


func _dessiner_ennemi(ci: Variant) -> void:
	if _ennemi == null:
		return
	var tremble := Vector2(sin(_horloge * 70.0), cos(_horloge * 57.0)) * _choc * 8.0
	var garde := _ennemi.pos
	_ennemi.pos += tremble
	_poser(ci, _ennemi, Color(1, 1, 1).lerp(Color(1.0, 0.55, 0.55), _choc * 0.8))
	_ennemi.pos = garde
	var e := jeu.etat_ennemi()
	var x := 576.0
	DessinCasino.texte(ci, REGLES.nom_carte(_ennemi.carte), Vector2(x + 196, 110), 28, ThemeLife.OR_CLAIR, Color.TRANSPARENT, true)
	# Points de vie.
	var barre := Rect2(x, 136, 392, 32)
	ci.draw_style_box(ThemeLife.cadre(Color(0.05, 0.01, 0.08, 0.95), 16, 2, 0.0), barre)
	var part := clampf(_vie / float(e["vie"]), 0.0, 1.0)
	if part > 0.04:
		var plein := StyleBoxFlat.new()
		plein.bg_color = Color("c2254a").lerp(Color("ff6a5c"), _choc)
		plein.set_corner_radius_all(12)
		ci.draw_style_box(plein, Rect2(barre.position + Vector2(4, 4), Vector2((barre.size.x - 8) * part, 24)))
	DessinCasino.texte(ci, "%d / %d" % [e["reste"], e["vie"]], barre.get_center(), 20, ThemeLife.BLANC, DessinCasino.ENCRE)
	# Attaque et immunité.
	for k in 2:
		ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.03, 0.16, 0.8), 14, 1, 0.0), Rect2(x + k * 200, 182, 192, 78))
	DessinCasino.texte(ci, "Attaque", Vector2(x + 96, 199), 16, Color("cdb7e6"))
	DessinCasino.texte(ci, str(e["attaque"]), Vector2(x + 96, 226), 34, Color("ff9a8a") if e["attaque"] > 0 else Color("8ff0a8"))
	if e["bouclier"] > 0:
		DessinCasino.texte(ci, "%d moins %d de bouclier" % [e["attaque_base"], e["bouclier"]], Vector2(x + 96, 249), 14, Color("c3adff"))
	DessinCasino.texte(ci, "Immunité", Vector2(x + 296, 199), 16, Color("cdb7e6"))
	if e["immunite"] < 0:
		DessinCasino.texte(ci, "Levée", Vector2(x + 296, 230), 24, Color("8ff0a8"))
	else:
		DessinRegicide.symbole(ci, e["famille"], Vector2(x + 252, 230), 32)
		_texte_gauche(ci, REGLES.NOMS_FAMILLES[e["famille"]], Vector2(x + 276, 230), 22, DessinRegicide.COULEURS[e["famille"]][0])
		if e["famille"] == REGLES.PIQUE and int(jeu.ennemi["piques"]) > 0:
			DessinCasino.texte(ci, "%d en attente du Bouffon" % jeu.ennemi["piques"], Vector2(x + 296, 251), 13, Color("c3adff"))
	DessinCasino.texte(ci, "%d sur 12 vaincus" % jeu.vaincus, Vector2(x + 196, 280), 16, Color("cdb7e6"))


## Ce que donnerait le coup choisi, en une rangée de pastilles.
func _dessiner_apercu(ci: Variant) -> void:
	var a := jeu.apercu(choix)
	if a.has("erreur"):
		DessinCasino.texte(ci, a["erreur"], Vector2(640, 420), 17, Color("ffb3bd"))
		return
	var pastilles := []        # [texte, famille ou -1, couleur]
	if a["bouffon"]:
		pastilles.append(["Lève l'immunité, puis vous choisissez qui joue", -1, ThemeLife.OR_CLAIR])
	else:
		pastilles.append([REGLES.pluriel(a["degats"], "dégât"), -1, Color("ffb08f")])
		for p: Dictionary in a["pouvoirs"]:
			var quoi: String = ["Soin %d", "Pioche %d", "Double", "Bouclier %d"][p["famille"]]
			if "%d" in quoi:
				quoi = quoi % p["valeur"]
			pastilles.append([quoi + (" bloqué" if p["bloque"] else ""), p["famille"], Color("9a8aa8") if p["bloque"] else ThemeLife.BLANC])
		if a["fatal"]:
			pastilles.append(["Pile ! Il se rallie" if a["pile"] else "Coup fatal", -1, ThemeLife.OR_CLAIR])
		else:
			var reste := REGLES.total(jeu.mains[_place].filter(func(c: int) -> bool: return not choix.has(c)))
			pastilles.append(["Riposte %d%s" % [a["riposte"], " : danger !" if a["riposte"] > reste else ""], -1, Color("ff8f9f") if a["riposte"] > reste else Color("cdb7e6")])
	var police := ThemeLife.police_grasse()
	var largeurs := []
	var total := -8.0
	for p: Array in pastilles:
		var l := police.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22.0 + (20.0 if p[1] >= 0 else 0.0)
		largeurs.append(l)
		total += l + 8.0
	var x := 640.0 - total * 0.5
	for i in pastilles.size():
		ci.draw_style_box(ThemeLife.cadre(Color(0.08, 0.02, 0.13, 0.92), 13, 1, 0.0), Rect2(x, 407, largeurs[i], 26))
		var debut := x + 11.0
		if pastilles[i][1] >= 0:
			DessinRegicide.symbole(ci, pastilles[i][1], Vector2(debut + 7, 420), 17)
			debut += 20.0
		_texte_gauche(ci, pastilles[i][0], Vector2(debut, 420), 16, pastilles[i][2])
		x += largeurs[i] + 8.0


func _dessiner_salon(ci: Variant) -> void:
	var places := _places()
	DessinRegicide.poser(ci, "couronne", Vector2(640, 182), 92)
	for i in REGLES.PLACES:
		var c := _siege(i)
		var libre := i >= places.size()
		ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.03, 0.16, 0.5 if libre else 0.9), 22, 1 if libre else 3, 0.0), Rect2(c - Vector2(76, 66), Vector2(152, 168)))
		ci.draw_circle(c, 40.0, Color(1, 1, 1, 0.07) if libre else COULEURS_PLACES[i])
		if libre:
			DessinCasino.texte(ci, "?", c, 40, Color(1, 1, 1, 0.3))
			DessinCasino.texte(ci, "Place libre", c + Vector2(0, 66), 17, Color("cdb7e6", 0.7))
			continue
		DessinCasino.texte(ci, (places[i]["nom"] as String).left(1).to_upper(), c, 42, ThemeLife.BLANC, Color(DessinCasino.ENCRE, 0.6))
		DessinCasino.texte(ci, _court(places[i]["nom"], 136, 18), c + Vector2(0, 62), 18, ThemeLife.BLANC)
		DessinCasino.texte(ci, "Allié" if places[i]["allie"] else ("Vous" if i == _place else "Joueur"), c + Vector2(0, 86), 15, ThemeLife.OR_CLAIR if i == _place else Color("cdb7e6"))


func _dessiner_fin(ci: Variant) -> void:
	var gagne := jeu.phase == REGLES.GAGNE
	ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.03, 0.17, 0.96), 28, 3, 0.0), Rect2(380, 96, 520, 310))
	DessinRegicide.poser(ci, "couronne", Vector2(640, 142), 78, Color.WHITE if gagne else Color(0.5, 0.45, 0.55))
	DessinCasino.texte(ci, "Victoire !" if gagne else "Défaite", Vector2(640, 196), 46, ThemeLife.OR_CLAIR if gagne else Color("e9d8f5"), Color.TRANSPARENT, true)
	DessinCasino.texte(ci, "Le dernier Roi est tombé." if gagne else "%d sur 12 vaincus." % jeu.vaincus, Vector2(640, 238), 22, ThemeLife.BLANC)
	var medaille := jeu.medaille()
	if medaille != "":
		DessinCasino.texte(ci, "Médaille %s%s" % ["d'" if medaille != "bronze" else "de ", medaille], Vector2(640, 266), 20, ThemeLife.OR_CLAIR)
	var pieces := TableRegicide.recompense(table.vue["jeu"])
	if _place >= 0 and pieces > 0:
		DessinCasino.poser(ci, "piece", Vector2(598, 294), 30)
		_texte_gauche(ci, "+%d" % pieces, Vector2(622, 294), 24, ThemeLife.OR_CLAIR)
	if not _boutons["rejouer"].visible and _place >= 0:
		DessinCasino.texte(ci, "%s peut relancer une bataille" % _nom_maitre(), Vector2(640, 350), 18, Color("cdb7e6"))


# ---------------------------------------------------------------- les règles

func _montrer_regles() -> void:
	if _regles:
		return
	_regles = Control.new()
	_regles.size = TAILLE
	_regles.mouse_filter = Control.MOUSE_FILTER_STOP
	var panneau := ToileCasino.new(func(ci: Variant) -> void:
		ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.04, 0.17, 0.985), 26, 3, 0.0), Rect2(190, 24, 900, 596)))
	panneau.size = TAILLE
	_regles.add_child(panneau)
	var texte := RichTextLabel.new()
	texte.bbcode_enabled = true
	texte.position = Vector2(226, 48)
	texte.size = Vector2(828, 478)
	texte.add_theme_font_size_override("normal_font_size", 20)
	texte.add_theme_font_size_override("bold_font_size", 20)
	texte.add_theme_font_override("normal_font", ThemeLife.police())
	texte.add_theme_font_override("bold_font", ThemeLife.police_grasse())
	texte.add_theme_color_override("default_color", ThemeLife.BLANC)
	texte.text = TEXTE_REGLES
	_regles.add_child(texte)
	scene.add_child(_regles)
	var b := bouton("J'ai compris", Rect2(520, 540, 240, 62), fermer, true, 24)
	b.reparent(_regles)


const TEXTE_REGLES := """[color=#ffe6a3][font_size=28]Les règles de Régicide[/font_size][/color]
Un jeu [b]coopératif[/b] de 1 à 4 joueurs. Ensemble, renversez les 12 souverains corrompus du château. Vous gagnez ou perdez tous ensemble.

[color=#ffe6a3][b]Le matériel[/b][/color]
[b]Le Château[/b] : les 12 figures, ennemis à abattre. On affronte d'abord les 4 Valets, puis les 4 Dames, puis les 4 Rois (mélangés à l'intérieur de chaque rang).
[b]La Taverne[/b] : la pioche, faite des cartes de l'As au 10 des quatre couleurs. On y ajoute 1 Bouffon à 3 joueurs, et 2 à 4 joueurs.
[b]La Défausse[/b] : les cartes utilisées.
Valet : 20 points de vie, attaque 10. Dame : 30 et 15. Roi : 40 et 20.
Taille de la main : 8 cartes seul, 7 à deux, 6 à trois, 5 à quatre.

[color=#ffe6a3][b]Le tour de jeu[/b][/color]
1. [b]Jouez[/b] une carte ou un combo de votre main contre l'ennemi, ou [b]passez[/b] (à plusieurs seulement).
2. Le [b]pouvoir[/b] de la couleur jouée s'active, sauf si l'ennemi y est immunisé.
3. La valeur des cartes s'ajoute aux [b]dégâts[/b] déjà subis. Si l'ennemi atteint ses points de vie, il est vaincu.
4. S'il survit, subissez la [b]riposte[/b] : défaussez des cartes dont la valeur totale est au moins égale à son attaque. Si c'est impossible, la partie est perdue.
Puis c'est au joueur suivant.

[color=#ffe6a3][b]Les pouvoirs[/b][/color]
[color=#ff7a96][b]Cœur, le soin[/b][/color] : la défausse est mélangée, puis autant de cartes que la valeur jouée sont glissées sous la Taverne.
[color=#ffc060][b]Carreau, la pioche[/b][/color] : on pioche autant de cartes que la valeur jouée, une par une entre les joueurs en commençant par vous. On saute les joueurs dont la main est pleine.
[color=#6fe0a4][b]Trèfle, le double[/b][/color] : les dégâts infligés sont doublés.
[color=#b79bff][b]Pique, le bouclier[/b][/color] : l'attaque de l'ennemi baisse de la valeur jouée. Les boucliers se cumulent tant que cet ennemi est en vie.
Le Cœur s'applique avant le Carreau.

[color=#ffe6a3][b]L'immunité[/b][/color]
Chaque ennemi est immunisé contre le [b]pouvoir de sa propre couleur[/b]. Le Roi de Trèfle ne subit jamais de dégâts doublés… sauf si un Bouffon a été joué contre lui.

[color=#ffe6a3][b]Combos et compagnons[/b][/color]
[b]Combo[/b] : 2 à 4 cartes de même valeur, si leur total ne dépasse pas 10 (deux 5, trois 3, quatre 2…). La valeur totale compte pour les dégâts et pour chaque pouvoir.
[b]As, le compagnon animal[/b] : il vaut 1 et peut accompagner n'importe quelle autre carte, sauf un Bouffon. Les pouvoirs des deux couleurs s'activent.
En main, un Valet vaut 10, une Dame 15, un Roi 20.

[color=#ffe6a3][b]Le Bouffon[/b][/color]
Il se joue [b]seul[/b] et vaut 0. Il annule l'immunité de l'ennemi en cours (les Piques déjà joués contre un ennemi de Pique prennent alors effet). Il n'inflige pas de dégâts et l'ennemi ne riposte pas. Celui qui le joue choisit qui joue ensuite.

[color=#ffe6a3][b]Vaincre un ennemi[/b][/color]
Si les dégâts égalent [b]pile[/b] ses points de vie, il se rallie à vous : il est posé sur le dessus de la Taverne. Sinon, il part à la défausse avec toutes les cartes jouées contre lui. Le joueur qui l'a vaincu ne subit pas de riposte et rejoue aussitôt contre l'ennemi suivant.

[color=#ffe6a3][b]Passer[/b][/color]
À plusieurs, vous pouvez passer votre tour sans jouer de carte, mais vous subissez quand même la riposte. On ne peut pas passer si tous les autres joueurs viennent de le faire. Sans carte en main, vous devez passer. Si c'est impossible, la partie est perdue.

[color=#ffe6a3][b]Communication[/b][/color]
Interdit de révéler sa main ou de donner des indications précises sur ses cartes. Les [b]petits mots[/b], à gauche, sont là pour exprimer votre humeur.

[color=#ffe6a3][b]Variante solo[/b][/color]
Main de 8 cartes, pas de Bouffon dans la Taverne. Vous disposez de [b]2 Bouffons de secours[/b] : au début de votre tour ou avant d'encaisser une riposte, défaussez toute votre main et piochez 8 nouvelles cartes. On ne peut pas passer en solo.
Médailles : Or si vous gagnez sans Bouffon, Argent avec 1, Bronze avec 2.

[color=#ffe6a3][b]Victoire[/b][/color]
Abattez le dernier Roi : le royaume est libéré !"""
