class_name TapisRoulette
extends Control
## Le tapis de la roulette : on touche une case pour y poser le jeton choisi (clic droit pour le reprendre).
## Au clavier : flèches pour se déplacer, Entrée pour poser, Retour arrière pour reprendre.

signal pose(pari: String)
signal reprise(pari: String)

const CASE := Vector2(60, 64)
const ROUGE := Color("a8202c")
const NOIR := Color("1b1520")
const VERT := Color("0f6b42")
const FEUTRE := Color("115a3e")

## pari -> rectangle
var cases := {}
var mises := {}
var gagnant := -1                # numéro sorti, mis en valeur
var bloque := false
var _survol := ""
var _curseur := ""


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size = Vector2(CASE.x * 14, CASE.y * 5)
	cases["0"] = Rect2(0, 0, CASE.x, CASE.y * 3)
	for i in 36:
		cases[str(i + 1)] = Rect2(CASE.x * (1 + i / 3), CASE.y * (2 - i % 3), CASE.x, CASE.y)
	for i in 3:
		cases["colonne%d" % (i + 1)] = Rect2(CASE.x * 13, CASE.y * (2 - i), CASE.x, CASE.y)
		cases["douzaine%d" % (i + 1)] = Rect2(CASE.x * (1 + 4 * i), CASE.y * 3, CASE.x * 4, CASE.y)
	var simples := ["manque", "pair", "rouge", "noir", "impair", "passe"]
	for i in 6:
		cases[simples[i]] = Rect2(CASE.x * (1 + 2 * i), CASE.y * 4, CASE.x * 2, CASE.y)
	mouse_exited.connect(func() -> void: _survoler(""))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _a(p: Vector2) -> String:
	for pari: String in cases:
		if (cases[pari] as Rect2).has_point(p):
			return pari
	return ""


func _survoler(pari: String) -> void:
	if pari != _survol:
		_survol = pari
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_survoler(_a(event.position))
	elif event is InputEventMouseButton and event.pressed and not bloque:
		var pari := _a(event.position)
		if pari == "":
			return
		_curseur = pari
		if event.button_index == MOUSE_BUTTON_LEFT:
			pose.emit(pari)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			reprise.emit(pari)
		accept_event()
	elif event is InputEventKey and event.pressed:
		var d := Vector2.ZERO
		match event.keycode:
			KEY_LEFT:
				d = Vector2.LEFT
			KEY_RIGHT:
				d = Vector2.RIGHT
			KEY_UP:
				d = Vector2.UP
			KEY_DOWN:
				d = Vector2.DOWN
			KEY_ENTER, KEY_KP_ENTER:
				if _curseur != "" and not bloque:
					pose.emit(_curseur)
				accept_event()
				return
			KEY_BACKSPACE, KEY_DELETE:
				if _curseur != "" and not bloque:
					reprise.emit(_curseur)
				accept_event()
				return
			_:
				return
		if _deplacer(d):
			accept_event()


## Déplace le curseur ; faux au bord du tapis (la touche sert alors à passer au bouton voisin).
func _deplacer(d: Vector2) -> bool:
	if _curseur == "":
		_curseur = "17"
		queue_redraw()
		return true
	var r: Rect2 = cases[_curseur]
	var p := r.get_center() + d * (r.size * 0.5 + Vector2(8, 8))
	if d.x != 0.0 and r.size.y > CASE.y:
		p.y = CASE.y * 1.5
	var suivant := _a(p)
	if suivant == "":
		return false
	_curseur = suivant
	queue_redraw()
	return true


func centre(pari: String) -> Vector2:
	return position + (cases[pari] as Rect2).get_center()


func _draw() -> void:
	peindre(self)


func peindre(ci: Variant) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color("0c3d2a"), 14, 3, 0.0), Rect2(Vector2(-10, -10), size + Vector2(20, 20)))
	for pari: String in cases:
		var r: Rect2 = cases[pari]
		var fond := FEUTRE
		var texte := ""
		if pari.is_valid_int():
			fond = {"rouge": ROUGE, "noir": NOIR, "vert": VERT}[ReglesRoulette.couleur(pari.to_int())]
			texte = pari
		else:
			texte = {"rouge": "", "noir": "", "manque": "1 à 18", "passe": "19 à 36", "pair": "Pair", "impair": "Impair",
					"douzaine1": "1 à 12", "douzaine2": "13 à 24", "douzaine3": "25 à 36"}.get(pari, "2:1")
		var sorti := gagnant >= 0 and ReglesRoulette.gagne(pari, gagnant)
		if sorti:
			fond = fond.lerp(Color("ffcf5e"), 0.55 if pari == str(gagnant) else 0.28)
		elif pari == _survol and not bloque:
			fond = fond.lightened(0.18)
		ci.draw_rect(r, Color("e9bf62"))
		ci.draw_rect(r.grow(-1.5), fond)
		if pari == "rouge" or pari == "noir":
			var c := r.get_center()
			var l := PackedVector2Array([c + Vector2(-34, 0), c + Vector2(0, -20), c + Vector2(34, 0), c + Vector2(0, 20)])
			ci.draw_colored_polygon(l, Color("d93545") if pari == "rouge" else Color("08060a"))
			l.append(l[0])
			ci.draw_polyline(l, Color("e9bf62"), 2.0, true)
		else:
			DessinCasino.texte(ci, texte, r.get_center(), 25 if pari.is_valid_int() else 21, Color("fff3d8"))
		if pari == _curseur and has_focus():
			ci.draw_rect(r.grow(-3), ThemeLife.OR_CLAIR, false, 4.0)
	for pari: String in mises:
		DessinCasino.pile(ci, (cases[pari] as Rect2).get_center() + Vector2(0, 5), 22, mises[pari])
