class_name Banniere
extends Control
## Bannière de palier (« La fontaine chante ») : un ruban violet et or qui s'ouvre avec un rebond
## élastique au milieu de l'écran, reste un moment, puis s'envole en fondu.

const TEXTES := {
	1: "Les lanternes s'allument",
	2: "La fontaine chante",
	3: "Les glycines fleurissent",
	4: "Les vitraux s'éveillent",
	5: "La Chrysalide s'éveille !",
}

var _ruban: PanelContainer
var _surtitre: Label
var _titre: Label
var _tween: Tween
var _temps := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ruban = PanelContainer.new()
	var style := ThemeLife.cadre(Color(0.13, 0.06, 0.2, 0.9), 999, 3, 0.0)
	style.content_margin_left = 70
	style.content_margin_right = 70
	style.content_margin_top = 12
	style.content_margin_bottom = 16
	style.shadow_size = 26
	style.shadow_color = Color(0.9, 0.6, 0.2, 0.35)
	style.shadow_offset = Vector2.ZERO
	_ruban.add_theme_stylebox_override("panel", style)
	_ruban.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ruban)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", -2)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	_ruban.add_child(colonne)
	_surtitre = ThemeLife.texte("PALIER 1 / 5", ThemeLife.TAILLE_PETIT, ThemeLife.OR)
	_surtitre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeLife.en_titre(_surtitre, 700)
	colonne.add_child(_surtitre)
	_titre = ThemeLife.texte("", ThemeLife.TAILLE_GRAND, ThemeLife.OR_CLAIR)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeLife.en_titre(_titre)
	colonne.add_child(_titre)
	_ruban.draw.connect(_ornements)
	_ruban.visible = false


func montrer(palier: int) -> void:
	_surtitre.text = "ÉVEIL FINAL" if palier >= 5 else "PALIER %d / 5" % palier
	_titre.text = TEXTES.get(palier, "")
	ThemeLife.regler_texte(_titre, ThemeLife.TAILLE_ENORME if palier >= 5 else 46, ThemeLife.OR_CLAIR)
	ThemeLife.jouer_son("banniere")
	_ruban.visible = true
	_ruban.reset_size()
	await get_tree().process_frame
	_ruban.reset_size()
	var taille := _ruban.size
	_ruban.position = Vector2((size.x - taille.x) / 2.0, size.y * 0.33 - taille.y / 2.0)
	_ruban.pivot_offset = taille / 2.0
	_ruban.scale = Vector2(0.05, 0.6)
	_ruban.modulate = Color(1, 1, 1, 0)
	_titre.modulate.a = 0.0
	_surtitre.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel()
	_tween.tween_property(_ruban, "modulate:a", 1.0, 0.15)
	_tween.tween_property(_ruban, "scale:x", 1.0, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_ruban, "scale:y", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_surtitre, "modulate:a", 1.0, 0.3).set_delay(0.15)
	_tween.tween_property(_titre, "modulate:a", 1.0, 0.3).set_delay(0.25)
	_tween.chain().tween_interval(2.6 if palier < 5 else 3.6)
	_tween.chain().tween_property(_ruban, "position:y", _ruban.position.y - 50, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(_ruban, "modulate:a", 0.0, 0.5)
	_tween.chain().tween_callback(func() -> void: _ruban.visible = false)


func _process(delta: float) -> void:
	if _ruban.visible:
		_temps += delta
		_ruban.queue_redraw()


## Papillons dorés qui battent des ailes de chaque côté, et un reflet qui balaie le ruban.
func _ornements() -> void:
	var t := _ruban.size
	var battement := 0.65 + 0.35 * absf(sin(_temps * 5.0))
	ThemeLife.dessiner_papillon(_ruban, Vector2(36, t.y / 2.0), 22.0, ThemeLife.OR, battement)
	ThemeLife.dessiner_papillon(_ruban, Vector2(t.x - 36, t.y / 2.0), 22.0, ThemeLife.OR, battement)
	var x := fmod(_temps * 600.0, t.x * 2.5) - 60.0
	if x < t.x - 20.0 and x > 20.0:
		_ruban.draw_line(Vector2(x, 4), Vector2(x - 30, t.y - 4), Color(1, 0.95, 0.8, 0.18), 22.0)
