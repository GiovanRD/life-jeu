class_name EcranTitre
extends Control
## L'écran titre : « LIFE » en grand et « Le Réveil de la Chrysalide » qui apparaissent en fondu doré,
## « Touche l'écran pour commencer » qui respire, et la caméra qui survole lentement la place
## (points de `PlaceEveil.camera_titre()`, interpolés en douceur).
## Au toucher (ou à une touche), la caméra plonge vers celle du joueur, puis `commencer` est émis.

signal commencer
## Le joueur a validé le titre : il reste à choisir le personnage, puis à appeler `plonger()`.
signal choisir_personnage

const DUREE_SEGMENT := 9.0
const DUREE_PLONGEON := 1.9
const SHADER_OR := preload("res://shaders/ui/texte_or.gdshader")

var place_eveil: PlaceEveil
var joueur: Joueur

var camera: Camera3D
var _points: Array[Transform3D] = []
var _t := 0.0
var _plonge := false
var _choix := false          # l'écran des personnages est ouvert par-dessus
var _pret := false           # on n'accepte le toucher qu'une fois le titre apparu
var _titre: Label
var _sous_titre: Label
var _invite: Label
var _voile: TextureRect
var _ornement: Control
var _poussieres: Array[CPUParticles2D] = []
var _image_dernier_appui := -1   # un clic souris et son toucher émulé arrivent la même image
var _temps := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Voile sombre en haut et en bas, pour la lisibilité.
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
	degrade.colors = PackedColorArray([Color(0.07, 0.02, 0.12, 0.75), Color(0.07, 0.02, 0.12, 0.0),
			Color(0.07, 0.02, 0.12, 0.0), Color(0.07, 0.02, 0.12, 0.85)])
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 128
	_voile = TextureRect.new()
	_voile.texture = texture
	_voile.stretch_mode = TextureRect.STRETCH_SCALE
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_voile)

	# Poussière dorée en trois profondeurs : fine et lointaine partout, plus dense en bas,
	# et quelques grosses lueurs floues tout près. Chaque couche dérive un peu (parallaxe).
	_poussieres = [
		_couche_poussiere(55, 9.0, 0.1, 0.28, 4.0, 12.0, Rect2(0, 0, 1, 1), 0.55),
		_couche_poussiere(55, 6.5, 0.22, 0.6, 10.0, 26.0, Rect2(0, 0.55, 1, 0.45), 0.9),
		_couche_poussiere(9, 6.0, 1.1, 2.0, 22.0, 40.0, Rect2(0, 0.3, 1, 0.7), 0.28),
	]
	resized.connect(_placer_poussieres)

	var materiau := ShaderMaterial.new()
	materiau.shader = SHADER_OR
	_titre = ThemeLife.texte("LIFE", ThemeLife.TAILLE_TITRE, Color.WHITE)
	_titre.add_theme_constant_override("outline_size", 22)
	_titre.add_theme_color_override("font_outline_color", Color(0.18, 0.06, 0.24))
	_titre.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_titre.add_theme_constant_override("shadow_offset_y", 8)
	_titre.material = materiau
	ThemeLife.en_titre(_titre, 900)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_titre, 0.13)

	_sous_titre = ThemeLife.texte("Le Réveil de la Chrysalide", 42, ThemeLife.OR_CLAIR)
	_sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeLife.en_titre(_sous_titre, 700)
	_place(_sous_titre, 0.43)

	_ornement = Control.new()
	_ornement.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ornement.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ornement.draw.connect(_dessiner_ornement)
	add_child(_ornement)

	var invite := "Touche l'écran pour commencer" if OS.has_feature("mobile") else "Clique ou appuie sur une touche pour commencer"
	_invite = ThemeLife.texte(invite, ThemeLife.TAILLE_MOYEN)
	_invite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_invite, 0.84)
	visible = false


## Une couche de poussière : `zone` est la part de l'écran (0..1) où elle naît.
func _couche_poussiere(nombre: int, duree: float, echelle_min: float, echelle_max: float, vitesse_min: float,
		vitesse_max: float, zone: Rect2, opacite: float) -> CPUParticles2D:
	var p := ThemeLife.particules_or(nombre, duree)
	p.preprocess = duree
	p.local_coords = true     # les grains suivent la dérive de leur couche
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.15, -1)
	p.spread = 30.0
	p.gravity = Vector2(0, -4)
	p.initial_velocity_min = vitesse_min
	p.initial_velocity_max = vitesse_max
	p.scale_amount_min = echelle_min
	p.scale_amount_max = echelle_max
	p.hue_variation_min = -0.03
	p.hue_variation_max = 0.04
	p.angular_velocity_min = -20.0
	p.angular_velocity_max = 20.0
	# Scintillement : l'éclat monte et retombe plusieurs fois pendant la vie de chaque grain.
	var teinte := Gradient.new()
	teinte.offsets = PackedFloat32Array([0.0, 0.12, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0])
	var a := PackedFloat32Array([0.0, 1.0, 0.35, 0.95, 0.3, 0.85, 0.4, 0.0])
	var couleurs := PackedColorArray()
	for i in a.size():
		couleurs.append(Color(ThemeLife.OR_CLAIR.lerp(ThemeLife.OR, float(i) / a.size()), a[i] * opacite))
	teinte.colors = couleurs
	p.color_ramp = teinte
	p.set_meta("zone", zone)
	add_child(p)
	return p


func _placer_poussieres() -> void:
	for p in _poussieres:
		var zone: Rect2 = p.get_meta("zone")
		var r := Rect2(zone.position * size, zone.size * size)
		p.set_meta("base", r.get_center())
		p.position = r.get_center()
		p.emission_rect_extents = r.size / 2.0


func _place(l: Label, hauteur: float) -> void:
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.anchor_top = hauteur
	l.anchor_bottom = hauteur
	l.offset_left = 0
	l.offset_right = 0
	l.resized.connect(func() -> void: l.pivot_offset = l.size / 2.0)
	add_child(l)


## Montre le titre et prend la main sur la caméra.
func ouvrir() -> void:
	visible = true
	_placer_poussieres()
	for p in _poussieres:
		p.restart()
		p.emitting = true
	modulate.a = 1.0
	_plonge = false
	_pret = false
	reprendre()
	_t = 0.0
	_points = place_eveil.camera_titre() if place_eveil else ([] as Array[Transform3D])
	if camera == null:
		camera = Camera3D.new()
		camera.name = "CameraTitre"
		camera.fov = 55.0
		camera.far = 3200.0
		add_child(camera)
	if not _points.is_empty():
		camera.global_transform = _points[0]
	camera.make_current()

	for l in [_titre, _sous_titre, _invite]:
		l.modulate = Color(1, 0.85, 0.5, 0.0)
	_voile.modulate.a = 0.0
	_titre.scale = Vector2.ONE * 1.25
	var t := create_tween().set_parallel()
	t.tween_property(_voile, "modulate:a", 1.0, 1.2)
	t.tween_property(_titre, "modulate", Color.WHITE, 1.8).set_delay(0.3)
	t.tween_property(_titre, "scale", Vector2.ONE, 2.4).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_sous_titre, "modulate", Color.WHITE, 1.4).set_delay(1.3)
	t.tween_property(_invite, "modulate", Color.WHITE, 1.0).set_delay(2.3)
	t.chain().tween_callback(func() -> void: _pret = true)
	ThemeLife.jouer_son("ui_apparition")


func fermer() -> void:
	visible = false
	for p in _poussieres:
		p.emitting = false
	_plonge = false


func _input(e: InputEvent) -> void:
	if not visible or _plonge or _choix:
		return
	var appui: bool = (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed) \
			or (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed)
	if not appui:
		return
	get_viewport().set_input_as_handled()
	# Clic souris + toucher émulé (ou l'inverse) : un seul appui compte.
	var image := Engine.get_process_frames()
	if image - _image_dernier_appui <= 1:
		return
	_image_dernier_appui = image
	if not _pret:
		# Impatient : on termine tout de suite l'apparition.
		for l in [_titre, _sous_titre, _invite, _voile]:
			l.modulate = Color.WHITE
		_titre.scale = Vector2.ONE
		_pret = true
		return
	_choix = true
	for l in [_titre, _sous_titre, _invite, _ornement]:
		l.visible = false
	choisir_personnage.emit()


## Retour de l'écran des personnages sans avoir choisi.
func reprendre() -> void:
	_choix = false
	for l in [_titre, _sous_titre, _invite, _ornement]:
		l.visible = true


## La caméra plonge vers le joueur, puis la partie commence.
func plonger() -> void:
	if _plonge or not visible:
		return
	_plonge = true
	ThemeLife.jouer_son("ui_clic")
	var depart := camera.global_transform
	var fov_depart := camera.fov
	var t := create_tween().set_parallel()
	t.tween_property(_invite, "scale", Vector2.ONE * 1.3, 0.25).set_trans(Tween.TRANS_BACK)
	t.tween_property(self, "modulate:a", 0.0, 0.7).set_delay(0.1)
	t.tween_method(func(k: float) -> void:
		var cible: Transform3D = joueur.camera.global_transform if joueur else depart
		var fov_cible: float = joueur.camera.fov if joueur else fov_depart
		var e := k * k * (3.0 - 2.0 * k)
		var e2 := 1.0 - pow(1.0 - k, 3.0)
		# Une courbe qui monte un peu avant de plonger sur l'épaule du joueur.
		var milieu := depart.origin.lerp(cible.origin, 0.5) + Vector3.UP * 6.0
		var a := depart.origin.lerp(milieu, e)
		var b := milieu.lerp(cible.origin, e)
		camera.global_transform = Transform3D(
				Basis(depart.basis.get_rotation_quaternion().slerp(cible.basis.get_rotation_quaternion(), e2)),
				a.lerp(b, e))
		camera.fov = lerpf(fov_depart, fov_cible, e), 0.0, 1.0, DUREE_PLONGEON)
	t.chain().tween_callback(func() -> void:
		if joueur:
			joueur.camera.make_current()
		fermer()
		commencer.emit())


func _process(delta: float) -> void:
	if not visible:
		return
	_temps += delta
	_ornement.queue_redraw()
	# Parallaxe légère : les couches proches dérivent plus que les lointaines.
	for i in _poussieres.size():
		var p := _poussieres[i]
		var profondeur := [0.3, 0.8, 2.0][i] as float
		var base: Vector2 = p.get_meta("base", p.position)
		p.position = base + Vector2(sin(_temps * 0.13), cos(_temps * 0.11) * 0.5) * 14.0 * profondeur
	if _pret and not _plonge:
		var r := 0.55 + 0.45 * (0.5 + 0.5 * sin(_temps * 2.6))
		_invite.modulate.a = r
		_invite.scale = Vector2.ONE * (1.0 + 0.04 * sin(_temps * 2.6))
	if _plonge or camera == null:
		return
	_t += delta
	camera.global_transform = _survol(_t)


## Survol : Catmull-Rom sur les positions, interpolation sphérique sur les orientations.
func _survol(temps: float) -> Transform3D:
	var n := _points.size()
	if n == 0:
		return camera.global_transform
	if n == 1:
		var base := _points[0]
		var derive := Vector3(sin(temps * 0.12) * 3.0, sin(temps * 0.21) * 0.8, cos(temps * 0.09) * 2.0)
		var t := Transform3D(base.basis.rotated(Vector3.UP, sin(temps * 0.1) * 0.08), base.origin + derive)
		return t
	var u := temps / DUREE_SEGMENT
	var i := floori(u) % n
	var f := u - floorf(u)
	f = f * f * (3.0 - 2.0 * f) * 0.35 + f * 0.65     # léger ralenti à chaque point de passage
	var p0 := _points[(i - 1 + n) % n].origin
	var p1 := _points[i].origin
	var p2 := _points[(i + 1) % n].origin
	var p3 := _points[(i + 2) % n].origin
	var pos: Vector3 = 0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f \
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f)
	var q := _points[i].basis.get_rotation_quaternion().slerp(_points[(i + 1) % n].basis.get_rotation_quaternion(), f)
	return Transform3D(Basis(q), pos)


## Deux traits dorés avec un papillon de part et d'autre du sous-titre.
func _dessiner_ornement() -> void:
	if _sous_titre.size.x <= 0.0:
		return
	var largeur := ThemeLife.police_titre(700).get_string_size(_sous_titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
	var y := _sous_titre.position.y + _sous_titre.size.y / 2.0
	var cx := size.x / 2.0
	var a := _sous_titre.modulate.a
	var couleur := Color(ThemeLife.OR, a)
	var battement := 0.6 + 0.4 * absf(sin(_temps * 3.0))
	for cote: float in [-1.0, 1.0]:
		var debut := cx + cote * (largeur / 2.0 + 24.0)
		var fin := cx + cote * (largeur / 2.0 + 150.0)
		_ornement.draw_line(Vector2(debut, y), Vector2(fin, y), couleur, 2.0, true)
		_ornement.draw_circle(Vector2(fin, y), 4.0, couleur)
		ThemeLife.dessiner_papillon(_ornement, Vector2(debut + cote * 40.0, y - 22.0), 18.0, couleur, battement)
