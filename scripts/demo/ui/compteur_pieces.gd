class_name CompteurPieces
extends Control
## Le compteur de pièces papillon : une pièce cuivrée (différente de la médaille d'or du score), le solde qui
## défile, et un « + 12 » ou « - 10 » à chaque mouvement. À un gain, quelques petites pièces tombent dans le
## compteur ; à une dépense, une pièce en sort. Les mouvements coup sur coup s'additionnent.
##
## Usage : `montrer(solde, montant)` ; montant 0 = afficher sans animation.

const TAILLE := Vector2(200, 56)
const NB_PIECES := 8            # petites pièces animées, au plus, quel que soit le montant
const DUREE_PIECE := 0.5
const CUMUL := 0.8              # s : en dessous, deux mouvements de même sens s'additionnent
const CUIVRE := Color("f0a06a")
const CUIVRE_CLAIR := Color("ffd9b0")
const CUIVRE_SOMBRE := Color("8a4526")
const DEPENSE := Color("ffb3a4")

var _total := 0
var _affiche := 0.0
var _montant := 0
var _montant_t := 99.0
var _tour := 0.0
var _rebond := 0.0             # écart d'échelle du nombre, ramené à 0 par un ressort
var _rebond_v := 0.0
## Petites pièces : [avancée (négative : pas encore partie), départ, entre dans le compteur ou en sort].
var _pieces: Array[Array] = []
var _nombre: Label
var _texte_montant: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = TAILLE
	size = TAILLE
	_nombre = ThemeLife.texte("0", 26, CUIVRE_CLAIR)
	_nombre.add_theme_font_override("font", ThemeLife.police_grasse())
	_nombre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nombre.position = Vector2(64, 0)
	_nombre.size = Vector2(TAILLE.x - 72, TAILLE.y)
	_nombre.pivot_offset = Vector2(0, TAILLE.y / 2.0)
	add_child(_nombre)
	_texte_montant = ThemeLife.texte("", 24, CUIVRE_CLAIR)
	_texte_montant.add_theme_font_override("font", ThemeLife.police_grasse())
	_texte_montant.visible = false
	add_child(_texte_montant)
	_ecrire()
	set_process(false)


func montrer(solde: int, montant := 0) -> void:
	_total = maxi(solde, 0)
	if montant == 0 or not is_visible_in_tree():
		_affiche = _total
		_ecrire()
		queue_redraw()
		return
	if _montant_t < CUMUL and signi(_montant) == signi(montant):
		_montant += montant
	else:
		_montant = montant
	_montant_t = 0.0
	_texte_montant.text = ("+ " if _montant > 0 else "- ") + ThemeLife.nombre(absi(_montant))
	_texte_montant.add_theme_color_override("font_color", CUIVRE_CLAIR if _montant > 0 else DEPENSE)
	_texte_montant.visible = true
	var entre := montant > 0
	for i in (clampi(ceili(montant / 2.0), 1, NB_PIECES) if entre else 1):
		if _pieces.size() >= NB_PIECES:
			break
		_pieces.append([-0.07 * i, Vector2(randf_range(40.0, 170.0), randf_range(84.0, 120.0)), entre])
	_rebond_v += 3.0 if entre else -1.6
	if entre:
		_tour = 1.0
	set_process(true)


## Ce qui est écrit en ce moment (pour les essais).
func texte() -> String:
	return _nombre.text


func _process(delta: float) -> void:
	# (Le compteur vit en temps réel : les ralentis du jeu ne le freinent pas.)
	delta = minf(delta / maxf(Engine.time_scale, 0.02), 0.05)
	if absf(_affiche - _total) > 0.01:
		_affiche = move_toward(_affiche, _total, maxf(12.0, absf(_total - _affiche) * 7.0) * delta)
		_ecrire()
	for i in range(_pieces.size() - 1, -1, -1):
		_pieces[i][0] += delta / DUREE_PIECE
		if _pieces[i][0] >= 1.0:
			if _pieces[i][2]:
				_rebond_v += 1.1     # chaque pièce qui arrive fait tinter le compteur
			_pieces.remove_at(i)
	_rebond_v += (-300.0 * _rebond - 13.0 * _rebond_v) * delta
	_rebond = clampf(_rebond + _rebond_v * delta, -0.3, 0.35)
	_nombre.scale = Vector2.ONE * (1.0 + _rebond)
	_tour = move_toward(_tour, 0.0, delta * 2.0)
	_montant_t += delta
	if _texte_montant.visible:
		var u := _montant_t / 1.5
		_texte_montant.position = Vector2(64, TAILLE.y + 12.0 - 18.0 * (1.0 - pow(1.0 - minf(u, 1.0), 3.0)))
		_texte_montant.modulate.a = 1.0 - smoothstep(0.65, 1.0, u)
		_texte_montant.visible = u < 1.0
	queue_redraw()
	if _pieces.is_empty() and absf(_rebond) < 0.002 and absf(_rebond_v) < 0.02 and _tour <= 0.0 \
			and not _texte_montant.visible and absf(_affiche - _total) <= 0.01:
		_rebond = 0.0
		_rebond_v = 0.0
		_nombre.scale = Vector2.ONE
		set_process(false)


func _ecrire() -> void:
	var t := ThemeLife.nombre(roundi(_affiche))
	if _nombre.text != t:
		_nombre.text = t


func _draw() -> void:
	var r := TAILLE.y / 2.0
	for i in 3:
		draw_circle(Vector2(r, r + 3), r + 2 - i * 2, Color(0, 0, 0, 0.1))
	draw_style_box(_fond(), Rect2(r * 0.5, 6, TAILLE.x - r * 0.5, TAILLE.y - 12))
	dessiner_piece(self, Vector2(r, r), (r - 2.0) * (1.0 + _rebond * 0.4), absf(cos(_tour * PI)))
	for i in _pieces.size():
		var u: float = _pieces[i][0]
		if u <= 0.0:
			continue
		var depart: Vector2 = _pieces[i][1]
		var p := depart.lerp(Vector2(r, r), u * u) + Vector2(0, -50.0 * sin(PI * u))
		if not _pieces[i][2]:
			p = Vector2(r, r).lerp(Vector2(r + 30.0, r + 90.0), u * u)      # une pièce qui s'en va
		dessiner_piece(self, p, 9.0, absf(cos(u * 9.0 + i)), 1.0 if _pieces[i][2] else 1.0 - u)


static var _style: StyleBoxFlat


static func _fond() -> StyleBoxFlat:
	if _style == null:
		_style = ThemeLife.cadre(ThemeLife.VIOLET, 999, 2, 0.0)
		_style.border_color = CUIVRE
		_style.shadow_size = 6
		_style.shadow_offset = Vector2(0, 3)
	return _style


## La pièce : tranche crantée, double cercle, papillon en relief. `face` : 1 de face, 0 de profil.
static func dessiner_piece(ci: CanvasItem, centre: Vector2, rayon: float, face := 1.0, opacite := 1.0) -> void:
	ci.draw_set_transform(centre, 0.0, Vector2(maxf(face, 0.14), 1.0))
	ci.draw_circle(Vector2.ZERO, rayon, Color(CUIVRE_SOMBRE, opacite))
	ci.draw_circle(Vector2(0, -rayon * 0.05), rayon * 0.9, Color(CUIVRE, opacite))
	if rayon > 14.0:
		for k in 20:
			var d := Vector2.from_angle(TAU * k / 20.0)
			ci.draw_line(d * rayon * 0.86, d * rayon * 0.97, Color(CUIVRE_CLAIR, opacite), 1.5)
		ci.draw_arc(Vector2.ZERO, rayon * 0.74, 0, TAU, 32, Color(CUIVRE_SOMBRE, opacite), 1.5, true)
	ThemeLife.dessiner_papillon(ci, Vector2(0, rayon * 0.06), rayon * 0.56, Color(CUIVRE_SOMBRE, opacite))
	ci.draw_circle(Vector2(-rayon * 0.4, -rayon * 0.45), rayon * 0.13, Color(1, 1, 1, 0.45 * opacite))
	ci.draw_set_transform(Vector2.ZERO)
