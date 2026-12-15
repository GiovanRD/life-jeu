class_name BoutonRond
extends Button
## Petit bouton rond violet et or avec une icône dessinée en code (menu, carte, photo, amis…), comme les
## boutons ronds de l'image de référence. Il marche au doigt comme à la souris.

var icone := "menu"
var rayon := 30.0


static func creer(nom_icone: String, action: Callable, r := 30.0) -> BoutonRond:
	var b := BoutonRond.new()
	b.icone = nom_icone
	b.rayon = r
	b.custom_minimum_size = Vector2(r, r) * 2.0
	b.size = b.custom_minimum_size
	b.focus_mode = Control.FOCUS_NONE
	var vide := StyleBoxEmpty.new()
	for etat in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(etat, vide)
	ThemeLife.rendre_vivant(b)
	b.pressed.connect(func() -> void:
		ThemeLife.jouer_son("ui_clic")
		action.call())
	return b


func _draw() -> void:
	var c := size / 2.0
	for i in 3:
		draw_circle(c + Vector2(0, 3), rayon + 4 - i * 2, Color(0, 0, 0, 0.12))
	var fond := ThemeLife.VIOLET.lightened(0.15) if is_hovered() or button_pressed else ThemeLife.VIOLET
	draw_circle(c, rayon, fond)
	draw_arc(c, rayon - 1.5, 0, TAU, 48, ThemeLife.OR, 2.5, true)
	draw_arc(c, rayon - 6, 0, TAU, 48, Color(ThemeLife.OR, 0.25), 1.0, true)
	var o := ThemeLife.OR_CLAIR
	var s := rayon * 0.42
	match icone:
		"menu":
			for k in [-1, 0, 1]:
				draw_line(c + Vector2(-s, k * s * 0.6), c + Vector2(s, k * s * 0.6), o, 3.5, true)
		"photo":
			draw_rect(Rect2(c + Vector2(-s, -s * 0.55), Vector2(s * 2, s * 1.4)), o, false, 3.0, true)
			draw_rect(Rect2(c + Vector2(-s * 0.4, -s * 0.85), Vector2(s * 0.8, s * 0.3)), o, true)
			draw_arc(c + Vector2(0, s * 0.15), s * 0.42, 0, TAU, 24, o, 3.0, true)
		"amis":
			draw_circle(c + Vector2(-s * 0.45, -s * 0.35), s * 0.32, o)
			draw_circle(c + Vector2(s * 0.5, -s * 0.45), s * 0.28, Color(o, 0.7))
			draw_arc(c + Vector2(-s * 0.45, s * 0.75), s * 0.6, PI, TAU, 16, o, 4.0, true)
			draw_arc(c + Vector2(s * 0.5, s * 0.55), s * 0.5, PI, TAU, 16, Color(o, 0.7), 3.5, true)
		"carte":
			# Une carte pliée en trois volets, avec un repère.
			var haut := [-0.75, -0.45, -0.75, -0.45]
			var bord := PackedVector2Array()
			for k in 4:
				bord.append(c + Vector2(lerpf(-s, s, k / 3.0), s * haut[k]))
			for k in 4:
				bord.append(c + Vector2(lerpf(s, -s, k / 3.0), s * (haut[3 - k] + 1.3)))
			bord.append(bord[0])
			draw_polyline(bord, o, 3.0, true)
			for k in [1, 2]:
				draw_line(bord[k], bord[7 - k], Color(o, 0.6), 2.0, true)
			draw_circle(c + Vector2(s * 0.66, -s * 0.05), s * 0.17, o)
		"plus":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), o, 4.0, true)
			draw_line(c + Vector2(0, -s), c + Vector2(0, s), o, 4.0, true)
		"moi":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.75, s * 0.8), c + Vector2(0, s * 0.35),
					c + Vector2(-s * 0.75, s * 0.8)]), o)
		"moins":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), o, 4.0, true)
		"retour":
			draw_line(c + Vector2(-s, -s), c + Vector2(s, s), o, 4.0, true)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), o, 4.0, true)
