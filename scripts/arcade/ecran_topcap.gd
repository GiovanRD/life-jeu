class_name EcranTopcap
extends EcranArcade
## L'écran de TopCap : toucher une de ses capsules, puis une case éclairée. Chacun voit sa bouteille en bas à gauche.
## Contre Méphisto, une victoire rapporte des points selon le niveau, la rapidité et la série en cours.

const N := ReglesTopcap.N
const PAS := 78.0
const COIN := Vector2(406, 87)
const BASE := {1: [100, 5], 2: [300, 15], 3: [700, 35]}

var _prise := -1
var _survol := -1
var _glisse := 1.0
var _points := 0


func _init() -> void:
	jeu_id = "topcap"


func couleur_place(i: int) -> Color:
	return [Color("c9a15a"), Color("2f72c4")][i]


func note_place(i: int) -> String:
	return ["Capsules crème", "Capsules bleues"][i]


## Le deuxième joueur voit le plateau tourné d'un demi-tour.
func _tourne(i: int) -> int:
	return 35 - i if place == 1 else i


func centre(i: int) -> Vector2:
	var k := _tourne(i)
	return COIN + Vector2(k % N + 0.5, k / N + 0.5) * PAS


func texte_record() -> String:
	var l := PackedStringArray()
	for k in 3:
		var r: int = RecordsArcade.lire(jeu_id, "record_%d" % (k + 1))
		if r > 0:
			l.append("%s %s" % [TableArcade.NIVEAUX[k + 1], ThemeLife.nombre(r)])
	return "" if l.is_empty() else "Vos records : " + ", ".join(l)


func _vue_changee(avant: Dictionary, meme: bool) -> void:
	if jeu.is_empty():
		_prise = -1
		return
	if not meme or jeu["seq"] != avant["seq"]:
		_prise = -1
	if not meme:
		_glisse = 1.0
		_points = 0
	elif jeu["dernier"] != avant["dernier"]:
		_glisse = 0.0
		son("lancer", 1.3, -8.0)
	if jeu["fini"]:
		dire_si_change("")
		if meme and not avant["fini"] and en_local() and place >= 0:
			_compter()
	elif mon_tour():
		dire_si_change("À vous : touchez une de vos capsules")
	else:
		dire_si_change("Au tour de %s…" % nom_place(jeu["tour"]))


## Le score contre l'ordinateur, comme dans l'application : base, rapidité et série de victoires.
func _compter() -> void:
	var niveau: int = table.places()[1 - place]["niveau"]
	var cle := "serie_%d" % niveau
	if not (jeu["gagnants"] as Array).has(place):
		RecordsArcade.ecrire(jeu_id, cle, 0)
		return
	var serie: int = RecordsArcade.lire(jeu_id, cle) + 1
	RecordsArcade.ecrire(jeu_id, cle, serie)
	_points = score(niveau, ceili(int(jeu["coups"]) / 2.0), serie)
	_record_battu = RecordsArcade.proposer(jeu_id, _points, "record_%d" % niveau)


static func score(niveau: int, coups: int, serie: int) -> int:
	var b: Array = BASE[niveau]
	return int(b[0]) + maxi(0, 20 - coups) * int(b[1]) + roundi(mini(serie - 1, 5) * 0.2 * int(b[0]))


func _avancer_jeu(delta: float) -> bool:
	if _glisse >= 1.0:
		return false
	_glisse = minf(_glisse + delta * 3.2, 1.0)
	if _glisse >= 1.0:
		son("bille", 1.2)
		effets.eclats(centre(jeu["dernier"]["vers"]), 4, Color("ffe6a3"), 80.0)
	return true


func _sur_plateau(event: InputEvent, p: Vector2) -> void:
	var c := Vector2i(((p - COIN) / PAS).floor())
	_survol = _tourne(c.y * N + c.x) if c.x >= 0 and c.x < N and c.y >= 0 and c.y < N else -1
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT or _survol < 0 or not mon_tour():
		return
	var b: PackedByteArray = jeu["plateau"]
	if b[_survol] == place + 1:
		_prise = -1 if _prise == _survol else _survol
		son("clic", 1.2)
		if _prise >= 0 and ReglesTopcap.arrivees(b, _prise).is_empty():
			dire("Cette capsule ne peut pas bouger", ThemeLife.BLANC, 22)
		_redessiner = 0.3
	elif _prise >= 0 and ReglesTopcap.arrivees(b, _prise).has(_survol):
		agir({"type": "jouer", "de": _prise, "vers": _survol})
	elif _prise >= 0:
		_prise = -1
		_redessiner = 0.3


# ---------------------------------------------------------------- dessin

func _dessiner_plateau_vide(ci: Variant) -> void:
	super(ci)
	var t := TraceCasino.new(1.0)
	var r := Rect2(COIN, Vector2(N, N) * PAS)
	t.aplat(TraceCasino.pave(r.grow(9), 14, 6), Color("3a2010"))
	t.aplat(TraceCasino.pave(r.grow(6), 12, 6), Color("8a5a2c"))
	t.plume = 0.0
	for y in N:
		for x in N:
			var c := Rect2(COIN + Vector2(x, y) * PAS, Vector2(PAS, PAS))
			var clair := (x + y) % 2 == 0
			t.rectangle(c, Color("c99a5f") if clair else Color("a87441"))
			for k in 4:      # veines du bois
				var h := c.position.y + 11.0 + k * 18.0 + (x * 7 + y * 5 + k * 3) % 9
				t.ligne(PackedVector2Array([Vector2(c.position.x, h), Vector2(c.get_center().x, h + 2.5), Vector2(c.end.x, h)]), 1.2, Color("6b4020", 0.28))
	ci.draw_mesh(t.maillage(), null)


func _dessiner_jeu(ci: Variant) -> void:
	var b: PackedByteArray = jeu["plateau"]
	for q in 2:
		var p := centre(ReglesTopcap.BOUTEILLES[q])
		DessinCasino.poser(ci, "halo", p, 92, 0.0, Vector2.ONE, Color(couleur_place(q).lightened(0.4), 0.35 + 0.1 * sin(_horloge * 2.5)))
		DessinArcade.poser(ci, "bouteille_%d" % q, p, 72)
	var d: Dictionary = jeu["dernier"]
	if not d.is_empty():
		for q: String in ["de", "vers"]:
			ci.draw_rect(Rect2(centre(d[q]) - Vector2(36, 36), Vector2(72, 72)), Color(1, 0.95, 0.6, 0.30), false, 3.0)
	if _prise >= 0:
		for i in ReglesTopcap.arrivees(b, _prise):
			var p := centre(i)
			ci.draw_circle(p, 21.0 + 2.0 * sin(_horloge * 5.0), Color(0.55, 1.0, 0.6, 0.55 if i == _survol else 0.32))
			ci.draw_arc(p, 23.0, 0, TAU, 28, Color("c8ffcf"), 2.5, true)
	for i in b.size():
		if b[i] == 0:
			continue
		var p := centre(i)
		if not d.is_empty() and d["vers"] == i and _glisse < 1.0:
			p = centre(d["de"]).lerp(p, ease(_glisse, -1.8))
		var leve := i == _prise
		if leve:
			p.y -= 5.0
			DessinCasino.poser(ci, "halo", p, 100, 0.0, Vector2.ONE, Color(1, 0.9, 0.5, 0.8))
		DessinArcade.poser(ci, "capsule_%d" % (b[i] - 1), p, 62 if leve else 58)
		DessinCasino.texte(ci, str(ReglesTopcap.voisines(b, i)), p, 26, Color("5a3a14") if b[i] == 1 else Color.WHITE)
	if jeu["fini"]:
		return
	pastille(ci, Rect2(1010, 84, 246, 236))
	DessinCasino.texte(ci, "Coup %d" % (int(jeu["coups"]) + 1), Vector2(1133, 114), 24, ThemeLife.OR_CLAIR)
	paragraphe(ci, "Le chiffre d'une capsule est le nombre de cases qu'elle doit parcourir, en ligne droite.\nVisez la bouteille en haut à droite !", Vector2(1133, 142), 214, 17, DOUX)


func phrase_fin() -> String:
	var t := "Un joueur a quitté la table."
	match jeu["raison"]:
		"bouteille":
			t = "Une capsule sur la bouteille adverse !"
		"bloque":
			t = "Plus aucun mouvement possible."
		"temps":
			t = "Temps de réflexion dépassé."
	if _points > 0:
		var serie: int = RecordsArcade.lire(jeu_id, "serie_%d" % table.places()[1 - place]["niveau"])
		t += "\n%d points%s" % [_points, ", série de %d" % serie if serie > 1 else ""]
	return t


func texte_regles() -> String:
	return """Chaque joueur a [b]4 capsules[/b]. Votre bouteille est en bas à gauche, celle de l'adversaire en haut à droite.

À votre tour, choisissez une de vos capsules et comptez les capsules ([b]des deux couleurs[/b]) sur les 8 cases autour d'elle. C'est le petit chiffre écrit dessus.

Déplacez-la en ligne droite (horizontale, verticale ou diagonale) d'[b]exactement[/b] ce nombre de cases.

[color=#ffe6a3][b]Interdit[/b][/color] : sortir du plateau, s'arrêter sur une capsule ou passer par-dessus, aller sur votre propre bouteille. Une capsule sans voisine ne peut pas bouger.

[color=#ffe6a3][b]Victoire[/b][/color] : posez une capsule sur la [b]bouteille adverse[/b]. Si un joueur ne peut plus faire aucun mouvement à son tour, il perd.

[color=#ffe6a3][b]Points contre Méphisto[/b][/color] : 100, 300 ou 700 selon le niveau, plus un bonus de rapidité et un bonus de série."""
