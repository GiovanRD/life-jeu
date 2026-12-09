extends SceneTree
## Importe les modèles libres (CC0, Quaternius « Stylized Nature MegaKit », téléchargés sur poly.pizza)
## en maillages prêts pour le mobile :
##   - un .res par modèle (pied à y = 0, niveaux de détail générés), dans modeles/nature_kit/ ;
##   - des matériaux partagés (un par écorce / feuillage…) dans modeles/nature_kit/materiaux/, textures
##     réduites et intégrées : les 40 modèles n'embarquent qu'une fois chaque texture ;
##   - le feuillage passe de la transparence « mélangée » (coûteuse, mal triée) à la transparence « découpée ».
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/importer_modeles_libres.gd
## Les fichiers sources (jeu_life\telechargements) ne sont jamais modifiés.

const SOURCE := "C:/Users/g.rocca-duringer/claude_environnement/jeu_life/telechargements/"
const SORTIE := "res://modeles/nature_kit/"
const TAILLE_TEXTURE := 512

## [fichier source (dans SOURCE), nom de sortie]
const LISTE := [
	# Grands arbres feuillus
	["nature_megakit/Tree_QVOop92WmG.glb", "arbre_1"],
	["nature_megakit/Tree_YWjGDJ9F7g.glb", "arbre_2"],
	["nature_megakit/Tree_aVOxaHRPWe.glb", "arbre_3"],
	["nature_megakit/Tree_qZtx0AHhcy.glb", "arbre_4"],
	["nature_megakit/Tree_t9KbsfYdXz.glb", "arbre_5"],
	# Arbres tordus, très grands : les géants de la Forêt des Murmures
	["recherche/Twisted_Tree_7PDBpElkQr.glb", "arbre_tordu_1"],
	["recherche/Twisted_Tree_8oraKn9m0x.glb", "arbre_tordu_2"],
	["recherche/Twisted_Tree_9aWlx82xUf.glb", "arbre_tordu_3"],
	["recherche/Twisted_Tree_GVTsMmuzv7.glb", "arbre_tordu_4"],
	# Pins
	["recherche/Pine_699sFuLCN2.glb", "pin_1"],
	["recherche/Pine_79gmlLnweB.glb", "pin_2"],
	["recherche/Pine_igSu0cPoBz.glb", "pin_3"],
	["recherche/Pine_rfnxJv0Rqa.glb", "pin_4"],
	["recherche/Pine_Zt62gceKXZ.glb", "pin_5"],
	# Arbres morts (ruines des Jardins, lisière)
	["nature_megakit/Dead_Tree_n8FhMgMldD.glb", "arbre_mort_1"],
	["nature_megakit/Dead_Tree_oM95bD8buf.glb", "arbre_mort_2"],
	["nature_megakit/Dead_Tree_MlmK5488ou.glb", "arbre_mort_3"],
	["nature_megakit/Dead_Tree_Mcd2zYqyww.glb", "arbre_mort_4"],
	# Sous-bois et massifs
	["nature_megakit/Bush_EoTERLq3z2.glb", "buisson"],
	["nature_megakit/Bush_with_Flowers_U1ymDy8tbY.glb", "buisson_fleuri"],
	["recherche/Fern_jqcanvH7D6.glb", "fougere"],
	["nature_megakit/Clover_IQ9NVyVpUw.glb", "trefle_1"],
	["nature_megakit/Clover_u5SOgBFiut.glb", "trefle_2"],
	["nature_megakit/Grass_vUJjrRsFp4.glb", "herbe"],
	["nature_megakit/Grass_Wispy_Msr9zx66VU.glb", "herbe_fine_1"],
	["nature_megakit/Grass_Wispy_6EzB7VA6vb.glb", "herbe_fine_2"],
	["nature_megakit/Tall_Grass_JSIYtscPmP.glb", "herbe_haute"],
	["nature_megakit/Pebble_Round_nMf8LHOsbM.glb", "galet"],
	["nature_megakit/Rock_Path_Round_Small_yHEdadj5I0.glb", "pas_japonais"],
]

var _materiaux := {}


func _initialize() -> void:
	_traiter.call_deferred()


func _traiter() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SORTIE + "materiaux"))
	var liste: Array = LISTE.duplicate()
	# Modèles ajoutés en plus (fleurs, champignons, rochers…) : voir LISTE_EN_PLUS.
	liste.append_array(LISTE_EN_PLUS)
	for e: Array in liste:
		print(_importer(SOURCE + e[0], SORTIE + e[1] + ".res"))
	quit(0)


func _importer(chemin: String, sortie: String) -> String:
	if not FileAccess.file_exists(chemin):
		return "ABSENT : " + chemin
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK:
		return "ÉCHEC de lecture : " + chemin
	var sortie_mesh := ImporterMesh.new()
	var nb_triangles := 0
	var bmin := Vector3.INF
	var bmax := -Vector3.INF
	# Transformations des nœuds : appliquées aux sommets (elles sont presque toujours neutres ici).
	var transformations := {}
	for n: GLTFNode in etat.get_nodes():
		if n.mesh >= 0:
			transformations[n.mesh] = _global(etat, n)
	for i in etat.get_meshes().size():
		var im: ImporterMesh = etat.get_meshes()[i].mesh
		var t: Transform3D = transformations.get(i, Transform3D())
		for s in im.get_surface_count():
			var arrays := im.get_surface_arrays(s)
			var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for k in pos.size():
				pos[k] = t * pos[k]
				bmin = bmin.min(pos[k])
				bmax = bmax.max(pos[k])
			arrays[Mesh.ARRAY_VERTEX] = pos
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var nor: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for k in nor.size():
					nor[k] = (t.basis * nor[k]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = nor
			arrays[Mesh.ARRAY_TANGENT] = null
			for j in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				arrays[j] = null
			var idx = arrays[Mesh.ARRAY_INDEX]
			nb_triangles += (idx.size() if idx != null else pos.size()) / 3
			sortie_mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _materiau(im.get_surface_material(s), im.get_surface_name(s)))
	# Pied du modèle à l'origine, centré en X/Z.
	var decal := Vector3((bmin.x + bmax.x) * 0.5, bmin.y, (bmin.z + bmax.z) * 0.5)
	var recentre := ImporterMesh.new()
	for s in sortie_mesh.get_surface_count():
		var arrays := sortie_mesh.get_surface_arrays(s)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in pos.size():
			pos[k] -= decal
		arrays[Mesh.ARRAY_VERTEX] = pos
		recentre.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, sortie_mesh.get_surface_material(s))
	recentre.generate_lods(60.0, 0.0, [])
	var mesh := recentre.get_mesh()
	# Couleur naturelle du feuillage du modèle (lue par Batisseur._nature quand on ne le teinte pas).
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if m and m.has_meta("couleur"):
			mesh.set_meta("feuillage", m.get_meta("couleur"))
	var err := ResourceSaver.save(mesh, sortie, ResourceSaver.FLAG_COMPRESS)
	var ko := FileAccess.get_file_as_bytes(sortie).size() / 1024
	return "%-22s %6d triangles, %d surfaces, %.1f x %.1f x %.1f m, %d Ko%s" % [sortie.get_file(), nb_triangles,
			mesh.get_surface_count(), bmax.x - bmin.x, bmax.y - bmin.y, bmax.z - bmin.z, ko, "" if err == OK else " ERREUR %d" % err]


func _global(etat: GLTFState, n: GLTFNode) -> Transform3D:
	var t := n.xform
	var p := n.parent
	while p >= 0:
		var parent: GLTFNode = etat.get_nodes()[p]
		t = parent.xform * t
		p = parent.parent
	return t


## Un matériau par nom (écorce, feuillage…), enregistré une seule fois et partagé par tous les modèles.
func _materiau(m: Material, nom_surface: String) -> Material:
	var nom := m.resource_name if m and m.resource_name != "" else nom_surface
	nom = nom.validate_filename()
	if _materiaux.has(nom):
		return _materiaux[nom]
	var chemin := SORTIE + "materiaux/" + nom + ".res"
	var mat: StandardMaterial3D
	if m is StandardMaterial3D:
		mat = (m as StandardMaterial3D).duplicate()
	else:
		mat = StandardMaterial3D.new()
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or nom.to_lower().contains("leaves") \
			or nom.to_lower().contains("grass") or nom.to_lower().contains("flower"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_OFF
	# Feuillage : texture en niveaux de gris, la couleur vient de chaque arbre (couleur d'instance) —
	# le vert d'origine par défaut, ou de l'or, du rose, du violet… Écorce, fleurs, herbes et rochers
	# gardent leurs couleurs.
	var feuillage := nom.to_lower().begins_with("leaves")
	if feuillage:
		mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.metallic = 0.0
	mat.metallic_texture = null
	for propriete in ["albedo_texture", "normal_texture", "roughness_texture", "orm_texture", "emission_texture", "ao_texture"]:
		if not propriete in mat:
			continue
		var tex = mat.get(propriete)
		if tex is Texture2D:
			var img: Image = (tex as Texture2D).get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			if maxi(img.get_width(), img.get_height()) > TAILLE_TEXTURE:
				var f := float(TAILLE_TEXTURE) / maxi(img.get_width(), img.get_height())
				img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
			if propriete == "albedo_texture":
				img.convert(Image.FORMAT_RGBA8)
				# Les pixels transparents prennent la couleur de leurs voisins : plus de liseré noir
				# au bord des feuilles quand la texture est réduite au loin.
				img.fix_alpha_edges()
				if feuillage:
					mat.set_meta("couleur", _en_gris(img) * mat.albedo_color)
					mat.albedo_color = Color.WHITE
			img.generate_mipmaps()
			mat.set(propriete, ImageTexture.create_from_image(img))
	mat.resource_name = nom
	ResourceSaver.save(mat, chemin, ResourceSaver.FLAG_COMPRESS)
	mat.take_over_path(chemin)
	_materiaux[nom] = mat
	return mat


## Passe l'image en niveaux de gris (clarté moyenne 0,8) et renvoie sa couleur moyenne d'origine.
func _en_gris(img: Image) -> Color:
	var somme := Color(0, 0, 0, 0)
	var somme_l := 0.0
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				somme += c
				somme_l += c.get_luminance()
				n += 1
	if n == 0:
		return Color.WHITE
	var moyenne := somme / n
	var l_moy := maxf(somme_l / n, 0.01)
	var k := 0.8 / l_moy
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var l := clampf(c.get_luminance() * k, 0.0, 1.0)
			img.set_pixel(x, y, Color(l, l, l, c.a))
	moyenne.a = 1.0
	return moyenne      # couleur moyenne d'origine (sRVB) : c'est la couleur « naturelle » du feuillage


const LISTE_EN_PLUS := [
	["recherche2/Twisted_Tree_edSPJNECM7.glb", "arbre_tordu_5"],
	["recherche2/Dead_Tree_CD4edbPSGm.glb", "arbre_mort_5"],
	["recherche2/Flower_Group_hfPzQAedOe.glb", "fleurs_1"],
	["recherche2/Flowers_NBUxHir6FJ.glb", "fleurs_2"],
	["recherche2/Mushroom_aOW08oSrd4.glb", "champignons"],
	["recherche2/Mushroom_Laetiporus_mxDOl0n6zt.glb", "champignon_etagere"],
	["recherche2/Rock_Medium_JQxF95498B.glb", "rocher_1"],
	["recherche2/Rock_Medium_KZdEP3uUpa.glb", "rocher_2"],
	["recherche2/Rock_Medium_s1OJ3bBzqc.glb", "rocher_3"],
	["recherche2/Rock_Path_Round_Thin_L1GeXpXEPY.glb", "pas_japonais_fin"],
	["recherche2/Rock_Path_Round_Wide_mWb3XxOctl.glb", "pas_japonais_large"],
]
