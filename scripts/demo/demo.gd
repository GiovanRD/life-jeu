class_name Demo
extends Node3D
## La démo « Le Réveil de la Chrysalide » (voir docs/DEMO.md) : la Grande Place endormie, des papillons
## de lumière à attraper, et la place qui s'éveille palier après palier jusqu'au final.
##
## Ce script assemble les parties et branche leurs signaux ; chacune vit dans son propre fichier.
##
## Options (après « -- ») : --sans-titre (on joue tout de suite), --etat titre|jeu|final|resultats,
## --energie 40 (énergie de départ), --capture image.png [--delai 6] [--vue x,y,z,cx,cy,cz],
## --qualite 0..3, --heberger, --rejoindre 192.168.1.20, --pseudo Nom.

const SCENE_TERRAIN := "res://scenes/terrain_monde.tscn"
const DEPART := Vector3(0, 0, 24.0)
const REPOS_ANNONCE_MS := 20000

var ambiance: Ambiance
var place: GrandePlace
var place_eveil: PlaceEveil
var joueur: Joueur
var chat: Chat
var reseau: Reseau
var partie: Partie
var nuee: Nuee
var hud: Hud
var juice: Juice
var son: Son
var lieux: Lieux
var monnaie: Monnaie
var interaction: Interaction
var gains: Gains

var _terrain: Terrain3D
var _arguments := PackedStringArray()
var _tache_paysage := -1
var _chargement: EcranChargement
var _dernier_lieu := ""
var _instant_lieu := -REPOS_ANNONCE_MS


func _ready() -> void:
	_arguments = OS.get_cmdline_user_args()
	_chargement = EcranChargement.new()
	add_child(_chargement)
	for i in 2:        # le temps qu'il s'affiche : la suite occupe le jeu quelques secondes
		await get_tree().process_frame
	Relief.preparer()
	Entrees.configurer()

	ambiance = Ambiance.new()
	ambiance.name = "Ambiance"
	add_child(ambiance)
	if _option("--qualite") != "":
		ambiance.qualite(_option("--qualite").to_int())
	else:
		ambiance.choisir_qualite(MenuPause.niveau_qualite())

	juice = Juice.new()
	juice.name = "Juice"
	add_child(juice)
	son = Son.new()
	son.name = "Son"
	add_child(son)

	# Le décor lointain : terrain, montagnes, maisons de la Cité autour de la place.
	_terrain = (load(SCENE_TERRAIN) as PackedScene).instantiate()
	add_child(_terrain)
	place = GrandePlace.new()
	place.name = "GrandePlace"
	place.etape = 3
	place.position = Vector3(0, Relief.hauteur(0, 0), 0)
	place.construire()
	var ville := Ville.new()
	ville.name = "Ville"
	ville.etape = 3
	ville.construire()
	place.add_child(ville)
	add_child(place)
	_tache_paysage = WorkerThreadPool.add_task(_construire_paysage, false, "Paysage")

	joueur = Joueur.new()
	joueur.name = "Joueur"
	joueur.add_to_group("joueur_local")
	add_child(joueur)
	joueur.position = place.position + DEPART + Vector3.UP
	_terrain.collision_target = joueur
	_terrain.clipmap_target = joueur

	# La monnaie du joueur, et les objets qu'on utilise avec E (tables et machines du casino…).
	monnaie = Monnaie.new()
	monnaie.name = "Monnaie"
	add_child(monnaie)
	interaction = Interaction.new()
	interaction.name = "Interaction"
	interaction.joueur = joueur
	add_child(interaction)

	# Les lieux autour de la Cité et la promenade (construits dans un autre fil).
	lieux = Lieux.new()
	lieux.name = "Lieux"
	lieux.joueur = joueur
	add_child(lieux)

	reseau = Reseau.new()
	reseau.name = "Reseau"
	reseau.joueur = joueur
	add_child(reseau)
	var regicide := TableRegicide.new()      # la même table pour tous les joueurs de la partie
	regicide.name = "TableRegicide"
	regicide.reseau = reseau
	add_child(regicide)
	for id: String in CatalogueArcade.JEUX:      # une table partagée par jeu de la salle d'arcade
		if CatalogueArcade.existe(id):
			add_child(TableArcade.creer(id, reseau))

	place_eveil = PlaceEveil.new()
	place_eveil.name = "PlaceEveil"
	place_eveil.place = place
	place_eveil.ambiance = ambiance
	add_child(place_eveil)

	partie = Partie.new()
	partie.name = "Partie"
	partie.reseau = reseau
	add_child(partie)
	gains = Gains.new()
	gains.name = "Gains"
	gains.partie = partie
	add_child(gains)

	nuee = Nuee.new()
	nuee.name = "Nuee"
	nuee.partie = partie
	nuee.place_eveil = place_eveil
	nuee.joueur = joueur
	nuee.reseau = reseau
	add_child(nuee)

	chat = Chat.new()
	chat.name = "Chat"
	chat.joueur = joueur
	add_child(chat)

	hud = Hud.new()
	hud.name = "Hud"
	hud.partie = partie
	hud.joueur = joueur
	hud.reseau = reseau
	hud.place_eveil = place_eveil
	hud.ambiance = ambiance
	hud.interaction = interaction
	hud.gains = gains
	hud.chat = chat
	add_child(hud)

	_brancher()

	# On attend que la collision du terrain soit prête avant de laisser tomber le joueur.
	joueur.set_physics_process(false)
	for i in 3:
		await get_tree().physics_frame
	joueur.set_physics_process(true)
	await _attendre_le_monde()

	place_eveil.palier(0)
	var energie := _option("--energie")
	if energie != "":
		partie.energie_depart = energie.to_float()
	match _option("--etat"):
		"jeu":
			partie.commencer()
		"final":
			partie.commencer()
			partie.forcer_final()
		"resultats":
			partie.commencer()
			partie.forcer_resultats()
		_:
			if _arguments.has("--sans-titre"):
				partie.commencer()
			else:
				partie.montrer_titre()

	if _option("--pseudo") != "":
		reseau.pseudo = _option("--pseudo")
	if _arguments.has("--heberger"):
		reseau.heberger()
	if _option("--rejoindre") != "":
		reseau.rejoindre(_option("--rejoindre"))
	# Par Internet (relais) : « --en-ligne » crée une partie, « --code ABCDE » la rejoint.
	if _arguments.has("--menu-amis"):        # captures : ouvre la page « Jouer à plusieurs »
		_ouvrir_menu_amis.call_deferred()
	elif _arguments.has("--en-ligne"):
		reseau.heberger_en_ligne()
	if _option("--code") != "":
		reseau.rejoindre_code(_option("--code"))

	if _option("--capture") != "":
		_capture.call_deferred()


## Attend que tout le décor soit construit (il l'est dans d'autres fils), puis le fait voir une fois à la
## carte graphique, derrière l'écran de chargement. Au bout de 40 s on commence quand même.
func _attendre_le_monde() -> void:
	var fin := Time.get_ticks_msec() + 40000
	while not (lieux.tout_pret() and _tache_paysage == -1) and Time.get_ticks_msec() < fin:
		_chargement.avancement = 0.1 + 0.5 * lieux.lieux.size() / Lieux.SCRIPTS.size()
		await get_tree().process_frame
	# Le décor arrivé entre-temps prend les distances d'affichage du niveau choisi.
	Portee.changer_niveau(get_tree(), ambiance.niveau)
	var vues := []
	for vers: Vector3 in [Vector3(0, 6, -40), Vector3(-30, 4, 24), Vector3(30, 4, 24), Vector3(0, 4, 60)]:
		vues.append([joueur.global_position + Vector3(0, 2, 0), place.position + vers])
	for id: String in PlanLieux.LIEUX:
		var c := PlanLieux.centre(id)
		var oeil := c.lerp(Vector2.ZERO, 34.0 / c.length())
		vues.append([Vector3(oeil.x, Relief.hauteur(oeil.x, oeil.y) + 5.0, oeil.y), Vector3(c.x, Relief.hauteur(c.x, c.y) + 3.0, c.y)])
	var casino := PlanLieux.centre("casino")       # l'intérieur du casino, que les vues de dehors ne montrent pas
	for cote: float in [0.0, 9.0]:
		vues.append([Vector3(casino.x, 3.0, casino.y + cote), Vector3(casino.x + 8.0 - cote * 2.0, 1.5, casino.y - 9.0 + cote)])
	_chargement.avancement = 0.6
	await _chargement.preparer_vues(self, vues)
	_chargement.fermer()


func _brancher() -> void:
	partie.palier_atteint.connect(func(n: int) -> void:
		if n >= 5:
			place_eveil.lancer_final()
			son.musique_final()
		else:
			place_eveil.palier(n)
			son.musique_palier(n))
	partie.energie_change.connect(func(e: float, _p: int) -> void:
		if partie.etat == Partie.Etat.JEU:
			ambiance.eveil(clampf(e / 100.0, 0.0, 1.0) * 0.8))
	place_eveil.final_termine.connect(partie.fin_du_final)
	partie.etat_change.connect(_sur_etat)
	lieux.entree_lieu.connect(_sur_lieu)
	# Partie démarrée avec de l'énergie, ou invité qui arrive en cours de partie : la musique suit
	# (la place, elle, est réglée par Nuee).
	if partie.has_signal("resynchro"):
		partie.resynchro.connect(func(n: int) -> void:
			if partie.etat == Partie.Etat.JEU:
				son.musique_palier(n))


## Arrivée dans un lieu : son nom s'affiche, et il rapporte des pièces la première fois. Quand on longe la
## limite, le même lieu n'est pas annoncé sans arrêt.
func _sur_lieu(nom: String) -> void:
	if partie.etat != Partie.Etat.JEU:
		return
	var pieces := gains.decouverte(PlanLieux.lieu(Vector2(joueur.global_position.x, joueur.global_position.z)))
	var maintenant := Time.get_ticks_msec()
	if pieces > 0 or nom != _dernier_lieu or maintenant - _instant_lieu > REPOS_ANNONCE_MS:
		hud.annoncer_lieu(nom, pieces)
	_dernier_lieu = nom
	_instant_lieu = maintenant


func _sur_etat(e: int) -> void:
	# La fluidité ne se mesure qu'en jouant (voir Ambiance, mode Auto).
	ambiance.mesurer(e == Partie.Etat.JEU)
	if e == Partie.Etat.TITRE:
		son.musique_titre()
		ambiance.eveil(0.0)
		place_eveil.palier(0)
	elif e == Partie.Etat.JEU:
		son.musique_palier(partie.palier)
	elif e == Partie.Etat.FINAL:
		ambiance.eveil(1.0)


func _construire_paysage() -> void:
	var paysage := Paysage.new()
	paysage.name = "Paysage"
	paysage.etape = 3
	paysage.construire()
	_paysage_pret.call_deferred(paysage)


func _paysage_pret(paysage: Paysage) -> void:
	WorkerThreadPool.wait_for_task_completion(_tache_paysage)
	_tache_paysage = -1
	add_child(paysage)


func _exit_tree() -> void:
	if _tache_paysage != -1:
		WorkerThreadPool.wait_for_task_completion(_tache_paysage)


## Point de départ du mode Auto : « bas » sur un téléphone, « moyen » sur une carte graphique intégrée,
## « haut » sur une carte dédiée. Il s'ajuste ensuite à la fluidité mesurée.
static func qualite_par_defaut() -> int:
	# Profil équilibré au démarrage sur téléphone : résolution et ombres modérées.
	# Le mode Auto peut ensuite réduire la qualité si la fréquence d'images baisse.
	if OS.has_feature("mobile"):
		return 1
	return 1 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 2


func _option(nom: String) -> String:
	var i := _arguments.find(nom)
	return _arguments[i + 1] if i != -1 and i + 1 < _arguments.size() else ""


## Outil de vérification : ouvre « Jouer à plusieurs » dès que la partie a commencé (le jeu est alors
## en pause), puis, avec --en-ligne, crée la partie en ligne comme le ferait le bouton.
func _ouvrir_menu_amis() -> void:
	while partie.etat != Partie.Etat.JEU:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	hud.call("_ouvrir_amis")
	if _arguments.has("--en-ligne"):
		reseau.heberger_en_ligne()


## Outil de vérification : capture d'écran après `--delai` secondes, puis on quitte.
func _capture() -> void:
	var v := _option("--vue")
	if v != "":
		var p := v.split_floats(",")
		var camera := Camera3D.new()
		camera.fov = 60.0
		camera.far = 3000.0
		add_child(camera)
		var y0 := place.position.y
		camera.global_position = Vector3(p[0], p[1] + y0, p[2])
		camera.look_at(Vector3(p[3], p[4] + y0, p[5]))
		camera.make_current()
		hud.visible = false
	var d := _option("--delai")
	await get_tree().create_timer(d.to_float() if d != "" else 6.0).timeout
	print("Capture : %d i/s, joueur en %s" % [Engine.get_frames_per_second(), joueur.global_position.snappedf(0.1)])
	get_viewport().get_texture().get_image().save_png(_option("--capture"))
	get_tree().quit()
