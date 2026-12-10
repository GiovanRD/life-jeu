class_name Carte
extends Control
## La carte du jeu, en plein écran, dessinée à partir des mêmes données que le monde
## (Relief pour le royaume, Ville pour les rues et les maisons) : elle reste juste quand le monde change.
##
## Deux échelles : « Cité » (rues, maisons, lieux) et « Royaume » (régions, rivière, routes, passages).
## Le joueur est une flèche dorée qui montre où il regarde, le chat un petit point rose.

signal fermee

const PARCHEMIN := Color("efe2c4")
const ENCRE := Color("4a3426")
const OR := Color("d9a43a")
const VIOLET := Color("3b1d5c")

var joueur: Joueur
var chat: Node3D
var echelle_cite := true

var _bouton_cite: Button
var _bouton_royaume: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 12)
	barre.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	barre.position.y = 14
	add_child(barre)
	_bouton_cite = _bouton("Cité", func(): _choisir(true))
	_bouton_royaume = _bouton("Royaume", func(): _choisir(false))
	barre.add_child(_bouton_cite)
	barre.add_child(_bouton_royaume)
	barre.add_child(_bouton("Fermer", func(): fermee.emit()))
	barre.resized.connect(func(): barre.position.x = (size.x - barre.size.x) * 0.5)


func ouvrir() -> void:
	var p := joueur.global_position
	echelle_cite = absf(p.x) < 112.0 and absf(p.z) < 112.0
	_choisir(echelle_cite)
	show()


func _choisir(cite: bool) -> void:
	echelle_cite = cite
	_bouton_cite.button_pressed = cite
	_bouton_royaume.button_pressed = not cite
	queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.toggle_mode = texte != "Fermer"
	b.custom_minimum_size = Vector2(130, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	return b


# ---------------------------------------------------------------- dessin

var _fond_royaume: ImageTexture
var _centre_monde := Vector2.ZERO
var _demi := 100.0
var _cadre := Rect2()


## Point du monde (x, z) -> point de l'écran.
func _vers_ecran(p: Vector2) -> Vector2:
	return _cadre.get_center() + (p - _centre_monde) / _demi * (_cadre.size.x * 0.5)


func _longueur(l: float) -> float:
	return l / _demi * (_cadre.size.x * 0.5)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.04, 0.12, 0.78))
	var cote := minf(size.x - 40.0, size.y - 100.0)
	_cadre = Rect2(Vector2((size.x - cote) * 0.5, 80.0), Vector2(cote, cote))
	draw_rect(_cadre.grow(8.0), OR)
	draw_rect(_cadre, PARCHEMIN)
	if echelle_cite:
		_centre_monde = Vector2(0, 0)
		_demi = 112.0
		_dessiner_cite()
	else:
		_centre_monde = Vector2(-330, -190)
		_demi = 560.0
		_dessiner_royaume()
	_dessiner_reperes()


func _dessiner_cite() -> void:
	# Remparts et tours.
	var r := Ville.REMPART
	var coins := [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]
	for i in 4:
		draw_line(_vers_ecran(coins[i]), _vers_ecran(coins[(i + 1) % 4]), Color("8d7d86"), _longueur(2.6))
	for p: Vector2 in coins + [Vector2(0, -r), Vector2(r, 0), Vector2(0, r)]:
		draw_circle(_vers_ecran(p), _longueur(4.6), Color("8d7d86"))
	# La porte : une ouverture dans le mur.
	var porte := Ville.PORTE
	draw_line(_vers_ecran(porte - Vector2(0, 4)), _vers_ecran(porte + Vector2(0, 4)), PARCHEMIN, _longueur(3.4))
	draw_rect(_rect_ecran(Rect2(porte.x - 3.5, porte.y - 10, 7, 6)), Color("8d7d86"))
	draw_rect(_rect_ecran(Rect2(porte.x - 3.5, porte.y + 4, 7, 6)), Color("8d7d86"))
	# Route vers les autres régions.
	for route in Relief.ROUTES:
		for i in route.size() - 1:
			draw_line(_vers_ecran(route[i]), _vers_ecran(route[i + 1]), Color("d8c6a8"), _longueur(6.0))
	# Rues.
	for rue in Ville.RUES:
		draw_rect(_rect_ecran(Ville._rect_rue(rue)), Color("d8c6a8"))
	# Place, terrasse, falaises, jardin.
	draw_rect(_rect_ecran(Rect2(-36.5, -34, 73, 68)), Color("f6eef0"))
	draw_rect(_rect_ecran(Rect2(-42, -78, 84, 44)), Color("ddd0da"))
	for s: float in [-1.0, 1.0]:
		draw_rect(_rect_ecran(Rect2(46.0 if s > 0 else -70.0, -38, 24, 40)), Color("a5929d"))
		draw_rect(_rect_ecran(Rect2(s * GrandePlace.X_VIADUC - 1.75, -34, 3.5, 62)), Color("cdbdc6"))
	draw_rect(_rect_ecran(Ville.JARDIN), Color("a9c98c"))
	draw_circle(_vers_ecran(Vector2(0, -8)), _longueur(6.7), Color("8fc6e8"))
	# Monument (ailes de papillon stylisées).
	var m := _vers_ecran(Vector2(0, -60))
	var l := _longueur(14.0)
	for s: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([m, m + Vector2(s * l * 2.0, -l * 1.1), m + Vector2(s * l * 1.6, l * 0.2)]), Color("b58ad6"))
		draw_colored_polygon(PackedVector2Array([m, m + Vector2(s * l * 1.4, l * 0.35), m + Vector2(s * l * 0.7, l * 1.0)]), Color("c9a2e6"))
	draw_rect(Rect2(m - Vector2(l * 0.35, l * 0.5), Vector2(l * 0.7, l)), Color("8b6aa8"))
	# Maisons.
	for maison in Ville.plan_maisons:
		draw_rect(_rect_ecran(maison), Color("c0806c"))
	# Grand Hall et Tour de la Lune.
	draw_rect(_rect_ecran(Rect2(-17, 76, 34, 18)), Color("9b78c0"))
	draw_circle(_vers_ecran(Vector2(61, -62)), _longueur(7.0), Color("9b78c0"))
	# Noms des lieux et des rues.
	for lieu in Ville.LIEUX:
		_texte(lieu[0], _vers_ecran(lieu[1]) + Vector2(0, -_longueur(4.0)), 15, VIOLET)
	for rue in Ville.RUES:
		var a: Vector2 = rue[1]
		var b: Vector2 = rue[2]
		var c := (a + b) * 0.5
		if rue[0] == "Grande-Rue":
			c = Vector2(0, 52)
		elif rue[0] == "Rue des Glycines":
			c = Vector2(-60, 42)
		var vertical := absf(b.y - a.y) > absf(b.x - a.x)
		_texte(rue[0], _vers_ecran(c), 12, ENCRE, PI * 0.5 if vertical else 0.0)
	_texte("Sortie → Forêt et Jardins", _vers_ecran(Vector2(-100, 26)), 13, ENCRE)


func _dessiner_royaume() -> void:
	# Relief (calculé une fois) : vallées claires, collines plus foncées, montagnes hors de la zone
	# jouable grisées, rivière en bleu.
	if _fond_royaume == null:
		var n := 140
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
		for j in n:
			for i in n:
				var x := _centre_monde.x - _demi + (i + 0.5) * 2.0 * _demi / n
				var z := _centre_monde.y - _demi + (j + 0.5) * 2.0 * _demi / n
				var h := Relief.hauteur(x, z)
				var t := clampf((h + 20.0) / 80.0, 0.0, 1.0)
				var c := Color("e8dcbc").lerp(Color("b4a283"), t)
				if Relief.distance_hors_jeu(x, z) > Relief.LIMITE:
					c = Color("a99a95").lerp(Color("7d6f78"), clampf(h / Relief.MONTAGNES, 0.0, 1.0))
				if h < Relief.RIVIERE_EAU + 0.5:
					c = Color("a9cfe0")
				img.set_pixel(i, j, c)
		_fond_royaume = ImageTexture.create_from_image(img)
	draw_texture_rect(_fond_royaume, _cadre, false)
	# Forêt, mare et ruisseau.
	var foret := PackedVector2Array()
	for p in Relief.contour_region("foret", 90, 8.0):
		foret.append(_vers_ecran(p))
	draw_colored_polygon(foret, Color(0.42, 0.6, 0.35, 0.75))
	for i in Relief.RUISSEAU.size() - 1:
		draw_line(_vers_ecran(Relief.RUISSEAU[i]), _vers_ecran(Relief.RUISSEAU[i + 1]), Color("6fb2d8"), 3.0)
	draw_circle(_vers_ecran(Relief.MARE), _longueur(Relief.MARE_RAYON), Color("6fb2d8"))
	# Plateau des Jardins, et sa falaise.
	var jardins := PackedVector2Array()
	for p in Relief.contour_region("jardins", 90, 8.0):
		jardins.append(_vers_ecran(p))
	draw_colored_polygon(jardins, Color(0.93, 0.62, 0.74, 0.75))
	# Cité.
	var r := Ville.REMPART
	draw_rect(_rect_ecran(Rect2(-r, -r, 2 * r, 2 * r)), Color("d9c9cf"))
	draw_rect(_rect_ecran(Rect2(-r, -r, 2 * r, 2 * r)), Color("8d7d86"), false, 2.0)
	draw_circle(_vers_ecran(Vector2(0, -50)), 6.0, Color("9b6fc4"))
	# Routes et ponts.
	for route in Relief.ROUTES:
		for i in route.size() - 1:
			draw_line(_vers_ecran(route[i]), _vers_ecran(route[i + 1]), Color("9d7b55"), 3.0)
	draw_line(_vers_ecran(Relief.PONT_EST), _vers_ecran(Relief.PONT_OUEST), Color("f4f0ea"), 5.0)
	draw_line(_vers_ecran(Relief.PONT_EST), _vers_ecran(Relief.PONT_OUEST), Color("8d7d86"), 1.0)
	draw_line(_vers_ecran(Relief.ESCALIER_BAS), _vers_ecran(Relief.ESCALIER_HAUT), Color("f2c14e"), 4.0)
	draw_line(_vers_ecran(Relief.LUCIOLES_BAS), _vers_ecran(Relief.LUCIOLES_HAUT), Color("9fe6ff"), 4.0)
	# Noms.
	_texte("Cité de la Chrysalide", _vers_ecran(Vector2(0, 130)), 16, VIOLET)
	_texte("Forêt des Murmures", _vers_ecran(Relief.FORET + Vector2(0, -40)), 18, Color("2f4f25"))
	_texte("Jardins du Crépuscule", _vers_ecran(Relief.JARDINS + Vector2(0, -20)), 18, Color("7a2f55"))
	_texte("Pont des Arches", _vers_ecran((Relief.PONT_EST + Relief.PONT_OUEST) * 0.5 + Vector2(0, 30)), 13, ENCRE)
	_texte("Escalier du Crépuscule", _vers_ecran((Relief.ESCALIER_BAS + Relief.ESCALIER_HAUT) * 0.5 + Vector2(60, 0)), 13, ENCRE)
	_texte("Pont des Lucioles", _vers_ecran((Relief.LUCIOLES_BAS + Relief.LUCIOLES_HAUT) * 0.5 + Vector2(55, 0)), 13, ENCRE)
	# Quais et dirigeables (en direct).
	var quais := Dirigeables.positions_quais()
	for i in quais.size():
		var q := _vers_ecran(quais[i])
		draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), Color("e8b44c"))
		draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), Color("5a3a1c"), false, 1.5)
		_texte("Quai — " + Dirigeables.NOMS[i], q + Vector2(0, 18), 12, ENCRE)
	var flotte := get_tree().current_scene.get_node_or_null("Dirigeables") as Dirigeables if get_tree().current_scene else null
	if flotte:
		for p: Vector3 in flotte.positions():
			var e := _vers_ecran(Vector2(p.x, p.z))
			draw_circle(e, 7.0, Color(0.95, 0.85, 0.6))
			draw_arc(e, 7.0, 0, TAU, 20, Color("5a3a1c"), 1.5)

## Joueur, chat, boussole et légende.
func _dessiner_reperes() -> void:
	var p := Vector2(joueur.global_position.x, joueur.global_position.z)
	if chat and chat.visible:
		var c := _vers_ecran(Vector2(chat.global_position.x, chat.global_position.z))
		if _cadre.has_point(c):
			draw_circle(c, 6.0, Color("ff8fc8"))
			draw_arc(c, 6.0, 0, TAU, 16, Color.WHITE, 1.5)
	var e := _vers_ecran(p)
	if _cadre.has_point(e):
		var regard := joueur.regard()
		var avant := Vector2(regard.x, regard.z).normalized()
		var cote := Vector2(-avant.y, avant.x)
		var taille := 14.0
		draw_circle(e, taille * 1.3, Color(1, 0.85, 0.4, 0.35))
		draw_colored_polygon(PackedVector2Array([e + avant * taille, e - avant * taille * 0.6 + cote * taille * 0.7,
				e - avant * taille * 0.25, e - avant * taille * 0.6 - cote * taille * 0.7]), OR)
		draw_polyline(PackedVector2Array([e + avant * taille, e - avant * taille * 0.6 + cote * taille * 0.7,
				e - avant * taille * 0.25, e - avant * taille * 0.6 - cote * taille * 0.7, e + avant * taille]), VIOLET, 2.0)
	else:
		# Hors de la carte : une flèche au bord montre la direction.
		var d := (e - _cadre.get_center()).normalized()
		var bord := _cadre.get_center() + d * (_cadre.size.x * 0.5 - 18.0)
		draw_circle(bord, 10.0, OR)
	# Boussole : le nord est en haut (vers le monument).
	var n := _cadre.position + Vector2(_cadre.size.x - 34, 40)
	draw_circle(n, 22.0, Color(1, 1, 1, 0.6))
	draw_colored_polygon(PackedVector2Array([n + Vector2(0, -18), n + Vector2(6, 0), n + Vector2(-6, 0)]), Color("b0302a"))
	draw_colored_polygon(PackedVector2Array([n + Vector2(0, 18), n + Vector2(6, 0), n + Vector2(-6, 0)]), ENCRE)
	_texte("N", n + Vector2(0, -26), 14, ENCRE)
	_texte("Toi", _cadre.position + Vector2(40, _cadre.size.y - 34), 14, ENCRE)
	draw_circle(_cadre.position + Vector2(18, _cadre.size.y - 38), 7.0, OR)
	_texte("Ton compagnon", _cadre.position + Vector2(130, _cadre.size.y - 34), 14, ENCRE)
	draw_circle(_cadre.position + Vector2(92, _cadre.size.y - 38), 6.0, Color("ff8fc8"))


func _rect_ecran(r: Rect2) -> Rect2:
	var a := _vers_ecran(r.position)
	var b := _vers_ecran(r.end)
	return Rect2(a, b - a)


func _texte(texte: String, centre: Vector2, taille: int, couleur: Color, angle := 0.0) -> void:
	var police := ThemeDB.fallback_font
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	draw_set_transform(centre, angle)
	draw_string_outline(police, Vector2(-largeur * 0.5, taille * 0.35), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 4, Color(PARCHEMIN, 0.9))
	draw_string(police, Vector2(-largeur * 0.5, taille * 0.35), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
	draw_set_transform(Vector2.ZERO, 0.0)
