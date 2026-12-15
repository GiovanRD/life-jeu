class_name BulleAction
extends Button
## « E  Jouer à la roulette » : la bulle qui dit ce qu'on peut faire ici. Sur PC elle montre la touche ; partout,
## on peut aussi cliquer ou appuyer dessus (`pressed`).

const HAUTEUR := 56.0
const TOUCHE := 34.0

## La touche n'est dessinée que sur PC.
var avec_touche := true

var _voulu := ""
var _tween: Tween
var _temps := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, HAUTEUR)
	add_theme_font_size_override("font_size", ThemeLife.TAILLE_NORMAL)
	for etat in ["normal", "hover", "pressed"]:
		var s := ThemeLife.cadre(Color(ThemeLife.VIOLET_VIF.lerp(ThemeLife.VIOLET_NUIT, 0.2 if etat != "normal" else 0.55), 0.92), 999, 2, 0.0)
		s.content_margin_left = 62.0 if avec_touche else 28.0
		s.content_margin_right = 28.0
		s.shadow_size = 8
		add_theme_stylebox_override(etat, s)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	visible = false
	set_process(false)


## Affiche `texte` ("" = la bulle s'en va), centrée en `centre`.
func montrer(texte: String, centre: Vector2) -> void:
	if texte == _voulu:
		return
	_voulu = texte
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	mouse_filter = Control.MOUSE_FILTER_STOP if texte != "" else Control.MOUSE_FILTER_IGNORE
	if texte == "":
		_tween.tween_property(self, "modulate:a", 0.0, 0.14)
		_tween.tween_property(self, "scale", Vector2.ONE * 0.85, 0.14)
		_tween.chain().tween_callback(func() -> void:
			visible = false
			set_process(false))
		return
	text = texte
	if not visible:
		modulate.a = 0.0
		scale = Vector2.ONE * 0.6
	visible = true
	set_process(true)
	centrer(centre)
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func centrer(centre: Vector2) -> void:
	reset_size()
	position = centre - size / 2.0
	pivot_offset = size / 2.0


func _process(delta: float) -> void:
	_temps += delta
	if avec_touche:
		queue_redraw()


func _draw() -> void:
	if not avec_touche:
		return
	# La touche, qui s'enfonce de temps en temps.
	var appui := 2.0 * smoothstep(0.85, 1.0, sin(_temps * 3.0))
	var r := Rect2(16, (size.y - TOUCHE) / 2.0 - 2.0 + appui, TOUCHE, TOUCHE)
	var socle := StyleBoxFlat.new()
	socle.set_corner_radius_all(8)
	socle.bg_color = ThemeLife.OR_SOMBRE
	draw_style_box(socle, Rect2(r.position.x, r.position.y + 4.0 - appui, TOUCHE, TOUCHE))
	var dessus := socle.duplicate() as StyleBoxFlat
	dessus.bg_color = ThemeLife.OR_CLAIR
	draw_style_box(dessus, r)
	var police := ThemeLife.police_grasse()
	var largeur := police.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(police, r.get_center() + Vector2(-largeur / 2.0, 8), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("2a1040"))
