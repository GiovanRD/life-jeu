class_name EcranResultats
extends Control
## L'écran de résultats : un cadre qui s'assemble élément par élément (titre, score, meilleur combo,
## temps, pièces gagnées, papillons par type), des chiffres qui comptent jusqu'à leur valeur, « Nouveau record ! »
## s'il y a lieu, puis les boutons « Rejouer » et « Quitter ».

signal rejouer
signal quitter

var _fond: ColorRect
var _cadre: PanelContainer
var _colonne: VBoxContainer
var _elements: Array[Control] = []
var _ornement_temps := 0.0
var _generation := 0
var _actif := false          # faux dès qu'un bouton a servi ou que l'écran se ferme
var _boutons: Array[Button] = []
const SHADER_VOILE := preload("res://shaders/ui/voile_flou.gdshader")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Voile flou derrière le cadre : la place éveillée reste visible, adoucie.
	_fond = ColorRect.new()
	var voile := ShaderMaterial.new()
	voile.shader = SHADER_VOILE
	voile.set_shader_parameter("force", 0.0)
	_fond.material = voile
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fond)
	visible = false


func ouvrir(stats: Dictionary) -> void:
	_generation += 1
	var generation := _generation
	for c in get_children():
		if c != _fond:
			c.queue_free()
	_elements.clear()
	visible = true
	_actif = true
	create_tween().tween_property(_fond.material, "shader_parameter/force", 1.0, 0.8).from(0.0) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_cadre = PanelContainer.new()
	var style := ThemeLife.cadre(Color(0.13, 0.06, 0.2, 0.9), 28, 3, 0.0)
	style.content_margin_left = 48
	style.content_margin_right = 48
	style.content_margin_top = 26
	style.content_margin_bottom = 28
	style.shadow_size = 30
	_cadre.add_theme_stylebox_override("panel", style)
	_cadre.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cadre.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cadre.grow_vertical = Control.GROW_DIRECTION_BOTH
	_cadre.custom_minimum_size = Vector2(600, 0)
	_cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	_cadre.draw.connect(_dessiner_coins.bind(_cadre))      # (l'ancien cadre peut encore se dessiner une fois)
	add_child(_cadre)

	_colonne = VBoxContainer.new()
	_colonne.add_theme_constant_override("separation", 6)
	_cadre.add_child(_colonne)

	var titre := ThemeLife.texte("La place s'est éveillée !", 40, ThemeLife.OR_CLAIR)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeLife.en_titre(titre)
	_ajouter(titre)
	var filet := _Trait.new()
	filet.custom_minimum_size = Vector2(0, 18)
	_ajouter(filet)

	var score := int(stats.get("score", 0))
	var meilleur := int(stats.get("meilleur_combo", 0))
	var temps := float(stats.get("temps", 0.0))
	var par_type: Dictionary = stats.get("par_type", {})
	var record := bool(stats.get("nouveau_record", false))

	var record_temps := float(stats.get("record_temps", 0.0))
	var l_score := _ligne("Score", 46, ThemeLife.OR_CLAIR, ThemeLife.nombre(int(stats.get("record_score", score))))
	ThemeLife.en_titre(l_score, 900)
	var l_combo := _ligne("Meilleur combo", ThemeLife.TAILLE_MOYEN, ThemeLife.BLANC, str(int(stats.get("record_combo", meilleur))))
	var l_temps := _ligne("Temps", ThemeLife.TAILLE_MOYEN, ThemeLife.BLANC,
			_duree(roundi(record_temps)) if record_temps > 0.0 else "")

	# Pièces gagnées pendant la partie (voir Gains.fin_de_partie), avec d'où elles viennent.
	var pieces: Dictionary = stats.get("pieces", {})
	var l_pieces: Label
	if not pieces.is_empty():
		var origines := PackedStringArray(["captures %d" % pieces["captures"], "éveil %d" % pieces["eveil"], "combo %d" % pieces["combo"]])
		if int(pieces["record"]) > 0:
			origines.append("record %d" % pieces["record"])
		l_pieces = _ligne("Pièces papillon", ThemeLife.TAILLE_MOYEN, CompteurPieces.CUIVRE_CLAIR, "  ·  ".join(origines), "")

	var papillons := HBoxContainer.new()
	papillons.alignment = BoxContainer.ALIGNMENT_CENTER
	papillons.add_theme_constant_override("separation", 26)
	var compteurs := {}
	for type in ["dore", "irise", "legendaire"]:
		var bloc := HBoxContainer.new()
		bloc.add_theme_constant_override("separation", 6)
		var icone := _Icone.new()
		icone.couleur = ThemeLife.COULEUR_TYPE[type]
		icone.custom_minimum_size = Vector2(44, 44)
		bloc.add_child(icone)
		var nombre := ThemeLife.texte("0", ThemeLife.TAILLE_MOYEN, ThemeLife.COULEUR_TYPE[type])
		bloc.add_child(nombre)
		compteurs[type] = nombre
		papillons.add_child(bloc)
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(0, 6)
	_ajouter(espace)
	_ajouter(papillons)

	var tampon := ThemeLife.texte("Nouveau record !", 34, Color("ff9ae0"))
	tampon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeLife.en_titre(tampon, 900)
	tampon.visible = record
	_colonne.add_child(tampon)

	var boutons := HBoxContainer.new()
	boutons.alignment = BoxContainer.ALIGNMENT_CENTER
	boutons.add_theme_constant_override("separation", 20)
	var b_rejouer := ThemeLife.bouton("Rejouer", func() -> void: _choisir(rejouer), true)
	var b_quitter := ThemeLife.bouton("Quitter", func() -> void: _choisir(quitter))
	_boutons = [b_rejouer, b_quitter]
	b_rejouer.custom_minimum_size.x = 230
	b_quitter.custom_minimum_size.x = 200
	boutons.add_child(b_quitter)
	boutons.add_child(b_rejouer)
	var espace2 := Control.new()
	espace2.custom_minimum_size = Vector2(0, 10)
	_colonne.add_child(espace2)
	_colonne.add_child(boutons)

	# Assemblage : le cadre s'ouvre, puis chaque ligne arrive l'une après l'autre.
	await get_tree().process_frame
	if generation != _generation or not is_instance_valid(_cadre):
		return
	_cadre.pivot_offset = _cadre.size / 2.0
	_cadre.scale = Vector2(0.4, 0.1)
	_cadre.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_cadre, "modulate:a", 1.0, 0.25)
	t.tween_property(_cadre, "scale:y", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_cadre, "scale:x", 1.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	ThemeLife.jouer_son("ui_apparition")
	for c in _colonne.get_children():
		(c as Control).modulate.a = 0.0
	var delai := 0.35
	for c in _colonne.get_children():
		if c == tampon:
			continue
		var ctrl := c as Control
		ctrl.pivot_offset = ctrl.size / 2.0
		ctrl.scale = Vector2.ONE * 0.5
		var a := ctrl.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		a.tween_property(ctrl, "modulate:a", 1.0, 0.25).set_delay(delai)
		a.tween_property(ctrl, "scale", Vector2.ONE, 0.5).set_delay(delai)
		delai += 0.16

	_compter(l_score, score, 0.6, 1.6, func(v: int) -> String: return ThemeLife.nombre(v))
	_compter(l_combo, meilleur, 0.8, 1.0, func(v: int) -> String: return str(v))
	_compter(l_temps, roundi(temps), 1.0, 1.0, func(v: int) -> String: return _duree(v))
	if l_pieces:
		_compter(l_pieces, int(pieces["total"]), 1.15, 1.2, func(v: int) -> String: return "+ " + ThemeLife.nombre(v))
	for type in compteurs:
		_compter(compteurs[type], int(par_type.get(type, 0)), 1.3, 0.9, func(v: int) -> String: return str(v))
	if record:
		tampon.rotation = -0.25
		var r := tampon.create_tween()
		r.tween_interval(delai + 0.9)
		r.tween_callback(func() -> void:
			ThemeLife.jouer_son("record")
			tampon.pivot_offset = tampon.size / 2.0
			tampon.scale = Vector2.ONE * 3.0
			tampon.modulate.a = 1.0)
		r.tween_property(tampon, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		r.tween_property(tampon, "rotation", -0.06, 0.3)
	b_rejouer.grab_focus.call_deferred()


## Un seul choix par ouverture : un double « Rejouer » ne lance pas deux parties.
func _choisir(choix: Signal) -> void:
	if not _actif:
		return
	_actif = false
	for b in _boutons:
		if is_instance_valid(b):
			b.disabled = true
	choix.emit()


static func _duree(secondes: int) -> String:
	return "%d:%02d" % [floori(secondes / 60.0), secondes % 60]


func fermer() -> void:
	_actif = false
	for b in _boutons:
		if is_instance_valid(b):
			b.disabled = true
	if not visible:
		return
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_property(_fond.material, "shader_parameter/force", 0.0, 0.3)
	if is_instance_valid(_cadre):
		t.tween_property(_cadre, "scale", Vector2.ONE * 0.8, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0)


func _ajouter(c: Control) -> void:
	_colonne.add_child(c)


## Une ligne « nom ........ valeur », avec le record en petit sous le nom ; renvoie le texte de la valeur.
func _ligne(nom: String, taille: int, couleur: Color, record := "", prefixe := "Record : ") -> Label:
	var ligne := HBoxContainer.new()
	var gauche := VBoxContainer.new()
	gauche.add_theme_constant_override("separation", -4)
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gauche.add_child(ThemeLife.texte(nom, ThemeLife.TAILLE_NORMAL, Color(ThemeLife.BLANC, 0.85)))
	if record != "":
		gauche.add_child(ThemeLife.texte(prefixe + record, 15, Color(ThemeLife.OR, 0.85)))
	ligne.add_child(gauche)
	var valeur := ThemeLife.texte("0", taille, couleur)
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ligne.add_child(valeur)
	_ajouter(ligne)
	return valeur


## Les chiffres défilent jusqu'à leur valeur, avec un petit saut à l'arrivée.
func _compter(l: Label, valeur: int, delai: float, duree: float, format: Callable) -> void:
	l.text = format.call(0)
	var t := l.create_tween()
	t.tween_interval(delai)
	t.tween_method(func(v: float) -> void: l.text = format.call(roundi(v)), 0.0, float(valeur), duree) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		l.pivot_offset = l.size / 2.0
		l.scale = Vector2.ONE * 1.35)
	t.tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if visible and is_instance_valid(_cadre):
		_ornement_temps += delta
		_cadre.queue_redraw()


## Papillons dorés aux quatre coins du cadre.
func _dessiner_coins(cadre: Control) -> void:
	var b := 0.7 + 0.3 * absf(sin(_ornement_temps * 4.0))
	for p: Vector2 in [Vector2.ZERO, Vector2(cadre.size.x, 0)]:
		cadre.draw_circle(p, 20.0, ThemeLife.VIOLET_NUIT)
		cadre.draw_arc(p, 20.0, 0, TAU, 32, ThemeLife.OR, 2.5, true)
		ThemeLife.dessiner_papillon(cadre, p, 14.0, ThemeLife.OR, b)


## Trait doré décoratif sous le titre.
class _Trait extends Control:
	func _draw() -> void:
		var y := size.y / 2.0
		var c := size.x / 2.0
		draw_line(Vector2(c - 200, y), Vector2(c + 200, y), Color(ThemeLife.OR, 0.7), 2.0, true)
		draw_circle(Vector2(c, y), 5.0, ThemeLife.OR)
		draw_circle(Vector2(c - 200, y), 3.0, ThemeLife.OR)
		draw_circle(Vector2(c + 200, y), 3.0, ThemeLife.OR)


## Icône de papillon d'une couleur (par type).
class _Icone extends Control:
	var couleur := Color.WHITE
	var _t := randf() * 5.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		ThemeLife.dessiner_papillon(self, size / 2.0, size.y * 0.5, couleur,
				0.7 + 0.3 * absf(sin(_t * 5.0)), ThemeLife.CONTOUR)
