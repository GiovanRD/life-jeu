class_name Interface
extends CanvasLayer
## Tout ce qui s'affiche par-dessus le jeu : commandes tactiles, boutons Carte et Photo,
## la carte, le mode photo (caméra libre, poses avec ou sans le chat, déclencheur).
##
## Raccourcis PC : M = carte, P = mode photo, Échap = fermer, Entrée = prendre la photo (en mode photo).

const OR := Color("e8b44c")

var joueur: Joueur
var chat: Chat

var controles: ControlesTactiles
var carte: Carte
var _camera_photo: CameraPhoto
var _panneau_photo: Control
var _bandeau_poses: ScrollContainer
var _colonne: VBoxContainer
var _bouton_chat: Button
var _etiquette_ips: Label
var _aide: Label
var _flash: ColorRect
var _message: Label
var _chat_visible := true
var _masque := false
var _en_photo := false


func _ready() -> void:
	controles = ControlesTactiles.new()
	controles.joueur = joueur
	controles.bouton_appuye.connect(_sur_bouton)
	add_child(controles)

	_etiquette_ips = _label(Vector2(16, 12), 16)
	_aide = _label(Vector2(16, 40), 13)
	_aide.text = "PC : ZQSD / flèches · glisser = caméra · Espace = saut · Maj = courir · V = vue · M = carte · P = photo"

	carte = Carte.new()
	carte.joueur = joueur
	carte.chat = chat
	carte.hide()
	carte.fermee.connect(fermer_carte)
	add_child(carte)

	_construire_panneau_photo()

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)

	_message = _label(Vector2.ZERO, 18)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.offset_top = -70
	_message.offset_left = -400
	_message.offset_right = 400
	_message.modulate.a = 0.0


func _process(_delta: float) -> void:
	_etiquette_ips.text = "%d i/s" % Engine.get_frames_per_second()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match (e as InputEventKey).keycode:
		KEY_M:
			if carte.visible:
				fermer_carte()
			elif not _en_photo:
				ouvrir_carte()
		KEY_P:
			if _en_photo:
				fermer_photo()
			elif not carte.visible:
				ouvrir_photo()
		KEY_ESCAPE:
			if carte.visible:
				fermer_carte()
			elif _en_photo:
				fermer_photo()
		KEY_ENTER, KEY_KP_ENTER:
			if _en_photo:
				prendre_photo()


func _input(e: InputEvent) -> void:
	# Interface masquée en mode photo : un toucher n'importe où la fait revenir.
	if _masque and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		_masquer(false)
		get_viewport().set_input_as_handled()


func _sur_bouton(nom: String) -> void:
	match nom:
		"carte":
			ouvrir_carte()
		"photo":
			ouvrir_photo()
		"declencher":
			prendre_photo()


# ---------------------------------------------------------------- carte

func ouvrir_carte() -> void:
	controles.relacher_tout()
	controles.hide()
	joueur.controle_actif = false
	carte.ouvrir()


func fermer_carte() -> void:
	carte.hide()
	controles.show()
	joueur.controle_actif = true


# ---------------------------------------------------------------- mode photo

func ouvrir_photo() -> void:
	_en_photo = true
	controles.relacher_tout()
	joueur.controle_actif = false
	if _camera_photo == null:
		_camera_photo = CameraPhoto.new()
		_camera_photo.joueur = joueur
		joueur.get_parent().add_child(_camera_photo)
	_camera_photo.commencer(joueur.camera)
	controles.pilote = _camera_photo
	controles.mode = "photo"
	_panneau_photo.show()
	_aide.hide()
	chat.attache = "assis_cote" if _chat_visible else "cache"
	_mettre_a_jour_zones.call_deferred()


func fermer_photo() -> void:
	_en_photo = false
	_masquer(false)
	controles.relacher_tout()
	controles.pilote = null
	controles.mode = "jeu"
	controles.zones_ignorees.clear()
	_panneau_photo.hide()
	_aide.show()
	joueur.camera.make_current()
	joueur.quitter_pose()
	joueur.controle_actif = true
	if chat.attache in ["", "assis_cote", "cache"]:
		chat.attache = ""
	else:
		chat.revenir()


func _choisir_pose(nom: String) -> void:
	joueur.prendre_pose(nom)
	var place: String = Joueur.POSES.get(nom, {}).get("chat", "")
	if place != "":
		_chat_visible = true
		chat.attache = place
	else:
		chat.attache = "assis_cote" if _chat_visible else "cache"
	_bouton_chat.text = "Chat : présent" if _chat_visible else "Chat : caché"


func _basculer_chat() -> void:
	_chat_visible = not _chat_visible
	if not _chat_visible and joueur.pose in Joueur.POSES_CHAT:
		joueur.prendre_pose("")
	chat.attache = "assis_cote" if _chat_visible else "cache"
	_bouton_chat.text = "Chat : présent" if _chat_visible else "Chat : caché"


## Le personnage se tourne vers l'objectif.
func _face_objectif() -> void:
	var d := _camera_photo.global_position - joueur.global_position
	joueur.tourner_corps(atan2(-d.x, -d.z))


func prendre_photo() -> void:
	if not _en_photo:
		return
	var etait_masque := _masque
	_masquer(true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var nom := "LIFE_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var texte := ""
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(), nom, "image/png")
		texte = "Photo téléchargée : " + nom
	else:
		var dossier := OS.get_user_data_dir().path_join("photos")
		DirAccess.make_dir_recursive_absolute(dossier)
		image.save_png(dossier.path_join(nom))
		texte = "Photo enregistrée : " + dossier.path_join(nom)
	if not etait_masque:
		_masquer(false)
	# Petit flash blanc et message.
	_flash.color.a = 0.85
	create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	_message.text = texte
	_message.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(2.5)
	t.tween_property(_message, "modulate:a", 0.0, 0.6)


func _masquer(oui: bool) -> void:
	_masque = oui
	controles.visible = not oui
	_panneau_photo.visible = _en_photo and not oui
	_etiquette_ips.visible = not oui
	if oui:
		controles.relacher_tout()


func _construire_panneau_photo() -> void:
	_panneau_photo = Control.new()
	_panneau_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panneau_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau_photo.hide()
	add_child(_panneau_photo)

	# Bandeau des poses, en haut (on le fait défiler du doigt).
	_bandeau_poses = ScrollContainer.new()
	_bandeau_poses.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bandeau_poses.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bandeau_poses.offset_left = 110
	_bandeau_poses.offset_right = -20
	_bandeau_poses.offset_top = 8
	_bandeau_poses.offset_bottom = 66
	_panneau_photo.add_child(_bandeau_poses)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 8)
	_bandeau_poses.add_child(ligne)
	ligne.add_child(_bouton("Aucune pose", func(): _choisir_pose(""), Color("6a5a7a")))
	for nom: String in Joueur.POSES_SEUL:
		ligne.add_child(_bouton(nom, _choisir_pose.bind(nom), Color("5b2d8a")))
	for nom: String in Joueur.POSES_CHAT:
		ligne.add_child(_bouton(nom, _choisir_pose.bind(nom), Color("a2457a")))

	# Colonne de réglages, à gauche.
	_colonne = VBoxContainer.new()
	_colonne.add_theme_constant_override("separation", 6)
	_colonne.position = Vector2(10, 76)
	_panneau_photo.add_child(_colonne)
	_colonne.add_child(_bouton("Quitter", fermer_photo, Color("7a2f3f")))
	_bouton_chat = _bouton("Chat : présent", _basculer_chat, Color("a2457a"))
	_colonne.add_child(_bouton_chat)
	_colonne.add_child(_bouton("Face à moi", _face_objectif, Color("5b2d8a")))
	var zoom := HBoxContainer.new()
	zoom.add_theme_constant_override("separation", 6)
	zoom.add_child(_bouton("Zoom +", func(): _camera_photo.zoomer(-6.0), Color("5b2d8a")))
	zoom.add_child(_bouton("Zoom −", func(): _camera_photo.zoomer(6.0), Color("5b2d8a")))
	_colonne.add_child(zoom)
	_colonne.add_child(_bouton("Masquer", func(): _masquer(true), Color("4a4a5a")))


func _mettre_a_jour_zones() -> void:
	controles.zones_ignorees = [_bandeau_poses.get_global_rect(), _colonne.get_global_rect()]


func _bouton(texte: String, action: Callable, couleur: Color) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 17)
	for etat in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(couleur, 0.82) if etat != "pressed" else couleur.lightened(0.25)
		s.border_color = OR
		s.set_border_width_all(2)
		s.set_corner_radius_all(14)
		s.content_margin_left = 14
		s.content_margin_right = 14
		b.add_theme_stylebox_override(etat, s)
	b.pressed.connect(action)
	return b


func _label(pos: Vector2, taille: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l
