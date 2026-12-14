extends SceneTree
## Génère le terrain de test une seule fois et l'enregistre sur disque.
##
## Pourquoi : calculer un relief de 2 km sur un iPhone prendrait plusieurs secondes.
## On le calcule ici sur PC, puis le jeu charge simplement le résultat.
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/generer_terrain.gd
##
## Plus tard, le terrain pourra être sculpté à la main dans l'éditeur avec les outils de Terrain3D.

const DOSSIER_DONNEES := "res://donnees_terrain"
const SCENE_SORTIE := "res://scenes/terrain_monde.tscn"
const TAILLE := 2048            # 2048 m de côté (1 pixel = 1 m)
const HAUTEUR_MAX := 120.0      # échelle des hauteurs (les montagnes la dépassent : l'image est en flottants)


func _initialize() -> void:
	_generer.call_deferred()


## Textures du sol (préparées par outils/preparer_textures_sol.gd, Poly Haven CC0), dans l'ordre des
## emplacements : [nom, répétition (uv_scale : 0,1 = un motif tous les 10 m)].
const TEXTURES := [
	["leafy_grass", 0.11],           # 0 herbe
	["withered_grass", 0.09],        # 1 herbe sèche
	["stony_dirt_path", 0.16],       # 2 chemin de terre
	["forest_leaves_02", 0.14],      # 3 sol de forêt
	["mossy_rock", 0.12],            # 4 mousse
	["rock_face_03", 0.05],          # 5 roche
	["ganges_river_pebbles", 0.2],   # 6 galets
	["grassy_cobblestone", 0.13],    # 7 pavés envahis d'herbe
]
enum { HERBE, HERBE_SECHE, CHEMIN, SOL_FORET, MOUSSE, ROCHE, GALETS, PAVES }


func _generer() -> void:
	var terrain := Terrain3D.new()
	terrain.name = "Terrain3D"
	root.add_child(terrain)

	terrain.region_size = Terrain3D.SIZE_1024
	terrain.material.world_background = Terrain3DMaterial.NONE
	# Les textures sont peintes point par point (voir _peindre) : pas de mélange automatique.
	terrain.material.auto_shader_enabled = false
	terrain.material.set_shader_param("blend_sharpness", 0.87)
	for i in TEXTURES.size():
		var asset := _texture(TEXTURES[i][0], TEXTURES[i][1])
		if asset == null:
			printerr("Texture manquante : lancer d'abord outils/preparer_textures_sol.gd puis --import")
			quit(1)
			return
		asset.id = i
		terrain.assets.set_texture_asset(i, asset)

	print("Calcul du relief (FastNoiseLite)…")
	var relief := _creer_relief()
	terrain.data.import_images([relief, null, null], Vector3(-TAILLE / 2.0, 0, -TAILLE / 2.0), 0.0, HAUTEUR_MAX)

	print("Peinture du sol…")
	var debut := Time.get_ticks_msec()
	_peindre(terrain.data, relief)
	terrain.data.update_maps(Terrain3DRegion.TYPE_CONTROL)
	print("Sol peint en %d s" % ((Time.get_ticks_msec() - debut) / 1000))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOSSIER_DONNEES))
	terrain.data.save_directory(DOSSIER_DONNEES)

	# Textures et réglages du matériau, enregistrés à part.
	ResourceSaver.save(terrain.assets, "res://scenes/terrain_textures.res")
	ResourceSaver.save(terrain.material, "res://scenes/terrain_materiau.res")

	# La scène du terrain est écrite à la main : en mode sans affichage, Terrain3D plante
	# si on recharge les données sur le nœud (« data_directory »).
	var fichier := FileAccess.open(SCENE_SORTIE, FileAccess.WRITE)
	fichier.store_string("""[gd_scene format=3]

[ext_resource type="Terrain3DAssets" path="res://scenes/terrain_textures.res" id="1_textures"]
[ext_resource type="Terrain3DMaterial" path="res://scenes/terrain_materiau.res" id="2_materiau"]

[node name="Terrain3D" type="Terrain3D"]
material = ExtResource("2_materiau")
assets = ExtResource("1_textures")
data_directory = "%s"
cast_shadows = 0
""" % DOSSIER_DONNEES)
	fichier.close()
	print("Terrain enregistré dans ", SCENE_SORTIE)
	terrain.free()
	quit(0)


## Relief : la formule commune (scripts/relief.gd) — Cité à plat, rivière en gorge, forêt, falaise et
## plateau des Jardins, collines puis montagnes tout autour. Un pixel = 1 m, la Cité au centre de l'image.
func _creer_relief() -> Image:
	Relief.preparer()
	var img := Image.create_empty(TAILLE, TAILLE, false, Image.FORMAT_RF)
	var moitie := TAILLE / 2.0
	for y in TAILLE:
		for x in TAILLE:
			img.set_pixel(x, y, Color(Relief.hauteur(x - moitie, y - moitie) / HAUTEUR_MAX, 0, 0))
	return img


func _texture(nom: String, repetition: float) -> Terrain3DTextureAsset:
	var chemin := "res://textures/sol/" + nom
	if not ResourceLoader.exists(chemin + "_couleur_hauteur.png"):
		return null
	var asset := Terrain3DTextureAsset.new()
	asset.name = nom
	asset.albedo_texture = load(chemin + "_couleur_hauteur.png")
	asset.normal_texture = load(chemin + "_relief_rugosite.png")
	asset.uv_scale = repetition
	# Casse la répétition du motif (rotation et décalage aléatoires par case).
	if "detiling_rotation" in asset:
		asset.set("detiling_rotation", 0.25)
	if "detiling_shift" in asset:
		asset.set("detiling_shift", 0.5)
	return asset


## Choisit pour chaque point du terrain une texture de base, une texture superposée et leur mélange :
##   - roche sur les pentes fortes (falaise des Jardins, gorge, montagnes) ;
##   - galets au bord de l'eau (rivière, ruisseau, mare) ;
##   - terre sur les sentiers de la forêt et les routes ;
##   - feuilles mortes et mousse dans la forêt, herbe et pavés envahis d'herbe dans les Jardins,
##     herbe et herbe sèche autour de la Cité, herbe sèche sur les collines et les montagnes.
func _peindre(data: Terrain3DData, relief: Image) -> void:
	var taches := FastNoiseLite.new()
	taches.seed = 31
	taches.frequency = 0.02
	taches.fractal_octaves = 3
	var grandes := FastNoiseLite.new()
	grandes.seed = 32
	grandes.frequency = 0.004
	var sentiers: Array = [ZoneForet.SENTIER, ZoneForet.SENTIER_MARE] + Relief.ROUTES
	for troncon: Array in PlanLieux.PROMENADE:
		sentiers.append(troncon[2])
	var moitie := TAILLE / 2.0
	for y in TAILLE:
		for x in TAILLE:
			var gx := x - moitie
			var gz := y - moitie
			var p := Vector2(gx, gz)
			# Pente (tangente) à partir des hauteurs voisines.
			var h := relief.get_pixel(x, y).r * HAUTEUR_MAX
			var hx := relief.get_pixel(mini(x + 1, TAILLE - 1), y).r * HAUTEUR_MAX - relief.get_pixel(maxi(x - 1, 0), y).r * HAUTEUR_MAX
			var hz := relief.get_pixel(x, mini(y + 1, TAILLE - 1)).r * HAUTEUR_MAX - relief.get_pixel(x, maxi(y - 1, 0)).r * HAUTEUR_MAX
			var pente := Vector2(hx, hz).length() * 0.5
			var n := taches.get_noise_2d(gx, gz)
			var N := grandes.get_noise_2d(gx, gz)

			# Sol selon le lieu.
			var base := HERBE_SECHE
			var dessus := HERBE
			var melange := clampf(0.5 + N * 1.4, 0.0, 1.0)
			var region := Relief.region(gx, gz, -6.0)
			match region:
				"foret":
					base = SOL_FORET
					dessus = MOUSSE
					melange = clampf((n - 0.05) * 2.5, 0.0, 0.85)
				"jardins":
					base = HERBE
					dessus = PAVES
					melange = clampf((0.15 - p.distance_to(Relief.JARDINS) / 160.0 + n * 0.8) * 2.0, 0.0, 1.0)
				"cite":
					base = HERBE
					dessus = HERBE_SECHE
					melange = clampf((N + n * 0.5) * 1.6, 0.0, 0.8)
					if PlanLieux.dans_bois(p):
						base = SOL_FORET
						dessus = MOUSSE
						melange = clampf((n - 0.05) * 2.5, 0.0, 0.85)
				_:
					if h > 90.0:
						melange = clampf(melange - (h - 90.0) / 80.0, 0.0, 1.0)

			# Sentiers et routes : de la terre au milieu, l'herbe reprend sur les bords.
			var ds := INF
			if p.distance_to(Relief.FORET) < 420.0 or p.length() < 220.0:
				for chemin: Array in sentiers:
					for i in chemin.size() - 1:
						ds = minf(ds, p.distance_to(Geometry2D.get_closest_point_to_segment(p, chemin[i], chemin[i + 1])))
			var terre := 1.0 - smoothstep(1.2, 3.2 + n * 1.2, ds)
			if terre > 0.05:
				dessus = CHEMIN
				melange = terre

			# Bord de l'eau : galets.
			var eau := 0.0
			if h < Relief.RIVIERE_EAU + 3.0:
				eau = 1.0 - smoothstep(Relief.RIVIERE_EAU + 0.5, Relief.RIVIERE_EAU + 3.0, h)
			if region == "foret":
				var dr := INF
				for i in Relief.RUISSEAU.size() - 1:
					dr = minf(dr, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Relief.RUISSEAU[i], Relief.RUISSEAU[i + 1])))
				dr = minf(dr, p.distance_to(Relief.MARE) - Relief.MARE_RAYON + 2.0)
				eau = maxf(eau, 1.0 - smoothstep(2.5, 4.5 + n * 1.5, dr))
			if region == "cite" and p.length() > 100.0:
				eau = maxf(eau, 1.0 - smoothstep(0.3, 1.8 + n * 1.2, PlanLieux.distance_rive(p)))
			if eau > 0.05:
				dessus = GALETS
				melange = eau

			# Pentes fortes : la roche l'emporte (tangente 0,55 ≈ 29°, 1,1 ≈ 48°).
			var roche := smoothstep(0.55, 1.1, pente + n * 0.15)
			if h > 150.0:
				roche = maxf(roche, smoothstep(150.0, 210.0, h + n * 20.0))
			if roche > 0.05:
				dessus = ROCHE
				melange = roche

			var pos := Vector3(gx, 0, gz)
			data.set_control_auto(pos, false)
			data.set_control_base_id(pos, base)
			data.set_control_overlay_id(pos, dessus)
			data.set_control_blend(pos, melange)
		if y % 256 == 0:
			print("  ligne %d / %d" % [y, TAILLE])
