class_name CompteurCombo
extends Control
## Le combo : un médaillon avec le nombre de captures enchaînées et le multiplicateur. Il grossit avec
## le combo, tremble d'autant plus que le multiplicateur est haut, change de couleur (x1 blanc,
## x2 or, x3 orange, x4 magenta), et son anneau se vide pendant les 2,5 s avant que le combo retombe.

const DELAI_COMBO := 2.5
const RAYON := 54.0

## La partie (posée par le Hud) : l'anneau suit `partie.reste_combo()`, qui s'arrête pendant la pause.
var partie: Partie

var _combo := 0
var _multiplicateur := 1
var _reste := 0.0          # temps restant avant que le combo retombe
var _tremblement := 0.0
var _secousse := 0.0       # petite secousse supplémentaire à chaque capture
var _couleur := ThemeLife.COULEUR_MULTIPLICATEUR[0]
var _nombre: Label
var _mult: Label
var _legende: Label
var _contenu: Control
var _temps := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(RAYON * 2 + 20, RAYON * 2 + 20)
	_contenu = Control.new()
	_contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_contenu)
	_contenu.draw.connect(_dessiner)

	_nombre = _centre(ThemeLife.texte("0", 38), Vector2(0, -1))
	_legende = _centre(ThemeLife.texte("COMBO", 12, ThemeLife.OR_CLAIR), Vector2(0, -RAYON * 0.55))
	_mult = _centre(ThemeLife.texte("x1", 20, ThemeLife.OR), Vector2(0, RAYON * 0.5))
	_nombre.add_theme_font_override("font", ThemeLife.police_grasse())
	_mult.add_theme_font_override("font", ThemeLife.police_grasse())
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	visible = false


func _centre(l: Label, decalage: Vector2) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.position += decalage
	_contenu.add_child(l)
	l.resized.connect(func() -> void: l.pivot_offset = l.size / 2.0)
	return l


func changer(combo: int, multiplicateur: int) -> void:
	var monte := multiplicateur > _multiplicateur
	_combo = combo
	_multiplicateur = clampi(multiplicateur, 1, 4)
	_reste = DELAI_COMBO
	if combo < 2:
		_disparaitre()
		return
	_couleur = ThemeLife.couleur_multiplicateur(_multiplicateur)
	_nombre.text = str(combo)
	_mult.text = "x%d" % _multiplicateur
	ThemeLife.regler_texte(_nombre, 38, _couleur)
	ThemeLife.regler_texte(_mult, 20, _couleur)
	_tremblement = [0.0, 0.0, 1.2, 2.4, 3.6][_multiplicateur]
	_secousse = 5.0
	var taille := 1.0 + minf(combo, 40) * 0.012
	if not visible:
		visible = true
		modulate = Color.WHITE
		scale = Vector2.ZERO
		rotation = -0.4
		var a := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		a.tween_property(self, "scale", Vector2.ONE * taille, 0.45)
		a.tween_property(self, "rotation", 0.0, 0.45)
		return
	var t := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE * (taille + 0.22), 0.06).set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "scale", Vector2.ONE * taille, 0.6)
	var n := _nombre.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_nombre.scale = Vector2.ONE * 1.5
	n.tween_property(_nombre, "scale", Vector2.ONE, 0.3)
	if monte:
		_mult.scale = Vector2.ONE * 2.2
		_mult.rotation = 0.5
		var m := _mult.create_tween().set_parallel().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		m.tween_property(_mult, "scale", Vector2.ONE, 0.8)
		m.tween_property(_mult, "rotation", 0.0, 0.8)


## Le combo retombe : le médaillon rougit, tombe et s'efface.
func perdre() -> void:
	_combo = 0
	_reste = 0.0
	if not visible:
		return
	_tremblement = 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "modulate", Color(1.0, 0.45, 0.45, 0.0), 0.5)
	t.tween_property(self, "scale", Vector2.ONE * 0.6, 0.5)
	t.tween_property(self, "rotation", 0.35, 0.5)
	t.chain().tween_callback(func() -> void:
		visible = false
		rotation = 0.0
		_multiplicateur = 1)


func _disparaitre() -> void:
	if visible:
		perdre()


func cacher() -> void:
	visible = false
	_combo = 0
	_multiplicateur = 1


func _process(delta: float) -> void:
	if not visible:
		return
	_temps += delta
	if partie and partie.has_method("reste_combo"):
		_reste = partie.reste_combo() * DELAI_COMBO
	elif not get_tree().paused:
		_reste = maxf(_reste - delta, 0.0)
	_secousse = move_toward(_secousse, 0.0, delta * 30.0)
	var force := _tremblement + _secousse
	_contenu.position = Vector2(randf_range(-force, force), randf_range(-force, force)) * 0.6
	if _multiplicateur >= 4:
		_couleur = ThemeLife.COULEUR_MULTIPLICATEUR[3].lerp(ThemeLife.OR_CLAIR, 0.5 + 0.5 * sin(_temps * 9.0))
		_nombre.add_theme_color_override("font_color", _couleur)
	_contenu.queue_redraw()


func _dessiner() -> void:
	var c := size / 2.0
	var part := _reste / DELAI_COMBO
	# Ombre douce, fond, anneau de temps.
	for i in 4:
		_contenu.draw_circle(c + Vector2(0, 5), RAYON + 10 - i * 3, Color(0, 0, 0, 0.08))
	_contenu.draw_circle(c, RAYON, ThemeLife.VIOLET)
	_contenu.draw_arc(c, RAYON - 7, 0, TAU, 64, Color(0, 0, 0, 0.35), 8.0, true)
	if part > 0.0:
		var urgent := part < 0.3
		var couleur := _couleur if not urgent else _couleur.lerp(Color("ff4a4a"), 0.5 + 0.5 * sin(_temps * 25.0))
		_contenu.draw_arc(c, RAYON - 7, -PI / 2, -PI / 2 + TAU * part, 64, couleur, 8.0, true)
		var bout := c + Vector2.from_angle(-PI / 2 + TAU * part) * (RAYON - 7)
		_contenu.draw_circle(bout, 6.5, Color(1, 1, 1, 0.9))
	_contenu.draw_arc(c, RAYON, 0, TAU, 64, ThemeLife.OR, 3.0, true)
	_contenu.draw_arc(c, RAYON - 13, 0, TAU, 64, Color(ThemeLife.OR, 0.35), 1.5, true)
