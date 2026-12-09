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

	_creer_arbres()
	_creer_nuages()
	# Le chat-papillon qui suit le joueur partout.
	_chat = Chat.new()
	_chat.name = "Chat"
	_chat.joueur = _joueur
	add_child(_chat)
	_creer_interface()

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
	ciel.ground_horizon_color = Color("c98a7a")
	ciel.ground_bottom_color = Color("2a1d3d")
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
		env.fog_light_color = Color("c393c4")
		env.fog_density = 0.0016
		env.fog_sun_scatter = 0.45
		env.fog_aerial_perspective = 0.5
		env.fog_height = 1.5
		env.fog_height_density = 0.18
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
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_max_distance = 140.0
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

	var zones := GestionZones.new()
	zones.name = "Regions"
	zones.joueur = _joueur
	zones.etape = etape
	zones.environnement = _env
	zones.cite = _place
	add_child(zones)


## 500 arbres sur les collines autour de la Cité (chênes et cerisiers importés, ou formes simples s'ils manquent).
func _creer_arbres() -> void:
	var tronc := _cylindre(0.15, 0.3, 3.0)
	var bois := StandardMaterial3D.new()
	bois.albedo_color = Color("4a3328")
	tronc.material = bois

	var feuillage := SphereMesh.new()
	feuillage.radius = 2.0
	feuillage.height = 3.2
	feuillage.radial_segments = 12
	feuillage.rings = 6
	var fleurs := StandardMaterial3D.new()
	fleurs.albedo_color = Color("c46fd0")
	fleurs.roughness = 0.9
	feuillage.material = fleurs

	var hasard := RandomNumberGenerator.new()
	hasard.seed = 7
	var positions: Array[Transform3D] = []
	while positions.size() < 500:
		var angle := hasard.randf() * TAU
		var distance := hasard.randf_range(135.0, 700.0)
		var p := Vector3(cos(angle), 0, sin(angle)) * distance
		if Relief.zone_reservee(p.x, p.z):   # pas d'arbre sur la Cité, la rivière, les routes ni les régions
			continue
		var h := _terrain.data.get_height(p)
		if is_nan(h):
			continue
		p.y = h
		var echelle := hasard.randf_range(0.8, 1.4)
		positions.append(Transform3D(Basis().rotated(Vector3.UP, hasard.randf() * TAU).scaled(Vector3.ONE * echelle), p))

	# Avec les modèles importés (chênes et cerisiers, versions légères) : des paquets de 150 m,
	# pour que seuls les paquets visibles soient dessinés, et rien au-delà de 650 m (la brume le cache).
	var especes := [Batisseur.maillage_modele("res://modeles/nature/chene_loin.res"),
			Batisseur.maillage_modele("res://modeles/nature/cerisier_loin.res")]
	if especes[0] and especes[1]:
		var paquets := {}
		for i in positions.size():
			var t := positions[i]
			var e := i % 2
			var m: Mesh = especes[e]
			var boite := m.get_aabb()
			var s := (10.0 if e == 0 else 7.5) / boite.size.y
			var b := t.basis.scaled(Vector3.ONE * s)
			var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
			var cle := Vector3i(floori(t.origin.x / 150.0), floori(t.origin.z / 150.0), e)
			if not paquets.has(cle):
				paquets[cle] = []
			paquets[cle].append(Transform3D(b, t.origin - b * decal))
		# De près (moins de 190 m du paquet) : version moyenne, plus fine ; au-delà : version légère.
		var moyens := [Batisseur.maillage_modele("res://modeles/nature/chene_moyen.res"),
				Batisseur.maillage_modele("res://modeles/nature/cerisier_moyen.res")]
		for cle: Vector3i in paquets:
			var liste: Array = paquets[cle]
			for detail in 2:
				var m: Mesh = moyens[cle.z] if detail == 0 else especes[cle.z]
				if m == null:
					continue
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = m
				multi.instance_count = liste.size()
				for i in liste.size():
					multi.set_instance_transform(i, liste[i])
				var instance := MultiMeshInstance3D.new()
				instance.multimesh = multi
				if detail == 0:
					instance.visibility_range_end = 190.0
				else:
					instance.visibility_range_begin = 190.0 if moyens[cle.z] else 0.0
					instance.visibility_range_end = 650.0
					instance.visibility_range_end_margin = 60.0
					instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
					instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(instance)
		return

	for partie in [[tronc, 1.5], [feuillage, 3.8]]:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = partie[0]
		multi.instance_count = positions.size()
		for i in positions.size():
			var t := positions[i]
			t.origin += t.basis.y * partie[1]
			multi.set_instance_transform(i, t)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		add_child(instance)


## Commandes tactiles, boutons Carte et Photo, carte et mode photo (voir interface.gd).
func _creer_interface() -> void:
	var interface := Interface.new()
	interface.name = "Interface"
	interface.joueur = _joueur
	interface.chat = _chat
	interface.reseau = _reseau
	add_child(interface)


## Quelques grands nuages violets (modèle importé) très loin, au-dessus des collines, éclairés par le couchant.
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
		var distance := hasard.randf_range(900.0, 1300.0)
		var nuage := MeshInstance3D.new()
		nuage.mesh = m
		nuage.material_override = mat
		nuage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := hasard.randf_range(160.0, 260.0)
		nuage.transform = Transform3D(Basis(Vector3.UP, angle + PI * 0.5).scaled(Vector3.ONE * s),
				Vector3(cos(angle) * distance, hasard.randf_range(160.0, 260.0), sin(angle) * distance))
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
