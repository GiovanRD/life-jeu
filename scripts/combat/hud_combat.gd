class_name HudCombat
extends CanvasLayer
## Affichage du combat, en haut de l'écran : vie, niveau et expérience, la vie du monstre visé,
## et les annonces (niveau gagné, nouvelle attaque…). Il ne se montre qu'en combat, ou juste après
## avoir gagné de l'expérience.

const OR := Color("e8b44c")
const VIOLET := Color(0.18, 0.08, 0.26, 0.7)

var combat: CombatJoueur
var _dessin: Control
var _annonce := ""
var _annonce_t := 0.0
var _visible_t := 0.0
var _vie_affichee := 1.0


func _ready() -> void:
	layer = 5
	_dessin = Control.new()
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dessin.draw.connect(_dessiner)
	add_child(_dessin)
	combat.etat_change.connect(func() -> void: _visible_t = 4.0)


func annoncer(texte: String, duree := 2.5) -> void:
	_annonce = texte
	_annonce_t = duree


func _process(delta: float) -> void:
	_annonce_t = maxf(0.0, _annonce_t - delta)
	_visible_t = maxf(0.0, _visible_t - delta)
	_vie_affichee = lerpf(_vie_affichee, combat.pv / combat.pv_max, minf(1.0, 4.0 * delta))
	var interface := get_tree().current_scene.get_node_or_null("Interface") if get_tree().current_scene else null
	visible = not (interface is CanvasLayer and not (interface as CanvasLayer).visible) or _annonce_t > 0.0
	_dessin.queue_redraw()


func _dessiner() -> void:
	var t := _dessin.size
	var police := ThemeDB.fallback_font
	var montrer := combat.en_garde or _visible_t > 0.0 or combat.pv < combat.pv_max
	if montrer:
		var largeur := minf(340.0, t.x * 0.4)
		var x := (t.x - largeur) * 0.5
		var y := 16.0
		# Vie.
		_dessin.draw_rect(Rect2(x - 3, y - 3, largeur + 6, 22), VIOLET)
		_dessin.draw_rect(Rect2(x, y, largeur * _vie_affichee, 16), Color(0.85, 0.25, 0.3))
		_dessin.draw_rect(Rect2(x, y, largeur * combat.pv / combat.pv_max, 16), Color(0.95, 0.35, 0.38))
		_dessin.draw_rect(Rect2(x - 3, y - 3, largeur + 6, 22), OR, false, 2.0)
		var texte := "%d / %d" % [int(ceil(combat.pv)), int(combat.pv_max)]
		_centre(police, texte, Vector2(t.x * 0.5, y + 13), 14, Color.WHITE)
		# Niveau et expérience.
		var p := combat.progression_niveau()
		y += 26.0
		_dessin.draw_rect(Rect2(x, y, largeur, 6), VIOLET)
		var k := 1.0 if p.y <= 0.0 else p.x / p.y
		_dessin.draw_rect(Rect2(x, y, largeur * k, 6), Color(0.75, 0.55, 1.0))
		_dessin.draw_string(police, Vector2(x - 62, y + 2), "Niv. %d" % combat.niveau, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, OR)
		var special := combat.nom_special_choisie()
		if special != "":
			var id: String = CombatJoueur.SPECIALES[combat.special_choisie]["id"]
			var reste: float = combat.recharges.get(id, 0.0)
			var s := special + ("  (%ds)" % ceili(reste) if reste > 0.0 else "  [R]")
			_dessin.draw_string(police, Vector2(x + largeur + 10, y + 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
					Color(0.8, 0.9, 1.0) if reste <= 0.0 else Color(0.7, 0.7, 0.75))
		# Le monstre visé.
		var cible := combat._cible
		if is_instance_valid(cible) and cible.vivant:
			y += 22.0
			var l2 := largeur * 0.7
			var x2 := (t.x - l2) * 0.5
			_dessin.draw_rect(Rect2(x2 - 2, y - 2, l2 + 4, 12), VIOLET)
			_dessin.draw_rect(Rect2(x2, y, l2 * cible.pv / cible.pv_max, 8), Color(0.9, 0.55, 0.2))
			_centre(police, cible.nom(), Vector2(t.x * 0.5, y + 26), 15, Color(1, 0.9, 0.8))
	if _annonce_t > 0.0:
		var a := minf(1.0, _annonce_t * 2.0)
		var lignes := _annonce.split("\n")
		for i in lignes.size():
			_centre(police, lignes[i], Vector2(t.x * 0.5, t.y * 0.3 + i * 34), 28 if i == 0 else 20, Color(OR, a))


func _centre(police: Font, texte: String, centre: Vector2, taille: int, couleur: Color) -> void:
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	_dessin.draw_string_outline(police, Vector2(centre.x - l * 0.5, centre.y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 5,
			Color(0.1, 0.04, 0.15, couleur.a))
	_dessin.draw_string(police, Vector2(centre.x - l * 0.5, centre.y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
