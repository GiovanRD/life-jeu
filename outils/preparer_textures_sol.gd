extends SceneTree
## Prépare les textures de sol de Terrain3D à partir des originaux Poly Haven (CC0) rangés hors du
## projet, dans jeu_life/ressources_brutes/polyhaven/<nom>/ (couleur, relief, rugosite, hauteur en JPG 2K).
##
## Pour chaque texture, deux images sont écrites dans res://textures/sol/ :
##   <nom>_couleur_hauteur.png  : couleur (RVB) + hauteur (alpha), pour le mélange des textures ;
##   <nom>_relief_rugosite.png  : normale OpenGL (RVB) + rugosité (alpha).
## Réduites à TAILLE px : assez fin vu de près, raisonnable en mémoire sur iPhone.
##
## Lancer (depuis le dossier jeu_life), puis réimporter le projet :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/preparer_textures_sol.gd
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --import

const TAILLE := 1024
const SORTIE := "res://textures/sol/"
## Dans l'ordre des emplacements de texture du terrain (voir outils/generer_terrain.gd).
const TEXTURES := ["leafy_grass", "withered_grass", "stony_dirt_path", "forest_leaves_02", "mossy_rock",
		"rock_face_03", "ganges_river_pebbles", "grassy_cobblestone"]
const MODELE_IMPORT := "res://addons/terrain_3d/menu/channel_packer_import_template.txt"


func _initialize() -> void:
	var sources := ProjectSettings.globalize_path("res://").path_join("../ressources_brutes/polyhaven").simplify_path()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SORTIE))
	var modele := FileAccess.get_file_as_string(MODELE_IMPORT)
	for nom: String in TEXTURES:
		var dossier := sources.path_join(nom)
		var couleur := _charger(dossier.path_join("couleur.jpg"))
		var hauteur := _charger(dossier.path_join("hauteur.jpg"))
		var relief := _charger(dossier.path_join("relief.jpg"))
		var rugosite := _charger(dossier.path_join("rugosite.jpg"))
		if couleur == null or hauteur == null or relief == null or rugosite == null:
			printerr("Texture incomplète : ", nom)
			continue
		_ecrire(_combiner(couleur, hauteur, true), nom + "_couleur_hauteur.png", modele)
		_ecrire(_combiner(relief, rugosite, false), nom + "_relief_rugosite.png", modele)
		print("Prête : ", nom)
	quit(0)


func _charger(chemin: String) -> Image:
	var img := Image.load_from_file(chemin)
	if img == null or img.is_empty():
		return null
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(TAILLE, TAILLE, Image.INTERPOLATE_LANCZOS)
	return img


## RVB de `rvb`, alpha = rouge de `alpha` (normalisé sur toute la plage pour la hauteur).
func _combiner(rvb: Image, alpha: Image, normaliser: bool) -> Image:
	var mini := 1.0
	var maxi := 0.0
	if normaliser:
		for y in TAILLE:
			for x in TAILLE:
				var v := alpha.get_pixel(x, y).r
				mini = minf(mini, v)
				maxi = maxf(maxi, v)
	var etendue := maxf(maxi - mini, 0.001)
	var sortie := Image.create_empty(TAILLE, TAILLE, false, Image.FORMAT_RGBA8)
	for y in TAILLE:
		for x in TAILLE:
			var c := rvb.get_pixel(x, y)
			var a := alpha.get_pixel(x, y).r
			c.a = (a - mini) / etendue if normaliser else a
			sortie.set_pixel(x, y, c)
	return sortie


## Écrit le PNG et son fichier d'import (compressé pour la carte graphique, avec mipmaps), comme le
## « Channel Packer » de Terrain3D.
func _ecrire(img: Image, fichier: String, modele: String) -> void:
	var chemin := SORTIE + fichier
	img.save_png(chemin)
	var reglages := modele.replace("$SOURCE_FILE", chemin).replace("$HIGH_QUALITY", "false").replace("$GENERATE_MIPMAPS", "true")
	var f := FileAccess.open(chemin + ".import", FileAccess.WRITE)
	f.store_string(reglages)
	f.close()
