class_name ThemeLife
extends RefCounted
## Le style de l'interface de la démo, en un seul endroit : couleurs, police, tailles de texte, cadres,
## boutons « juicy » et petit dessin de papillon.
##
## Polices : `FICHIER_TITRES` (Cinzel) et `FICHIER_TEXTES` (Nunito), graisses réglées ici.
## Les tailles sont en unités de l'écran virtuel (environ 640 de haut sur iPhone en paysage,
## 720 sur un PC en 1600×900).

const OR := Color("eab34a")
const OR_CLAIR := Color("ffe8b5")
const OR_SOMBRE := Color("8a5a1c")
const VIOLET := Color(0.12, 0.045, 0.19, 0.88)
const VIOLET_VIF := Color("713b91")
const VIOLET_NUIT := Color("160b22")
const BLANC := Color(1.0, 0.97, 0.92)
const CONTOUR := Color(0.08, 0.02, 0.12)
const OMBRE := Color(0, 0, 0, 0.5)

const COULEUR_TYPE := {
	"dore": Color("ffd25e"),
	"irise": Color("8fe9ff"),
	"legendaire": Color("ff7ad9"),
}
## Couleur du combo selon le multiplicateur (x1, x2, x3, x4).
const COULEUR_MULTIPLICATEUR: Array[Color] = [Color("fff3d6"), Color("ffd25e"), Color("ff8a3d"), Color("ff5fd2")]

const TAILLE_PETIT := 18
const TAILLE_NORMAL := 22
const TAILLE_MOYEN := 28
const TAILLE_GRAND := 40
const TAILLE_ENORME := 64
const TAILLE_TITRE := 150

const HAUTEUR_BOUTON := 64.0

## Polices validées : Cinzel (titres, logo, bannières, score) et Nunito (textes, boutons, combo).
## Toutes deux variables : on choisit la graisse avec FontVariation.
const FICHIER_TITRES := "res://polices/Cinzel.ttf"
const FICHIER_TEXTES := "res://polices/Nunito.ttf"
const GRAISSE_TEXTE := 700
const GRAISSE_TEXTE_FORT := 900
const GRAISSE_TITRE := 800

static var _polices := {}
static var _theme: Theme


static func _variation(fichier: String, graisse: int) -> Font:
	var cle := "%s:%d" % [fichier, graisse]
	if not _polices.has(cle):
		var base: Font = load(fichier) if ResourceLoader.exists(fichier) else ThemeDB.fallback_font
		var f := FontVariation.new()
		f.base_font = base
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): graisse}
		_polices[cle] = f
	return _polices[cle]


## Police des textes et des boutons (Nunito).
static func police(graisse := GRAISSE_TEXTE) -> Font:
	return _variation(FICHIER_TEXTES, graisse)


## Police des textes importants et des chiffres du combo (Nunito très grasse).
static func police_grasse() -> Font:
	return _variation(FICHIER_TEXTES, GRAISSE_TEXTE_FORT)


## Police des titres, du logo, des bannières et du score (Cinzel, effet gravure dorée).
static func police_titre(graisse := GRAISSE_TITRE) -> Font:
	return _variation(FICHIER_TITRES, graisse)


## Applique la police de titre à un texte.
static func en_titre(l: Control, graisse := GRAISSE_TITRE) -> void:
	l.add_theme_font_override("font", police_titre(graisse))


static func couleur_multiplicateur(m: int) -> Color:
	return COULEUR_MULTIPLICATEUR[clampi(m, 1, 4) - 1]


## Le thème posé sur la racine de l'interface : tous les textes, boutons et cadres en héritent.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = police()
	t.default_font_size = TAILLE_NORMAL

	t.set_color("font_color", "Label", BLANC)
	t.set_color("font_outline_color", "Label", CONTOUR)
	t.set_color("font_shadow_color", "Label", OMBRE)
	t.set_constant("outline_size", "Label", 7)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 3)
	t.set_constant("shadow_outline_size", "Label", 8)

	t.set_stylebox("panel", "PanelContainer", cadre())
	t.set_stylebox("panel", "Panel", cadre())

	for etat in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(etat, "Button", _style_bouton(etat, false))
	t.set_font_size("font_size", "Button", TAILLE_MOYEN)
	t.set_font("font", "Button", police_grasse())
	t.set_color("font_color", "Button", BLANC)
	t.set_color("font_hover_color", "Button", OR_CLAIR)
	t.set_color("font_pressed_color", "Button", OR_CLAIR)
	t.set_color("font_focus_color", "Button", BLANC)
	t.set_color("font_outline_color", "Button", CONTOUR)
	t.set_constant("outline_size", "Button", 6)

	t.set_stylebox("normal", "LineEdit", _style_champ(false))
	t.set_stylebox("focus", "LineEdit", _style_champ(true))
	t.set_font_size("font_size", "LineEdit", TAILLE_NORMAL)
	t.set_color("font_color", "LineEdit", BLANC)
	t.set_color("font_placeholder_color", "LineEdit", Color(BLANC, 0.4))
	t.set_color("caret_color", "LineEdit", OR)
	_theme = t
	return t


## Cadre violet translucide à bordure dorée, coins arrondis et ombre portée.
static func cadre(fond := VIOLET, rayon := 22, bordure := 3, marge := 22.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = OR
	s.set_border_width_all(bordure)
	s.set_corner_radius_all(rayon)
	s.set_content_margin_all(marge)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	s.anti_aliasing = true
	return s


static func _style_bouton(etat: String, principal: bool) -> StyleBoxFlat:
	var fond := Color(OR, 0.95) if principal else Color(VIOLET_VIF, 0.9)
	match etat:
		"hover":
			fond = fond.lightened(0.15)
		"pressed":
			fond = fond.lightened(0.3)
		"disabled":
			fond = Color(fond.darkened(0.4), 0.6)
	var s := cadre(fond, 999, 3, 0.0)
	s.content_margin_left = 30
	s.content_margin_right = 30
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.border_color = OR_CLAIR if principal else OR
	if etat == "focus":
		s.bg_color = Color(0, 0, 0, 0)
		s.border_color = OR_CLAIR
		s.shadow_size = 0
	if etat == "pressed":
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
	return s


static func _style_champ(actif: bool) -> StyleBoxFlat:
	var s := cadre(Color(0.05, 0.02, 0.09, 0.8), 14, 2, 12.0)
	s.border_color = OR_CLAIR if actif else Color(OR, 0.6)
	s.shadow_size = 0
	return s


## Un texte avec contour et ombre proportionnés à sa taille.
static func texte(contenu: String, taille := TAILLE_NORMAL, couleur := BLANC) -> Label:
	var l := Label.new()
	l.text = contenu
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	regler_texte(l, taille, couleur)
	return l


static func regler_texte(l: Label, taille: int, couleur := BLANC) -> void:
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_constant_override("outline_size", maxi(5, roundi(taille * 0.22)))
	l.add_theme_constant_override("shadow_offset_y", maxi(2, roundi(taille * 0.07)))
	l.add_theme_constant_override("shadow_outline_size", maxi(6, roundi(taille * 0.26)))


## Un bouton qui grossit au survol, s'enfonce à l'appui et rebondit en le relâchant.
static func bouton(contenu: String, action: Callable, principal := false) -> Button:
	var b := Button.new()
	b.text = contenu
	b.custom_minimum_size = Vector2(240, HAUTEUR_BOUTON)
	b.focus_mode = Control.FOCUS_ALL
	if principal:
		for etat in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(etat, _style_bouton(etat, true))
		for nom in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(nom, Color("2a1040"))
		b.add_theme_color_override("font_outline_color", Color(OR_CLAIR, 0.6))
		b.add_theme_constant_override("outline_size", 2)
	rendre_vivant(b)
	b.pressed.connect(func() -> void:
		jouer_son("ui_clic")
		action.call())
	return b


## Animations de survol et d'appui, pour n'importe quel bouton.
static func rendre_vivant(b: BaseButton) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.mouse_entered.connect(func() -> void: _echelle(b, 1.06, 0.18, Tween.TRANS_BACK))
	b.mouse_exited.connect(func() -> void: _echelle(b, 1.0, 0.18, Tween.TRANS_BACK))
	b.button_down.connect(func() -> void: _echelle(b, 0.9, 0.08, Tween.TRANS_QUAD))
	b.button_up.connect(func() -> void: _echelle(b, 1.0, 0.5, Tween.TRANS_ELASTIC))


static func _echelle(c: Control, valeur: float, duree: float, transition: Tween.TransitionType) -> void:
	if not c.is_inside_tree():
		return
	var t := c.create_tween().set_trans(transition).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", Vector2.ONE * valeur, duree)


## Apparition élastique : le contrôle surgit de `depuis` (échelle) et de `decalage` (position).
static func apparaitre(c: Control, delai := 0.0, decalage := Vector2(0, 30), depuis := 0.6,
		duree := 0.55) -> Tween:
	c.pivot_offset = c.size / 2.0
	c.modulate.a = 0.0
	c.scale = Vector2.ONE * depuis
	var t := c.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if decalage != Vector2.ZERO:
		var arrivee := c.position
		c.position = arrivee + decalage
		t.tween_property(c, "position", arrivee, duree).set_delay(delai)
	t.tween_property(c, "scale", Vector2.ONE, duree).set_delay(delai)
	t.tween_property(c, "modulate:a", 1.0, duree * 0.5).set_delay(delai)
	return t


## « 12 500 » : les milliers séparés par une espace, comme sur l'image de référence.
static func nombre(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = " " + s.right(3) + r
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + r


static var _texture_eclat: GradientTexture2D


## Petites lumières dorées pour l'interface (éclats du score, poussière du titre). Peu nombreuses,
## sur le processeur (CPUParticles2D) : légères sur iPhone.
static func particules_or(nombre: int, duree: float) -> CPUParticles2D:
	if _texture_eclat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_texture_eclat = GradientTexture2D.new()
		_texture_eclat.gradient = g
		_texture_eclat.fill = GradientTexture2D.FILL_RADIAL
		_texture_eclat.fill_from = Vector2(0.5, 0.5)
		_texture_eclat.fill_to = Vector2(1.0, 0.5)
		_texture_eclat.width = 32
		_texture_eclat.height = 32
	var p := CPUParticles2D.new()
	p.amount = nombre
	p.lifetime = duree
	p.texture = _texture_eclat
	var materiau := CanvasItemMaterial.new()
	materiau.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = materiau
	var teinte := Gradient.new()
	teinte.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	teinte.colors = PackedColorArray([Color(1, 0.97, 0.85, 1), Color(OR, 0.9), Color(OR, 0.0)])
	p.color_ramp = teinte
	return p


static func jouer_son(nom: String) -> void:
	if Son.instance:
		Son.instance.jouer(nom)


## Un papillon stylisé (icône), centré en `centre`. `battement` < 1 replie les ailes.
static func dessiner_papillon(ci: CanvasItem, centre: Vector2, taille: float, couleur: Color,
		battement := 1.0, contour := Color(0, 0, 0, 0)) -> void:
	for cote in [-1.0, 1.0]:
		var haute := _aile(Vector2(0.48, -0.26), Vector2(0.5, 0.36), -0.55, cote, centre, taille, battement)
		var basse := _aile(Vector2(0.32, 0.3), Vector2(0.3, 0.25), 0.6, cote, centre, taille, battement)
		ci.draw_colored_polygon(haute, couleur)
		ci.draw_colored_polygon(basse, couleur.darkened(0.12))
		if contour.a > 0.0:
			haute.append(haute[0])
			basse.append(basse[0])
			ci.draw_polyline(haute, contour, maxf(1.0, taille * 0.05), true)
			ci.draw_polyline(basse, contour, maxf(1.0, taille * 0.05), true)
		ci.draw_line(centre + Vector2(0, -0.42) * taille, centre + Vector2(0.22 * cote, -0.78) * taille,
				couleur, maxf(1.0, taille * 0.05), true)
	var corps := contour if contour.a > 0.0 else couleur.darkened(0.35)
	ci.draw_line(centre + Vector2(0, -0.45) * taille, centre + Vector2(0, 0.5) * taille, corps,
			maxf(2.0, taille * 0.12), true)


static func _aile(c: Vector2, r: Vector2, angle: float, cote: float, centre: Vector2, taille: float,
		battement: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var p := Vector2(cos(a) * r.x, sin(a) * r.y).rotated(angle) + c
		points.append(centre + Vector2(p.x * cote * battement, p.y) * taille)
	return points
