class_name Hud
extends CanvasLayer
## L'interface de la démo « Le Réveil de la Chrysalide » : écran titre (survol puis plongeon de la caméra),
## score qui défile, combo, jauge d'énergie en papillon, chiffres qui s'envolent depuis les captures,
## bannières de palier, recharge de l'élan, résultats, pause (qualité, jouer à plusieurs) et commandes
## tactiles. Le style (couleurs, polices, tailles) est centralisé dans `ThemeLife`.
##
## Raccourcis PC : Échap = pause, P = photo, J = jouer à plusieurs.
## Test : « --tactile » force l'affichage des commandes tactiles, « --encoche » simule les marges
## de sécurité d'un iPhone en paysage.

const RECHARGE_ELAN := 1.15          # durée de l'élan + recharge (docs/DEMO.md), si Joueur ne l'expose pas
const MARGE := 18.0

var partie: Partie
var joueur: Joueur
var reseau: Reseau
var place_eveil: PlaceEveil
var ambiance: Ambiance
var controles: ControlesTactiles

var _racine: Control
var _jeu: Control
var _cadre_score: PanelContainer
var _score: Label
var _icone_score: _IconeScore
var _combo: CompteurCombo
var _jauge: JaugePapillon
var _boutons_haut: Array[BoutonRond] = []
var _aide: Label
var _elan_pc: _IndicateurElan
var _couche_chiffres: Control
var _banniere: Banniere
var _titre: EcranTitre
var _personnages: EcranPersonnages
var _resultats: EcranResultats
var _pause: MenuPause
var _flash: ColorRect
var _message: Label
var _attente_hote: Label
var _temps_attente := 0.0

var _marges := Vector4.ZERO
var _tactile := true
var _score_cible := 0
var _score_affiche := 0.0
var _elan_t := 99.0
var _pile := 0
var _derniere_capture := -10000
var _eclats_score: CPUParticles2D

const DECALAGES_PILE: Array[Vector2] = [Vector2.ZERO, Vector2(46, -34), Vector2(-46, -34), Vector2(70, -68),
		Vector2(-70, -68), Vector2(0, -96)]
var _etat := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var arguments := OS.get_cmdline_user_args()
	# Commandes tactiles : seulement sur téléphone (un PC à écran tactile se joue à la souris).
	_tactile = OS.has_feature("mobile") or arguments.has("--tactile")

	controles = ControlesTactiles.new()
	controles.joueur = joueur
	controles.process_mode = Node.PROCESS_MODE_PAUSABLE
	controles.tactile = _tactile
	add_child(controles)

	_racine = Control.new()
	_racine.name = "Racine"
	_racine.theme = ThemeLife.theme()
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_racine)

	_construire_jeu()
	_banniere = Banniere.new()
	_racine.add_child(_banniere)
	_couche_chiffres = _calque()
	_couche_chiffres.process_mode = Node.PROCESS_MODE_PAUSABLE

	_titre = EcranTitre.new()
	_titre.place_eveil = place_eveil
	_titre.joueur = joueur
	_titre.commencer.connect(func() -> void:
		if partie:
			partie.commencer()
			_verifier_attente_hote())
	_racine.add_child(_titre)
	_personnages = EcranPersonnages.new()
	_racine.add_child(_personnages)
	_titre.choisir_personnage.connect(_personnages.ouvrir)
	_personnages.annule.connect(_titre.reprendre)
	_personnages.choisi.connect(func(id: String) -> void:
		if joueur:
			joueur.changer_personnage(id)
		_titre.plonger())

	# Invité qui a validé le titre pendant que l'hôte est encore sur ses résultats.
	_attente_hote = ThemeLife.texte("En attente de l'hôte…", ThemeLife.TAILLE_MOYEN, ThemeLife.OR_CLAIR)
	_attente_hote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_attente_hote.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_attente_hote.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_attente_hote.visible = false
	_racine.add_child(_attente_hote)

	_resultats = EcranResultats.new()
	_resultats.rejouer.connect(func() -> void:
		_resultats.fermer()
		if partie:
			partie.rejouer())
	_resultats.quitter.connect(func() -> void:
		_resultats.fermer()
		if partie:
			partie.montrer_titre())
	_racine.add_child(_resultats)

	_pause = MenuPause.new()
	_pause.ambiance = ambiance
	_pause.reseau = reseau
	_pause.reprendre.connect(_fermer_pause)
	_pause.retour_titre.connect(func() -> void:
		_fermer_pause()
		if partie:
			partie.montrer_titre())
	_racine.add_child(_pause)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.95, 0.8, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(_flash)

	_message = ThemeLife.texte("", ThemeLife.TAILLE_NORMAL)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	_racine.add_child(_message)

	if partie:
		partie.etat_change.connect(_sur_etat)
		partie.capture.connect(_sur_capture)
		partie.combo_change.connect(_combo.changer)
		partie.combo_perdu.connect(func(_c: int) -> void: _combo.perdre())
		partie.energie_change.connect(func(e: float, p: int) -> void: _jauge.regler(e, p))
		partie.palier_atteint.connect(_sur_palier)
		partie.resultats.connect(_sur_resultats)

	get_viewport().size_changed.connect(_disposer)
	_disposer.call_deferred()
	_jeu.visible = false
	controles.visible = false


func _calque() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(c)
	return c


# ---------------------------------------------------------------- construction du jeu

func _construire_jeu() -> void:
	_jeu = _calque()

	_cadre_score = PanelContainer.new()
	var style := ThemeLife.cadre(ThemeLife.VIOLET, 999, 3, 0.0)
	style.content_margin_left = 10
	style.content_margin_right = 30
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_cadre_score.add_theme_stylebox_override("panel", style)
	_cadre_score.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jeu.add_child(_cadre_score)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	_cadre_score.add_child(ligne)
	_icone_score = _IconeScore.new()
	_icone_score.custom_minimum_size = Vector2(52, 52)
	_icone_score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(_icone_score)
	# Éclats dorés qui jaillissent de la pièce à chaque gain.
	_eclats_score = ThemeLife.particules_or(16, 0.7)
	_eclats_score.one_shot = true
	_eclats_score.explosiveness = 0.9
	_eclats_score.emitting = false
	_eclats_score.direction = Vector2.ZERO
	_eclats_score.spread = 180.0
	_eclats_score.initial_velocity_min = 70.0
	_eclats_score.initial_velocity_max = 170.0
	_eclats_score.gravity = Vector2(0, 140)
	_eclats_score.damping_min = 60.0
	_eclats_score.damping_max = 120.0
	_eclats_score.scale_amount_min = 0.25
	_eclats_score.scale_amount_max = 0.6
	_icone_score.add_child(_eclats_score)
	_icone_score.resized.connect(func() -> void: _eclats_score.position = _icone_score.size / 2.0)
	_score = ThemeLife.texte("0", 36, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(_score, 900)
	_score.custom_minimum_size = Vector2(96, 0)
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score.resized.connect(func() -> void: _score.pivot_offset = Vector2(0, _score.size.y / 2.0))
	ligne.add_child(_score)

	_combo = CompteurCombo.new()
	_combo.partie = partie
	_jeu.add_child(_combo)

	_jauge = JaugePapillon.new()
	_jauge.size = Vector2(250, 96)
	_jeu.add_child(_jauge)

	for icone in ["menu", "photo", "amis"]:
		var action := _ouvrir_pause
		if icone == "photo":
			action = prendre_photo
		elif icone == "amis":
			action = _ouvrir_amis
		var b := BoutonRond.creer(icone, action, 36.0 if icone == "menu" else 30.0)
		if icone != "menu":
			b.modulate.a = 0.85
		_boutons_haut.append(b)
		_jeu.add_child(b)

	_aide = ThemeLife.texte("E ou clic gauche : attraper   ·   Ctrl ou clic droit : élan   ·   Espace : saut (maintenu : planer)   ·   Molette : zoom",
			ThemeLife.TAILLE_PETIT, Color(ThemeLife.BLANC, 0.9))
	_aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jeu.add_child(_aide)
	_elan_pc = _IndicateurElan.new()
	_elan_pc.size = Vector2(64, 64)
	_jeu.add_child(_elan_pc)


## Place les éléments selon la taille de l'écran et les marges de sécurité (encoche).
func _disposer() -> void:
	var t := _racine.size
	_marges = _calculer_marges()
	controles.marges = _marges
	var g := _marges.x + MARGE
	var h := _marges.y + 12.0
	var d := t.x - _marges.z - MARGE
	_cadre_score.position = Vector2(g, h)
	_combo.reset_size()
	_combo.position = Vector2(g + 6, h + 76)
	# En haut à droite, sous les boutons ronds : le centre de l'écran reste au monument.
	_jauge.position = Vector2(d - _jauge.size.x + 6, h + 78)
	_jauge.pivot_offset = _jauge.size / 2.0
	var x := d
	for b in _boutons_haut:
		x -= b.size.x
		b.position = Vector2(x, h + (36.0 - b.size.y / 2.0))
		x -= 14.0
	_aide.reset_size()
	_aide.position = Vector2((t.x - _aide.size.x) / 2.0, t.y - _marges.w - 40)
	_aide.visible = not _tactile
	_elan_pc.visible = not _tactile
	_elan_pc.position = Vector2((t.x - _elan_pc.size.x) / 2.0, t.y - _marges.w - 116)
	_message.reset_size()
	_message.size.x = t.x
	_message.position = Vector2(0, t.y * 0.62)
	_zones_boutons.call_deferred()


func _zones_boutons() -> void:
	var zones: Array[Rect2] = []
	for b in _boutons_haut:
		zones.append(b.get_global_rect().grow(8))
	controles.zones_ignorees = zones


## Marges de sécurité, en unités de l'interface : celles de l'appareil (encoche, barre d'accueil)
## sur mobile, ou celles d'un iPhone en paysage avec « --encoche ».
func _calculer_marges() -> Vector4:
	var fenetre := Vector2(DisplayServer.window_get_size())
	if fenetre.x <= 0.0:
		return Vector4.ZERO
	var echelle := _racine.size.x / fenetre.x
	if OS.get_cmdline_user_args().has("--encoche"):
		return Vector4(177, 0, 177, 63) * echelle
	if OS.has_feature("mobile"):
		var sur := DisplayServer.get_display_safe_area()
		var ecran := Vector2(DisplayServer.screen_get_size())
		return Vector4(sur.position.x, sur.position.y, ecran.x - sur.end.x, ecran.y - sur.end.y) * echelle
	return Vector4.ZERO


# ---------------------------------------------------------------- états

func _sur_etat(e: int) -> void:
	var avant := _etat
	_etat = e
	match e:
		Partie.Etat.TITRE:
			get_tree().paused = false
			_attente_hote.visible = false
			_pause.visible = false
			_resultats.fermer()
			_personnages.fermer()
			_cacher_jeu()
			_combo.cacher()
			if joueur:
				joueur.controle_actif = false
			controles.relacher_tout()
			_titre.ouvrir()
		Partie.Etat.JEU:
			_titre.fermer()
			_personnages.fermer()
			if joueur:
				joueur.controle_actif = true
				if joueur.camera:
					joueur.camera.make_current()
			_score_cible = partie.score
			_score_affiche = partie.score
			_jauge.regler(partie.energie, partie.palier, true)
			_montrer_jeu(avant != Partie.Etat.JEU)
		Partie.Etat.FINAL:
			if _pause.visible:
				_fermer_pause()
			controles.relacher_tout()
			controles.visible = false
			_combo.perdre()
			for c in [_cadre_score, _aide, _elan_pc, _jauge] + _boutons_haut:
				create_tween().tween_property(c, "modulate:a", 0.0, 0.6)
		Partie.Etat.RESULTATS:
			if _pause.visible:
				_fermer_pause()
			_cacher_jeu()
			if joueur:
				joueur.controle_actif = false


func _montrer_jeu(animer: bool) -> void:
	_jeu.visible = true
	controles.visible = true
	_score.text = ThemeLife.nombre(_score_cible)
	for c in [_cadre_score, _jauge, _aide, _elan_pc] + _boutons_haut:
		(c as Control).modulate.a = 1.0
		(c as Control).scale = Vector2.ONE
	for b in _boutons_haut:
		if b.icone != "menu":
			b.modulate.a = 0.85
	if not animer:
		return
	await get_tree().process_frame
	if partie and partie.etat != Partie.Etat.JEU:
		return     # le final ou les résultats sont arrivés entre-temps : ne pas réafficher le HUD
	ThemeLife.apparaitre(_cadre_score, 0.1, Vector2(-80, 0))
	ThemeLife.apparaitre(_jauge, 0.25, Vector2(0, -90), 0.3, 0.8)
	var delai := 0.35
	for b in _boutons_haut:
		ThemeLife.apparaitre(b, delai, Vector2(0, -40), 0.2)
		delai += 0.08
	controles.modulate.a = 0.0
	create_tween().tween_property(controles, "modulate:a", 1.0, 0.6).set_delay(0.3)
	if _aide.visible:
		ThemeLife.apparaitre(_aide, 0.6, Vector2(0, 30))
		var t := create_tween()
		t.tween_interval(12.0)
		t.tween_property(_aide, "modulate:a", 0.0, 1.5)


func _cacher_jeu() -> void:
	_jeu.visible = false
	controles.relacher_tout()
	controles.visible = false


# ---------------------------------------------------------------- événements de la partie

func _sur_capture(type: String, position_3d: Vector3, _combo_n: int, points: int, par_moi: bool) -> void:
	# Captures coup sur coup : les chiffres s'empilent en éventail au lieu de se superposer.
	var maintenant := Time.get_ticks_msec()
	_pile = (_pile + 1) % DECALAGES_PILE.size() if maintenant - _derniere_capture < 450 else 0
	_derniere_capture = maintenant
	var ecran := _projeter(position_3d) + DECALAGES_PILE[_pile]
	var couleur: Color = ThemeLife.COULEUR_TYPE.get(type, ThemeLife.OR_CLAIR)
	if not par_moi:
		_eclat_discret(_projeter(position_3d), couleur)   # capture d'un autre joueur : juste un éclat
		return
	var taille := 40 if type == "dore" else (48 if type == "irise" else 64)
	_chiffre_volant("+%d" % points, ecran, couleur, taille, 80.0)
	if type == "irise":
		_chiffre_volant("IRISÉ !", ecran + Vector2(0, -48), couleur, 30, 70.0, true)
	elif type == "legendaire":
		_chiffre_volant("LÉGENDAIRE !", _racine.size * Vector2(0.5, 0.42), couleur, 58, 40.0, true)
		_flash.color = Color(1.0, 0.85, 0.95, 0.45)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.7)
	_score_cible = maxi(partie.score if partie else 0, _score_cible + points)
	_sauter_score(type != "dore")


func _projeter(p: Vector3) -> Vector2:
	var t := _racine.size
	var camera := get_viewport().get_camera_3d()
	var ecran := t / 2.0
	if camera and not camera.is_position_behind(p):
		ecran = camera.unproject_position(p)
	return ecran.clamp(Vector2(80, 80), t - Vector2(80, 80))


func _sauter_score(fort: bool) -> void:
	var t := _score.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_score.scale = Vector2.ONE * (1.35 if fort else 1.2)
	t.tween_property(_score, "scale", Vector2.ONE, 0.6)
	_icone_score.tourner()
	_eclats_score.amount = 22 if fort else 12
	_eclats_score.restart()


## Petit éclat doré discret (capture faite par un autre joueur).
func _eclat_discret(ou: Vector2, couleur: Color) -> void:
	var p := ThemeLife.particules_or(10, 0.5)
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 70.0
	p.damping_min = 60.0
	p.damping_max = 90.0
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.45
	p.color = Color(couleur, 0.8)
	p.position = ou
	_couche_chiffres.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Un texte qui jaillit à l'endroit de la capture, monte et s'efface.
func _chiffre_volant(texte: String, ou: Vector2, couleur: Color, taille: int, montee: float, arc_en_ciel := false) -> void:
	var l := ThemeLife.texte(texte, taille, couleur)
	ThemeLife.en_titre(l, 900)
	_couche_chiffres.add_child(l)
	l.reset_size()
	l.position = ou - l.size / 2.0 + Vector2(randf_range(-14, 14), 0)
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2.ONE * 0.2
	l.rotation = randf_range(-0.15, 0.15)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "scale", Vector2.ONE * 1.15, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position:y", l.position.y - montee, 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if arc_en_ciel:
		t.tween_method(func(k: float) -> void:
			l.add_theme_color_override("font_color", Color.from_hsv(fmod(k * 2.0, 1.0), 0.45, 1.0)), 0.0, 1.0, 1.1)
	t.chain().tween_property(l, "scale", Vector2.ONE, 0.15)
	t.chain().tween_property(l, "modulate:a", 0.0, 0.35)
	t.chain().tween_callback(l.queue_free)


func _sur_palier(n: int) -> void:
	_banniere.montrer(n)
	_jauge.eclater()
	_flash.color = Color(1.0, 0.88, 0.6, 0.3)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.8)


func _sur_resultats(stats: Dictionary) -> void:
	_cacher_jeu()
	_resultats.ouvrir(stats)


# ---------------------------------------------------------------- pause, photo, amis

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not e.is_echo():
		if _pause.visible:
			_pause.retour()
		elif _etat == Partie.Etat.JEU:
			_ouvrir_pause()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and _etat == Partie.Etat.JEU and not _pause.visible:
		match (e as InputEventKey).physical_keycode:
			KEY_P:
				prendre_photo()
			KEY_J:
				_ouvrir_amis()


func _ouvrir_pause() -> void:
	if _pause.visible or _etat != Partie.Etat.JEU:
		return
	controles.relacher_tout()
	get_tree().paused = true
	_pause.ouvrir()


func _ouvrir_amis() -> void:
	_ouvrir_pause()
	if reseau:
		_pause.ouvrir_reseau()


func _fermer_pause() -> void:
	get_tree().paused = false
	_pause.fermer()


## Photo souvenir : l'interface se cache, l'image est enregistrée, petit flash blanc.
func prendre_photo() -> void:
	_racine.visible = false
	controles.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var nom := "LIFE_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var texte := ""
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(), nom, "image/png")
		texte = "Photo téléchargée"
	else:
		var dossier := OS.get_user_data_dir().path_join("photos")
		DirAccess.make_dir_recursive_absolute(dossier)
		image.save_png(dossier.path_join(nom))
		texte = "Photo enregistrée"
	_racine.visible = true
	controles.visible = _etat == Partie.Etat.JEU
	_flash.color = Color(1, 1, 1, 0.85)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	annoncer(texte)


## Petit message en bas de l'écran.
func annoncer(texte: String, couleur := ThemeLife.BLANC) -> void:
	_message.text = texte
	_message.add_theme_color_override("font_color", couleur)
	_message.pivot_offset = _message.size / 2.0
	ThemeLife.apparaitre(_message, 0.0, Vector2(0, 20), 0.7, 0.4)
	var t := create_tween()
	t.tween_interval(2.4)
	t.tween_property(_message, "modulate:a", 0.0, 0.5)


# ---------------------------------------------------------------- chaque image

## Montre « En attente de l'hôte… » si, invité, on est resté au TITRE après l'avoir validé.
func _verifier_attente_hote() -> void:
	var invite := reseau != null and reseau.en_ligne() and not multiplayer.is_server()
	if not invite or partie.etat != Partie.Etat.TITRE:
		return
	_temps_attente = 0.0
	_attente_hote.visible = true
	ThemeLife.apparaitre(_attente_hote, 0.0, Vector2.ZERO, 0.8, 0.5)


func _process(delta: float) -> void:
	if _attente_hote.visible:
		if partie == null or partie.etat != Partie.Etat.TITRE:
			_attente_hote.visible = false
		else:
			_temps_attente += delta
			_attente_hote.modulate.a = 0.6 + 0.4 * (0.5 + 0.5 * sin(_temps_attente * 3.0))
	if partie and partie.score > _score_cible:
		_score_cible = partie.score
	if absf(_score_affiche - _score_cible) > 0.01:
		_score_affiche = move_toward(_score_affiche, _score_cible, maxf(30.0, absf(_score_cible - _score_affiche) * 6.0) * delta)
		_score.text = ThemeLife.nombre(roundi(_score_affiche))
	_suivre_elan(delta)


## Recharge de l'élan : lue sur le joueur (`elan_pret`, 0..1) s'il l'expose, sinon estimée.
func _suivre_elan(delta: float) -> void:
	var pret := 1.0
	var valeur: Variant = joueur.get("elan_pret") if joueur else null
	var reste: Variant = joueur.get("_elan_recharge") if joueur else null
	if valeur is float:
		pret = clampf(valeur, 0.0, 1.0)
	elif reste is float:
		# En attendant `elan_pret` : on lit la recharge interne du joueur (lecture seule).
		var total: Variant = joueur.get_script().get_script_constant_map().get("ELAN_RECHARGE", RECHARGE_ELAN)
		pret = 1.0 - clampf(reste / maxf(float(total), 0.01), 0.0, 1.0)
	else:
		_elan_t += delta
		if _etat == Partie.Etat.JEU and not get_tree().paused and Input.is_action_just_pressed("elan") \
				and _elan_t >= RECHARGE_ELAN:
			_elan_t = 0.0
		pret = clampf(_elan_t / RECHARGE_ELAN, 0.0, 1.0)
	controles.recharge_elan = pret
	_elan_pc.regler(pret)


## Pièce dorée au papillon, à côté du score (comme la pièce de l'image de référence).
class _IconeScore extends Control:
	var _t := 0.0
	var _tour := 0.0

	func tourner() -> void:
		_tour = 1.0

	func _process(delta: float) -> void:
		_t += delta
		_tour = move_toward(_tour, 0.0, delta * 2.5)
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.y / 2.0
		var aplati := absf(cos(_tour * PI * 2.0))
		draw_set_transform(c, 0.0, Vector2(maxf(aplati, 0.12), 1.0))
		draw_circle(Vector2(0, 2), r, Color(0, 0, 0, 0.3))
		draw_circle(Vector2.ZERO, r, ThemeLife.OR_SOMBRE)
		draw_circle(Vector2.ZERO, r - 3, ThemeLife.OR)
		draw_arc(Vector2.ZERO, r - 7, 0, TAU, 40, ThemeLife.OR_SOMBRE, 1.5, true)
		draw_circle(Vector2(-r * 0.3, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.25))
		ThemeLife.dessiner_papillon(self, Vector2(0, 1), r * 0.55, ThemeLife.OR_SOMBRE.darkened(0.1),
				0.8 + 0.2 * sin(_t * 4.0))
		draw_set_transform(Vector2.ZERO)


## Indicateur d'élan sur PC : un médaillon qui se remplit et brille quand l'élan est prêt.
class _IndicateurElan extends Control:
	var _pret := 1.0
	var _eclat := 0.0

	func regler(pret: float) -> void:
		if pret >= 1.0 and _pret < 1.0:
			_eclat = 1.0
		if absf(pret - _pret) > 0.001 or _eclat > 0.0:
			_pret = pret
			_eclat = move_toward(_eclat, 0.0, get_process_delta_time() * 2.5)
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.y / 2.0 - 4.0
		draw_circle(c + Vector2(0, 3), r + 2, Color(0, 0, 0, 0.25))
		draw_circle(c, r, ThemeLife.VIOLET)
		var couleur := ThemeLife.OR_CLAIR if _pret >= 1.0 else Color(ThemeLife.OR, 0.6)
		draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * _pret, 40, couleur, 5.0, true)
		draw_arc(c, r, 0, TAU, 40, ThemeLife.OR, 2.0, true)
		for k in 2:
			var x := c.x - 8 + k * 11
			draw_polyline(PackedVector2Array([Vector2(x - 5, c.y - 9), Vector2(x + 5, c.y), Vector2(x - 5, c.y + 9)]),
					couleur, 3.5, true)
		if _eclat > 0.0:
			draw_arc(c, r + 3 + (1.0 - _eclat) * 14.0, 0, TAU, 40, Color(ThemeLife.OR_CLAIR, _eclat), 3.0, true)
