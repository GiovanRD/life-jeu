class_name EcranChargement
extends CanvasLayer
## L'écran de chargement : un papillon qui bat des ailes, une phrase et une barre dorée.
## Il couvre tout pendant que le monde se construit, puis pendant `preparer_vues` : une caméra cachée derrière
## lui regarde chaque lieu, pour que textures, maillages et effets soient déjà dans la carte graphique quand
## la partie commence (sinon l'image se fige un instant à chaque découverte).

const IMAGES_PAR_VUE := 3

var avancement := 0.0
var _affiche := 0.0
var _temps := 0.0
var _fond: ColorRect
var _dessin: Control
var _texte: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fond = ColorRect.new()
	_fond.color = Color("1c0c2b")
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fond)
	_dessin = Control.new()
	_dessin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.draw.connect(_dessiner)
	_fond.add_child(_dessin)
	_texte = ThemeLife.texte("La Cité se prépare…", ThemeLife.TAILLE_MOYEN, ThemeLife.OR_CLAIR)
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_texte.anchor_top = 0.58
	_texte.anchor_bottom = 0.58
	_texte.offset_left = 0
	_texte.offset_right = 0
	_fond.add_child(_texte)


## Rien ne passe au jeu tant que l'écran est là.
func _input(_e: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_temps += delta
	_affiche = move_toward(_affiche, avancement, delta * 0.9)
	_dessin.queue_redraw()


func _dessiner() -> void:
	var t := _dessin.size
	var centre := Vector2(t.x * 0.5, t.y * 0.42)
	ThemeLife.dessiner_papillon(_dessin, centre, 64.0, ThemeLife.OR, 0.65 + 0.35 * absf(sin(_temps * 2.6)))
	var barre := Rect2(t.x * 0.32, t.y * 0.70, t.x * 0.36, 8.0)
	_dessin.draw_rect(barre, Color(ThemeLife.OR, 0.22))
	_dessin.draw_rect(Rect2(barre.position, Vector2(barre.size.x * _affiche, barre.size.y)), ThemeLife.OR_CLAIR)


## Regarde chaque vue [œil, point visé] quelques images ; `part` = avancement à la fin.
func preparer_vues(monde: Node3D, vues: Array, part := 1.0) -> void:
	_texte.text = "Les papillons prennent place…"
	var camera := Camera3D.new()
	camera.fov = 80.0
	camera.far = 3200.0
	monde.add_child(camera)
	var avant := get_viewport().get_camera_3d()
	camera.make_current()
	var depart := avancement
	for i in vues.size():
		camera.look_at_from_position(vues[i][0], vues[i][1])
		for k in IMAGES_PAR_VUE:
			await get_tree().process_frame
		avancement = lerpf(depart, part, float(i + 1) / vues.size())
	if is_instance_valid(avant):
		avant.make_current()
	camera.queue_free()


func fermer() -> void:
	set_process_input(false)
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_fond, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)
