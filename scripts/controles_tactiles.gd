class_name ControlesTactiles
extends Control
## Commandes tactiles pour iPhone (elles marchent aussi à la souris sur PC) :
## - moitié gauche de l'écran : joystick qui apparaît sous le doigt ;
## - moitié droite : glisser pour tourner la caméra, écarter ou rapprocher deux doigts pour zoomer ;
## - sous le pouce droit : gros bouton « Attraper », avec « Élan » et « Saut » autour
##   (ils appuient sur les actions `attraper`, `elan` et `sauter`, comme le clavier) ;
## - en mode photo (ancien monde) : déclencheur, monter, descendre.
##
## Plusieurs doigts sont suivis en même temps (marcher ET regarder autour de soi).
## Sur PC (`tactile` faux), rien n'est dessiné : glisser à la souris tourne la caméra, et un clic court
## (sans glisser) appuie sur `attraper`.
## Le joystick et le regard pilotent `pilote` s'il est donné (caméra du mode photo), sinon le joueur.

signal bouton_appuye(nom: String)

const RAYON_JOYSTICK := 85.0
const RAYON_MANETTE := 38.0
const SENSIBILITE_REGARD := 0.006
const VIOLET_FOND := Color(0.13, 0.06, 0.2, 0.62)
const OR := Color("e8b44c")
const OR_CLAIR := Color("ffe6a3")
const BLANC_DOUX := Color(1, 0.97, 0.92, 0.95)
const ACTIONS := {"sauter": "sauter", "attraper": "attraper", "elan": "elan"}
const CLIC_DISTANCE := 10.0     # au-delà, c'est un glisser (regard), pas un clic
const CLIC_DUREE := 350         # ms
const CRAN_ZOOM := 1.13         # un cran de molette

var joueur: Joueur
var pilote: Object = null
## Boutons et joystick dessinés (écran tactile). Faux sur PC : la souris ne sert qu'à regarder.
var tactile := true:
	set(valeur):
		tactile = valeur
		_placer_boutons()
## Marges de sécurité (encoche de l'iPhone, barre d'accueil) : gauche, haut, droite, bas.
var marges := Vector4.ZERO:
	set(valeur):
		marges = valeur
		_placer_boutons()
## Recharge de l'élan : 1 = prêt, 0 = vient d'être utilisé (anneau autour du bouton).
var recharge_elan := 1.0:
	set(valeur):
		if absf(valeur - recharge_elan) > 0.001:
			if valeur >= 1.0 and recharge_elan < 1.0:
				_eclat["elan"] = 1.0
			recharge_elan = valeur
			queue_redraw()
## "jeu" ou "photo" : change les boutons affichés.
var mode := "jeu":
	set(valeur):
		mode = valeur
		_placer_boutons()
## Texte du bouton d'action qui apparaît selon la situation (« Jouer » près d'une table du casino,
## « Monter » près d'un cheval, « Descendre » en selle) ; "" = pas de bouton.
var texte_action := "":
	set(valeur):
		if valeur != texte_action:
			texte_action = valeur
			_placer_boutons()
## Rectangles (coordonnées écran) où les doigts sont laissés aux boutons de l'interface.
var zones_ignorees: Array[Rect2] = []

var _doigt_joystick := -1
var _centre_joystick := Vector2.ZERO
var _position_manette := Vector2.ZERO
var _doigts_regard := {}            # index du doigt -> dernière position
var _doigts_boutons := {}           # index du doigt -> nom du bouton
var _clics := {}                    # index du doigt -> [départ (ms), distance parcourue] (PC)
var _boutons := {}                  # nom -> {centre, rayon, texte}
var _enfoncement := {}              # nom -> 0..1 (animation d'appui)
var _eclat := {}                    # nom -> 0..1 (éclat quand l'élan est rechargé)
var _temps := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_placer_boutons)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placer_boutons()


func _cible() -> Object:
	return pilote if pilote else joueur


func _placer_boutons() -> void:
	var t := size - Vector2(marges.z, marges.w)
	if not tactile:
		_boutons = {}
	elif mode == "photo":
		_boutons = {
			"declencher": {"centre": Vector2(t.x - 105, t.y - 110), "rayon": 56.0, "texte": "Photo"},
			"monter": {"centre": Vector2(t.x - 225, t.y - 150), "rayon": 34.0, "texte": "Haut"},
			"descendre": {"centre": Vector2(t.x - 225, t.y - 72), "rayon": 34.0, "texte": "Bas"},
		}
	else:
		var attraper := Vector2(t.x - 104, t.y - 108)
		_boutons = {
			"attraper": {"centre": attraper, "rayon": 66.0, "texte": "Attraper"},
			"sauter": {"centre": attraper + Vector2.from_angle(deg_to_rad(196)) * 136.0, "rayon": 44.0, "texte": "Saut"},
			"elan": {"centre": attraper + Vector2.from_angle(deg_to_rad(254)) * 136.0, "rayon": 44.0, "texte": "Élan"},
		}
		if texte_action != "":
			_boutons["action"] = {"centre": attraper + Vector2(-250, -10), "rayon": 50.0, "texte": texte_action}
	# Un bouton qui apparaît pendant qu'on marche ne déplace pas le joystick sous le doigt.
	if _doigt_joystick == -1:
		_centre_joystick = _centre_joystick_repos()
		_position_manette = _centre_joystick
	queue_redraw()


func _centre_joystick_repos() -> Vector2:
	return Vector2(marges.x + 150, size.y - marges.w - 140)


func _input(evenement: InputEvent) -> void:
	if not visible:
		return
	if evenement is InputEventScreenTouch:
		if evenement.pressed:
			_doigt_pose(evenement.index, evenement.position)
		else:
			_doigt_leve(evenement.index)
	elif evenement is InputEventScreenDrag:
		_doigt_glisse(evenement.index, evenement.position, evenement.relative)
	elif evenement is InputEventMouseButton and evenement.pressed:
		if evenement.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoomer(1.0 / CRAN_ZOOM)
		elif evenement.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoomer(CRAN_ZOOM)
	elif evenement is InputEventMagnifyGesture:     # pavé tactile
		_zoomer(1.0 / maxf(evenement.factor, 0.1))


## Le zoom ne concerne que la caméra du joueur (pas le mode photo).
func _zoomer(facteur: float) -> void:
	if joueur and pilote == null:
		joueur.zoomer(facteur)


func _doigt_pose(index: int, position_doigt: Vector2) -> void:
	for zone in zones_ignorees:
		if zone.has_point(position_doigt):
			return
	# 1) Un bouton ?
	for nom: String in _boutons:
		var bouton: Dictionary = _boutons[nom]
		if position_doigt.distance_to(bouton.centre) <= bouton.rayon * 1.2:
			_doigts_boutons[index] = nom
			_appuyer(nom)
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
	# 2) Moitié gauche : joystick (écran tactile seulement).
	if tactile and position_doigt.x < size.x * 0.45 and _doigt_joystick == -1:
		_doigt_joystick = index
		_centre_joystick = position_doigt
		_position_manette = position_doigt
	# 3) Ailleurs : regard.
	else:
		_doigts_regard[index] = position_doigt
		if not tactile:
			_clics[index] = [Time.get_ticks_msec(), 0.0]
	get_viewport().set_input_as_handled()
	queue_redraw()


func _doigt_glisse(index: int, position_doigt: Vector2, deplacement: Vector2) -> void:
	if index == _doigt_joystick:
		var ecart := (position_doigt - _centre_joystick).limit_length(RAYON_JOYSTICK)
		_position_manette = _centre_joystick + ecart
		if _cible():
			_cible().direction_joystick = ecart / RAYON_JOYSTICK
		queue_redraw()
	elif _doigts_regard.has(index) and _doigts_regard.size() == 2:
		# Deux doigts : on zoome, la caméra ne tourne pas.
		var autre: Vector2
		for i: int in _doigts_regard:
			if i != index:
				autre = _doigts_regard[i]
		var avant := maxf(autre.distance_to(_doigts_regard[index]), 40.0)
		var apres := maxf(autre.distance_to(position_doigt), 40.0)
		_doigts_regard[index] = position_doigt
		_zoomer(clampf(avant / apres, 0.7, 1.4))
	elif _doigts_regard.has(index):
		_doigts_regard[index] = position_doigt
		if _clics.has(index):
			_clics[index][1] += deplacement.length()
		if _cible():
			_cible().tourner_camera(deplacement, SENSIBILITE_REGARD)
	else:
		return
	get_viewport().set_input_as_handled()


func _doigt_leve(index: int) -> void:
	if index == _doigt_joystick:
		_doigt_joystick = -1
		_centre_joystick = _centre_joystick_repos()
		_position_manette = _centre_joystick
		var c := _cible()
		if c:
			c.direction_joystick = Vector2.ZERO
	elif _doigts_boutons.has(index):
		_relacher(_doigts_boutons[index])
		_doigts_boutons.erase(index)
	if _clics.has(index):
		var clic: Array = _clics[index]
		_clics.erase(index)
		if clic[1] < CLIC_DISTANCE and Time.get_ticks_msec() - int(clic[0]) < CLIC_DUREE:
			_clic_attraper()
	_doigts_regard.erase(index)
	queue_redraw()


## Clic court à la souris : un appui bref sur « attraper » (gardé deux images physiques).
func _clic_attraper() -> void:
	Input.action_press("attraper")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("attraper")


## Oublie tous les doigts (à l'ouverture d'un menu, du mode photo…).
func relacher_tout() -> void:
	_doigt_joystick = -1
	_centre_joystick = _centre_joystick_repos()
	_position_manette = _centre_joystick
	for c in [joueur, pilote]:
		if c:
			c.direction_joystick = Vector2.ZERO
	for i in _doigts_boutons:
		_relacher(_doigts_boutons[i])
	_doigts_boutons.clear()
	_doigts_regard.clear()
	_clics.clear()
	queue_redraw()


func _appuyer(nom: String) -> void:
	_enfoncement[nom] = 1.0
	if ACTIONS.has(nom):
		Input.action_press(ACTIONS[nom])
		return
	match nom:
		"action":
			if not Interaction.agir() and joueur:
				joueur.basculer_monture()
		"monter", "descendre":
			if pilote:
				pilote.vertical = 1.0 if nom == "monter" else -1.0
		_:
			bouton_appuye.emit(nom)


func _relacher(nom: String) -> void:
	if ACTIONS.has(nom):
		Input.action_release(ACTIONS[nom])
	elif nom in ["monter", "descendre"] and pilote:
		pilote.vertical = 0.0


func _process(delta: float) -> void:
	_temps += delta
	var anime := false
	for nom in _enfoncement.keys():
		if not _doigts_boutons.values().has(nom):
			_enfoncement[nom] = move_toward(_enfoncement[nom], 0.0, delta * 6.0)
		anime = anime or _enfoncement[nom] > 0.0
	for nom in _eclat.keys():
		_eclat[nom] = move_toward(_eclat[nom], 0.0, delta * 2.5)
		anime = anime or _eclat[nom] > 0.0
	if anime or recharge_elan < 1.0 or _boutons.has("attraper"):
		queue_redraw()


func _draw() -> void:
	if not tactile:
		return
	# Joystick : socle + manette.
	var actif := _doigt_joystick != -1
	for i in 3:
		draw_circle(_centre_joystick + Vector2(0, 4), RAYON_JOYSTICK + 6 - i * 3, Color(0, 0, 0, 0.07))
	draw_circle(_centre_joystick, RAYON_JOYSTICK, Color(VIOLET_FOND, 0.7 if actif else 0.5))
	draw_arc(_centre_joystick, RAYON_JOYSTICK, 0, TAU, 64, Color(OR, 0.85), 3.0, true)
	draw_arc(_centre_joystick, RAYON_JOYSTICK - 10, 0, TAU, 64, Color(OR, 0.2), 1.5, true)
	for k in 4:
		var d := Vector2.from_angle(k * PI / 2.0)
		var p := _centre_joystick + d * (RAYON_JOYSTICK - 20)
		draw_colored_polygon(PackedVector2Array([p + d * 7, p + d.orthogonal() * 7, p - d.orthogonal() * 7]), Color(OR_CLAIR, 0.6))
	draw_circle(_position_manette + Vector2(0, 3), RAYON_MANETTE, Color(0, 0, 0, 0.25))
	draw_circle(_position_manette, RAYON_MANETTE, Color(0.85, 0.8, 0.9, 0.75))
	draw_circle(_position_manette - Vector2(8, 10), RAYON_MANETTE * 0.45, Color(1, 1, 1, 0.35))
	draw_arc(_position_manette, RAYON_MANETTE, 0, TAU, 48, OR, 2.5, true)

	# Boutons.
	var police: Font = ThemeLife.police_grasse()
	for nom: String in _boutons:
		var bouton: Dictionary = _boutons[nom]
		var e: float = _enfoncement.get(nom, 0.0)
		var r: float = bouton.rayon * (1.0 - 0.1 * e)
		var c: Vector2 = bouton.centre
		var principal := nom in ["attraper", "declencher", "action"]
		for i in 4:
			draw_circle(c + Vector2(0, 5), r + 8 - i * 3, Color(0, 0, 0, 0.07))
		var fond := VIOLET_FOND.lerp(Color(0.45, 0.22, 0.6, 0.85), e)
		if principal:
			fond = Color(0.2, 0.08, 0.3, 0.72).lerp(Color(0.6, 0.35, 0.7, 0.9), e)
		draw_circle(c, r, fond)
		if principal:
			var halo := 0.5 + 0.5 * sin(_temps * 2.4)
			draw_arc(c, r + 5, 0, TAU, 64, Color(OR, 0.15 + 0.2 * halo), 4.0, true)
		draw_arc(c, r, 0, TAU, 64, OR_CLAIR if e > 0.0 else OR, 3.5 if principal else 3.0, true)
		draw_arc(c, r - 7, 0, TAU, 64, Color(OR, 0.25), 1.5, true)
		if nom == "elan":
			_dessiner_recharge(c, r)
		_dessiner_icone(nom, c + Vector2(0, -r * 0.18), r)
		var taille_texte := 19 if principal and nom != "action" else 15
		var largeur := police.get_string_size(bouton.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte).x
		var pos := c + Vector2(-largeur / 2.0, r * 0.52)
		draw_string_outline(police, pos, bouton.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte, 5, Color(0.08, 0.02, 0.12, 0.9))
		draw_string(police, pos, bouton.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte, BLANC_DOUX)


func _dessiner_recharge(c: Vector2, r: float) -> void:
	if recharge_elan < 1.0:
		draw_circle(c, r - 2, Color(0, 0, 0, 0.35))
		draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * recharge_elan, 48, Color(OR_CLAIR, 0.9), 5.0, true)
	var eclat: float = _eclat.get("elan", 0.0)
	if eclat > 0.0:
		draw_arc(c, r + 4 + (1.0 - eclat) * 16.0, 0, TAU, 48, Color(OR_CLAIR, eclat), 4.0, true)


func _dessiner_icone(nom: String, c: Vector2, r: float) -> void:
	var o := Color(OR_CLAIR, 0.95)
	match nom:
		"attraper":
			var b := 0.7 + 0.3 * absf(sin(_temps * 4.0))
			ThemeLife.dessiner_papillon(self, c - Vector2(0, 4), r * 0.42, OR, b, Color(0.3, 0.12, 0.05))
		"action":
			# Un losange qui respire : « il y a quelque chose à faire ici ».
			var l := r * (0.3 + 0.04 * sin(_temps * 4.0))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -l * 1.25), c + Vector2(l, 0), c + Vector2(0, l * 1.25),
					c + Vector2(-l, 0)]), o)
			draw_circle(c, l * 0.32, Color(0.3, 0.12, 0.4))
		"elan":
			for k in 2:
				var x := c.x - 10 + k * 12
				draw_polyline(PackedVector2Array([Vector2(x - 6, c.y - 11), Vector2(x + 6, c.y), Vector2(x - 6, c.y + 11)]), o, 4.0, true)
		"sauter":
			draw_polyline(PackedVector2Array([c + Vector2(-12, 6), c + Vector2(0, -8), c + Vector2(12, 6)]), o, 4.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-12, -4), c + Vector2(0, -18), c + Vector2(12, -4)]), Color(o, 0.5), 3.0, true)
		"monter":
			draw_polyline(PackedVector2Array([c + Vector2(-10, 5), c + Vector2(0, -6), c + Vector2(10, 5)]), o, 3.5, true)
		"descendre":
			draw_polyline(PackedVector2Array([c + Vector2(-10, -5), c + Vector2(0, 6), c + Vector2(10, -5)]), o, 3.5, true)
