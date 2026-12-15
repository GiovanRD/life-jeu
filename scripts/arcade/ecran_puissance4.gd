class_name EcranPuissance4
extends EcranArcade
## L'écran de Puissance 4 : on clique une colonne, le jeton tombe. Clavier : 1 à 7, ou flèches et Entrée.

const C := ReglesPuissance4.C
const R := ReglesPuissance4.R
const PAS := 78.0
const COIN := Vector2(367, 87)
const GEMMES := ["rubis", "topaze"]
const NOMS := ["Rubis", "Topaze"]

static var _facade: ArrayMesh

var _colonne := -1
var _chute := 1.0                   # 0 = en haut, 1 = posé


func _init() -> void:
	jeu_id = "puissance4"


func couleur_place(i: int) -> Color:
	return [Color("d3204a"), Color("e0961c")][i]


func note_place(i: int) -> String:
	return NOMS[i]


static func centre(i: int) -> Vector2:
	return COIN + Vector2(i % C + 0.5, i / C + 0.5) * PAS


func _vue_changee(avant: Dictionary, meme: bool) -> void:
	if jeu.is_empty():
		return
	if meme and jeu["seq"] > avant["seq"] and jeu["dernier"] >= 0 and jeu["dernier"] != avant["dernier"]:
		_chute = 0.0
		son("lancer", 1.5, -8.0)
	elif not meme:
		_chute = 1.0
		_colonne = -1
	if jeu["fini"]:
		dire_si_change("")
	elif mon_tour():
		dire_si_change("À vous : choisissez une colonne")
	else:
		dire_si_change("Au tour de %s…" % nom_place(jeu["tour"]))


func _avancer_jeu(delta: float) -> bool:
	if _chute >= 1.0:
		return false
	var haut := maxf(1.0, int(jeu["dernier"]) / C + 1.0)
	_chute = minf(_chute + delta * 4.6 / sqrt(haut), 1.0)
	if _chute >= 1.0:
		son("jeton", randf_range(0.8, 0.95))
		effets.eclats(centre(jeu["dernier"]) + Vector2(0, 30), 5, couleur_place(1 - int(jeu["tour"])).lightened(0.4), 90.0)
	return true


func _sur_plateau(event: InputEvent, p: Vector2) -> void:
	var c := floori((p.x - COIN.x) / PAS)
	_colonne = c if c >= 0 and c < C else -1
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_jouer(_colonne)


func _jouer(c: int) -> void:
	if mon_tour() and _chute >= 1.0 and c >= 0 and ReglesPuissance4.libre(jeu["plateau"], c) >= 0:
		agir({"type": "jouer", "colonne": c})


func _touche_jeu(event: InputEventKey) -> bool:
	var n := event.physical_keycode - KEY_1
	if n < 0 or n >= C:
		n = event.keycode - KEY_KP_1
	if n >= 0 and n < C:
		_jouer(n)
		return true
	match event.keycode:
		KEY_LEFT:
			_colonne = posmod(_colonne - 1, C) if _colonne >= 0 else 3
		KEY_RIGHT:
			_colonne = posmod(_colonne + 1, C)
		KEY_ENTER, KEY_KP_ENTER, KEY_DOWN, KEY_SPACE:
			if not mon_tour():
				return false
			_jouer(_colonne)
		_:
			return false
	return true


# ---------------------------------------------------------------- dessin

## La façade percée de trous, devant les jetons.
static func _construire_facade() -> ArrayMesh:
	if _facade == null:
		var t := TraceCasino.new(0.0)
		var haut := Color("6a35a0")
		var bas := Color("341060")
		for i in C * R:
			var o := centre(i)
			var teinte := haut.lerp(bas, float(i / C) / R)
			for q in 4:
				var p := PackedVector2Array([o + Vector2.from_angle(PI * 0.5 * q + PI * 0.25) * PAS * 0.5 * sqrt(2.0)])
				p.append(o + Vector2.from_angle(PI * 0.5 * (q + 1)) * PAS * 0.5)
				for k in 9:
					p.append(o + Vector2.from_angle(PI * 0.5 * (q + 1 - k / 8.0)) * 32.0)
				p.append(o + Vector2.from_angle(PI * 0.5 * q) * PAS * 0.5)
				t.aplat(p, teinte)
		t.plume = 1.0
		for i in C * R:
			t.contour(TraceCasino.cercle(centre(i), Vector2(32.5, 32.5), 36), 4.5, Color("e2a741"))
			t.contour(TraceCasino.cercle(centre(i) - Vector2(0, 0.8), Vector2(33, 33), 36), 1.4, Color("fff0b8"))
		_facade = t.maillage()
	return _facade


func _dessiner_jeu(ci: Variant) -> void:
	var b: PackedByteArray = jeu["plateau"]
	ci.draw_rect(Rect2(COIN, Vector2(C, R) * PAS), Color("12051e"))
	var fini: bool = jeu["fini"]
	if _colonne >= 0 and mon_tour() and _chute >= 1.0:
		ci.draw_rect(Rect2(COIN.x + _colonne * PAS, COIN.y, PAS, R * PAS), Color(1, 0.9, 0.6, 0.16))
		var r := ReglesPuissance4.libre(b, _colonne)
		if r >= 0:
			DessinArcade.poser(ci, GEMMES[place], centre(r * C + _colonne), 64, 0.0, Color(1, 1, 1, 0.4))
	var ligne: Array = jeu["ligne"]
	for i in b.size():
		if b[i] == 0:
			continue
		var p := centre(i)
		if i == jeu["dernier"] and _chute < 1.0:
			p.y = lerpf(COIN.y - 20.0, p.y, _chute * _chute)
		var teinte := Color.WHITE if not fini or ligne.is_empty() or ligne.has(i) else Color(0.5, 0.45, 0.6)
		DessinArcade.poser(ci, GEMMES[b[i] - 1], p, 68, 0.0, teinte)
	ci.draw_mesh(_construire_facade(), null)
	if _chute >= 1.0:
		for i: int in ligne:
			ci.draw_arc(centre(i), 34.0, 0, TAU, 32, Color(1, 1, 0.8, 0.65 + 0.35 * sin(_horloge * 6.0)), 6.0, true)
		if ligne.is_empty() and jeu["dernier"] >= 0:
			ci.draw_arc(centre(jeu["dernier"]), 34.0, 0, TAU, 32, Color(1, 1, 1, 0.75), 3.0, true)
	if fini:
		return
	pastille(ci, Rect2(1010, 84, 246, 190))
	DessinCasino.texte(ci, "Au tour de", Vector2(1133, 112), 18, DOUX)
	DessinArcade.poser(ci, GEMMES[jeu["tour"]], Vector2(1133, 176), 78)
	DessinCasino.texte(ci, NOMS[jeu["tour"]], Vector2(1133, 242), 26, ThemeLife.OR_CLAIR)


func phrase_fin() -> String:
	match jeu["raison"]:
		"quatre":
			return "Quatre jetons alignés."
		"plein":
			return "Le plateau est plein."
		"temps":
			return "Temps de réflexion dépassé."
	return "Un joueur a quitté la table."


func texte_regles() -> String:
	return """Plateau de [b]7 colonnes et 6 rangées[/b]. Deux joueurs : [color=#ff8aa0][b]Rubis[/b][/color] et [color=#ffd25e][b]Topaze[/b][/color]. Le premier à jouer est tiré au sort.

À tour de rôle, chacun lâche un jeton dans une colonne : il tombe jusqu'à la case libre la plus basse.

[color=#ffe6a3][b]Victoire[/b][/color] : le premier à aligner [b]quatre jetons[/b] (ligne, colonne ou diagonale) gagne. Si le plateau est plein, c'est match nul.

[color=#ffe6a3][b]Commandes[/b][/color]
Cliquez ou touchez une colonne. Au clavier : touches 1 à 7, ou flèches puis Entrée."""
