class_name ControlesTactiles
extends Control
## Commandes tactiles pour iPhone (elles marchent aussi à la souris sur PC) :
## - moitié gauche de l'écran : joystick qui apparaît sous le doigt ;
## - moitié droite : glisser pour tourner la caméra ;
## - boutons ronds : sauter, changer de vue, carte, photo (et ceux du mode photo).
##
## Plusieurs doigts sont suivis en même temps (marcher ET regarder autour de soi).
## Tout est dessiné en code, aux couleurs LIFE (violet et or), en attendant les icônes définitives.
##
## Le joystick et le regard pilotent `pilote` s'il est donné (caméra du mode photo), sinon le joueur.

signal bouton_appuye(nom: String)

const RAYON_JOYSTICK := 85.0
const RAYON_MANETTE := 38.0
const SENSIBILITE_REGARD := 0.006
const VIOLET_FOND := Color(0.18, 0.08, 0.26, 0.55)
const OR := Color("e8b44c")
const BLANC_DOUX := Color(1, 1, 1, 0.85)

var joueur: Joueur
var pilote: Object = null
## "jeu" ou "photo" : change les boutons affichés.
var mode := "jeu":
	set(valeur):
		mode = valeur
		_placer_boutons()
## Texte du bouton d'action qui apparaît selon la situation (« Monter » près d'un cheval,
## « Descendre » en selle) ; "" = pas de bouton.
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
var _boutons := {}                  # nom -> {centre, rayon, texte}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_placer_boutons)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placer_boutons()


func _cible() -> Object:
	return pilote if pilote else joueur


func _placer_boutons() -> void:
	var t := size
	if mode == "photo":
		_boutons = {
			"declencher": {"centre": Vector2(t.x - 105, t.y - 110), "rayon": 56.0, "texte": "Photo"},
			"monter": {"centre": Vector2(t.x - 225, t.y - 150), "rayon": 30.0, "texte": "Haut"},
			"descendre": {"centre": Vector2(t.x - 225, t.y - 72), "rayon": 30.0, "texte": "Bas"},
		}
	else:
		_boutons = {
			"sauter": {"centre": Vector2(t.x - 110, t.y - 115), "rayon": 52.0, "texte": "Saut"},
			"vue": {"centre": Vector2(t.x - 220, t.y - 70), "rayon": 36.0, "texte": "Vue"},
			"carte": {"centre": Vector2(t.x - 62, 62), "rayon": 36.0, "texte": "Carte"},
			"photo": {"centre": Vector2(t.x - 150, 62), "rayon": 36.0, "texte": "Photo"},
			"reseau": {"centre": Vector2(t.x - 238, 62), "rayon": 36.0, "texte": "Amis"},
		}
		if texte_action != "":
			_boutons["action"] = {"centre": Vector2(t.x - 128, t.y - 248), "rayon": 44.0, "texte": texte_action}
		if _combat_affiche:
			# En garde : les boutons de combat prennent la place (le saut reste, plus petit).
			_boutons.erase("vue")
			_boutons.erase("action")
			_boutons["attaque"] = {"centre": Vector2(t.x - 115, t.y - 120), "rayon": 58.0, "texte": "Attaque"}
			_boutons["roulade"] = {"centre": Vector2(t.x - 250, t.y - 72), "rayon": 40.0, "texte": "Roulade"}
			_boutons["parade"] = {"centre": Vector2(t.x - 238, t.y - 190), "rayon": 40.0, "texte": "Parade"}
			_boutons["sauter"] = {"centre": Vector2(t.x - 92, t.y - 262), "rayon": 34.0, "texte": "Saut"}
			_boutons["special"] = {"centre": Vector2(t.x - 362, t.y - 110), "rayon": 38.0, "texte": _texte_special()}
			_boutons["cible"] = {"centre": Vector2(t.x - 205, t.y - 300), "rayon": 30.0, "texte": "Cible"}
			_boutons["choix_special"] = {"centre": Vector2(t.x - 425, t.y - 185), "rayon": 26.0, "texte": "Choix"}
	_centre_joystick = _centre_joystick_repos()
	_position_manette = _centre_joystick
	queue_redraw()


var _combat_affiche := false
var _minuterie_combat := 0.0


## Les boutons de combat apparaissent quand le joueur est en garde (monstre proche).
func _process(delta: float) -> void:
	_minuterie_combat -= delta
	if _minuterie_combat > 0.0:
		return
	_minuterie_combat = 0.25
	var garde := mode == "jeu" and joueur != null and joueur.combat != null and joueur.combat.en_garde
	if garde != _combat_affiche:
		_combat_affiche = garde
		_placer_boutons()
	elif garde and _boutons.has("special") and _boutons["special"]["texte"] != _texte_special():
		_boutons["special"]["texte"] = _texte_special()
		queue_redraw()


func _texte_special() -> String:
	if joueur == null or joueur.combat == null:
		return "Spécial"
	var nom := joueur.combat.nom_special_choisie()
	if nom == "":
		return "Niv. 2"
	var id: String = CombatJoueur.SPECIALES[joueur.combat.special_choisie]["id"]
	var reste: float = joueur.combat.recharges.get(id, 0.0)
	return "%ds" % ceili(reste) if reste > 0.0 else nom.get_slice(" ", 0)


func _centre_joystick_repos() -> Vector2:
	return Vector2(150, size.y - 140)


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
	# 2) Moitié gauche : joystick.
	if position_doigt.x < size.x * 0.45 and _doigt_joystick == -1:
		_doigt_joystick = index
		_centre_joystick = position_doigt
		_position_manette = position_doigt
	# 3) Ailleurs : regard.
	else:
		_doigts_regard[index] = position_doigt
	get_viewport().set_input_as_handled()
	queue_redraw()


func _doigt_glisse(index: int, position_doigt: Vector2, deplacement: Vector2) -> void:
	if index == _doigt_joystick:
		var ecart := (position_doigt - _centre_joystick).limit_length(RAYON_JOYSTICK)
		_position_manette = _centre_joystick + ecart
		if _cible():
			_cible().direction_joystick = ecart / RAYON_JOYSTICK
		queue_redraw()
	elif _doigts_regard.has(index):
		_doigts_regard[index] = position_doigt
		if _cible():
			_cible().tourner_camera(deplacement, SENSIBILITE_REGARD)
	else:
		return
	get_viewport().set_input_as_handled()


func _doigt_leve(index: int) -> void:
	if index == _doigt_joystick:
		relacher_tout()
		return
	elif _doigts_boutons.has(index):
		_relacher(_doigts_boutons[index])
		_doigts_boutons.erase(index)
	_doigts_regard.erase(index)
	queue_redraw()


## Oublie tous les doigts (à l'ouverture de la carte, du mode photo…).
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
	queue_redraw()


func _appuyer(nom: String) -> void:
	match nom:
		"sauter":
			Input.action_press("sauter")
		"vue":
			if joueur:
				joueur.basculer_vue()
		"action":
			if joueur:
				joueur.basculer_monture()
		"monter", "descendre":
			if pilote:
				pilote.vertical = 1.0 if nom == "monter" else -1.0
		"attaque":
			Input.action_press("attaquer")
		"parade":
			Input.action_press("parer")
		"roulade":
			Input.action_press("rouler")
		"special":
			if joueur:
				joueur.combat.lancer_special(joueur.combat.special_choisie)
		"choix_special":
			if joueur:
				joueur.combat.changer_special()
		"cible":
			if joueur:
				joueur.combat.basculer_cible()
		_:
			bouton_appuye.emit(nom)


func _relacher(nom: String) -> void:
	if nom == "sauter":
		Input.action_release("sauter")
	elif nom in ["attaque", "parade", "roulade"]:
		Input.action_release({"attaque": "attaquer", "parade": "parer", "roulade": "rouler"}[nom])
	elif nom in ["monter", "descendre"] and pilote:
		pilote.vertical = 0.0


func _draw() -> void:
	# Joystick : socle + manette.
	draw_circle(_centre_joystick, RAYON_JOYSTICK, VIOLET_FOND)
	draw_arc(_centre_joystick, RAYON_JOYSTICK, 0, TAU, 64, Color(OR, 0.8), 3.0, true)
	draw_circle(_position_manette, RAYON_MANETTE, Color(1, 1, 1, 0.7))
	draw_arc(_position_manette, RAYON_MANETTE, 0, TAU, 48, OR, 2.0, true)

	# Boutons.
	var police := ThemeDB.fallback_font
	for nom: String in _boutons:
		var bouton: Dictionary = _boutons[nom]
		var appuye := _doigts_boutons.values().has(nom)
		var fond := Color(0.35, 0.15, 0.5, 0.75) if appuye else VIOLET_FOND
		if nom == "declencher":
			fond = Color(1, 1, 1, 0.9) if appuye else Color(1, 1, 1, 0.55)
		draw_circle(bouton.centre, bouton.rayon, fond)
		draw_arc(bouton.centre, bouton.rayon, 0, TAU, 64, OR, 3.0, true)
		var taille_texte := 18 if bouton.rayon > 40.0 else 15
		var couleur := Color("3b1d5c") if nom == "declencher" else BLANC_DOUX
		var largeur := police.get_string_size(bouton.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte).x
		draw_string(police, bouton.centre + Vector2(-largeur / 2.0, taille_texte * 0.35), bouton.texte,
				HORIZONTAL_ALIGNMENT_LEFT, -1, taille_texte, couleur)
