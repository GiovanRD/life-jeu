class_name EcranCasino
extends Control
## Base commune des écrans de jeu du casino : le plateau de 1280 × 640 mis à l'échelle de l'écran (hors de
## l'encoche), le titre, le solde, le bouton fermer, le message du croupier, les boutons et les jetons de mise,
## les sons, les pièces qui volent et les éclats.
##
## Un écran surcharge `titre()`, `_monter()` (place ses éléments dans `scene`), `_actualiser()` (boutons grisés…)
## et `_touche(event)`. L'argent passe par `tour` (TourCasino) : le gain est promis dès le tirage, et versé à la
## fermeture si l'animation n'était pas finie. Voir docs/CASINO.md.

## Le meuble en relief accompagne l'écran (voir JeuCasino._sur_geste).
signal geste(nom: String)

const TAILLE := Vector2(1280, 640)
const SONS := "res://audio/casino/"
const VOLUMES := {"clic": -10.0, "jeton": -6.0, "carte": -5.0, "bille": -12.0, "cran": -13.0, "bumper": -8.0, "batteur": -10.0, "rouleau": -8.0, "gain": -5.0,
		"gros_gain": -3.0, "perdu": -10.0, "levier": -5.0, "piece": -9.0, "cible": -8.0, "lancer": -6.0}

var scene: Control
var effets: EffetsCasino
var tour: TourCasino
var hasard := RandomNumberGenerator.new()

var _solde: Label
var _solde_affiche := -1.0
var _pastille: Control
var _message: Label
var _aide: Label
var _lecteurs: Array[AudioStreamPlayer] = []
var _suivant := 0
var _marges := Vector4.ZERO
var _flux := {}


func titre() -> String:
	return ""


func _monter() -> void:
	pass


func _actualiser() -> void:
	pass


func _touche(_event: InputEventKey) -> bool:
	return false


## Termine proprement un tour en cours quand l'écran se ferme : calcule ce qui est dû (voir blackjack).
func _cloturer() -> void:
	pass


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = ThemeLife.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	hasard.randomize()
	var voile := TextureRect.new()
	voile.texture = _degrade_fond()
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(voile)
	scene = Control.new()
	scene.size = TAILLE
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scene)
	for i in 8:
		var l := AudioStreamPlayer.new()
		l.bus = "Effets" if AudioServer.get_bus_index("Effets") >= 0 else "Master"
		add_child(l)
		_lecteurs.append(l)
	_message = ThemeLife.texte("", 30, ThemeLife.BLANC)
	_message.add_theme_font_override("font", ThemeLife.police_grasse())
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scene.add_child(_message)
	placer_message(Rect2(340, 78, 600, 46))
	_monter()
	scene.move_child(_message, -1)      # par-dessus ce que `_monter` a posé
	_barre()
	effets = EffetsCasino.new()
	effets.size = TAILLE
	scene.add_child(effets)
	resized.connect(_ajuster)
	get_viewport().size_changed.connect(_ajuster)
	_ajuster()
	if Monnaie.instance:
		Monnaie.instance.change.connect(_solde_change)
	_solde_affiche = Monnaie.solde()
	_solde.text = ThemeLife.nombre(Monnaie.solde())
	_actualiser()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _exit_tree() -> void:
	_regler_tout()


func _notification(quoi: int) -> void:
	# Application quittée ou mise de côté (téléphone) : ce qui est dû est versé tout de suite.
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		abandonner()
	elif quoi == NOTIFICATION_APPLICATION_PAUSED and tour and tour.en_attente():
		# L'animation reprendra au retour ; le gain, lui, est versé et enregistré avant que le téléphone nous coupe.
		tour.encaisser()
		if Monnaie.instance:
			Monnaie.instance.notification(NOTIFICATION_APPLICATION_PAUSED)


func _regler_tout() -> void:
	_cloturer()
	if tour:
		tour.encaisser()
		tour = null


## Fin de partie, retour au titre, jeu quitté : le résultat déjà tiré est payé tout de suite (une main de
## blackjack en cours est menée à son terme, le score du flipper est payé), et plus rien ne bouge.
func abandonner() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	_regler_tout()


## Un écran peut toujours se fermer : le tour en cours est réglé par `_exit_tree`.
func peut_fermer() -> bool:
	return true


func fermer() -> void:
	if not Interaction.fermer():
		queue_free()


func _degrade_fond() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.08, 0.02, 0.14, 0.62), Color(0.08, 0.02, 0.14, 0.05), Color(0.08, 0.02, 0.14, 0.55), Color(0.06, 0.01, 0.11, 0.92)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 128
	return t


## Place le plateau au centre de la zone sûre (sans l'encoche ni la barre du bas), le plus grand possible.
func _ajuster() -> void:
	if not is_inside_tree():
		return
	_marges = Interaction.marges
	var zone := Rect2(_marges.x, _marges.y, size.x - _marges.x - _marges.z, size.y - _marges.y - _marges.w)
	var e := minf(zone.size.x / TAILLE.x, zone.size.y / TAILLE.y)
	if e <= 0.0:
		return
	scene.scale = Vector2.ONE * e
	scene.position = zone.position + (zone.size - TAILLE * e) * 0.5


func _unhandled_key_input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo:
		return
	if touche.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		fermer()
	elif _touche(touche):
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- barre du haut et message

func _barre() -> void:
	var t := ThemeLife.texte(titre(), 34, ThemeLife.OR_CLAIR)
	ThemeLife.en_titre(t)
	t.position = Vector2(28, 12)
	t.size = Vector2(520, 50)
	scene.add_child(t)

	_pastille = ToileCasino.new(func(ci: Variant) -> void:
		ci.draw_style_box(ThemeLife.cadre(Color(0.10, 0.04, 0.17, 0.92), 28, 2, 0.0), Rect2(0, 0, 220, 56))
		DessinCasino.poser(ci, "piece", Vector2(30, 28), 46))
	_pastille.position = Vector2(960, 12)
	_pastille.size = Vector2(220, 56)
	_pastille.pivot_offset = Vector2(110, 28)
	scene.add_child(_pastille)
	_solde = ThemeLife.texte("", 28, ThemeLife.OR_CLAIR)
	_solde.add_theme_font_override("font", ThemeLife.police_grasse())
	_solde.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_solde.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_solde.position = Vector2(56, 0)
	_solde.size = Vector2(146, 56)
	_pastille.add_child(_solde)

	var croix := bouton("", Rect2(1196, 8, 64, 64), fermer)
	croix.tooltip_text = "Fermer (Échap)"
	var dessin := ToileCasino.new(func(ci: Variant) -> void:
		for s: float in [-1.0, 1.0]:
			ci.draw_line(Vector2(32 - 11, 32 - 11 * s), Vector2(32 + 11, 32 + 11 * s), ThemeLife.OR_CLAIR, 5.0, true))
	dessin.size = Vector2(64, 64)
	croix.add_child(dessin)


## Message du croupier ; il rebondit en arrivant.
func dire(contenu: String, couleur := ThemeLife.BLANC, taille := 30) -> void:
	_message.text = contenu
	ThemeLife.regler_texte(_message, taille, couleur)
	if contenu == "" or not is_inside_tree():
		return
	_message.pivot_offset = _message.size * 0.5
	_message.scale = Vector2.ONE * 0.7
	create_tween().tween_property(_message, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func placer_message(rect: Rect2) -> void:
	_message.position = rect.position
	_message.size = rect.size


func _solde_change(_nouveau: int, montant: int, _raison: String) -> void:
	_actualiser()
	if montant > 0 and is_inside_tree():
		_pastille.scale = Vector2.ONE * 1.12
		create_tween().tween_property(_pastille, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _marges != Interaction.marges:      # téléphone retourné : l'encoche a changé de côté
		_ajuster()
	var vrai := float(Monnaie.solde())
	if not is_equal_approx(_solde_affiche, vrai):
		_solde_affiche = move_toward(lerpf(_solde_affiche, vrai, 1.0 - exp(-9.0 * delta)), vrai, delta * 12.0)
		_solde.text = ThemeLife.nombre(roundi(_solde_affiche))


## Verse le gain du tour avec une envolée de pièces depuis `depuis`. Renvoie le montant versé.
func verser(depuis: Vector2) -> int:
	if tour == null:
		return 0
	tour.encaisser()
	var g := tour.gain      # même s'il a déjà été versé (téléphone mis de côté), on l'annonce
	if g > 0:
		effets.pieces(depuis, Vector2(990, 40), clampi(4 + g / 12, 5, 26))
		for i in mini(6, 2 + g / 40):
			_plus_tard(0.45 + i * 0.07, func() -> void: son("piece", 1.0 + i * 0.06))
	return g


func _plus_tard(delai: float, action: Callable) -> void:
	create_tween().tween_callback(action).set_delay(delai)


# ---------------------------------------------------------------- boutons et jetons

func bouton(texte: String, r: Rect2, action: Callable, principal := false, taille := 26) -> Button:
	var b := ThemeLife.bouton(texte, action, principal)
	b.custom_minimum_size = Vector2.ZERO
	scene.add_child(b)      # avant de lire son style : hors de l'arbre, il n'a pas encore le thème du jeu
	b.add_theme_font_size_override("font_size", taille)
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := b.get_theme_stylebox(etat).duplicate() as StyleBoxFlat
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.shadow_size = mini(s.shadow_size, 6)
		b.add_theme_stylebox_override(etat, s)
	b.add_theme_color_override("font_disabled_color", Color(ThemeLife.BLANC, 0.35))
	b.position = r.position
	b.size = r.size
	b.pivot_offset = r.size * 0.5
	return b


## Rangée de jetons ronds ; `choisi` est appelé avec la valeur. `garder` : le jeton choisi reste entouré
## (sinon chaque appui compte, comme quand on pose ses jetons un à un).
func rangee_jetons(valeurs: Array[int], debut: Vector2, choisi: Callable, ecart := 84.0, garder := true) -> Array[JetonCasino]:
	var liste: Array[JetonCasino] = []
	for i in valeurs.size():
		var j := JetonCasino.new()
		j.valeur = valeurs[i]
		j.position = debut + Vector2(i * ecart, 0)
		j.size = Vector2(76, 76)
		j.pivot_offset = j.size * 0.5
		ThemeLife.rendre_vivant(j)
		j.pressed.connect(func() -> void:
			son("jeton", 1.0 + i * 0.05)
			choisi.call(valeurs[i])
			for autre in liste:
				autre.choisi = garder and autre == j
				autre.queue_redraw())
		scene.add_child(j)
		liste.append(j)
	liste[0].choisi = garder
	return liste


# ---------------------------------------------------------------- sons

func son(nom: String, hauteur := 1.0, volume := 0.0) -> void:
	if not is_inside_tree() or _lecteurs.is_empty():
		return
	if not _flux.has(nom):
		var chemin := SONS + nom + ".wav"
		_flux[nom] = load(chemin) if ResourceLoader.exists(chemin) else null
	if _flux[nom] == null:
		return
	var l := _lecteurs[_suivant]
	_suivant = (_suivant + 1) % _lecteurs.size()
	l.stream = _flux[nom]
	l.pitch_scale = hauteur
	l.volume_db = VOLUMES.get(nom, -6.0) + volume
	l.play()


## Musique de victoire selon le gain rapporté à la mise.
func son_gain(gain: int, mise: int) -> void:
	son("gros_gain" if gain >= mise * 5 and gain >= 50 else "gain")
