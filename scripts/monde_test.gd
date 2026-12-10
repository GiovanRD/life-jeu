extends Node3D
## Scène de test : terrain, Grande Place de la Cité, ambiance coucher de soleil, joueur, commandes tactiles.
##
## La place se construit par étapes (voir GrandePlace) : 1 = blocs gris, 2 = textures,
## 3 = lumières, ombres et effets (par défaut). Pour voir une étape : « -- --etape 1 » au lancement.

const SCENE_TERRAIN := "res://scenes/terrain_monde.tscn"

var etape := 3
var _terrain: Terrain3D
var _joueur: Joueur
var _env: Environment
var _place: GrandePlace
var _chat: Chat
var _reseau: Reseau


func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	var ie := arguments.find("--etape")
	if ie != -1 and ie + 1 < arguments.size():
		etape = clampi(arguments[ie + 1].to_int(), 1, 3)

	Relief.preparer()
	Entrees.configurer()
	_creer_ambiance()

	_terrain = (load(SCENE_TERRAIN) as PackedScene).instantiate()
	add_child(_terrain)

	_joueur = Joueur.new()
	_joueur.name = "Joueur"
	add_child(_joueur)
	_joueur.position = Vector3(0, _hauteur_sol(Vector3.ZERO) + 1.0, 26.0)
	# « --depart x,z » : apparaître ailleurs (par ex. « -- --depart -300,-10 » au bout du Pont des Arches).
	var id := arguments.find("--depart")
	if id != -1 and id + 1 < arguments.size():
		var xz := arguments[id + 1].split_floats(",")
		_joueur.position = Vector3(xz[0], Relief.hauteur(xz[0], xz[1]) + 1.5, xz[1])
	# Le jeu à plusieurs (voir reseau.gd) : prêt dès le départ, la partie s'ouvre depuis le bouton « Amis ».
	_reseau = Reseau.new()
	_reseau.name = "Reseau"
	_reseau.joueur = _joueur
	add_child(_reseau)
	_terrain.collision_target = _joueur
	_terrain.clipmap_target = _joueur
	_creer_place()
	_creer_passages_et_regions()
	# On attend que la collision du terrain soit construite avant de laisser tomber le joueur.
	_joueur.set_physics_process(false)
	for i in 3:
		await get_tree().physics_frame
	_joueur.set_physics_process(true)

	_creer_nuages()
	# Les trois dirigeables qui font le tour de la carte, et les monstres en bordure des régions.
	var dirigeables := Dirigeables.new()
	dirigeables.name = "Dirigeables"
	add_child(dirigeables)
	var monstres := Monstres.new()
	monstres.name = "Monstres"
	monstres.joueur = _joueur
	add_child(monstres)
	# Le chat-papillon qui suit le joueur partout.
	_chat = Chat.new()
	_chat.name = "Chat"
	_chat.joueur = _joueur
	add_child(_chat)
	_creer_interface()
	# L'intro (voir intro.gd), sauf pour les captures, un départ ailleurs ou « -- --sans-intro ».
	if not (arguments.has("--sans-intro") or arguments.has("--capture") or id != -1):
		_lancer_intro()

	# Jeu à plusieurs lancé directement : « -- --heberger » ou « -- --rejoindre 192.168.1.20 », « --pseudo Nom ».
	var ip := arguments.find("--pseudo")
	if ip != -1 and ip + 1 < arguments.size():
		_reseau.pseudo = arguments[ip + 1]
	if arguments.has("--heberger"):
		_reseau.heberger()
	var ir := arguments.find("--rejoindre")
	if ir != -1 and ir + 1 < arguments.size():
		_reseau.rejoindre(arguments[ir + 1])

	# Outil de vérification : « -- --capture chemin.png » prend une capture puis quitte.
	var i := arguments.find("--capture")
	if i != -1 and i + 1 < arguments.size():
		if arguments.has("--premiere-personne"):
			_joueur.basculer_vue()
		if arguments.has("--cheval"):
			await get_tree().create_timer(0.5).timeout
			_joueur.monter(_joueur.cheval_proche())
			if arguments.has("--galop"):
				Input.action_press("courir")
		if arguments.has("--carte"):
			var interface := get_node("Interface") as Interface
			interface.ouvrir_carte()
			interface.carte._choisir(false)
		if arguments.has("--panneau-amis"):
			(get_node("Interface") as Interface).ouvrir_reseau()
		# « --vue x,y,z,cx,cy,cz » : caméra fixe placée en (x,y,z) qui regarde (cx,cy,cz), interface masquée.
		var iv := arguments.find("--vue")
		if iv != -1 and iv + 1 < arguments.size():
			var v := arguments[iv + 1].split_floats(",")
			var camera := Camera3D.new()
			camera.fov = 60.0
			camera.far = 2000.0
			add_child(camera)
			var y0 := _hauteur_sol(Vector3.ZERO)
			camera.global_position = Vector3(v[0], v[1] + y0, v[2])
			camera.look_at(Vector3(v[3], v[4] + y0, v[5]))
			camera.make_current()
			for enfant in get_children():
				if enfant is CanvasLayer:
					enfant.visible = false
		var depart := _joueur.global_position
		if arguments.has("--avancer"):
			Input.action_press("avancer")
		var idl := arguments.find("--delai")   # secondes avant la capture (4 par défaut)
		var delai := arguments[idl + 1].to_float() if idl != -1 and idl + 1 < arguments.size() else 4.0
		await get_tree().create_timer(delai).timeout
		print("Joueur : départ ", depart.snappedf(0.1), " -> arrivée ", _joueur.global_position.snappedf(0.1),
				" | au sol : ", _joueur.is_on_floor())
		get_viewport().get_texture().get_image().save_png(arguments[i + 1])
		get_tree().quit()


func _hauteur_sol(point: Vector3) -> float:
	var h := _terrain.data.get_height(point)
	return 0.0 if is_nan(h) else h


## Ciel violet et doré, soleil bas, brouillard léger, halo lumineux (bloom).
## Tout ceci fonctionne avec le moteur de rendu mobile.
func _creer_ambiance() -> void:
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color("3b2a78")
	ciel.sky_horizon_color = Color("f2a46b")
	ciel.sky_curve = 0.12
	# Sous l'horizon (rarement visible : montagnes et brume le cachent), une terre sombre embrumée.
	ciel.ground_horizon_color = Color("b98fa6")
	ciel.ground_bottom_color = Color("3d3050")
	ciel.ground_curve = 0.08
	ciel.sun_angle_max = 12.0
	ciel.sun_curve = 0.08

	var sky := Sky.new()
	sky.sky_material = ciel

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	if etape < 3:
		# Étapes 1 et 2 : lumière plate et uniforme, pour juger les volumes puis les matières.
		env.ambient_light_energy = 1.0
		env.tonemap_exposure = 1.05
	else:
		# Étape 3 : contraste du coucher de soleil, halos lumineux, brume au sol, perspective atmosphérique.
		env.ambient_light_energy = 0.55
		env.ambient_light_sky_contribution = 0.85
		env.tonemap_exposure = 1.1
		env.tonemap_white = 6.0
		env.glow_enabled = true
		env.glow_intensity = 1.0
		env.glow_strength = 1.1
		env.glow_bloom = 0.12
		env.glow_hdr_threshold = 1.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.fog_enabled = true
		# Perspective atmosphérique : les plans lointains (collines, montagnes) s'estompent par couches.
		env.fog_light_color = Color("c393c4")
		env.fog_density = 0.0022
		env.fog_sun_scatter = 0.45
		env.fog_aerial_perspective = 0.6
		# Brume qui s'accumule dans les creux : la gorge de la rivière et le ravin sous les Jardins.
		env.fog_height = -4.0
		env.fog_height_density = 0.03
		env.adjustment_saturation = 1.18
		env.adjustment_contrast = 1.06

	_env = env
	var monde := WorldEnvironment.new()
	monde.environment = env
	add_child(monde)

	# Soleil qui éclaire et projette les ombres : bas, venant de la gauche et de devant,
	# pour dorer la façade du monument et les personnages vus de dos.
	var soleil := DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.light_color = Color("ffc285")
	soleil.light_energy = 1.7 if etape >= 3 else 1.2
	soleil.rotation_degrees = Vector3(-25, -56, 0)
	soleil.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	soleil.shadow_enabled = etape >= 3
	# Deux tranches d'ombres jusqu'à 110 m : assez pour le personnage et ce qui l'entoure, deux fois
	# moins coûteux sur téléphone que quatre tranches (au-delà, la brume prend le relais).
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = 110.0
	soleil.directional_shadow_fade_start = 0.75
	soleil.shadow_blur = 1.5
	soleil.shadow_normal_bias = 1.2
	add_child(soleil)

	# Le disque du soleil dans le ciel, couchant derrière le monument (n'éclaire pas la scène).
	var soleil_ciel := DirectionalLight3D.new()
	soleil_ciel.name = "SoleilCouchant"
	soleil_ciel.light_color = Color("ffb070")
	soleil_ciel.rotation_degrees = Vector3(-7, 163, 0)
	soleil_ciel.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	add_child(soleil_ciel)


## La Grande Place de la Cité (voir grande_place.gd).
func _creer_place() -> void:
	_place = GrandePlace.new()
	_place.name = "GrandePlace"
	_place.etape = etape
	_place.position = Vector3(0, Relief.hauteur(0, 0), 0)
	_place.construire()
	# La ville autour de la place (rues, maisons, remparts) : enfant de la place, pour être masquée avec elle au loin.
	var ville := Ville.new()
	ville.name = "Ville"
	ville.etape = etape
	ville.construire()
	_place.add_child(ville)
	add_child(_place)
	# Les habitants et les animaux de la Cité (après la place : ils ont besoin de sa hauteur).
	var habitants := HabitantsCite.new()
	habitants.name = "Habitants"
	habitants.etape = etape
	habitants.joueur = _joueur
	_place.add_child(habitants)
	habitants.construire()


## Les passages (Pont des Arches, Escalier du Crépuscule) restent chargés ;
## la Forêt des Murmures et les Jardins du Crépuscule se chargent et se déchargent à la demande.
func _creer_passages_et_regions() -> void:
	var passages := Passages.new()
	passages.name = "Passages"
	passages.etape = etape
	passages.construire()
	add_child(passages)

	# Les collines boisées autour des régions, les montagnes lointaines et la limite de la zone jouable :
	# construits sur un autre cœur du processeur (le joueur démarre au centre de la Cité, loin de la
	# limite), puis ajoutés à la scène.
	var tache := WorkerThreadPool.add_task(_construire_paysage, false, "Paysage")
	_tache_paysage = tache

	var zones := GestionZones.new()
	zones.name = "Regions"
	zones.joueur = _joueur
	zones.etape = etape
	zones.environnement = _env
	zones.cite = _place
	add_child(zones)


var _tache_paysage := -1


func _construire_paysage() -> void:
	var paysage := Paysage.new()
	paysage.name = "Paysage"
	paysage.etape = etape
	paysage.construire()
	_paysage_pret.call_deferred(paysage)


func _paysage_pret(paysage: Paysage) -> void:
	WorkerThreadPool.wait_for_task_completion(_tache_paysage)
	_tache_paysage = -1
	add_child(paysage)


func _exit_tree() -> void:
	if _tache_paysage != -1:
		WorkerThreadPool.wait_for_task_completion(_tache_paysage)


## Commandes tactiles, boutons Carte et Photo, carte et mode photo (voir interface.gd).
func _creer_interface() -> void:
	var interface := Interface.new()
	interface.name = "Interface"
	interface.joueur = _joueur
	interface.chat = _chat
	interface.reseau = _reseau
	add_child(interface)


## Cinématique d'ouverture : le papillon doré, puis le joueur assis sur un banc de la place.
func _lancer_intro() -> void:
	var intro := Intro.new()
	intro.name = "Intro"
	intro.joueur = _joueur
	intro.place = _place
	intro.chat = _chat
	intro.environnement = _env
	intro.interface = get_node("Interface") as CanvasLayer
	add_child(intro)


## Quelques grands nuages violets (modèle importé) très loin, au-dessus des montagnes, éclairés par le couchant.
func _creer_nuages() -> void:
	var m := Batisseur.maillage_modele("res://modeles/nature/nuages.glb")
	if m == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b79ad1")
	mat.emission_enabled = true
	mat.emission = Color("ff9f7a")
	mat.emission_energy_multiplier = 0.25
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 11
	for i in 7:
		var angle := TAU * i / 7.0 + hasard.randf_range(-0.3, 0.3)
		var distance := hasard.randf_range(1300.0, 1900.0)
		var nuage := MeshInstance3D.new()
		nuage.mesh = m
		nuage.material_override = mat
		nuage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := hasard.randf_range(160.0, 260.0)
		nuage.transform = Transform3D(Basis(Vector3.UP, angle + PI * 0.5).scaled(Vector3.ONE * s),
				Vector3(cos(angle) * distance, hasard.randf_range(380.0, 520.0), sin(angle) * distance))
		add_child(nuage)


func _cylindre(rayon_haut: float, rayon_bas: float, hauteur: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rayon_haut
	c.bottom_radius = rayon_bas
	c.height = hauteur
	c.radial_segments = 24
	return c


func _ajouter_forme(maillage: Mesh, materiau: Material, position_forme: Vector3) -> void:
	var forme := MeshInstance3D.new()
	forme.mesh = maillage
	forme.material_override = materiau
	forme.position = position_forme
	add_child(forme)
	# Collision simple pour ne pas traverser la place.
	var corps := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = maillage.create_convex_shape()
	corps.add_child(collision)
	forme.add_child(corps)
