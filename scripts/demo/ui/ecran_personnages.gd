class_name EcranPersonnages
extends Control
## « Choisis ton personnage » : une carte par personnage avec son modèle 3D animé. On touche une carte pour
## la choisir (ou flèches gauche / droite), puis « Jouer » (ou Entrée). Échap revient au titre.
## Les modèles ne sont chargés que pendant que l'écran est ouvert.

signal choisi(id: String)
signal annule

const TAILLE_CARTE := Vector2(236, 400)
const DELAI_OUVERTURE := 0.35      # l'appui qui ouvre l'écran ne doit pas aussi choisir une carte

var _cartes: Array[Dictionary] = []     # {id, bouton, vue, modele, anim, dispo}
var _ligne: HBoxContainer
var _titre: Label
var _jouer: Button
var _index := 0
var _age := 0.0
var _ferme := true
var _studio: Sky                        # ce que reflètent les tenues


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fond := ColorRect.new()
	fond.color = Color(0.06, 0.02, 0.1, 0.72)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 18)
	centre.add_child(colonne)

	_titre = ThemeLife.texte("Choisis ton personnage", ThemeLife.TAILLE_GRAND, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(_titre)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(_titre)
	_ligne = HBoxContainer.new()
	_ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	_ligne.add_theme_constant_override("separation", 16)
	colonne.add_child(_ligne)
	for i in Personnages.LISTE.size():
		_ligne.add_child(_creer_carte(i))

	_jouer = ThemeLife.bouton("Jouer", valider, true)
	_jouer.focus_mode = Control.FOCUS_NONE
	_jouer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_jouer.custom_minimum_size.x = 320
	colonne.add_child(_jouer)
	visible = false


func _creer_carte(i: int) -> Button:
	var fiche := Personnages.LISTE[i]
	var dispo := Personnages.disponible(fiche["id"])
	var b := Button.new()
	b.custom_minimum_size = TAILLE_CARTE
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not dispo
	b.clip_contents = true
	ThemeLife.rendre_vivant(b)
	b.pressed.connect(func() -> void:
		if _age >= DELAI_OUVERTURE:
			choisir(i))
	var vue := SubViewportContainer.new()
	vue.stretch = true
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	vue.offset_bottom = -78
	b.add_child(vue)

	var textes := VBoxContainer.new()
	textes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textes.add_theme_constant_override("separation", -2)
	textes.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	textes.offset_top = -76
	textes.offset_bottom = -10
	b.add_child(textes)
	var nom := ThemeLife.texte(fiche["nom"], ThemeLife.TAILLE_MOYEN, ThemeLife.OR_CLAIR if dispo else Color(ThemeLife.BLANC, 0.5))
	var titre := ThemeLife.texte(fiche["titre"] if dispo else "Bientôt", 16, Color(ThemeLife.BLANC, 0.85 if dispo else 0.5))
	for l: Label in [nom, titre]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		textes.add_child(l)
	if not dispo:
		var mystere := ThemeLife.texte("?", ThemeLife.TAILLE_TITRE, Color(ThemeLife.OR, 0.35))
		ThemeLife.en_titre(mystere)
		mystere.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mystere.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mystere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mystere.offset_bottom = -78
		b.add_child(mystere)
	_cartes.append({"id": fiche["id"], "bouton": b, "vue": vue, "modele": null, "anim": null, "dispo": dispo})
	return b


## Un seul studio pour toutes les cartes : ses reflets ne sont calculés qu'une fois, à l'ouverture.
func _ciel_studio() -> Sky:
	if _studio == null:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/personnages/studio.gdshader")
		_studio = Sky.new()
		_studio.sky_material = m
		_studio.radiance_size = Sky.RADIANCE_SIZE_128
	return _studio


## Petite scène 3D indépendante de la carte : le personnage, trois lumières et sa caméra.
func _peupler(carte: Dictionary) -> void:
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	var monde := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cdb7e6")
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Le studio n'est pas affiché : il sert de reflet à l'or et au satin des tenues.
	e.sky = _ciel_studio()
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	monde.environment = e
	sv.add_child(monde)
	# Lumière principale, contre-jour violet et contre-jour doré qui accroche les broderies.
	for l in [[Vector3(-32, 150, 0), Color("ffe2b0"), 1.7], [Vector3(-15, -60, 0), Color("b78cff"), 0.8],
			[Vector3(-17, 52, 0), Color("ffc773"), 0.6]]:
		var lumiere := DirectionalLight3D.new()
		lumiere.rotation_degrees = l[0]
		lumiere.light_color = l[1]
		lumiere.light_energy = l[2]
		sv.add_child(lumiere)
	var modele := Node3D.new()
	sv.add_child(modele)
	var p := Personnages.creer(carte["id"])
	modele.add_child(p)
	carte["anim"] = Personnages.lecteur(p)
	(carte["anim"] as AnimationPlayer).play("Short_Breathe_and_Look_Around")
	(carte["anim"] as AnimationPlayer).animation_finished.connect(func(_n: StringName) -> void:
		(carte["anim"] as AnimationPlayer).play("Short_Breathe_and_Look_Around", 0.4))
	carte["modele"] = modele
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.position = Vector3(0, 1.0, -4.15)
	camera.rotation.y = PI
	sv.add_child(camera)
	(carte["vue"] as SubViewportContainer).add_child(sv)


func ouvrir() -> void:
	if not _ferme:
		return
	_ferme = false
	_age = 0.0
	visible = true
	for c in _cartes:
		if c["dispo"]:
			_peupler(c)
	var dernier := Personnages.dernier_choix()
	for i in _cartes.size():
		if _cartes[i]["id"] == dernier:
			_index = i
	_surligner()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	ThemeLife.jouer_son("ui_apparition")


func fermer() -> void:
	if _ferme:
		return
	_ferme = true
	visible = false
	for c in _cartes:
		for n in (c["vue"] as Node).get_children():
			n.queue_free()
		c["modele"] = null
		c["anim"] = null


func ouvert() -> bool:
	return not _ferme


func choisir(i: int) -> void:
	if i == _index or not _cartes[i]["dispo"]:
		return
	_index = i
	ThemeLife.jouer_son("ui_clic")
	_surligner()


## Carte suivante ou précédente, en sautant les personnages pas encore disponibles.
func _decaler(pas: int) -> void:
	var i := _index
	for essai in _cartes.size():
		i = posmod(i + pas, _cartes.size())
		if _cartes[i]["dispo"]:
			choisir(i)
			return


func valider() -> void:
	if _ferme or _age < DELAI_OUVERTURE:
		return
	var id: String = _cartes[_index]["id"]
	Personnages.retenir(id)
	fermer()
	choisi.emit(id)


func _surligner() -> void:
	for i in _cartes.size():
		var b: Button = _cartes[i]["bouton"]
		var actif := i == _index
		var s := ThemeLife.cadre(Color(0.27, 0.13, 0.42, 0.92) if actif else Color(0.12, 0.05, 0.19, 0.85), 24, 5 if actif else 2, 0.0)
		s.border_color = ThemeLife.OR_CLAIR if actif else Color(ThemeLife.OR, 0.45)
		for etat in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(etat, s)
		b.create_tween().tween_property(b, "modulate", Color.WHITE if actif else Color(0.72, 0.68, 0.78), 0.2)
	_jouer.text = "Jouer " + String(Personnages.LISTE[_index]["nom"])


func _process(delta: float) -> void:
	if _ferme:
		return
	_age += delta
	for i in _cartes.size():
		var m := _cartes[i]["modele"] as Node3D
		if m:
			# Le personnage choisi tourne doucement sur lui-même, pour montrer aussi sa cape ou sa robe.
			if i == _index:
				m.rotation.y += delta * 0.55
			else:
				# Les autres se balancent à peine : leurs broderies et leurs paillettes accrochent la lumière.
				m.rotation.y = lerp_angle(m.rotation.y, 0.16 * sin(_age * 0.7 + i * 1.4), 1.0 - exp(-4.0 * delta))


func _input(e: InputEvent) -> void:
	if _ferme or _age < DELAI_OUVERTURE:
		return
	if e.is_action_pressed("ui_left"):
		_decaler(-1)
	elif e.is_action_pressed("ui_right"):
		_decaler(1)
	elif e.is_action_pressed("ui_accept"):
		valider()
	elif e.is_action_pressed("ui_cancel"):
		fermer()
		annule.emit()
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()
