class_name EcranEnchere
extends EcranArcade
## L'écran d'Enchère royale : désigner trois cases (toucher les deux bouts suffit), puis répartir ses points.

const N := ReglesEnchere.N
const PAS := 41.0
const COIN := Vector2(414.5, 99)
const GEMMES := ["rubis", "saphir"]
const NOMS := ["Rubis", "Saphir"]

var _choix: Array[int] = []
var _survol := -1
var _mises: Array[int] = [1, 1, 1]
var _moins: Array[Button] = []
var _plus: Array[Button] = []
var _valider: Button
var _pose := 1.0                    # apparition des trois derniers jetons


func _init() -> void:
	jeu_id = "enchere"


func couleur_place(i: int) -> Color:
	return [Color("d3204a"), Color("2a78d8")][i]


func note_place(i: int) -> String:
	return "%s · %d points" % [NOMS[i], jeu["points"][i]]


static func centre(i: int) -> Vector2:
	return COIN + Vector2(i % N + 0.5, i / N + 0.5) * PAS


func _monter_jeu() -> void:
	for k in 3:
		_moins.append(bouton("–", Rect2(290 + k * 174, 576, 52, 58), _changer.bind(k, -1), false, 30))
		_plus.append(bouton("+", Rect2(398 + k * 174, 576, 52, 58), _changer.bind(k, 1), false, 30))
	_valider = bouton("Miser", Rect2(820, 576, 178, 58), _envoyer, true, 26)


func _vue_changee(avant: Dictionary, meme: bool) -> void:
	if jeu.is_empty():
		_choix.clear()
		return
	var nouveau: bool = not meme or jeu["tour"] != avant["tour"] or jeu["phase"] != avant["phase"]
	if nouveau:
		_choix.clear()
		if jeu["phase"] == ReglesEnchere.MISER:
			_mises = [1, 1, 1]
			if meme:
				son("cran", 1.3)
	if meme and jeu["dernier"] != avant["dernier"]:
		_pose = 0.0
		var d: Dictionary = jeu["dernier"]
		for k in 3:
			var c: int = d["cases"][k]
			_plus_tard(0.15 + k * 0.28, func() -> void:
				son("jeton", 0.9 + k * 0.1)
				effets.eclats(centre(c), 8, couleur_place(d["pris"][k]).lightened(0.4), 120.0))
	elif not meme:
		_pose = 1.0
	if jeu["fini"]:
		dire_si_change("")
	elif not mon_tour():
		dire_si_change("%s choisit trois cases…" % nom_place(jeu["choisit"]) if jeu["phase"] == ReglesEnchere.CHOISIR else \
				("%s mise en secret…" % nom_place(1 - place) if place >= 0 else "Les deux joueurs misent…"))
	elif jeu["phase"] == ReglesEnchere.CHOISIR:
		dire_si_change("À vous : touchez trois cases libres alignées")
	else:
		dire_si_change("Répartissez vos %d points, 1 au moins par case" % jeu["points"][place], 21)


func _boutons_jeu() -> void:
	if _valider == null:
		return
	var mise: bool = mon_tour() and jeu["phase"] == ReglesEnchere.MISER
	var choisir: bool = mon_tour() and jeu["phase"] == ReglesEnchere.CHOISIR
	_valider.visible = mise or choisir
	for k in 3:
		_moins[k].visible = mise
		_plus[k].visible = mise
		if mise:
			_moins[k].disabled = _mises[k] <= 1
			_plus[k].disabled = _total() >= int(jeu["points"][place])
	if choisir:
		_valider.text = "Valider"
		_valider.disabled = ReglesEnchere.segment(jeu["plateau"], _choix).is_empty()
		_valider.position.x = 551.0
	elif mise:
		_valider.text = "Miser %d" % _total()
		_valider.disabled = false
		_valider.position.x = 820.0


func _total() -> int:
	return _mises[0] + _mises[1] + _mises[2]


func _changer(k: int, d: int) -> void:
	if mon_tour() and _mises[k] + d >= 1 and _total() + d <= int(jeu["points"][place]):
		_mises[k] += d
		son("jeton", 1.0 + _mises[k] * 0.03, -4.0)
	_redessiner = 0.3
	_actualiser()


func _envoyer() -> void:
	if not mon_tour() or not _valider.visible or _valider.disabled:
		return
	if jeu["phase"] == ReglesEnchere.CHOISIR:
		agir({"type": "choisir", "cases": _choix.duplicate()})
	else:
		agir({"type": "miser", "mises": _mises.duplicate()})


func _avancer_jeu(delta: float) -> bool:
	_pose = minf(_pose + delta * 1.1, 1.0)
	return _pose < 1.0


func _sur_plateau(event: InputEvent, p: Vector2) -> void:
	var c := Vector2i(((p - COIN) / PAS).floor())
	_survol = c.y * N + c.x if c.x >= 0 and c.x < N and c.y >= 0 and c.y < N else -1
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _survol >= 0:
		_toucher(_survol)


func _toucher(i: int) -> void:
	if not mon_tour() or jeu["phase"] != ReglesEnchere.CHOISIR or jeu["plateau"][i] != 0:
		return
	son("clic", 1.2)
	if _choix.has(i):
		_choix.erase(i)
	else:
		if _choix.size() == 3:
			_choix.clear()
		_choix.append(i)
		if _choix.size() == 2:      # les deux bouts : la case du milieu vient toute seule
			var milieu := (_choix[0] + _choix[1]) / 2
			if (_choix[0] + _choix[1]) % 2 == 0 and not ReglesEnchere.segment(jeu["plateau"], [_choix[0], milieu, _choix[1]] as Array[int]).is_empty():
				_choix.append(milieu)
		elif _choix.size() == 3 and ReglesEnchere.segment(jeu["plateau"], _choix).is_empty():
			_choix = [i]            # ne s'aligne pas : on repart de cette case
	_redessiner = 0.3
	_actualiser()


func _touche_jeu(event: InputEventKey) -> bool:
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and _valider.visible:
		_envoyer()
		return true
	return false


# ---------------------------------------------------------------- dessin

func _dessiner_jeu(ci: Variant) -> void:
	var b: PackedByteArray = jeu["plateau"]
	var cote := N * PAS
	ci.draw_rect(Rect2(COIN - Vector2(4, 4), Vector2(cote + 8, cote + 8)), Color("c8963c"))
	ci.draw_rect(Rect2(COIN, Vector2(cote, cote)), Color("1d0b30"))
	for i in b.size():
		var p := centre(i)
		ci.draw_rect(Rect2(p - Vector2(PAS, PAS) * 0.5 + Vector2(1, 1), Vector2(PAS - 2, PAS - 2)), Color("3a1b5c") if (i / N + i % N) % 2 == 0 else Color("321650"))
	for k in N:
		DessinCasino.texte(ci, "ABCDEFGHIJK"[k], Vector2(COIN.x + (k + 0.5) * PAS, COIN.y - 9), 12, Color(DOUX, 0.8))
		DessinCasino.texte(ci, str(k + 1), Vector2(COIN.x - 16, COIN.y + (k + 0.5) * PAS), 13, Color(DOUX, 0.8))
	var zone: Array = jeu["cases"] if jeu["phase"] == ReglesEnchere.MISER else _choix
	for i: int in zone:
		ci.draw_rect(Rect2(centre(i) - Vector2(PAS, PAS) * 0.5 + Vector2(2, 2), Vector2(PAS - 4, PAS - 4)), Color(1.0, 0.82, 0.35, 0.55 + 0.2 * sin(_horloge * 5.0)))
	if mon_tour() and jeu["phase"] == ReglesEnchere.CHOISIR and _survol >= 0 and b[_survol] == 0:
		ci.draw_rect(Rect2(centre(_survol) - Vector2(PAS, PAS) * 0.5 + Vector2(2, 2), Vector2(PAS - 4, PAS - 4)), Color(1, 0.9, 0.6), false, 2.0)
	var d: Dictionary = jeu["dernier"]
	var ligne: Array = jeu["ligne"]
	for i in b.size():
		if b[i] == 0:
			continue
		var taille := 37.0
		if not d.is_empty() and (d["cases"] as Array).has(i):
			var u := clampf((_pose * 1.0 - 0.14 - (d["cases"] as Array).find(i) * 0.28) * 5.0, 0.0, 1.0)
			taille *= 1.0 if _pose >= 1.0 else ease(u, 0.4) * (1.0 + 0.3 * sin(u * PI))
			if not jeu["fini"]:
				ci.draw_arc(centre(i), 19.5, 0, TAU, 24, Color(1, 1, 1, 0.7), 2.0, true)
		if taille > 1.0:
			DessinArcade.poser(ci, GEMMES[b[i] - 1], centre(i), taille, 0.0, Color.WHITE if ligne.is_empty() or ligne.has(i) else Color(0.5, 0.45, 0.6))
	for i: int in ligne:
		ci.draw_arc(centre(i), 19.5, 0, TAU, 24, Color(1, 1, 0.8, 0.7 + 0.3 * sin(_horloge * 6.0)), 4.0, true)
	if mon_tour() and jeu["phase"] == ReglesEnchere.MISER:
		for k in 3:
			var x := 370.0 + k * 174.0
			DessinCasino.texte(ci, str(_mises[k]), Vector2(x, 598), 30, ThemeLife.OR_CLAIR)
			DessinCasino.texte(ci, ReglesEnchere.nom_case(jeu["cases"][k]), Vector2(x, 625), 15, DOUX)
			DessinCasino.texte(ci, str(_mises[k]), centre(jeu["cases"][k]), 22, DessinCasino.ENCRE)
	_dessiner_dernier(ci, d)


## Les mises du tour précédent, révélées.
func _dessiner_dernier(ci: Variant, d: Dictionary) -> void:
	var r := Rect2(1010, 84, 246, 240)
	pastille(ci, r)
	if d.is_empty():
		DessinCasino.texte(ci, "Tour %d" % jeu["tour"], Vector2(1133, 116), 26, ThemeLife.OR_CLAIR)
		paragraphe(ci, "Les mises s'affichent ici après chaque tour.\n+%d points par tour, %d au plus." % [ReglesEnchere.GAIN, ReglesEnchere.POINTS_MAX], Vector2(1133, 150), 210, 17, DOUX)
		return
	DessinCasino.texte(ci, "Mises du tour %d" % d["tour"], Vector2(1133, 108), 20, ThemeLife.OR_CLAIR)
	for s in 2:
		DessinArcade.poser(ci, GEMMES[s], Vector2(1128 + s * 78, 146), 32)
	for k in 3:
		var y := 190.0 + k * 38.0
		DessinCasino.texte(ci, ReglesEnchere.nom_case(d["cases"][k]), Vector2(1052, y), 20, DOUX)
		for s in 2:
			var gagne: bool = d["pris"][k] == s
			if gagne:
				ci.draw_style_box(ThemeLife.cadre(Color(couleur_place(s), 0.75), 12, 0, 0.0), Rect2(1103 + s * 78, y - 16, 50, 32))
			DessinCasino.texte(ci, str(d["mises"][s][k]), Vector2(1128 + s * 78, y), 22, ThemeLife.BLANC if gagne else Color(DOUX, 0.7))
	DessinCasino.texte(ci, "Choisi par %s" % NOMS[d["choisit"]], Vector2(1133, 304), 14, Color(DOUX, 0.8))


func phrase_fin() -> String:
	match jeu["raison"]:
		"cinq":
			return "Cinq jetons alignés."
		"plein":
			return "Plus trois cases libres alignées."
		"temps":
			return "Temps de réflexion dépassé."
	return "Un joueur a quitté la table."


func texte_regles() -> String:
	return """Plateau 11 × 11, deux joueurs : [color=#ff8aa0][b]Rubis[/b][/color] et [color=#8ec8ff][b]Saphir[/b][/color]. Chacun commence avec [b]10 points[/b], en regagne [b]10 à chaque tour[/b], sans jamais dépasser [b]16[/b].

[color=#ffe6a3][b]1. Choix[/b][/color] : à tour de rôle, un joueur désigne [b]3 cases vides qui se touchent[/b], alignées en ligne, en colonne ou en diagonale. Toucher les deux bouts suffit.

[color=#ffe6a3][b]2. Enchères[/b][/color] : les deux joueurs misent en secret sur ces 3 cases, [b]au moins 1 point par case[/b]. Les points misés sont dépensés, que la case soit gagnée ou non.

[color=#ffe6a3][b]3. Résultat[/b][/color] : sur chaque case, la plus forte mise pose son jeton. En cas d'égalité, la case va au joueur qui n'a [b]pas[/b] choisi les cases.

[color=#ffe6a3][b]Victoire[/b][/color] : le premier à aligner [b]exactement 5 jetons[/b] gagne. Une ligne de 6 ou plus ne compte pas.
Si les deux y arrivent au même tour, la victoire va à celui qui n'a pas choisi les cases. S'il ne reste plus 3 cases libres alignées, c'est match nul.

Ces points ne servent que dans la partie : ce ne sont pas vos pièces papillon."""
