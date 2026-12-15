class_name EcranSnake
extends EcranDefi
## L'écran de Snake. Flèches, ZQSD, ou glisser le doigt ; Espace met en pause quand on joue seul.

const PAS := 22.0
const COIN := Vector2(387, 90)

var _serpent: SerpentArcade
var _cumul := 0.0
var _glisse := Vector2.INF          # départ du geste


func _init() -> void:
	jeu_id = "snake"


func _nouvelle(graine: int) -> void:
	_serpent = SerpentArcade.new(graine)
	_cumul = 0.0
	dire_si_change("")


func _score() -> int:
	return _serpent.score if _serpent else 0


func _preuve() -> Dictionary:
	return {"preuve": _serpent.virages, "pas": _serpent.pas}


func _jouer_temps(delta: float) -> void:
	_cumul += minf(delta, 0.25)
	while _actif and _cumul >= 1.0 / _serpent.vitesse():
		_cumul -= 1.0 / _serpent.vitesse()
		var avant := _serpent.score
		var niveau := _serpent.niveau()
		_serpent.avancer()
		var p := centre(_serpent.corps[0])
		match _serpent.evenement:
			"fruit":
				son("jeton", 1.0 + (_serpent.manges % 5) * 0.08)
				effets.eclats(p, 7, Color("ff9aa8"), 130.0)
				if _serpent.niveau() > niveau:
					effets.annonce(COIN + Vector2(SerpentArcade.NX, 6) * PAS * 0.5, "Niveau %d" % _serpent.niveau(), ThemeLife.OR_CLAIR, 34)
					son("gain")
			"or":
				son("gros_gain")
				effets.eclats(p, 18, ThemeLife.OR_CLAIR, 240.0)
				effets.annonce(p, "+%d" % (_serpent.score - avant), ThemeLife.OR_CLAIR, 34)
			"mort":
				effets.eclats(p, 16, Color("9ff0b0"), 200.0)
				_terminer()


static func centre(c: Vector2i) -> Vector2:
	return COIN + (Vector2(c) + Vector2(0.5, 0.5)) * PAS


func _tourner(d: int) -> void:
	if _actif and _serpent and not _pause:
		_serpent.tourner(d)


func _touche_jeu(event: InputEventKey) -> bool:
	if not _actif:
		return false
	match event.keycode:
		KEY_RIGHT:
			_tourner(0)
		KEY_DOWN:
			_tourner(1)
		KEY_LEFT:
			_tourner(2)
		KEY_UP:
			_tourner(3)
		KEY_SPACE:
			basculer_pause()
		_:
			# `physical` : les quatre touches sont au même endroit sur tous les claviers.
			var d: int = [KEY_D, KEY_S, KEY_A, KEY_W].find(event.physical_keycode)
			if d < 0:
				return false
			_tourner(d)
	return true


func _sur_plateau(event: InputEvent, p: Vector2) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_glisse = p if event.pressed else Vector2.INF
		if event.pressed and _pause:
			basculer_pause()
	elif event is InputEventMouseMotion and _glisse != Vector2.INF and p.distance_to(_glisse) > 24.0:
		var d := p - _glisse
		_tourner((0 if d.x > 0.0 else 2) if absf(d.x) > absf(d.y) else (1 if d.y > 0.0 else 3))
		_glisse = p


# ---------------------------------------------------------------- dessin

func _dessiner_plateau_vide(ci: Variant) -> void:
	super(ci)
	var t := TraceCasino.new(0.0)
	var r := Rect2(COIN, Vector2(SerpentArcade.NX, SerpentArcade.NY) * PAS)
	t.rectangle(r.grow(5), Color("c8963c"))
	t.rectangle(r, Color("143524"))
	for y in SerpentArcade.NY:
		for x in SerpentArcade.NX:
			if (x + y) % 2 == 0:
				t.rectangle(Rect2(COIN + Vector2(x, y) * PAS, Vector2(PAS, PAS)), Color("194330"))
	ci.draw_mesh(t.maillage(), null)


func _dessiner_jeu(ci: Variant) -> void:
	if _serpent == null or place < 0:
		DessinCasino.texte(ci, "Les joueurs jouent chacun sur leur écran", COIN + Vector2(253, 230), 22, ThemeLife.BLANC)
		return
	var battement := 1.0 + sin(_horloge * 6.0) * 0.08
	DessinArcade.poser(ci, "fruit", centre(_serpent.fruit), PAS * 1.25 * battement)
	if _serpent.dore != SerpentArcade.RIEN and (_serpent.dore_reste > 2.0 or fmod(_horloge, 0.24) > 0.1):
		DessinArcade.poser(ci, "fruit_or", centre(_serpent.dore), PAS * 1.7 * battement)
	var c := _serpent.corps
	var n := c.size()
	for passe in 2:
		for i in range(n - 1, 0, -1):
			var u := float(i) / n
			var l := lerpf(PAS * 0.86, PAS * 0.5, u) + (0.0 if passe else 3.0)
			var teinte := Color("0d3a20") if passe == 0 else Color("6fe08a").lerp(Color("1f8f52"), u)
			ci.draw_line(centre(c[i]), centre(c[i - 1]), teinte, l)
			ci.draw_circle(centre(c[i]), l * 0.5, teinte)
	DessinArcade.poser(ci, "tete_serpent", centre(c[0]), PAS * 1.35, Vector2(_serpent.direction).angle(), Color.WHITE if _serpent.vivant else Color(0.6, 0.6, 0.6))
	_dessiner_score(ci, ["Niveau %d" % _serpent.niveau(), "%d fruit%s" % [_serpent.manges, "s" if _serpent.manges > 1 else ""], texte_record()])
	_dessiner_compte(ci, COIN + Vector2(SerpentArcade.NX, SerpentArcade.NY) * PAS * 0.5)


func texte_regles() -> String:
	return """Dirigez le serpent sur une grille de 23 × 21 cases et avalez les fruits. Chaque fruit l'allonge et l'accélère. Toucher un mur ou sa propre queue termine la partie.

[color=#ffe6a3][b]Points[/b][/color]
Un fruit rapporte [b]10 points × le niveau[/b]. Le niveau monte tous les 5 fruits.
Tous les 7 fruits, un [color=#ffd25e][b]fruit d'or[/b][/color] apparaît pendant 6 secondes : il vaut [b]50 points × le niveau[/b].

[color=#ffe6a3][b]Commandes[/b][/color]
Flèches ou ZQSD ; au doigt, glissez dans la direction voulue. Espace : pause (quand on joue seul).

[color=#ffe6a3][b]À plusieurs[/b][/color]
Chacun joue sur son écran, avec les mêmes fruits au départ. Le meilleur score gagne."""
