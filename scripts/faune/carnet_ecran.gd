class_name CarnetEcran
extends Control
## L'écran du carnet des animaux : une fiche par espèce (« ??? » tant qu'on ne l'a pas aperçue),
## sa zone, le nombre de joueurs qu'il faut pour l'attraper, et les variantes déjà attrapées.

signal ferme

const OR := Color("e8b44c")

var _grille: GridContainer
var _resume: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fond := ColorRect.new()
	fond.color = Color(0.06, 0.03, 0.1, 0.88)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)

	var marge := MarginContainer.new()
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 24)
	add_child(marge)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 10)
	marge.add_child(colonne)

	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 16)
	colonne.add_child(haut)
	var titre := Label.new()
	titre.text = "Carnet des animaux"
	titre.add_theme_font_size_override("font_size", 28)
	titre.add_theme_color_override("font_color", OR)
	haut.add_child(titre)
	_resume = Label.new()
	_resume.add_theme_font_size_override("font_size", 17)
	_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	haut.add_child(_resume)
	var fermer := Button.new()
	fermer.text = "Fermer"
	fermer.custom_minimum_size = Vector2(120, 46)
	fermer.add_theme_font_size_override("font_size", 18)
	fermer.pressed.connect(func(): ferme.emit())
	haut.add_child(fermer)

	var aide := Label.new()
	aide.text = "Approche-toi d'un animal pour l'effrayer. Le chiffre, c'est le nombre de joueurs qu'il faut : encerclez-le tous ensemble, chacun d'un côté, jusqu'à ce que l'anneau devienne vert."
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide.add_theme_font_size_override("font_size", 15)
	aide.modulate = Color(1, 1, 1, 0.75)
	colonne.add_child(aide)

	var defilement := ScrollContainer.new()
	defilement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonne.add_child(defilement)
	_grille = GridContainer.new()
	_grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grille.add_theme_constant_override("h_separation", 10)
	_grille.add_theme_constant_override("v_separation", 10)
	defilement.add_child(_grille)


func actualiser() -> void:
	for f in _grille.get_children():
		f.queue_free()
	_grille.columns = clampi(int((size.x - 48.0) / 330.0), 1, 5)
	var vues := 0
	for espece: String in Bestiaire.ESPECES:
		if Carnet.vu(espece):
			vues += 1
		_grille.add_child(_fiche(espece))
	_resume.text = "  %d / %d espèces aperçues · %d attrapées · %d / %d variantes" % [
		vues, Bestiaire.ESPECES.size(), Carnet.nombre_especes_attrapees(),
		Carnet.nombre_variantes_attrapees(), Bestiaire.ESPECES.size() * Bestiaire.VARIANTES.size()]


func _fiche(espece: String) -> Control:
	var e: Dictionary = Bestiaire.ESPECES[espece]
	var vu := Carnet.vu(espece)
	var prises := Carnet.captures(espece)
	var cadre := PanelContainer.new()
	cadre.custom_minimum_size = Vector2(320, 0)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.08, 0.24, 0.95) if vu else Color(0.12, 0.1, 0.14, 0.9)
	style.border_color = Bestiaire.COULEUR_RARETE[e["rarete"]] if vu else Color(0.35, 0.35, 0.4)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	cadre.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	cadre.add_child(col)

	var ligne := HBoxContainer.new()
	col.add_child(ligne)
	var nom := Label.new()
	nom.text = String(e["nom"]) if vu else "???"
	nom.add_theme_font_size_override("font_size", 20)
	nom.add_theme_color_override("font_color", Bestiaire.COULEUR_RARETE[e["rarete"]] if vu else Color(0.6, 0.6, 0.65))
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(nom)
	var diff := Label.new()
	diff.text = "%d joueur%s" % [e["difficulte"], "s" if int(e["difficulte"]) > 1 else ""]
	diff.add_theme_font_size_override("font_size", 15)
	diff.add_theme_color_override("font_color", OR)
	ligne.add_child(diff)

	var infos := Label.new()
	var zones := PackedStringArray()
	for z: String in e["zones"]:
		zones.append(Bestiaire.NOMS_ZONES[z])
	infos.text = "%s · %s" % [String(e["rarete"]).capitalize(), ", ".join(zones)] if vu else "Pas encore aperçu"
	infos.add_theme_font_size_override("font_size", 14)
	infos.modulate = Color(1, 1, 1, 0.7)
	col.add_child(infos)

	var variantes := HFlowContainer.new()
	variantes.add_theme_constant_override("h_separation", 8)
	col.add_child(variantes)
	for v: String in Bestiaire.VARIANTES:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 14)
		var titre := "normal" if v == "commun" else String(Bestiaire.VARIANTES[v]["nom_f" if e.get("f", false) else "nom"])
		if prises.has(v):
			l.text = "%s ×%d" % [titre, prises[v]]
			l.add_theme_color_override("font_color", Bestiaire.COULEUR_RARETE[Bestiaire.VARIANTES[v]["rarete"]])
		else:
			l.text = "?" if not vu else "·"
			l.add_theme_color_override("font_color", Color(0.45, 0.45, 0.5))
		variantes.add_child(l)
	return cadre
