class_name Interface
extends CanvasLayer
## Tout ce qui s'affiche par-dessus le jeu : commandes tactiles, boutons Carte et Photo,
## la carte, le mode photo (caméra libre, poses avec ou sans le chat, déclencheur).
##
## Raccourcis PC : M = carte, P = mode photo, Échap = fermer, Entrée = prendre la photo (en mode photo).

const OR := Color("e8b44c")

var joueur: Joueur
var chat: Chat
var reseau: Reseau

var controles: ControlesTactiles
var carte: Carte
var _camera_photo: CameraPhoto
var _panneau_photo: Control
var _bandeau_poses: ScrollContainer
var _colonne: VBoxContainer
var _bouton_chat: Button
var _bouton_compagnon: Button
var _etiquette_ips: Label
var _aide: Label
var _flash: ColorRect
var _message: Label
var _panneau_reseau: PanelContainer
var _champ_pseudo: LineEdit
var _champ_adresse: LineEdit
var _etat_reseau: Label
var _bouton_quitter_partie: Button
var _carnet: CarnetEcran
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
	_aide.text = "PC : ZQSD / flèches · glisser = caméra · Espace = saut · Maj = courir · V = vue · E = monter/descendre de cheval · C = compagnon · M = carte · P = photo · J = jouer à plusieurs · K = carnet des animaux\nCapture : approche-toi d'un animal pour l'effrayer ; à plusieurs, encerclez-le (le chiffre = joueurs nécessaires)"

	carte = Carte.new()
	carte.joueur = joueur
	carte.chat = chat
	carte.hide()
	carte.fermee.connect(fermer_carte)
	add_child(carte)

	_construire_panneau_photo()
	if reseau:
		_construire_panneau_reseau()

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

	_carnet = CarnetEcran.new()
	_carnet.hide()
	_carnet.ferme.connect(fermer_carnet)
	add_child(_carnet)
	var faune := get_parent().get_node_or_null("Faune") as Faune
	if faune:
		faune.attrape.connect(_sur_capture)
		faune.apercu.connect(func(espece: String) -> void:
			annoncer("Nouvel animal aperçu : %s (voir le carnet)" % Bestiaire.ESPECES[espece]["nom"], Color(1, 1, 1)))


# ---------------------------------------------------------------- animaux

func _sur_capture(espece: String, variante: String, par_moi: bool, nouvelle: bool) -> void:
	var nom := Bestiaire.nom(espece, variante)
	var rarete := Bestiaire.rarete(espece, variante)
	var couleur: Color = Bestiaire.COULEUR_RARETE[rarete]
	if par_moi:
		var texte := "Attrapé : %s !" % nom
		if rarete != "commune":
			texte += "  (%s)" % rarete
		if nouvelle:
			texte += "\nNouveau dans le carnet !"
		annoncer(texte, couleur)
		_flash.color = Color(couleur, 0.35)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.6)
	else:
		annoncer("Tes amis ont attrapé : %s" % nom, couleur)


func annoncer(texte: String, couleur := Color.WHITE) -> void:
	_message.text = texte
	_message.add_theme_color_override("font_color", couleur)
	_message.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(2.8)
	t.tween_property(_message, "modulate:a", 0.0, 0.6)


func ouvrir_carnet() -> void:
	controles.relacher_tout()
	controles.hide()
	joueur.controle_actif = false
	_carnet.show()
	_carnet.actualiser()


func fermer_carnet() -> void:
	_carnet.hide()
	controles.show()
	joueur.controle_actif = true


func _process(_delta: float) -> void:
	_etiquette_ips.text = "%d i/s" % Engine.get_frames_per_second()
	# Bouton « Monter » à côté d'un cheval, « Descendre » en selle.
	if not joueur.cheval.is_empty():
		controles.texte_action = "Descendre"
	elif joueur.controle_actif and joueur.cheval_proche():
		controles.texte_action = "Monter"
	else:
		controles.texte_action = ""
	if reseau and reseau.en_ligne():
		_etiquette_ips.text += "  ·  en ligne : %d joueur%s" % [reseau.nombre_joueurs(),
				"s" if reseau.nombre_joueurs() > 1 else ""]


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match (e as InputEventKey).keycode:
		KEY_M:
			if carte.visible:
				fermer_carte()
			elif not _en_photo and not _reseau_ouvert() and not _carnet.visible:
				ouvrir_carte()
		KEY_J:
			if _reseau_ouvert():
				fermer_reseau()
			elif not _en_photo and not carte.visible:
				ouvrir_reseau()
		KEY_P:
			if _en_photo:
				fermer_photo()
			elif not carte.visible and not _reseau_ouvert():
				ouvrir_photo()
		KEY_K:
			if _carnet.visible:
				fermer_carnet()
			elif not _en_photo and not carte.visible and not _reseau_ouvert():
				ouvrir_carnet()
		KEY_ESCAPE:
			if _carnet.visible:
				fermer_carnet()
			elif _reseau_ouvert():
				fermer_reseau()
			elif carte.visible:
				fermer_carte()
			elif _en_photo:
				fermer_photo()
		KEY_ENTER, KEY_KP_ENTER:
			if _en_photo:
				prendre_photo()
		KEY_C:
			if not _reseau_ouvert():
				changer_compagnon()


## Passe au compagnon suivant (chat ailé, serpent ailé) ; le choix est gardé pour les prochaines parties.
func changer_compagnon() -> void:
	var especes := Chat.ESPECES.keys()
	chat.espece = especes[(especes.find(chat.espece) + 1) % especes.size()]
	_bouton_compagnon.text = "Compagnon : " + String(Chat.ESPECES[chat.espece]["nom"])
	annoncer("Ton compagnon : " + String(Chat.ESPECES[chat.espece]["nom"]).to_lower() + " ailé")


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
		"reseau":
			ouvrir_reseau()
		"carnet":
			ouvrir_carnet()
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


# ---------------------------------------------------------------- jouer à plusieurs

func _reseau_ouvert() -> bool:
	return _panneau_reseau != null and _panneau_reseau.visible


func ouvrir_reseau() -> void:
	if reseau == null:
		return
	controles.relacher_tout()
	controles.hide()
	joueur.controle_actif = false
	_champ_pseudo.text = reseau.pseudo
	_champ_adresse.text = reseau.derniere_adresse
	_actualiser_reseau()
	_panneau_reseau.show()


func fermer_reseau() -> void:
	_panneau_reseau.hide()
	controles.show()
	joueur.controle_actif = true


func _heberger() -> void:
	reseau.pseudo = _champ_pseudo.text
	reseau.heberger()


func _rejoindre() -> void:
	reseau.pseudo = _champ_pseudo.text
	reseau.rejoindre(_champ_adresse.text)


func _actualiser_reseau() -> void:
	if _etat_reseau == null:
		return
	var lignes := PackedStringArray([reseau.statut])
	if reseau.est_hote() or not reseau.en_ligne():
		var adresses := Reseau.adresses_locales()
		if adresses.is_empty():
			lignes.append("Ton adresse : aucun réseau trouvé")
		else:
			lignes.append("Ton adresse (à donner à tes amis) : " + " ou ".join(adresses))
	if reseau.en_ligne():
		lignes.append("Joueurs : " + ", ".join(reseau.noms_joueurs()))
	_etat_reseau.text = "\n".join(lignes)
	_bouton_quitter_partie.visible = reseau.en_ligne() or reseau.en_connexion()


func _construire_panneau_reseau() -> void:
	reseau.etat_change.connect(_actualiser_reseau)

	_panneau_reseau = PanelContainer.new()
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(0.13, 0.06, 0.2, 0.93)
	fond.border_color = OR
	fond.set_border_width_all(2)
	fond.set_corner_radius_all(18)
	fond.set_content_margin_all(20)
	_panneau_reseau.add_theme_stylebox_override("panel", fond)
	_panneau_reseau.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panneau_reseau.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panneau_reseau.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panneau_reseau.custom_minimum_size = Vector2(560, 0)
	_panneau_reseau.hide()
	add_child(_panneau_reseau)

	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 10)
	_panneau_reseau.add_child(colonne)

	var titre := _texte("Jouer à plusieurs", 24)
	titre.add_theme_color_override("font_color", OR)
	colonne.add_child(titre)

	var ligne_nom := HBoxContainer.new()
	ligne_nom.add_theme_constant_override("separation", 8)
	ligne_nom.add_child(_texte("Ton nom :", 17))
	_champ_pseudo = _champ("Voyageur")
	_champ_pseudo.max_length = Reseau.LONGUEUR_PSEUDO
	ligne_nom.add_child(_champ_pseudo)
	colonne.add_child(ligne_nom)

	colonne.add_child(_bouton("Héberger une partie", _heberger, Color("5b2d8a")))

	colonne.add_child(_texte("… ou rejoindre un ami (son adresse) :", 17))
	var ligne_adresse := HBoxContainer.new()
	ligne_adresse.add_theme_constant_override("separation", 8)
	_champ_adresse = _champ("192.168.1.20")
	_champ_adresse.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	ligne_adresse.add_child(_champ_adresse)
	ligne_adresse.add_child(_bouton("Rejoindre", _rejoindre, Color("a2457a")))
	colonne.add_child(ligne_adresse)

	_etat_reseau = _texte("", 15)
	_etat_reseau.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etat_reseau.custom_minimum_size = Vector2(520, 0)
	colonne.add_child(_etat_reseau)

	var ligne_bas := HBoxContainer.new()
	ligne_bas.add_theme_constant_override("separation", 8)
	_bouton_quitter_partie = _bouton("Quitter la partie", reseau.quitter, Color("7a2f3f"))
	ligne_bas.add_child(_bouton_quitter_partie)
	ligne_bas.add_child(_bouton("Fermer", fermer_reseau, Color("4a4a5a")))
	colonne.add_child(ligne_bas)


func _texte(contenu: String, taille: int) -> Label:
	var l := Label.new()
	l.text = contenu
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	return l


func _champ(exemple: String) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = exemple
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(0, 46)
	c.add_theme_font_size_override("font_size", 18)
	return c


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
	_bouton_chat.text = "Compagnon : présent" if _chat_visible else "Compagnon : caché"


func _basculer_chat() -> void:
	_chat_visible = not _chat_visible
	if not _chat_visible and joueur.pose in Joueur.POSES_CHAT:
		joueur.prendre_pose("")
	chat.attache = "assis_cote" if _chat_visible else "cache"
	_bouton_chat.text = "Compagnon : présent" if _chat_visible else "Compagnon : caché"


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
	annoncer(texte)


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
	_bouton_chat = _bouton("Compagnon : présent", _basculer_chat, Color("a2457a"))
	_colonne.add_child(_bouton_chat)
	_bouton_compagnon = _bouton("Compagnon : " + String(Chat.ESPECES[chat.espece]["nom"]), changer_compagnon, Color("a2457a"))
	_colonne.add_child(_bouton_compagnon)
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
