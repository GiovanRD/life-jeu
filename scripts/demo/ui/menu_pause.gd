class_name MenuPause
extends Control
## Le menu pause : reprendre, qualité graphique (gardée dans `user://reglages.cfg`), jouer à plusieurs
## (héberger ou rejoindre avec `Reseau`), liste des commandes, retour au titre. Le jeu est en pause tant qu'il est ouvert.

signal reprendre
signal retour_titre

const FICHIER_REGLAGES := "user://reglages.cfg"
## Bouton -> niveau d'Ambiance.
const NOMS_QUALITE := ["Auto", "Bas", "Moyen", "Haut", "Ultra"]
const NIVEAUX := [Ambiance.AUTO, 0, 1, 2, 3]
## Nouvelle clé : les niveaux ont changé de sens le 14/12/2026, les anciens choix repartent donc sur Auto.
const CLE_QUALITE := "qualite_v2"

const COMMANDES_PC := [
	["Z Q S D ou flèches", "marcher"],
	["Maj", "courir"],
	["Espace", "sauter, sauter encore en l'air, maintenir pour planer"],
	["Ctrl ou clic droit", "élan (attrape aussi au passage)"],
	["E ou clic gauche", "attraper un papillon"],
	["E", "jouer, utiliser ce qui est à portée"],
	["Glisser, molette, V", "tourner la caméra, zoomer, changer de vue"],
	["M", "carte, pour poser un repère"],
	["P", "photo souvenir"],
	["J", "jouer à plusieurs"],
	["Échap", "fermer, ou menu pause"],
]
const COMMANDES_TACTILES := [
	["À gauche", "joystick : marcher, pousser à fond pour courir"],
	["Glisser à droite", "tourner la caméra"],
	["Écarter deux doigts", "zoomer"],
	["Attraper", "attraper un papillon devant soi"],
	["Saut", "sauter, sauter encore en l'air, maintenir pour planer"],
	["Élan", "filer tout droit (attrape aussi au passage)"],
	["Bouton au losange", "jouer, utiliser ce qui est à portée"],
	["En haut", "menu, carte, photo, jouer à plusieurs"],
]

var ambiance: Ambiance
var reseau: Reseau
## Commandes affichées : au doigt ou au clavier (posé par le Hud).
var tactile := false

var _fond: ColorRect
var _cadre: PanelContainer
var _page_menu: VBoxContainer
var _page_reseau: VBoxContainer
var _page_commandes: VBoxContainer
var _boutons_qualite: Array[Button] = []
var _champ_pseudo: LineEdit
var _champ_adresse: LineEdit
var _champ_code: LineEdit
var _code_affiche: Label
var _etat_reseau: Label
var _bouton_quitter_partie: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fond = ColorRect.new()
	_fond.color = Color(0.05, 0.01, 0.09, 0.6)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fond)

	_cadre = PanelContainer.new()
	var style := ThemeLife.cadre(Color(0.13, 0.06, 0.2, 0.92), 28, 3, 0.0)
	style.content_margin_left = 44
	style.content_margin_right = 44
	style.content_margin_top = 24
	style.content_margin_bottom = 28
	style.shadow_size = 30
	_cadre.add_theme_stylebox_override("panel", style)
	_cadre.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cadre.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cadre.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_cadre)
	var pages := VBoxContainer.new()
	_cadre.add_child(pages)
	_page_menu = _construire_menu()
	pages.add_child(_page_menu)
	if reseau:
		_page_reseau = _construire_reseau()
		_page_reseau.visible = false
		pages.add_child(_page_reseau)
	_page_commandes = _construire_commandes()
	_page_commandes.visible = false
	pages.add_child(_page_commandes)
	visible = false


func _construire_menu() -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 14)
	c.custom_minimum_size = Vector2(560, 0)
	c.add_child(_titre("Pause"))
	var b := ThemeLife.bouton("Reprendre", func() -> void: reprendre.emit(), true)
	c.add_child(b)

	var legende := ThemeLife.texte("Qualité graphique", ThemeLife.TAILLE_PETIT, ThemeLife.OR)
	legende.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(legende)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 6)
	for i in NOMS_QUALITE.size():
		var q := ThemeLife.bouton(NOMS_QUALITE[i], _choisir_qualite.bind(NIVEAUX[i]))
		q.custom_minimum_size = Vector2(0, 56)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.add_theme_font_size_override("font_size", ThemeLife.TAILLE_NORMAL)
		q.toggle_mode = true
		_boutons_qualite.append(q)
		ligne.add_child(q)
	c.add_child(ligne)
	var ligne_pages := HBoxContainer.new()
	ligne_pages.add_theme_constant_override("separation", 10)
	c.add_child(ligne_pages)
	if reseau:
		ligne_pages.add_child(ThemeLife.bouton("Jouer à plusieurs", ouvrir_reseau))
	ligne_pages.add_child(ThemeLife.bouton("Commandes", ouvrir_commandes))
	for b_page: Button in ligne_pages.get_children():
		b_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(ThemeLife.bouton("Retour au titre", func() -> void: retour_titre.emit()))
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		c.add_child(ThemeLife.bouton("Quitter le jeu", func() -> void: get_tree().quit()))
	return c


func _titre(texte: String) -> Label:
	var t := ThemeLife.texte(texte, ThemeLife.TAILLE_GRAND, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(t)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return t


func ouvrir() -> void:
	visible = true
	_page_menu.visible = true
	if _page_reseau:
		_page_reseau.visible = false
	_page_commandes.visible = false
	_actualiser_qualite()
	_fond.modulate.a = 0.0
	create_tween().tween_property(_fond, "modulate:a", 1.0, 0.25)
	_animer_cadre()


func _animer_cadre() -> void:
	await get_tree().process_frame
	_cadre.reset_size()
	_cadre.pivot_offset = _cadre.size / 2.0
	_cadre.scale = Vector2.ONE * 0.7
	_cadre.modulate.a = 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_cadre, "scale", Vector2.ONE, 0.4)
	t.tween_property(_cadre, "modulate:a", 1.0, 0.2)


func fermer() -> void:
	var t := create_tween().set_parallel()
	t.tween_property(_cadre, "scale", Vector2.ONE * 0.85, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(self, "modulate:a", 0.0, 0.18)
	t.chain().tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0)


## Échap : revient au menu depuis « Jouer à plusieurs » ou « Commandes », sinon reprend la partie.
func retour() -> void:
	if _page_reseau and _page_reseau.visible:
		_fermer_reseau()
	elif _page_commandes.visible:
		_fermer_commandes()
	else:
		reprendre.emit()


# ---------------------------------------------------------------- commandes

## La liste des commandes : celles du doigt sur téléphone, celles du clavier et de la souris sur PC.
func _construire_commandes() -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	c.custom_minimum_size = Vector2(620, 0)
	c.add_child(_titre("Commandes"))
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 24)
	grille.add_theme_constant_override("v_separation", 3)
	c.add_child(grille)
	for ligne: Array in COMMANDES_TACTILES if tactile else COMMANDES_PC:
		var touche := ThemeLife.texte(ligne[0], ThemeLife.TAILLE_PETIT, ThemeLife.OR_CLAIR)
		touche.add_theme_font_override("font", ThemeLife.police_grasse())
		grille.add_child(touche)
		grille.add_child(ThemeLife.texte(ligne[1], ThemeLife.TAILLE_PETIT))
	var note := ThemeLife.texte("Les pièces papillon se gagnent en jouant. C'est une monnaie de jeu, sans valeur réelle.", 15, Color(ThemeLife.BLANC, 0.75))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(note)
	c.add_child(ThemeLife.bouton("Retour", _fermer_commandes))
	return c


func ouvrir_commandes() -> void:
	_page_menu.visible = false
	_page_commandes.visible = true
	_animer_cadre()


func _fermer_commandes() -> void:
	_page_commandes.visible = false
	_page_menu.visible = true
	_animer_cadre()


# ---------------------------------------------------------------- qualité

## Le niveau choisi par le joueur, ou Ambiance.AUTO.
static func niveau_qualite() -> int:
	var f := ConfigFile.new()
	if f.load(FICHIER_REGLAGES) == OK:
		return clampi(int(f.get_value("graphismes", CLE_QUALITE, Ambiance.AUTO)), Ambiance.AUTO, 3)
	return Ambiance.AUTO


func _choisir_qualite(n: int) -> void:
	if ambiance:
		ambiance.choisir_qualite(n)
	var f := ConfigFile.new()
	f.load(FICHIER_REGLAGES)
	f.set_value("graphismes", CLE_QUALITE, n)
	f.save(FICHIER_REGLAGES)
	_actualiser_qualite()

func _actualiser_qualite() -> void:
	var n := NIVEAUX.find(niveau_qualite())
	for i in _boutons_qualite.size():
		var b := _boutons_qualite[i]
		b.set_pressed_no_signal(i == n)
		b.add_theme_color_override("font_color", Color("2a1040") if i == n else ThemeLife.BLANC)
		if i == n:
			var s := ThemeLife.cadre(ThemeLife.OR, 999, 3, 0.0)
			s.border_color = ThemeLife.OR_CLAIR
			s.shadow_size = 6
			b.add_theme_stylebox_override("normal", s)
			b.add_theme_stylebox_override("pressed", s)
			b.add_theme_stylebox_override("hover", s)
			b.add_theme_color_override("font_hover_color", Color("2a1040"))
			b.add_theme_color_override("font_pressed_color", Color("2a1040"))
			b.add_theme_color_override("font_outline_color", Color(ThemeLife.OR_CLAIR, 0.6))
			b.add_theme_constant_override("outline_size", 2)
		else:
			for etat in ["normal", "pressed", "hover"]:
				b.remove_theme_stylebox_override(etat)
			b.remove_theme_color_override("font_hover_color")
			b.remove_theme_color_override("font_pressed_color")
			b.remove_theme_color_override("font_outline_color")
			b.remove_theme_constant_override("outline_size")


# ---------------------------------------------------------------- jouer à plusieurs

func _construire_reseau() -> VBoxContainer:
	reseau.etat_change.connect(_actualiser_reseau)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 10)
	c.custom_minimum_size = Vector2(560, 0)
	c.add_child(_titre("Jouer à plusieurs"))

	var ligne_nom := HBoxContainer.new()
	ligne_nom.add_theme_constant_override("separation", 10)
	ligne_nom.add_child(ThemeLife.texte("Ton nom", ThemeLife.TAILLE_NORMAL))
	_champ_pseudo = _champ("Voyageur")
	_champ_pseudo.max_length = Reseau.LONGUEUR_PSEUDO
	ligne_nom.add_child(_champ_pseudo)
	c.add_child(ligne_nom)

	# Par Internet (relais LIFE) : un code de partie à partager.
	c.add_child(ThemeLife.texte("Par Internet", ThemeLife.TAILLE_NORMAL, ThemeLife.OR))
	c.add_child(ThemeLife.bouton("Créer une partie en ligne", func() -> void:
		reseau.pseudo = _champ_pseudo.text
		reseau.heberger_en_ligne(), true))
	var ligne_code := HBoxContainer.new()
	ligne_code.add_theme_constant_override("separation", 10)
	_champ_code = _champ("Code de la partie")
	_champ_code.max_length = 6
	_champ_code.text_changed.connect(func(t: String) -> void:
		var curseur := _champ_code.caret_column
		_champ_code.text = t.to_upper()
		_champ_code.caret_column = curseur)
	ligne_code.add_child(_champ_code)
	var rejoindre_code := ThemeLife.bouton("Rejoindre", func() -> void:
		reseau.pseudo = _champ_pseudo.text
		reseau.rejoindre_code(_champ_code.text))
	rejoindre_code.custom_minimum_size.x = 170
	ligne_code.add_child(rejoindre_code)
	c.add_child(ligne_code)

	_code_affiche = ThemeLife.texte("", ThemeLife.TAILLE_GRAND, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(_code_affiche)
	_code_affiche.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_affiche.visible = false
	c.add_child(_code_affiche)

	# Sur le même réseau (Wi-Fi) : par l'adresse de l'hôte. Replié par défaut (le plus courant : Internet).
	var wifi := VBoxContainer.new()
	wifi.add_theme_constant_override("separation", 10)
	wifi.visible = false
	var deplier := LinkButton.new()
	deplier.text = "Jouer sur le même Wi-Fi…"
	deplier.add_theme_font_size_override("font_size", ThemeLife.TAILLE_PETIT)
	deplier.add_theme_color_override("font_color", ThemeLife.OR)
	deplier.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	deplier.pressed.connect(func() -> void:
		wifi.visible = not wifi.visible
		deplier.text = "Masquer le Wi-Fi" if wifi.visible else "Jouer sur le même Wi-Fi…"
		_code_affiche.visible = not wifi.visible and reseau.code_partie() != "")
	c.add_child(deplier)
	c.add_child(wifi)
	var ligne_wifi := HBoxContainer.new()
	ligne_wifi.add_theme_constant_override("separation", 10)
	var hote_wifi := ThemeLife.bouton("Héberger ici", func() -> void:
		reseau.pseudo = _champ_pseudo.text
		reseau.heberger())
	hote_wifi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne_wifi.add_child(hote_wifi)
	wifi.add_child(ligne_wifi)

	wifi.add_child(ThemeLife.texte("… ou rejoindre un ami (son adresse) :", ThemeLife.TAILLE_PETIT, Color(ThemeLife.BLANC, 0.85)))
	var ligne_adresse := HBoxContainer.new()
	ligne_adresse.add_theme_constant_override("separation", 10)
	_champ_adresse = _champ("192.168.1.20")
	_champ_adresse.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	ligne_adresse.add_child(_champ_adresse)
	var rejoindre := ThemeLife.bouton("Rejoindre", func() -> void:
		reseau.pseudo = _champ_pseudo.text
		reseau.rejoindre(_champ_adresse.text))
	rejoindre.custom_minimum_size.x = 170
	ligne_adresse.add_child(rejoindre)
	wifi.add_child(ligne_adresse)

	_etat_reseau = ThemeLife.texte("", ThemeLife.TAILLE_PETIT, ThemeLife.OR_CLAIR)
	_etat_reseau.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etat_reseau.custom_minimum_size = Vector2(540, 0)
	c.add_child(_etat_reseau)

	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 10)
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	_bouton_quitter_partie = ThemeLife.bouton("Quitter la partie", reseau.quitter)
	bas.add_child(_bouton_quitter_partie)
	bas.add_child(ThemeLife.bouton("Retour", _fermer_reseau))
	c.add_child(bas)
	return c


func _champ(exemple: String) -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = exemple
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(0, 56)
	return l


func ouvrir_reseau() -> void:
	_champ_pseudo.text = reseau.pseudo
	_champ_adresse.text = reseau.derniere_adresse
	_champ_code.text = reseau.dernier_code
	_actualiser_reseau()
	_page_menu.visible = false
	_page_reseau.visible = true
	_animer_cadre()


func _fermer_reseau() -> void:
	_page_reseau.visible = false
	_page_menu.visible = true
	_animer_cadre()


func _actualiser_reseau() -> void:
	if _etat_reseau == null:
		return
	var code := reseau.code_partie()
	_code_affiche.visible = code != "" and not _champ_adresse.is_visible_in_tree()
	_code_affiche.text = "Code : " + code
	var lignes := PackedStringArray([reseau.statut])
	if code != "" and reseau.est_hote():
		lignes.append("Donne ce code à tes amis : ils le tapent dans « Rejoindre ».")
	elif reseau.est_hote() or not reseau.en_ligne():
		var adresses := Reseau.adresses_locales()
		lignes.append("Ton adresse : " + (" ou ".join(adresses) if not adresses.is_empty() else "aucun réseau trouvé"))
	if reseau.en_ligne():
		lignes.append("Joueurs : " + ", ".join(reseau.noms_joueurs()))
	_etat_reseau.text = "\n".join(lignes)
	_bouton_quitter_partie.visible = reseau.en_ligne() or reseau.en_connexion()
