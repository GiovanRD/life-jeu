class_name Carte
extends Control
## La carte du jeu, en plein écran, dessinée à partir des mêmes données que le monde (PlanLieux pour les lieux
## et la promenade, Ville pour les rues et les maisons, Relief pour les contours) : elle reste juste quand le
## monde change, et un lieu ajouté à `PlanLieux.LIEUX` y apparaît tout seul (dessin, liste, repère).
##
## On la déplace (glisser, ZQSD), on zoome (molette, deux doigts, + et -), et on touche un lieu pour y poser un
## repère, montré ensuite dans le jeu par RepereJeu. Le joueur est une flèche dorée, ses amis des points bleus.
## Le monde n'est pas mis en pause : c'est l'interface qui immobilise le joueur pendant la lecture.

signal fermee
## Le repère a changé : {nom, point (x, z), rayon (arrivée, en m)}, ou {} s'il a été retiré.
signal repere_change(repere: Dictionary)

const UNITE := 4.0                 # points du dessin du plan par mètre
const ECHELLE_MAX := 9.0           # pixels par mètre
const ECHELLE_DETAILS := 2.1       # à partir d'ici : monuments et portes
const ECHELLE_RUES := 3.4          # à partir d'ici : noms des rues
const LARGEUR_PANNEAU := 330.0
const TAP_DISTANCE := 14.0
const TAP_DUREE := 450             # ms
const RAYON_REPERE := 8.0          # m : on est arrivé (hors des lieux)

const FOND := Color("150a22")
const TERRE := Color("4a3c63")
const TERRE_BORD := Color("6d5a8c")
const BOIS := Color("3c4f4a")
const ARBRE := Color("527062")
const ARBRE_CLAIR := Color("6b8a6c")
const CITE := Color("7d6b98")
const RUE := Color("dccba8")
const PLACE := Color("efe3ee")
const MAISON := Color("5a4275")
const CHEMIN := Color("e9cf95")
const CHEMIN_BORD := Color("33254a")
const EAU := Color("5aa7d8")
const EAU_BORD := Color("a9ddf2")
const AMI := Color("8fe9ff")
const COULEURS_LIEUX := {
	"jardin": Color("c79bf0"), "lac": Color("7cc8ef"), "roue": Color("ff9ec4"), "gardiens": Color("9bd08a"),
	"bibliotheque": Color("ffb877"), "casino": Color("ffd25e"),
}

var joueur: Joueur
var chat: Node3D
var reseau: Reseau
var marges := Vector4.ZERO:
	set(valeur):
		marges = valeur
		if is_node_ready():
			_disposer()
var repere := {}

var _vue: Control
var _plan: Control
var _dessus: Control
var _titre: Label
var _conseil: Label
var _panneau: PanelContainer
var _liste: VBoxContainer
var _retirer: Button
var _bouton_fermer: BoutonRond
var _boutons_zoom: Array[BoutonRond] = []
var _lignes: Array[Dictionary] = []        # {lieu, bouton, detail} de la liste
var _elements: Array[Array] = []
var _lieux: Array[Dictionary] = []

var _centre := Vector2.ZERO                # point du monde (x, z) au milieu de la zone libre
var _centre_voulu := Vector2.ZERO
var _echelle := 1.5
var _echelle_voulue := 1.5
var _libre := Rect2(0, 0, 900, 640)        # partie de l'écran que le panneau ne couvre pas
var _limites := Rect2()
var _doigts := {}                          # index -> position
var _tap := {}                             # index -> [instant (ms), distance parcourue, départ]
var _temps := 0.0
var _apparition := 1.0                     # 0 → 1 pendant l'ouverture
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ThemeLife.theme()
	_lieux = Carte.liste_lieux()
	_elements = Carte.elements_plan()

	var fond := ColorRect.new()
	fond.color = FOND
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_vue = _couche(self)
	_vue.clip_contents = true
	_plan = Control.new()
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan.draw.connect(_dessiner_plan)
	_vue.add_child(_plan)
	_dessus = _couche(_vue)
	_dessus.draw.connect(_dessiner_dessus)

	_titre = ThemeLife.texte("Aurélia", ThemeLife.TAILLE_GRAND, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(_titre)
	add_child(_titre)
	_conseil = ThemeLife.texte("Touche un lieu pour y poser un repère.", ThemeLife.TAILLE_PETIT, Color(ThemeLife.BLANC, 0.85))
	add_child(_conseil)

	_bouton_fermer = BoutonRond.creer("retour", func() -> void: fermee.emit(), 36.0)
	add_child(_bouton_fermer)
	for b in [["plus", func() -> void: _zoomer(1.5, _libre.get_center())], ["moins", func() -> void: _zoomer(1.0 / 1.5, _libre.get_center())],
			["moi", centrer_sur_joueur]]:
		var rond := BoutonRond.creer(b[0], b[1], 32.0)
		_boutons_zoom.append(rond)
		add_child(rond)
	_construire_panneau()
	resized.connect(_disposer)
	visibility_changed.connect(func() -> void:
		set_process(visible)
		_doigts.clear()
		_tap.clear())
	set_process(visible)


func _couche(parent: Control) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(c)
	return c


func _construire_panneau() -> void:
	_panneau = PanelContainer.new()
	_panneau.add_theme_stylebox_override("panel", ThemeLife.cadre(Color(0.13, 0.06, 0.2, 0.9), 24, 3, 12.0))
	add_child(_panneau)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 8)
	_panneau.add_child(colonne)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.follow_focus = true
	colonne.add_child(defile)
	_liste = VBoxContainer.new()
	_liste.add_theme_constant_override("separation", 6)
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(_liste)
	for lieu in _lieux:
		if lieu["principal"] or lieu["id"] == "place":
			_liste.add_child(_creer_ligne(lieu))
	_retirer = ThemeLife.bouton("Retirer le repère", retirer_repere)
	_retirer.custom_minimum_size = Vector2(0, 56)
	_retirer.add_theme_font_size_override("font_size", ThemeLife.TAILLE_NORMAL)
	_retirer.visible = false
	colonne.add_child(_retirer)


## Une ligne de la liste : icône, nom, « à découvrir » et distance.
func _creer_ligne(lieu: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 60)
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # laisse défiler la liste au doigt
	for etat in ["normal", "hover", "pressed", "focus"]:
		var s := ThemeLife.cadre(Color(ThemeLife.VIOLET_VIF, 0.75 if etat in ["hover", "pressed"] else 0.35), 16, 2, 0.0)
		s.border_color = ThemeLife.OR_CLAIR if etat == "focus" else Color(ThemeLife.OR, 0.45)
		s.shadow_size = 0
		s.draw_center = etat != "focus"
		b.add_theme_stylebox_override(etat, s)
	b.pressed.connect(func() -> void:
		ThemeLife.jouer_son("ui_clic")
		basculer_repere(lieu)
		if not repere.is_empty():
			_centre_voulu = _borner(repere["point"]))
	var icone := Control.new()
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.position = Vector2(30, 30)
	icone.draw.connect(func() -> void: Carte.dessiner_icone(icone, lieu["id"], Vector2.ZERO, 19.0))
	b.add_child(icone)
	var nom := ThemeLife.texte(lieu["nom"], 18)
	nom.position = Vector2(60, 5)
	b.add_child(nom)
	var detail := ThemeLife.texte("", 15, Color(ThemeLife.OR_CLAIR, 0.85))
	detail.position = Vector2(60, 30)
	b.add_child(detail)
	_lignes.append({"lieu": lieu, "bouton": b, "detail": detail, "nom": nom})
	return b


func _disposer() -> void:
	var g := marges.x + 18.0
	var h := marges.y + 12.0
	var d := size.x - marges.z - 18.0
	var bas := size.y - marges.w - 14.0
	_titre.position = Vector2(g, h)
	_conseil.position = Vector2(g, h + 52.0)
	_bouton_fermer.position = Vector2(d - _bouton_fermer.size.x, h)
	var haut_panneau := h + _bouton_fermer.size.y + 12.0
	_panneau.position = Vector2(d - LARGEUR_PANNEAU, haut_panneau)
	_panneau.size = Vector2(LARGEUR_PANNEAU, bas - haut_panneau)
	var y := bas
	for i in range(_boutons_zoom.size() - 1, -1, -1):
		y -= _boutons_zoom[i].size.y
		_boutons_zoom[i].position = Vector2(g, y)
		y -= 12.0
	_libre = Rect2(0, 0, maxf(d - LARGEUR_PANNEAU - 10.0, 200.0), size.y)
	_calculer_limites()
	_echelle_voulue = clampf(_echelle_voulue, _echelle_min(), ECHELLE_MAX)


# ---------------------------------------------------------------- ouverture, vue

func ouvrir() -> void:
	show()
	_disposer()
	_actualiser_liste()
	_echelle_voulue = _echelle_min()
	_centre_voulu = _limites.get_center()
	_echelle = _echelle_voulue * 0.72
	_centre = _centre_voulu
	ThemeLife.jouer_son("ui_apparition")
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	modulate.a = 0.0
	_apparition = 0.0
	_tween.tween_property(self, "modulate:a", 1.0, 0.22)
	_tween.tween_property(self, "_apparition", 1.0, 0.9)
	var arrivee := _panneau.position
	_panneau.position = arrivee + Vector2(90, 0)
	_tween.tween_property(_panneau, "position", arrivee, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_process(0.0)


func fermer() -> void:
	if not visible:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_tween.tween_callback(hide)


## Ancien monde : `vrai` = la Cité de près, `faux` = tout.
func _choisir(cite: bool) -> void:
	_centre_voulu = Vector2.ZERO if cite else _limites.get_center()
	_echelle_voulue = maxf(_echelle_min(), minf(_libre.size.x, _libre.size.y) / 224.0) if cite else _echelle_min()


func centrer_sur_joueur() -> void:
	if joueur:
		_centre_voulu = _borner(Vector2(joueur.global_position.x, joueur.global_position.z))
		_echelle_voulue = maxf(_echelle_voulue, 3.0)


## Ce que la carte montre : la Cité, tous les lieux, et le joueur s'il est allé plus loin.
func _calculer_limites() -> void:
	var r := Rect2(-Ville.REMPART, -Ville.REMPART, 2.0 * Ville.REMPART, 2.0 * Ville.REMPART)
	for lieu in _lieux:
		r = r.expand((lieu["point"] as Vector2) - Vector2.ONE * float(lieu["rayon"]))
		r = r.expand((lieu["point"] as Vector2) + Vector2.ONE * float(lieu["rayon"]))
	r = r.grow(14.0)
	if joueur and joueur.is_inside_tree():
		var p := Vector2(joueur.global_position.x, joueur.global_position.z)
		if not r.has_point(p):
			r = r.expand(p - Vector2.ONE * 30.0).expand(p + Vector2.ONE * 30.0)
	_limites = r


func _echelle_min() -> float:
	return minf(_libre.size.x / _limites.size.x, _libre.size.y / _limites.size.y)


func _borner(p: Vector2) -> Vector2:
	return p.clamp(_limites.position, _limites.end)


func vers_ecran(p: Vector2) -> Vector2:
	return _libre.get_center() + (p - _centre) * _echelle


func vers_monde(e: Vector2) -> Vector2:
	return _centre + (e - _libre.get_center()) / _echelle


## Zoome en gardant sous `ancre` (point de l'écran) le même endroit du monde.
func _zoomer(facteur: float, ancre: Vector2, direct := false) -> void:
	var nouvelle := clampf(_echelle_voulue * facteur, _echelle_min(), ECHELLE_MAX)
	var ecart := ancre - _libre.get_center()
	_centre_voulu = _borner(_centre_voulu + ecart / _echelle_voulue - ecart / nouvelle)
	_echelle_voulue = nouvelle
	if direct:
		_echelle = nouvelle
		_centre = _centre_voulu


func _process(delta: float) -> void:
	_temps += delta
	var sens := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.25:
		sens += stick
	if sens != Vector2.ZERO:
		_centre_voulu = _borner(_centre_voulu + sens.limit_length(1.0) * 620.0 * delta / _echelle)
	var k := 1.0 - exp(-11.0 * delta)
	_echelle = lerpf(_echelle, _echelle_voulue, k)
	_centre = _centre.lerp(_centre_voulu, k)
	_plan.scale = Vector2.ONE * (_echelle / UNITE)
	_plan.position = vers_ecran(Vector2.ZERO)
	_dessus.queue_redraw()


# ---------------------------------------------------------------- gestes

func _sur_interface(p: Vector2) -> bool:
	for c: Control in [_panneau, _bouton_fermer] + _boutons_zoom:
		if c.get_global_rect().grow(6.0).has_point(p):
			return true
	return false


func _input(e: InputEvent) -> void:
	if not visible or modulate.a < 0.05:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if not _sur_interface(e.position):
				_doigts[e.index] = e.position
				_tap[e.index] = [Time.get_ticks_msec(), 0.0, e.position]
				if _doigts.size() > 1:
					_tap.clear()       # deux doigts : c'est un zoom, pas un appui
		else:
			_doigts.erase(e.index)
			if _tap.has(e.index):
				var t: Array = _tap[e.index]
				_tap.erase(e.index)
				if t[1] < TAP_DISTANCE and Time.get_ticks_msec() - int(t[0]) < TAP_DUREE:
					toucher(t[2])
	elif e is InputEventScreenDrag:
		_glisser(e.index, e.position)
	elif e is InputEventMouseButton and e.pressed and not _sur_interface(e.position):
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoomer(1.2, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoomer(1.0 / 1.2, e.position)
	elif e is InputEventMagnifyGesture:
		_zoomer(maxf(e.factor, 0.1), e.position)
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				_zoomer(1.25, _libre.get_center())
			KEY_MINUS, KEY_KP_SUBTRACT, KEY_6:       # « - » est sur la touche 6 d'un clavier AZERTY
				_zoomer(1.0 / 1.25, _libre.get_center())
			KEY_UP, KEY_DOWN:
				_prendre_focus()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_RIGHT_SHOULDER:
				_zoomer(1.4, _libre.get_center())
			JOY_BUTTON_LEFT_SHOULDER:
				_zoomer(1.0 / 1.4, _libre.get_center())
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
				_prendre_focus()


## Les flèches (ou la croix de la manette) parcourent la liste ; Entrée pose le repère.
func _prendre_focus() -> void:
	var actuel := get_viewport().gui_get_focus_owner()
	if not _lignes.is_empty() and (actuel == null or not is_ancestor_of(actuel)):
		(_lignes[0]["bouton"] as Button).grab_focus()
		get_viewport().set_input_as_handled()


func _glisser(index: int, p: Vector2) -> void:
	if not _doigts.has(index):
		return
	var avant: Vector2 = _doigts[index]
	_doigts[index] = p
	if _tap.has(index):
		_tap[index][1] += p.distance_to(avant)
		if _tap[index][1] < TAP_DISTANCE:
			return
		avant = _tap[index][2] if _tap[index].size() == 3 else avant
		_tap[index].append(true)       # le départ n'est rattrapé qu'une fois
	if _doigts.size() >= 2:
		var autre := p
		for i: int in _doigts:
			if i != index:
				autre = _doigts[i]
		var milieu := (p + autre) * 0.5
		_zoomer(clampf(maxf(p.distance_to(autre), 30.0) / maxf(avant.distance_to(autre), 30.0), 0.6, 1.6), milieu, true)
		_centre_voulu = _borner(_centre_voulu - (p - avant) * 0.5 / _echelle_voulue)
	else:
		_centre_voulu = _borner(_centre_voulu - (p - avant) / _echelle_voulue)
	_centre = _centre_voulu


## Un appui sur la carte : pose le repère sur le lieu touché (ou à cet endroit), ou retire celui qui y est.
func toucher(ou: Vector2) -> void:
	ThemeLife.jouer_son("ui_clic")
	if not repere.is_empty() and repere.get("id", "") == "" and vers_ecran(repere["point"]).distance_to(ou) < 34.0:
		retirer_repere()
		return
	var lieu := _lieu_a(ou)
	if lieu.is_empty():
		var p := _borner(vers_monde(ou))
		lieu = {"id": "", "nom": "Repère", "point": p, "rayon": RAYON_REPERE, "principal": false}
	basculer_repere(lieu)


func _lieu_a(ou: Vector2) -> Dictionary:
	var trouve := {}
	var mieux := INF
	for lieu in _lieux:
		if not lieu["principal"] and _echelle < ECHELLE_DETAILS and lieu["id"] != "place":
			continue
		var d := vers_ecran(lieu["point"]).distance_to(ou)
		var portee := maxf(46.0, float(lieu["rayon"]) * _echelle * 0.8) if lieu["principal"] else 34.0
		if d < portee and d < mieux:
			mieux = d
			trouve = lieu
	return trouve


# ---------------------------------------------------------------- repère

func basculer_repere(lieu: Dictionary) -> void:
	if not repere.is_empty() and repere["id"] == lieu["id"] and lieu["id"] != "":
		retirer_repere()
	else:
		repere = lieu.duplicate()
		_repere_change()


func retirer_repere() -> void:
	if not repere.is_empty():
		repere = {}
		_repere_change()


func _repere_change() -> void:
	_actualiser_liste()
	repere_change.emit(repere)


func _actualiser_liste() -> void:
	_retirer.visible = not repere.is_empty()
	_conseil.text = "Repère : %s. Suis la flèche dorée dans le jeu." % repere["nom"] if not repere.is_empty() and repere["id"] != "" \
			else ("Repère posé. Suis la flèche dorée dans le jeu." if not repere.is_empty() else "Touche un lieu pour y poser un repère.")
	_conseil.reset_size()
	var moi := Vector2(joueur.global_position.x, joueur.global_position.z) if joueur and joueur.is_inside_tree() else Vector2.ZERO
	for ligne in _lignes:
		var lieu: Dictionary = ligne["lieu"]
		var d := moi.distance_to(lieu["point"])
		var texte := "Tu es ici" if d < float(lieu["rayon"]) else "%d m" % (roundi(d / 10.0) * 10)
		if lieu["principal"] and Monnaie.instance and not Monnaie.lieu_connu(lieu["id"]):
			texte = "À découvrir  ·  " + texte
		if not repere.is_empty() and repere["id"] == lieu["id"]:
			texte = "Repère  ·  " + texte
		(ligne["detail"] as Label).text = texte
		(ligne["nom"] as Label).add_theme_color_override("font_color",
				ThemeLife.OR_CLAIR if not repere.is_empty() and repere["id"] == lieu["id"] else ThemeLife.BLANC)


# ---------------------------------------------------------------- données

## Tous les endroits où l'on peut poser un repère : les lieux du plan, puis les monuments de la Cité.
static func liste_lieux() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for id: String in PlanLieux.LIEUX:
		var l: Dictionary = PlanLieux.LIEUX[id]
		liste.append({"id": id, "nom": l["nom"], "point": l["centre"], "rayon": l["rayon"], "principal": true})
	for m: Array in Ville.LIEUX:
		var place: bool = m[0] == "Grande Place"
		liste.append({"id": "place" if place else m[0], "nom": m[0], "point": m[1], "rayon": 24.0 if place else RAYON_REPERE, "principal": false})
	return liste


static func couleur_lieu(id: String) -> Color:
	return COULEURS_LIEUX.get(id, ThemeLife.OR)


## Le plan, en mètres : [genre, données, couleur, largeur]. Genres : « poly » (points), « ligne » (points, largeur),
## « rond » ([centre, rayon]), « rect » (Rect2).
static func elements_plan() -> Array[Array]:
	var e: Array[Array] = []
	var terre := Relief.contour_region("cite", 140, -6.0)
	for region: String in ["foret", "jardins"]:
		e.append(["poly", Relief.contour_region(region, 90), TERRE.darkened(0.35), 0.0])
	for route: Array in [[Relief.PONT_EST, Relief.PONT_OUEST], [Relief.ESCALIER_BAS, Relief.ESCALIER_HAUT], [Relief.LUCIOLES_BAS, Relief.LUCIOLES_HAUT]]:
		e.append(["ligne", PackedVector2Array(route), TERRE.darkened(0.2), 24.0])
	e.append(["poly", terre, TERRE, 0.0])
	var bord := terre.duplicate()
	bord.append(terre[0])
	e.append(["ligne", bord, TERRE_BORD, 2.0])
	# La rivière, à l'ouest.
	var riviere := PackedVector2Array()
	for i in 41:
		var z := -330.0 + i * 16.5
		riviere.append(Vector2(Relief.riviere_x(z), z))
	e.append(["ligne", riviere, EAU_BORD.darkened(0.25), 17.0])
	e.append(["ligne", riviere, EAU.darkened(0.15), 13.0])
	_ajouter_arbres(e)

	# Les lieux : une clairière à leur couleur.
	for id: String in PlanLieux.LIEUX:
		var l: Dictionary = PlanLieux.LIEUX[id]
		e.append(["rond", [l["centre"], l["rayon"]], couleur_lieu(id).lerp(TERRE, 0.55), 0.0])
	# L'eau, d'après la même rive que le relief.
	var lac := PackedVector2Array()
	var etang := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		lac.append(PlanLieux.LAC + Vector2.from_angle(a) * PlanLieux.rayon_lac(a))
		etang.append(PlanLieux.ETANG + Vector2.from_angle(a) * PlanLieux.ETANG_RAYON * (1.0 + 0.08 * sin(3.0 * a + 0.6)))
	var ruisseau := PackedVector2Array(PlanLieux.RUISSEAU)
	e.append(["ligne", ruisseau, EAU_BORD, PlanLieux.RUISSEAU_DEMI * 2.0 + 1.6])
	for rive: PackedVector2Array in [lac, etang]:
		var contour := rive.duplicate()
		contour.append(rive[0])
		e.append(["ligne", contour, EAU_BORD, 1.8])
		e.append(["poly", rive, EAU, 0.0])
	e.append(["ligne", ruisseau, EAU, PlanLieux.RUISSEAU_DEMI * 2.0])
	e.append(["rond", [PlanLieux.ILE, PlanLieux.ILE_RAYON], ARBRE_CLAIR, 0.0])
	e.append(["rond", [PlanLieux.MARE, PlanLieux.MARE_RAYON], EAU, 0.0])

	# Routes et promenade.
	var chemins: Array[PackedVector2Array] = []
	for route: Array in Relief.ROUTES:
		chemins.append(PackedVector2Array(route))
	for troncon: Array in PlanLieux.PROMENADE:
		chemins.append(PackedVector2Array(troncon[2]))
	for passe in 2:
		for c in chemins:
			var l := PlanLieux.LARGEUR_PROMENADE + (2.4 if passe == 0 else 0.0)
			var teinte := CHEMIN_BORD if passe == 0 else CHEMIN
			e.append(["ligne", c, teinte, l])
			for p in c:        # joints ronds
				e.append(["rond", [p, l * 0.5], teinte, 0.0])
	_ajouter_cite(e)
	return e


static func _ajouter_arbres(e: Array[Array]) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 12
	var pas := 15.0
	var n := int(440.0 / pas)
	for i in n:
		for j in n:
			var p := Vector2(-220.0 + (i + hasard.randf()) * pas, -220.0 + (j + hasard.randf()) * pas)
			var r := hasard.randf_range(2.6, 4.6)
			var garde := hasard.randf()
			if maxf(absf(p.x), absf(p.y)) < 108.0 or p.length() > 205.0:
				continue
			var bois := PlanLieux.dans_bois(p)
			if (not bois and garde > 0.35) or PlanLieux.occupe(p, 3.0) or Relief.distance_routes(p.x, p.y) < 9.0:
				continue
			e.append(["rond", [p, r], BOIS if bois else ARBRE, 0.0])
			e.append(["rond", [p - Vector2(r, r) * 0.22, r * 0.62], ARBRE if bois else ARBRE_CLAIR, 0.0])


static func _ajouter_cite(e: Array[Array]) -> void:
	var r := Ville.REMPART
	e.append(["rect", Rect2(-r, -r, 2.0 * r, 2.0 * r), CITE, 0.0])
	for rue: Array in Ville.RUES:
		e.append(["rect", Ville._rect_rue(rue), RUE, 0.0])
	e.append(["rect", Ville.JARDIN, ARBRE, 0.0])
	for k in 9:
		var p := Ville.JARDIN.position + Vector2(6.0 + (k % 3) * 10.0, 7.0 + floorf(k / 3.0) * 15.0)
		e.append(["rond", [p, 3.4], Color("f2a7cf"), 0.0])
	for maison in Ville.plan_maisons:
		e.append(["rect", maison, MAISON, 0.0])
	# Grande Place, terrasse du monument, fontaine.
	e.append(["rect", Rect2(-42, -78, 84, 46), PLACE.darkened(0.16), 0.0])
	e.append(["rect", Rect2(-36.5, -34, 73, 68), PLACE, 0.0])
	e.append(["rond", [Vector2(0, -8), 8.2], ThemeLife.OR, 0.0])
	e.append(["rond", [Vector2(0, -8), 6.7], EAU, 0.0])
	e.append(["rect", Rect2(-17, 76, 34, 18), Color("8b63b5"), 0.0])
	e.append(["rond", [Vector2(Ville.TOUR.x, Ville.TOUR.z), 7.0], Color("8b63b5"), 0.0])
	# Remparts, ouverts aux deux portes.
	var demi := Ville.LARGEUR_PORTE * 0.5
	var mur := ThemeLife.OR.darkened(0.12)
	for passe in 2:
		var l := 5.6 if passe == 0 else 3.2
		var teinte := CHEMIN_BORD if passe == 0 else mur
		e.append(["ligne", PackedVector2Array([Vector2(r, Ville.PORTE_EST.y - demi), Vector2(r, -r), Vector2(-r, -r), Vector2(-r, Ville.PORTE.y - demi)]), teinte, l])
		e.append(["ligne", PackedVector2Array([Vector2(r, Ville.PORTE_EST.y + demi), Vector2(r, r), Vector2(-r, r), Vector2(-r, Ville.PORTE.y + demi)]), teinte, l])
		var plus := 1.2 if passe == 0 else 0.0
		for p: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r), Vector2(0, -r), Vector2(0, r)]:
			e.append(["rond", [p, 4.8 + plus], teinte, 0.0])
		for porte: Vector2 in [Ville.PORTE, Ville.PORTE_EST]:
			for s: float in [-1.0, 1.0]:
				e.append(["rect", Rect2(porte.x - 3.5, porte.y + s * (demi + 3.0) - 3.0, 7, 6).grow(plus), teinte, 0.0])


# ---------------------------------------------------------------- dessin

## Le plan ne change pas : il est dessiné une fois, puis seulement déplacé et agrandi.
func _dessiner_plan() -> void:
	var transfo := Transform2D(0.0, Vector2.ONE * UNITE, 0.0, Vector2.ZERO)
	for e in _elements:
		match e[0]:
			"poly":
				_plan.draw_colored_polygon(transfo * (e[1] as PackedVector2Array), e[2])
			"ligne":
				_plan.draw_polyline(transfo * (e[1] as PackedVector2Array), e[2], float(e[3]) * UNITE, true)
			"rond":
				_plan.draw_circle((e[1][0] as Vector2) * UNITE, float(e[1][1]) * UNITE, e[2])
			"rect":
				_plan.draw_rect(transfo * (e[1] as Rect2), e[2])
	ThemeLife.dessiner_papillon(_plan, Vector2(0, -58) * UNITE, 24.0 * UNITE, Color("b987e8"), 1.0, Color("4b2a70"))


## Icônes, noms, repère, boussole et joueurs : toujours à la même taille à l'écran.
func _dessiner_dessus() -> void:
	if joueur == null or not joueur.is_inside_tree():
		return
	var details := smoothstep(ECHELLE_DETAILS - 0.25, ECHELLE_DETAILS + 0.1, _echelle)
	var rues := smoothstep(ECHELLE_RUES - 0.3, ECHELLE_RUES + 0.1, _echelle)
	if rues > 0.0:
		for rue: Array in Ville.RUES:
			var a: Vector2 = rue[1]
			var b: Vector2 = rue[2]
			var vertical := absf(b.y - a.y) > absf(b.x - a.x)
			var c := (a + b) * 0.5 + (Vector2(-26, 0) if rue[0] in ["Rue des Glycines", "Boulevard du Sud", "Boulevard du Nord"] else Vector2.ZERO)
			_ecrire(rue[0], vers_ecran(c), 14, Color(ThemeLife.BLANC, rues), PI * 0.5 if vertical else 0.0)
	if details < 1.0:
		_ecrire("Cité de la", vers_ecran(Vector2(0, 14)), 19, Color(ThemeLife.BLANC, 1.0 - details), 0.0, true)
		_ecrire("Chrysalide", vers_ecran(Vector2(0, 14)) + Vector2(0, 21), 19, Color(ThemeLife.BLANC, 1.0 - details), 0.0, true)
	var rang := 0
	for lieu in _lieux:
		var e := vers_ecran(lieu["point"])
		if lieu["principal"]:
			var k := _arrivee(0.12 + 0.06 * rang)
			rang += 1
			if k <= 0.0:
				continue
			var r := 25.0 * k * (1.0 + 0.1 * clampf(_echelle / 4.0, 0.0, 1.0))
			Carte.dessiner_icone(_dessus, lieu["id"], e, r)
			var connu: bool = Monnaie.instance == null or Monnaie.lieu_connu(lieu["id"])
			if not connu:
				_dessus.draw_circle(e + Vector2(r * 0.8, -r * 0.8), 8.0 + sin(_temps * 4.0), Color("ff7ad9"))
				_dessus.draw_arc(e + Vector2(r * 0.8, -r * 0.8), 8.0 + sin(_temps * 4.0), 0, TAU, 20, Color.WHITE, 2.0, true)
			var y := r + 16.0
			for morceau in Carte.couper(lieu["nom"]):
				_ecrire(morceau, e + Vector2(0, y), 17, Color(ThemeLife.BLANC, minf(k, 1.0)), 0.0, true)
				y += 19.0
		elif details > 0.0:
			_dessus.draw_circle(e, 6.0, Color(ThemeLife.VIOLET_NUIT, details))
			_dessus.draw_circle(e, 4.0, Color(ThemeLife.OR_CLAIR, details))
			_ecrire(lieu["nom"], e + Vector2(0, 19), 16, Color(ThemeLife.OR_CLAIR, details), 0.0, true)
	_dessiner_joueurs()
	if not repere.is_empty():
		var saut := absf(sin(_temps * 3.0)) * 5.0
		Carte.dessiner_epingle(_dessus, vers_ecran(repere["point"]) - Vector2(0, saut + (22.0 if repere["principal"] else 0.0)), 1.0)
	# Boussole : le nord est en haut.
	var n := Vector2(marges.x + 50.0, marges.y + 138.0)
	_dessus.draw_circle(n, 25.0, ThemeLife.VIOLET)
	_dessus.draw_arc(n, 25.0, 0, TAU, 40, ThemeLife.OR, 2.0, true)
	_dessus.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -8), n + Vector2(6, 8), n + Vector2(-6, 8)]), Color("ff7ad9"))
	_dessus.draw_colored_polygon(PackedVector2Array([n + Vector2(0, 22), n + Vector2(6, 8), n + Vector2(-6, 8)]), Color(ThemeLife.BLANC, 0.7))
	_ecrire("N", n + Vector2(0, -15), 14, ThemeLife.OR_CLAIR)


func _dessiner_joueurs() -> void:
	if chat and chat.is_inside_tree() and chat.visible:
		_dessus.draw_circle(vers_ecran(Vector2(chat.global_position.x, chat.global_position.z)), 4.5, Color("ff8fc8"))
	if reseau and reseau.en_ligne():
		for n in reseau.get_parent().get_children():
			var ami := n as JoueurDistant
			if ami == null or not ami.visible or ami.is_queued_for_deletion():
				continue
			var ou := vers_ecran(Vector2(ami.global_position.x, ami.global_position.z))
			_dessus.draw_circle(ou, 10.0, ThemeLife.VIOLET_NUIT)
			_dessus.draw_circle(ou, 7.5, AMI)
			_ecrire(ami.pseudo, ou + Vector2(0, -20), 16, AMI, 0.0, true)
	var e := vers_ecran(Vector2(joueur.global_position.x, joueur.global_position.z))
	var regard := joueur.regard()
	var avant := Vector2(regard.x, regard.z).normalized()
	var cote := avant.orthogonal()
	var taille := 17.0 * maxf(_arrivee(0.35), 0.01)
	var onde := fmod(_temps * 0.7, 1.0)
	_dessus.draw_circle(e, taille * (1.0 + onde * 1.4), Color(ThemeLife.OR_CLAIR, 0.35 * (1.0 - onde)))
	var fleche := PackedVector2Array([e + avant * taille, e - avant * taille * 0.75 + cote * taille * 0.72,
			e - avant * taille * 0.35, e - avant * taille * 0.75 - cote * taille * 0.72])
	_dessus.draw_colored_polygon(fleche, Color("fff0b8"))
	fleche.append(fleche[0])
	_dessus.draw_polyline(fleche, Color("7a2fb0"), 3.0, true)


## Rebond d'apparition (0 → 1, avec un léger dépassement) d'un élément qui arrive à `debut` (0..1).
func _arrivee(debut: float) -> float:
	var u := clampf((_apparition - debut) / 0.4, 0.0, 1.0)
	var v := u - 1.0
	return 1.0 + 2.7 * v * v * v + 1.7 * v * v


func _ecrire(texte: String, centre: Vector2, taille: int, couleur: Color, angle := 0.0, fort := false) -> void:
	if couleur.a <= 0.01:
		return
	var police := ThemeLife.police_grasse() if fort else ThemeLife.police()
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var p := Vector2(-largeur * 0.5, taille * 0.35)
	_dessus.draw_set_transform(centre, angle)
	_dessus.draw_string_outline(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 6, Color(ThemeLife.CONTOUR, 0.9 * couleur.a))
	_dessus.draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
	_dessus.draw_set_transform(Vector2.ZERO)


## Coupe un nom en deux lignes équilibrées, pour que les lieux voisins ne se chevauchent pas.
static func couper(nom: String) -> PackedStringArray:
	if nom.length() <= 14:
		return PackedStringArray([nom])
	var mieux := -1
	for i in nom.length():
		if nom[i] == " " and (mieux == -1 or absi(i * 2 - nom.length()) < absi(mieux * 2 - nom.length())):
			mieux = i
	return PackedStringArray([nom]) if mieux == -1 else PackedStringArray([nom.left(mieux), nom.substr(mieux + 1)])


## Épingle dorée au papillon, la pointe en `pointe`.
static func dessiner_epingle(ci: CanvasItem, pointe: Vector2, echelle: float) -> void:
	var c := pointe - Vector2(0, 30.0 * echelle)
	var r := 16.0 * echelle
	ci.draw_colored_polygon(PackedVector2Array([pointe, c + Vector2(r * 0.8, r * 0.5), c + Vector2(-r * 0.8, r * 0.5)]), ThemeLife.OR)
	ci.draw_circle(c, r, ThemeLife.OR)
	ci.draw_circle(c, r * 0.8, ThemeLife.VIOLET_NUIT)
	ThemeLife.dessiner_papillon(ci, c, r * 0.6, ThemeLife.OR_CLAIR)


## Le médaillon d'un lieu. Un lieu sans dessin à lui a un papillon.
static func dessiner_icone(ci: CanvasItem, id: String, c: Vector2, r: float) -> void:
	if r < 1.0:
		return
	var teinte := couleur_lieu(id)
	ci.draw_circle(c + Vector2(0, 3), r + 1.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, r, ThemeLife.VIOLET_NUIT)
	ci.draw_circle(c, r * 0.86, Color("3a1c58"))
	ci.draw_arc(c, r * 0.94, 0, TAU, 40, ThemeLife.OR, maxf(1.5, r * 0.1), true)
	var s := r * 0.55
	var t := maxf(1.5, r * 0.11)
	match id:
		"jardin":       # une fleur de glycine
			for k in 5:
				ci.draw_circle(c + Vector2.from_angle(-PI / 2 + TAU * k / 5.0) * s * 0.58, s * 0.42, teinte)
			ci.draw_circle(c, s * 0.34, ThemeLife.OR_CLAIR)
		"lac":          # des vagues
			for k in 3:
				var vague := PackedVector2Array()
				for i in 13:
					vague.append(c + Vector2(lerpf(-s, s, i / 12.0), (k - 1) * s * 0.6 + sin(i / 12.0 * TAU * 1.5) * s * 0.17))
				ci.draw_polyline(vague, teinte, t, true)
		"roue":         # la grande roue
			ci.draw_arc(c, s * 0.8, 0, TAU, 32, teinte, t, true)
			for k in 4:
				var d := Vector2.from_angle(PI * k / 4.0) * s * 0.8
				ci.draw_line(c - d, c + d, Color(teinte, 0.8), t * 0.6, true)
			for k in 8:
				ci.draw_circle(c + Vector2.from_angle(TAU * k / 8.0) * s * 0.8, s * 0.17, ThemeLife.OR_CLAIR)
		"gardiens":     # un sapin
			ci.draw_rect(Rect2(c + Vector2(-s * 0.12, s * 0.5), Vector2(s * 0.24, s * 0.45)), ThemeLife.OR)
			for k in 2:
				var y := c.y + s * (0.6 - 0.65 * k)
				var l := s * (0.8 - 0.2 * k)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x, y - s * 0.95), Vector2(c.x + l, y), Vector2(c.x - l, y)]), teinte)
		"bibliotheque": # un livre ouvert
			for cote: float in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cote * s * 0.07, -s * 0.45), c + Vector2(cote * s * 0.95, -s * 0.65),
						c + Vector2(cote * s * 0.95, s * 0.4), c + Vector2(cote * s * 0.07, s * 0.65)]), teinte)
				ci.draw_line(c + Vector2(cote * s * 0.25, -s * 0.1), c + Vector2(cote * s * 0.78, -s * 0.24), Color("7a4a22"), t * 0.6, true)
				ci.draw_line(c + Vector2(cote * s * 0.25, s * 0.2), c + Vector2(cote * s * 0.78, s * 0.06), Color("7a4a22"), t * 0.6, true)
		"casino":       # un dé
			ci.draw_rect(Rect2(c - Vector2.ONE * s * 0.68, Vector2.ONE * s * 1.36), teinte)
			for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]:
				ci.draw_circle(c + p * s * 0.38, s * 0.16, Color("5b1f4a"))
		"place":        # la fontaine
			ci.draw_arc(c + Vector2(0, s * 0.1), s * 0.75, 0.15, PI - 0.15, 20, ThemeLife.OR_CLAIR, t, true)
			for k: float in [-1.0, 0.0, 1.0]:
				ci.draw_line(c + Vector2(k * s * 0.15, s * 0.3), c + Vector2(k * s * 0.5, -s * (0.75 - absf(k) * 0.3)), EAU_BORD, t, true)
		_:
			ThemeLife.dessiner_papillon(ci, c, s * 0.95, teinte)
