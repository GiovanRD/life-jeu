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
const HAUTEUR_MAX := 120.0      # dénivelé maximal en mètresconst RAYON_CLAIRIERE := 100.0   # zone plate au centre : la Grande Place, la terrasse du monument et la ville


func _initialize() -> void:
	_generer.call_deferred()


func _generer() -> void:
	print("Génération des textures du sol…")
	var herbe := await _creer_texture("Herbe", Color.from_hsv(0.27, 0.45, 0.32), Color.from_hsv(0.31, 0.5, 0.42))
	herbe.uv_scale = 0.08
	var roche := await _creer_texture("Roche", Color.from_hsv(0.78, 0.18, 0.30), Color.from_hsv(0.08, 0.20, 0.45))
	roche.uv_scale = 0.06

	var terrain := Terrain3D.new()
	terrain.name = "Terrain3D"
	root.add_child(terrain)

	terrain.region_size = Terrain3D.SIZE_1024
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = true  # roche automatiquement sur les pentes
	terrain.material.set_shader_param("auto_slope", 6.0)
	terrain.material.set_shader_param("blend_sharpness", 0.9)
	terrain.assets.set_texture_asset(0, herbe)
	terrain.assets.set_texture_asset(1, roche)

	print("Calcul du relief (FastNoiseLite)…")
	terrain.data.import_images([_creer_relief(), null, null], Vector3(-TAILLE / 2.0, 0, -TAILLE / 2.0), 0.0, HAUTEUR_MAX)

	# Îles flottantes : hors des îles, le terrain est troué (ni sol, ni collision).
	print("Découpe des îles…")
	var debut := Time.get_ticks_msec()
	var moitie := TAILLE / 2.0
	for y in TAILLE:
		for x in TAILLE:
			var gx := x - moitie
			var gz := y - moitie
			if not Relief.sur_ile(gx, gz, -0.5):
				terrain.data.set_control_hole(Vector3(gx, 0, gz), true)
	terrain.data.update_maps(Terrain3DRegion.TYPE_CONTROL)
	print("Îles découpées en %d ms" % (Time.get_ticks_msec() - debut))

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
""" % DOSSIER_DONNEES)
	fichier.close()
	print("Terrain enregistré dans ", SCENE_SORTIE)
	terrain.free()
	quit(0)


## Relief : la formule commune (scripts/relief.gd) — collines, Cité à plat, rivière en gorge,
## forêt, plateau des Jardins, routes. Un pixel = 1 m, la Cité au centre de l'image.
func _creer_relief() -> Image:
	Relief.preparer()
	var img := Image.create_empty(TAILLE, TAILLE, false, Image.FORMAT_RF)
	var moitie := TAILLE / 2.0
	for y in TAILLE:
		for x in TAILLE:
			img.set_pixel(x, y, Color(Relief.hauteur(x - moitie, y - moitie) / HAUTEUR_MAX, 0, 0))
	return img


## Texture de sol procédurale (couleur + relief + normales), en attendant les vraies textures.
func _creer_texture(nom: String, couleur_a: Color, couleur_b: Color) -> Terrain3DTextureAsset:
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.01
	var degrade := Gradient.new()
	degrade.set_color(0, couleur_a)
	degrade.set_color(1, couleur_b)

	var tex_couleur := NoiseTexture2D.new()
	tex_couleur.width = 512
	tex_couleur.height = 512
	tex_couleur.seamless = true
	tex_couleur.noise = bruit
	tex_couleur.color_ramp = degrade
	await tex_couleur.changed
	var img_couleur := tex_couleur.get_image()
	img_couleur.convert(Image.FORMAT_RGBA8)
	for y in img_couleur.get_height():
		for x in img_couleur.get_width():
			var c := img_couleur.get_pixel(x, y)
			c.a = c.v  # le canal alpha sert de hauteur pour le mélange des textures
			img_couleur.set_pixel(x, y, c)
	img_couleur.generate_mipmaps()

	var tex_normale := NoiseTexture2D.new()
	tex_normale.width = 512
	tex_normale.height = 512
	tex_normale.seamless = true
	tex_normale.as_normal_map = true
	tex_normale.noise = bruit
	await tex_normale.changed
	var img_normale := tex_normale.get_image()
	img_normale.convert(Image.FORMAT_RGBA8)
	for y in img_normale.get_height():
		for x in img_normale.get_width():
			var n := img_normale.get_pixel(x, y)
			n.a = 0.85  # rugosité
			img_normale.set_pixel(x, y, n)
	img_normale.generate_mipmaps()

	var asset := Terrain3DTextureAsset.new()
	asset.name = nom
	asset.albedo_texture = ImageTexture.create_from_image(img_couleur)
	asset.normal_texture = ImageTexture.create_from_image(img_normale)
	return asset
