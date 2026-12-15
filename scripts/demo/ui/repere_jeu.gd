class_name RepereJeu
extends Control
## Le repère posé sur la carte, vu dans le jeu : une petite épingle dorée au-dessus de l'endroit, avec son nom
## et la distance. Hors du champ, une flèche discrète au bord de l'écran montre de quel côté aller.
## Il s'efface tout seul quand on arrive (`arrive`).

signal arrive(nom: String)

const HAUTEUR := 5.0                # l'épingle flotte au-dessus du sol (m)
const PAS_DISTANCE := 5             # la distance affichée ne change pas à chaque pas

var joueur: Joueur
var marges := Vector4.ZERO

var _repere := {}
var _hauteur := 0.0
var _temps := 0.0
var _position := Vector2.ZERO       # lissée, pour ne pas sauter quand le repère sort du champ
var _direction := Vector2.ZERO      # vers où pointe la flèche (zéro : l'endroit est visible)
var _distance := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func regler(repere: Dictionary) -> void:
	_repere = repere
	visible = not repere.is_empty()
	if visible:
		var p: Vector2 = repere["point"]
		# (Au-dessus de l'eau, pas au fond.)
		_hauteur = maxf(Relief.hauteur(p.x, p.y), PlanLieux.EAU) + HAUTEUR
		_position = Vector2.ZERO


func _process(delta: float) -> void:
	if _repere.is_empty() or joueur == null:
		return
	_temps += delta
	var p: Vector2 = _repere["point"]
	_distance = p.distance_to(Vector2(joueur.global_position.x, joueur.global_position.z))
	# Arrivé : dans un lieu, pas la peine d'aller jusqu'au centre (il peut être au milieu du lac).
	if _distance < maxf(Carte.RAYON_REPERE, float(_repere["rayon"]) * 0.75):
		var nom: String = _repere["nom"]
		regler({})
		arrive.emit(nom)
		return
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var but := _placer(camera, Vector3(p.x, _hauteur, p.y))
	_position = but if _position == Vector2.ZERO else _position.lerp(but, 1.0 - exp(-18.0 * delta))
	queue_redraw()


## Où dessiner le repère, et vers où pointe la flèche s'il est hors du champ.
func _placer(camera: Camera3D, monde: Vector3) -> Vector2:
	var cadre := Rect2(marges.x + 70.0, marges.y + 190.0, size.x - marges.x - marges.z - 140.0,
			size.y - marges.y - marges.w - 190.0 - 195.0)
	var derriere := camera.is_position_behind(monde)
	if not derriere:
		var e := camera.unproject_position(monde)
		if cadre.grow_individual(30, 130, 30, 60).has_point(e):
			_direction = Vector2.ZERO
			return e
	# Direction à l'écran, d'après l'angle vu de la caméra : gauche, droite, ou derrière (en bas).
	var local := camera.global_transform.affine_inverse() * monde
	_direction = Vector2(local.x, maxf(local.z, 0.0) if derriere else 0.0)
	_direction = _direction.normalized() if _direction.length() > 0.01 else Vector2.DOWN
	var c := cadre.get_center()
	var k := minf(cadre.size.x * 0.5 / maxf(absf(_direction.x), 0.001), cadre.size.y * 0.5 / maxf(absf(_direction.y), 0.001))
	return c + _direction * k


func _draw() -> void:
	if _repere.is_empty() or _position == Vector2.ZERO:
		return
	var texte := "%d m" % (roundi(_distance / PAS_DISTANCE) * PAS_DISTANCE)
	var base := _position
	if _direction == Vector2.ZERO:
		base += Vector2(0, sin(_temps * 2.5) * 3.0)
		Carte.dessiner_epingle(self, base, 0.85)
		base.y -= 58.0
		if _repere["nom"] != "Repère":
			texte = "%s  ·  %s" % [_repere["nom"], texte]
	else:
		var c := base + _direction * (sin(_temps * 3.5) * 4.0)
		var o := _direction.orthogonal()
		draw_circle(base, 19.0, Color(ThemeLife.VIOLET, 0.7))
		draw_arc(base, 19.0, 0, TAU, 36, Color(ThemeLife.OR, 0.8), 2.0, true)
		draw_colored_polygon(PackedVector2Array([c + _direction * 12.0, c - _direction * 7.0 + o * 9.0, c - _direction * 3.0,
				c - _direction * 7.0 - o * 9.0]), ThemeLife.OR_CLAIR)
		base.y += 36.0
	var police := ThemeLife.police_grasse()
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	base.x = clampf(base.x - largeur * 0.5, marges.x + 10.0, size.x - marges.z - largeur - 10.0)
	draw_string_outline(police, base, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(ThemeLife.CONTOUR, 0.85))
	draw_string(police, base, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ThemeLife.OR_CLAIR)
