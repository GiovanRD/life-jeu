class_name JaugePapillon
extends Control
## Jauge d'énergie en forme de papillon (shader `shaders/ui/jauge_papillon.gdshader`) : les ailes se
## remplissent de lumière depuis le corps, avec une encoche dorée par palier.
## La valeur affichée rattrape la vraie en douceur ; chaque gain fait « respirer » la jauge.

const PALIERS: Array[float] = [15.0, 35.0, 55.0, 78.0, 100.0]
const SHADER := preload("res://shaders/ui/jauge_papillon.gdshader")

var _dessin: ColorRect
var _materiau: ShaderMaterial
var _pourcentage: Label
var _cible := 0.0
var _affiche := 0.0
var _eclat := 0.0
var _paliers_atteints := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_materiau = ShaderMaterial.new()
	_materiau.shader = SHADER
	var encoches := PackedFloat32Array()
	for p in PALIERS:
		encoches.append(_vers_aile(p))
	_materiau.set_shader_parameter("paliers", encoches)
	_dessin = ColorRect.new()
	_dessin.material = _materiau
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dessin)

	_pourcentage = ThemeLife.texte("0 %", ThemeLife.TAILLE_PETIT, ThemeLife.OR_CLAIR)
	_pourcentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pourcentage.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_pourcentage.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pourcentage.offset_top = -4
	_pourcentage.offset_bottom = 22
	add_child(_pourcentage)
	resized.connect(_adapter)
	_adapter()


func _adapter() -> void:
	pivot_offset = size / 2.0
	_materiau.set_shader_parameter("rapport", size.x / maxf(size.y, 1.0))


## Position d'une énergie (0..100) le long de l'aile (0..1) : le premier palier est vite visible.
static func _vers_aile(energie: float) -> float:
	return clampf(energie / 100.0, 0.0, 1.0)


func regler(energie: float, palier: int, instantane := false) -> void:
	var avant := _cible
	_cible = clampf(energie, 0.0, 100.0)
	_paliers_atteints = palier
	_materiau.set_shader_parameter("paliers_atteints", palier)
	if instantane:
		_affiche = _cible
	elif _cible > avant + 0.01:
		var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "scale", Vector2.ONE * 1.08, 0.08)
		t.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC)


## Grand éclat quand un palier est franchi.
func eclater() -> void:
	_eclat = 1.0
	var t := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE * 1.25, 0.12).set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "scale", Vector2.ONE, 0.9)


func _process(delta: float) -> void:
	_affiche = move_toward(_affiche, _cible, maxf(4.0, absf(_cible - _affiche) * 3.0) * delta)
	_eclat = move_toward(_eclat, 0.0, delta * 1.6)
	_materiau.set_shader_parameter("remplissage", _vers_aile(_affiche))
	_materiau.set_shader_parameter("eclat", _eclat * _eclat)
	_pourcentage.text = "%d %%" % roundi(_affiche)
