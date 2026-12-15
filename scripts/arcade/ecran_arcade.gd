class_name EcranArcade
extends EcranCasino
## Base des écrans de la salle d'arcade : le menu (contre Méphisto, seul, à plusieurs), la table où l'on s'assoit,
## les joueurs à gauche, le résultat à droite, les règles. L'écran ne décide de rien : il montre la `vue` de sa
## TableArcade et lui envoie des demandes.
##
## Un jeu surcharge : `_monter_jeu` (ses boutons), `_vue_changee` (animer ce qui vient de se passer), `_dessiner_jeu`,
## `_sur_plateau` (clic et survol), `_boutons_jeu` (qui est visible), `_touche_jeu`, `_avancer_jeu` (vrai = redessiner),
## `phrase_fin` et `texte_regles`.

const ZONE := Rect2(282, 72, 716, 498)          # le plateau
const DROITE := Rect2(1010, 84, 246, 412)       # la colonne de droite
const COULEURS: Array[Color] = [Color("e2395c"), Color("3f8fe0"), Color("3fb27a"), Color("e89a35")]
const DOUX := Color("cdb7e6")

enum Mode { MENU, TABLE }

var jeu_id := ""
var mode := Mode.MENU
var table: TableArcade
## La partie vue d'ici ({} au salon ou au menu).
var jeu := {}
var place := -1

var _partie := -1
var _horloge := 0.0
var _redessiner := 0.5
var _bulles := {}
var _b := {}                        # boutons communs
var _reactions: Array[Button] = []
var _renvois: Array[Button] = []
var _choix_options: Array = []      # [bouton, nom, valeur]
var _options := {}                  # réglages choisis au menu pour jouer seul
var _toile: ToileCasino
var _fond: ToileCasino
var _zone: Control                   # reçoit les clics du plateau
var _regles: Control
var _record_battu := false


# ---------------------------------------------------------------- à surcharger

func _monter_jeu() -> void:
	pass


func _vue_changee(_avant: Dictionary, _meme: bool) -> void:
	pass


func _dessiner_jeu(_ci: Variant) -> void:
	pass


func _dessiner_plateau_vide(ci: Variant) -> void:
	cadre_plateau(ci, ZONE)


func _sur_plateau(_event: InputEvent, _p: Vector2) -> void:
	pass


func _boutons_jeu() -> void:
	pass


func _touche_jeu(_event: InputEventKey) -> bool:
	return false


func _avancer_jeu(_delta: float) -> bool:
	return false


func phrase_fin() -> String:
	return ""


func texte_regles() -> String:
	return ""


## Couleur d'une place (le deuxième joueur de Puissance 4 est Topaze, celui d'Enchère est Saphir).
func couleur_place(i: int) -> Color:
	return COULEURS[i % COULEURS.size()]


## Une petite note sous le nom d'un joueur.
func note_place(_i: int) -> String:
	return ""


## Ce que rappelle le menu : le record.
func texte_record() -> String:
	var r: int = RecordsArcade.lire(jeu_id)
	return "Votre record : %s" % ThemeLife.nombre(r) if r > 0 else ""


# ---------------------------------------------------------------- montage

func fiche() -> Dictionary:
	return CatalogueArcade.JEUX[jeu_id]


func titre() -> String:
	return fiche()["titre"]


func partagee() -> TableArcade:
	return TableArcade.tables.get(jeu_id)


func _monter() -> void:
	_fond = ToileCasino.new(_dessiner_fond)
	_fond.size = TAILLE
	scene.add_child(_fond)
	_toile = ToileCasino.new(_dessiner)
	_toile.size = TAILLE
	scene.add_child(_toile)
	_zone = Control.new()
	_zone.position = ZONE.position
	_zone.size = ZONE.size
	_zone.gui_input.connect(func(event: InputEvent) -> void:
		if mode == Mode.TABLE and not jeu.is_empty() and event is InputEventMouse:
			_sur_plateau(event, ZONE.position + event.position))
	scene.add_child(_zone)
	placer_message(Rect2(372, 12, 580, 52))
	for nom: String in fiche().get("options", {}):
		_options[nom] = fiche()["options"][nom]["defaut"]

	# Le menu.
	for k in 3:
		_b["niveau_%d" % (k + 1)] = bouton(["Facile", "Moyen", "Difficile"][k], Rect2(368 + k * 186, 286, 172, 60), _jouer_local.bind(k + 1), k == 1, 26)
	_b["seul"] = bouton("Jouer seul", Rect2(500, 330, 280, 64), _jouer_local.bind(0), true, 28)
	_b["plusieurs"] = bouton("Avec les joueurs de la partie", Rect2(440, 424, 400, 64), _aller_table, false, 24)
	# Le salon.
	_b["bot"] = bouton("Ajouter Méphisto", Rect2(425, 500, 210, 58), func() -> void: table.demander("bot", 2), false, 20)
	_b["commencer"] = bouton("Commencer", Rect2(645, 500, 210, 58), func() -> void: table.demander("commencer"), true, 26)
	_b["asseoir"] = bouton("S'asseoir", Rect2(535, 500, 210, 58), func() -> void: table.demander("asseoir"), true, 26)
	for i in int(fiche()["max"]):
		_renvois.append(bouton("Renvoyer", Rect2(_siege(i).x - 62, 366, 124, 50), _renvoyer.bind(i), false, 17))
	var x := 0.0
	for nom: String in fiche().get("options", {}):
		var choix: Array = fiche()["options"][nom]["choix"]
		for c: Array in choix:
			var l := 520.0 / choix.size()
			_choix_options.append([bouton(c[1], Rect2(380 + x, 430, l - 8, 50), _regler.bind(nom, c[0]), false, 17), nom, c[0]])
			x += l
	# Pendant et après la partie.
	_b["rejouer"] = bouton("Rejouer", Rect2(520, 576, 240, 58), func() -> void: table.demander("recommencer"), true, 26)
	_b["liberer"] = bouton("Nouvelle partie", Rect2(500, 576, 280, 58), func() -> void: table.demander("liberer"), true, 24)
	_b["regles"] = bouton("Règles", Rect2(1010, 576, 118, 58), _montrer_regles, false, 21)
	_b["menu"] = bouton("Quitter", Rect2(1138, 576, 118, 58), _retour, false, 21)
	for i in TableArcade.REACTIONS.size():
		_reactions.append(bouton(TableArcade.REACTIONS[i], Rect2(24 + (i % 2) * 127, 394 + (i / 2) * 60, 119, 52), _reagir.bind(i), false, 15))
	_monter_jeu()
	# Une partie m'attend déjà à la table partagée : on y retourne tout de suite.
	var t := partagee()
	if t and t.ma_place() >= 0 and t.en_partie() and not t.vue["jeu"]["fini"]:
		_aller_table()


func _exit_tree() -> void:
	super()
	_laisser_table(false)


# ---------------------------------------------------------------- menu et tables

func _brancher(t: TableArcade) -> void:
	_laisser_table(false)
	table = t
	mode = Mode.TABLE
	table.change.connect(_sur_change)
	table.reaction.connect(_sur_reaction)
	table.refus.connect(_sur_refus)


## `quitter` : on abandonne sa place ; sinon on peut revenir.
func _laisser_table(quitter: bool) -> void:
	if table == null or not is_instance_valid(table):
		table = null
		return
	table.change.disconnect(_sur_change)
	table.reaction.disconnect(_sur_reaction)
	table.refus.disconnect(_sur_refus)
	if table.reseau == null:
		table.queue_free()
	else:
		if quitter:
			table.demander("quitter")
		table.regarder(false)
	table = null


## Une petite table rien qu'à nous : contre Méphisto (niveau 1 à 3), ou seul (0).
func _jouer_local(niveau: int) -> void:
	var t := TableArcade.creer(jeu_id)
	add_child(t)
	_brancher(t)
	t.demander("venir")
	if niveau > 0:
		t.demander("bot", niveau)
	for nom: String in _options:
		t.demander("option", [nom, _options[nom]])
	t.demander("commencer")


func _aller_table() -> void:
	var t := partagee()
	if t == null:
		return
	_brancher(t)
	t.regarder(true)
	_sur_change()


func _retour() -> void:
	_laisser_table(true)
	mode = Mode.MENU
	jeu = {}
	place = -1
	_partie = -1
	_vue_changee({}, false)
	_actualiser()


func _regler(nom: String, valeur: Variant) -> void:
	if mode == Mode.MENU:
		_options[nom] = valeur
		_actualiser()
	else:
		table.demander("option", [nom, valeur])


func _renvoyer(i: int) -> void:
	table.demander("renvoyer", i)


func _reagir(i: int) -> void:
	table.demander("reagir", i)


## Envoie un coup à la table.
func agir(action: Dictionary) -> void:
	if table and place >= 0 and not jeu.is_empty() and not jeu["fini"]:
		table.demander("agir", action)


func mon_tour() -> bool:
	return not jeu.is_empty() and place >= 0 and not jeu["fini"] and (jeu["attendus"] as Array).has(place)


func nom_place(i: int) -> String:
	var l := table.places() if table else []
	return l[i]["nom"] if i >= 0 and i < l.size() else "?"


func nombre_joueurs() -> int:
	return table.places().size() if table else 0


func en_local() -> bool:
	return table != null and table.reseau == null


func _sur_change() -> void:
	if table == null:
		return
	var avant := jeu
	var meme: bool = _partie == table.vue["partie"] and place == table.ma_place() and not avant.is_empty()
	place = table.ma_place()
	_partie = table.vue["partie"]
	jeu = table.vue["jeu"]
	if not meme:
		_record_battu = false
	_vue_changee(avant, meme and not jeu.is_empty())
	if not jeu.is_empty() and jeu["fini"] and meme and not avant["fini"]:
		_fin()
	_redessiner = 0.6
	_actualiser()


## La partie vient de finir.
func _fin() -> void:
	var gagne: bool = place >= 0 and (jeu["gagnants"] as Array).has(place)
	if gagne:
		effets.papillons(ZONE.get_center(), 22)
		_plus_tard(0.3, func() -> void: son("gros_gain"))
	elif place >= 0 and nombre_joueurs() > 1 and not (jeu["gagnants"] as Array).is_empty():
		_plus_tard(0.3, func() -> void: son("perdu"))
	if int(jeu["gain"]) > 0:
		_plus_tard(0.6, func() -> void:
			effets.pieces(Vector2(1133, 440), Vector2(990, 40), clampi(3 + int(jeu.get("gain", 0)) / 4, 4, 18))
			son("piece"))


func _sur_reaction(i: int, numero: int) -> void:
	_bulles[i] = [TableArcade.REACTIONS[numero], 0.0]
	_redessiner = 2.6
	son("clic", 1.4)


func _sur_refus(message: String) -> void:
	dire(message, Color("ffb3bd"), 21)
	son("perdu", 1.5, -8.0)


# ---------------------------------------------------------------- boutons et messages

func _actualiser() -> void:
	if not _b.has("menu") or _toile == null:
		return
	_toile.queue_redraw()
	for nom: String in _b:
		_b[nom].visible = false
	for b in _reactions:
		b.visible = false
	for b in _renvois:
		b.visible = false
	for c: Array in _choix_options:
		c[0].visible = false
	_b["regles"].visible = true
	if mode == Mode.MENU:
		for k in 3:
			_b["niveau_%d" % (k + 1)].visible = fiche()["bots"]
		_b["seul"].visible = fiche()["seul"]
		_b["plusieurs"].visible = partagee() != null
		_montrer_options(true, _options, 270.0)
		dire_si_change("")
		_boutons_jeu()
		return
	_b["menu"].visible = true
	var l := table.places()
	var maitre: bool = place >= 0 and l[place]["id"] == table.vue["maitre"]
	if jeu.is_empty():
		var plein: bool = l.size() >= int(fiche()["max"])
		_b["asseoir"].visible = place < 0 and not plein
		_b["commencer"].visible = maitre
		_b["commencer"].disabled = l.size() < int(fiche()["min"])
		_b["commencer"].position.x = 645.0 if fiche()["bots"] else 535.0
		_b["bot"].visible = maitre and fiche()["bots"]
		_b["bot"].disabled = plein
		_montrer_options(maitre, table.vue["options"], 430.0)
		for i in _renvois.size():
			_renvois[i].visible = maitre and i < l.size() and l[i]["niveau"] > 0
		if place < 0:
			dire_si_change("La table est pleine" if plein else "Prenez place à la table")
		elif maitre:
			dire_si_change("En attente d'un adversaire…" if l.size() < int(fiche()["min"]) else "À vous de lancer la partie")
		else:
			dire_si_change("En attente de %s, qui lance la partie" % _nom_maitre())
	else:
		for b in _reactions:
			b.visible = place >= 0 and not en_local() and l.size() > 1
		if jeu["fini"]:
			_b["rejouer"].visible = maitre
			_b["rejouer"].text = "Rejouer" if l.filter(func(p: Dictionary) -> bool: return p["niveau"] > 0 or p["present"]).size() >= int(fiche()["min"]) else "Nouvelle table"
			dire_si_change("" if maitre or place < 0 else "%s peut relancer une partie" % _nom_maitre())
		elif not table.quelqu_un():
			_b["liberer"].visible = place < 0
	_boutons_jeu()


func _montrer_options(visibles: bool, valeurs: Dictionary, y: float) -> void:
	for c: Array in _choix_options:
		c[0].visible = visibles
		c[0].position.y = y
		c[0].modulate = Color.WHITE if valeurs.get(c[1]) == c[2] else Color(0.6, 0.55, 0.7, 0.85)


func dire_si_change(texte: String, taille := 22) -> void:
	if _message.text != texte:
		dire(texte, ThemeLife.BLANC, taille)


func _nom_maitre() -> String:
	for p: Dictionary in table.places():
		if p["niveau"] == 0 and p["id"] == table.vue["maitre"]:
			return p["nom"]
	return "quelqu'un"


func _touche(event: InputEventKey) -> bool:
	if _regles:
		return false
	if event.keycode == KEY_R and event.ctrl_pressed:
		return false
	if mode == Mode.TABLE and not jeu.is_empty():
		if _touche_jeu(event):
			return true
		if jeu["fini"] and _b["rejouer"].visible and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			table.demander("recommencer")
			return true
	return false


func fermer() -> void:
	if _regles:
		_regles.queue_free()
		_regles = null
		return
	super()


func _process(delta: float) -> void:
	super(delta)
	_horloge += delta
	for i: int in _bulles.keys():
		_bulles[i][1] += delta
		if _bulles[i][1] > 2.4:
			_bulles.erase(i)
	_redessiner = maxf(_redessiner - delta, 0.0)
	var bouge := mode == Mode.TABLE and not jeu.is_empty() and _avancer_jeu(delta)
	if bouge or _redessiner > 0.0 or not _bulles.is_empty() or (mode == Mode.TABLE and not jeu.is_empty() and not jeu["fini"]):
		_toile.queue_redraw()


# ---------------------------------------------------------------- dessin

func _siege(i: int) -> Vector2:
	return Vector2(640 + (i - (int(fiche()["max"]) - 1) * 0.5) * 168, 220)


func texte_gauche(ci: Variant, texte: String, p: Vector2, taille: int, couleur: Color) -> float:
	var police := ThemeLife.police_grasse()
	ci.draw_string(police, p + Vector2(0, (police.get_ascent(taille) - police.get_descent(taille)) * 0.5), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


func court(texte: String, largeur: float, taille: int) -> String:
	var police := ThemeLife.police_grasse()
	var t := texte
	while t.length() > 3 and police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
		t = t.left(-2) + "…"
	return t


## Texte centré sur plusieurs lignes, coupé à `largeur`. Renvoie la hauteur utilisée.
func paragraphe(ci: Variant, texte: String, haut: Vector2, largeur: float, taille: int, couleur: Color) -> float:
	var police := ThemeLife.police_grasse()
	var y := 0.0
	for morceau in texte.split("\n"):
		var l := ""
		for mot in morceau.split(" "):
			var essai := mot if l == "" else l + " " + mot
			if l != "" and police.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
				DessinCasino.texte(ci, l, haut + Vector2(0, y + taille * 0.65), taille, couleur)
				y += taille * 1.3
				l = mot
			else:
				l = essai
		DessinCasino.texte(ci, l, haut + Vector2(0, y + taille * 0.65), taille, couleur)
		y += taille * 1.3
	return y


func pastille(ci: Variant, r: Rect2, vif := false) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color("5b2d8a") if vif else Color(0.12, 0.05, 0.2, 0.88), 18, 3 if vif else 1, 0.0), r)


## Le cadre doré et le tapis violet du plateau.
func cadre_plateau(ci: Variant, r: Rect2) -> void:
	var t := TraceCasino.new(1.2)
	t.aplat(TraceCasino.pave(r.grow(-3), 34, 10), Color("a8671a"))
	t.degrade(TraceCasino.pave(r.grow(-5), 33, 10), Color("7a4a14"), Color("ffd98a"), r.get_center())
	t.degrade(TraceCasino.pave(r.grow(-11), 28, 10), Color("160822"), Color("43205f"), r.get_center())
	ci.draw_mesh(t.maillage(), null)


func _dessiner_fond(ci: Variant) -> void:
	_dessiner_plateau_vide(ci)


func _dessiner(ci: Variant) -> void:
	if mode == Mode.MENU:
		_dessiner_menu(ci)
	elif jeu.is_empty():
		_dessiner_salon(ci)
	else:
		_dessiner_jeu(ci)
		_dessiner_joueurs(ci)
		if jeu["fini"]:
			_dessiner_fin(ci)


## Un voile sur le plateau, pour le menu et le salon.
func _voile(ci: Variant) -> void:
	ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.04, 0.17, 0.97), 28, 3, 0.0), Rect2(312, 84, 656, 486))


func _dessiner_menu(ci: Variant) -> void:
	_voile(ci)
	DessinCasino.texte(ci, titre(), Vector2(640, 128), 42, ThemeLife.OR_CLAIR, Color.TRANSPARENT, true)
	paragraphe(ci, fiche()["resume"], Vector2(640, 160), 580, 21, ThemeLife.BLANC)
	if texte_record() != "":
		DessinCasino.texte(ci, texte_record(), Vector2(640, 226), 19, ThemeLife.OR_CLAIR)
	if fiche()["bots"]:
		DessinCasino.texte(ci, "Contre Méphisto", Vector2(640, 264), 20, DOUX)
	if partagee():
		DessinCasino.texte(ci, _qui_est_la(), Vector2(640, 512), 18, DOUX)


func _qui_est_la() -> String:
	var t := partagee()
	var noms := PackedStringArray()
	for p: Dictionary in t.places():
		if p["niveau"] == 0 and p["present"]:
			noms.append(p["nom"])
	if noms.is_empty():
		return "Personne à la table pour l'instant"
	return court(", ".join(noms), 420, 18) + (" est à la table" if noms.size() == 1 else " sont à la table")


func _dessiner_salon(ci: Variant) -> void:
	_voile(ci)
	var l := table.places()
	for i in int(fiche()["max"]):
		var c := _siege(i)
		var libre := i >= l.size()
		ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.03, 0.16, 0.5 if libre else 0.9), 22, 1 if libre else 3, 0.0), Rect2(c - Vector2(76, 70), Vector2(152, 196)))
		ci.draw_circle(c, 40.0, Color(1, 1, 1, 0.07) if libre else couleur_place(i))
		if libre:
			DessinCasino.texte(ci, "?", c, 40, Color(1, 1, 1, 0.3))
			DessinCasino.texte(ci, "Place libre", c + Vector2(0, 66), 17, Color(DOUX, 0.7))
			continue
		DessinCasino.texte(ci, (l[i]["nom"] as String).left(1).to_upper(), c, 42, ThemeLife.BLANC, Color(DessinCasino.ENCRE, 0.6))
		DessinCasino.texte(ci, court(l[i]["nom"], 136, 18), c + Vector2(0, 62), 18, ThemeLife.BLANC)
		DessinCasino.texte(ci, TableArcade.NIVEAUX[l[i]["niveau"]].capitalize() if l[i]["niveau"] > 0 else ("Vous" if i == place else "Joueur"), c + Vector2(0, 88), 15, ThemeLife.OR_CLAIR if i == place else DOUX)


func place_joueur(i: int) -> Rect2:
	return Rect2(24, 84 + i * 74, 246, 66)


func _dessiner_joueurs(ci: Variant) -> void:
	var l := table.places()
	for i in l.size():
		var r := place_joueur(i)
		var actif: bool = not jeu["fini"] and (jeu["attendus"] as Array).has(i)
		pastille(ci, r, actif)
		var c := r.position + Vector2(33, 33)
		ci.draw_circle(c, 21.0 + (sin(_horloge * 5.0) * 1.5 if actif else 0.0), couleur_place(i))
		DessinCasino.texte(ci, (l[i]["nom"] as String).left(1).to_upper(), c, 22, ThemeLife.BLANC, Color(DessinCasino.ENCRE, 0.6))
		texte_gauche(ci, court(l[i]["nom"], 168, 19), r.position + Vector2(64, 22), 19, ThemeLife.OR_CLAIR if i == place else ThemeLife.BLANC)
		var note := note_place(i)
		if l[i]["niveau"] == 0 and not l[i]["present"]:
			note = "parti" if l[i]["id"] == 0 else "absent"
		elif note == "":
			note = TableArcade.NIVEAUX[l[i]["niveau"]] if l[i]["niveau"] > 0 else ("vous" if i == place else "joueur")
		texte_gauche(ci, court(note, 172, 15), r.position + Vector2(64, 46), 15, DOUX)
	for i in l.size():
		if _bulles.has(i):
			var u: float = _bulles[i][1]
			var a := clampf(minf(u * 8.0, (2.4 - u) * 3.0), 0.0, 1.0)
			var b := Rect2(place_joueur(i).end.x - 12, place_joueur(i).position.y + 8 - a * 4.0, 146, 42)
			ci.draw_style_box(ThemeLife.cadre(Color(1, 0.97, 0.9, a), 16, 0, 0.0), b)
			DessinCasino.texte(ci, _bulles[i][0], b.get_center(), 18, Color(DessinCasino.ENCRE, a))


func titre_fin() -> String:
	var g: Array = jeu["gagnants"]
	if nombre_joueurs() == 1:
		return "Partie finie"
	if g.is_empty():
		return "Match nul"
	if place < 0:
		return "%s gagne" % court(nom_place(g[0]), 130, 26)
	return "Victoire !" if g.has(place) else "Perdu"


func _dessiner_fin(ci: Variant) -> void:
	var r := Rect2(1010, 338, 246, 230)
	ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.03, 0.17, 0.97), 24, 3, 0.0), r)
	var milieu := r.get_center().x
	DessinCasino.texte(ci, titre_fin(), Vector2(milieu, 374), 29, ThemeLife.OR_CLAIR, Color.TRANSPARENT, true)
	var y := 400.0 + paragraphe(ci, phrase_fin(), Vector2(milieu, 400), 214, 18, ThemeLife.BLANC)
	if _record_battu:
		DessinCasino.texte(ci, "Nouveau record !", Vector2(milieu, y + 16), 19, Color("8ff0a8"))
	if int(jeu["gain"]) > 0:
		DessinCasino.poser(ci, "piece", Vector2(milieu - 34, 538), 32)
		texte_gauche(ci, "+%d" % jeu["gain"], Vector2(milieu - 10, 538), 25, ThemeLife.OR_CLAIR)


# ---------------------------------------------------------------- les règles

func _montrer_regles() -> void:
	if _regles:
		return
	_regles = Control.new()
	_regles.size = TAILLE
	_regles.mouse_filter = Control.MOUSE_FILTER_STOP
	var panneau := ToileCasino.new(func(ci: Variant) -> void:
		ci.draw_style_box(ThemeLife.cadre(Color(0.1, 0.04, 0.17, 0.985), 26, 3, 0.0), Rect2(190, 24, 900, 596)))
	panneau.size = TAILLE
	_regles.add_child(panneau)
	var texte := RichTextLabel.new()
	texte.bbcode_enabled = true
	texte.position = Vector2(226, 48)
	texte.size = Vector2(828, 478)
	texte.add_theme_font_size_override("normal_font_size", 21)
	texte.add_theme_font_size_override("bold_font_size", 21)
	texte.add_theme_font_override("normal_font", ThemeLife.police())
	texte.add_theme_font_override("bold_font", ThemeLife.police_grasse())
	texte.add_theme_color_override("default_color", ThemeLife.BLANC)
	texte.text = "[color=#ffe6a3][font_size=28]%s[/font_size][/color]\n\n%s" % [titre(), texte_regles()]
	_regles.add_child(texte)
	scene.add_child(_regles)
	var b := bouton("J'ai compris", Rect2(520, 540, 240, 62), fermer, true, 24)
	b.reparent(_regles)
