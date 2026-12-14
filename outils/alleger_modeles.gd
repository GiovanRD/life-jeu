extends SceneTree
## Allège les modèles générés (Meshy…) pour le mobile, sans logiciel externe :
## simplification du maillage par l'algorithme intégré à Godot (meshoptimizer), textures réduites,
## puis export en .glb dans le projet (Godot les importe ensuite avec la compression mobile).
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/alleger_modeles.gd -- <nom>
## Sans nom : traite toute la liste. Les fichiers sources ne sont jamais modifiés.

const SOURCE := "C:/Users/g.rocca-duringer/claude_environnement/jeu_life/documents/visuels/"

## [fichier source, fichier de sortie, triangles visés, taille max des textures, mode]
## mode : "" = simplification normale ; "grappe" = regroupement des sommets avec couleurs peintes sur
## les sommets (pour les modèles que la simplification normale ne sait pas réduire : feuillages, etc.,
## et pour les versions « de loin »), enregistré en .res ; "decouper" = un objet par élément d'une rangée.
## Le monument papillon de la démo (modèle Meshy du 11/12/2026, 3,2 millions de triangles).
## L'ancien : "Meshy_AI_Butterfly_Cathedral_at_Dawn_20261209_texture.glb".
const CATHEDRALE := "Meshy_AI_monument_papillon_20261211_texture.glb"
const PAVILLON_B := "Meshy_AI_Amethyst_Moon_Pavilion_20261105_texture (1).glb"
const ATELIER := "Meshy_AI_Amethyst_Tide_Atelier_20261105_texture.glb"
const CERISIER := "Meshy_AI_Blushing_Cherry_Tree_20261113_texture.glb"
const CHENE := "Meshy_AI_fellable_oak_tree_3d_20261117_image-to-3d-texture.glb"
const LISTE := [
	# Pièce maîtresse de la démo PC : plus de détail que les autres modèles.
	[CATHEDRALE, "res://modeles/ville/cathedrale.glb", 160000, 4096, ""],
	[CATHEDRALE, "res://modeles/ville/cathedrale_loin.res", 14000, 2048, "grappe"],
	["Meshy_AI_juste_la_fontaine_du_milleu_sans_eaux_20261209_texture.glb", "res://modeles/ville/fontaine.glb", 22000, 2048, ""],
	["Meshy_AI_Elven_Grand_Hall_3D_20261029_image-to-3d-texture_remesh_tri.glb", "res://modeles/ville/grand_hall.glb", 90000, 2048, ""],
	["Meshy_AI_Elven_Grand_Hall_3D_20261029_image-to-3d-texture_remesh_tri.glb", "res://modeles/ville/grand_hall.res", 50000, 2048, "grappe"],
	["Meshy_AI_Amethyst_Moon_Pavilion_20261105_texture.glb", "res://modeles/ville/pavillon_a.glb", 40000, 2048, ""],
	[PAVILLON_B, "res://modeles/ville/pavillon_b.glb", 40000, 2048, ""],
	[PAVILLON_B, "res://modeles/ville/pavillon_b_loin.res", 6000, 1024, "grappe"],
	["Meshy_AI_Amethyst_Moonspire_20261105_texture.glb", "res://modeles/ville/tour_lune.glb", 40000, 2048, ""],
	[ATELIER, "res://modeles/ville/atelier.glb", 40000, 2048, ""],
	[ATELIER, "res://modeles/ville/atelier_loin.glb", 9000, 1024, ""],
	["Meshy_AI_park_bench_20251009_texture.glb", "res://modeles/ville/banc.glb", 2000, 512, ""],
	[CERISIER, "res://modeles/nature/cerisier.res", 16000, 2048, "grappe"],
	[CERISIER, "res://modeles/nature/cerisier_loin.res", 2500, 2048, "grappe"],
	[CERISIER, "res://modeles/nature/cerisier_moyen.res", 5000, 2048, "grappe"],
	[CHENE, "res://modeles/nature/chene_moyen.res", 5000, 2048, "grappe"],
	[CHENE, "res://modeles/nature/chene.res", 16000, 2048, "grappe"],
	[CHENE, "res://modeles/nature/chene_loin.res", 2500, 2048, "grappe"],
	["Meshy_AI_Conifer_Collection_20261201_texture.glb", "res://modeles/nature/sapins.glb", 40000, 1024, "decouper"],
	["Meshy_AI_Tall_Rock_Formation_Mesh_20261101_texture.glb", "res://modeles/nature/rocher.glb", 5200, 1024, ""],
	["Meshy_AI_Violet_Thunderclouds_20261103_generate.glb", "res://modeles/nature/nuages.glb", 4000, 512, ""],
	["Meshy_AI_Fluttercat_20261106_texture.glb", "res://modeles/personnages/chat.glb", 12000, 1024, ""],
]


func _initialize() -> void:
	_traiter.call_deferred()


func _traiter() -> void:
	var noms := OS.get_cmdline_user_args()
	for e: Array in LISTE:
		var choisi := noms.is_empty()
		for n in noms:
			if String(e[1]).get_file().begins_with(n):
				choisi = true
		if not choisi:
			continue
		var debut := Time.get_ticks_msec()
		var res := _alleger(SOURCE + e[0], e[1], e[2], e[3], e[4])
		print("%-60s %s (%d s)" % [String(e[0]).left(58), res, (Time.get_ticks_msec() - debut) / 1000])
	quit(0)


func _alleger(chemin: String, sortie: String, cible_triangles: int, taille_texture: int, mode: String) -> String:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK:
		return "ÉCHEC de lecture"
	var maillages := etat.get_meshes()
	if maillages.is_empty():
		return "aucun maillage"
	var im: ImporterMesh = maillages[0].mesh
	var arrays := im.get_surface_arrays(0)
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	else:
		for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			indices.append(i)
	var avant: int = indices.size() / 3
	var materiau := im.get_surface_material(0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sortie.get_base_dir()))
	if mode == "grappe":
		return _en_grappe(arrays, indices, materiau, sortie, cible_triangles, taille_texture, avant)
	var nouveau := _compacter(arrays, indices)
	# Plusieurs passes : la simplification de Godot s'arrête quand l'erreur devient trop grande,
	# on repart alors de la version la plus légère obtenue.
	for passe in 8:
		var nb: int = (nouveau[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if nb <= cible_triangles:
			break
		var tmp := ImporterMesh.new()
		tmp.add_surface(Mesh.PRIMITIVE_TRIANGLES, nouveau)
		tmp.generate_lods(25.0 + passe * 20.0, 60.0, [])
		if tmp.get_surface_lod_count(0) == 0:
			break
		var meilleur := PackedInt32Array()
		for lod in tmp.get_surface_lod_count(0):
			meilleur = tmp.get_surface_lod_indices(0, lod)
			if meilleur.size() / 3 <= cible_triangles:
				break
		if meilleur.size() / 3 >= nb * 0.97:
			break
		nouveau = _compacter(nouveau, meilleur)
	if materiau is BaseMaterial3D:
		_reduire_textures(materiau, taille_texture)

	var racine := Node3D.new()
	racine.name = sortie.get_file().get_basename()
	var morceaux: Array = [nouveau] if mode != "decouper" else _decouper(nouveau)
	for k in morceaux.size():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, morceaux[k])
		mesh.surface_set_material(0, materiau)
		var mi := MeshInstance3D.new()
		mi.name = "Maillage" if morceaux.size() == 1 else "Objet%d" % k
		mi.mesh = mesh
		racine.add_child(mi)
		mi.owner = racine

	var doc_sortie := GLTFDocument.new()
	doc_sortie.image_format = "JPEG"
	doc_sortie.lossy_quality = 0.85
	var etat_sortie := GLTFState.new()
	doc_sortie.append_from_scene(racine, etat_sortie)
	var err := doc_sortie.write_to_filesystem(etat_sortie, ProjectSettings.globalize_path(sortie))
	racine.free()
	var ko := FileAccess.get_file_as_bytes(sortie).size() / 1024
	return "%s : %d -> %d triangles, %d Ko%s" % [sortie.get_file(), avant, nouveau[Mesh.ARRAY_INDEX].size() / 3, ko, "" if err == OK else " ERREUR %d" % err]


## Sépare les objets alignés le long de X (rangée d'arbres) : les colonnes vides séparent les objets.
## Chaque objet est recentré : milieu en X/Z, pied à y = 0.
func _decouper(arrays: Array) -> Array:
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mini := INF
	var maxi := -INF
	for p in pos:
		mini = minf(mini, p.x)
		maxi = maxf(maxi, p.x)
	var nb_cases := 400
	var occupe := PackedByteArray()
	occupe.resize(nb_cases)
	for p in pos:
		occupe[clampi(int((p.x - mini) / (maxi - mini) * (nb_cases - 1)), 0, nb_cases - 1)] = 1
	var groupe_case := PackedInt32Array()
	groupe_case.resize(nb_cases)
	var g := -1
	var avant_vide := true
	for c in nb_cases:
		if occupe[c] == 1 and avant_vide:
			g += 1
		avant_vide = occupe[c] == 0
		groupe_case[c] = g
	var listes := []
	for k in g + 1:
		listes.append(PackedInt32Array())
	for t in range(0, idx.size(), 3):
		var cx := (pos[idx[t]].x + pos[idx[t + 1]].x + pos[idx[t + 2]].x) / 3.0
		var k := groupe_case[clampi(int((cx - mini) / (maxi - mini) * (nb_cases - 1)), 0, nb_cases - 1)]
		var l: PackedInt32Array = listes[maxi(k, 0)]
		l.append(idx[t]); l.append(idx[t + 1]); l.append(idx[t + 2])
		listes[maxi(k, 0)] = l
	var sortie := []
	for l: PackedInt32Array in listes:
		if l.size() < 300:
			continue
		var a := _compacter(arrays, l)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bmin := Vector3.INF
		var bmax := -Vector3.INF
		for v in p:
			bmin = bmin.min(v)
			bmax = bmax.max(v)
		var decal := Vector3((bmin.x + bmax.x) * 0.5, bmin.y, (bmin.z + bmax.z) * 0.5)
		for i in p.size():
			p[i] -= decal
		a[Mesh.ARRAY_VERTEX] = p
		sortie.append(a)
	return sortie


## Simplification « en grappe » : les sommets proches sont fusionnés sur une grille ; la couleur de la
## texture est reportée sur les sommets. Marche sur n'importe quel maillage (feuillages, coutures de texture).
func _en_grappe(arrays: Array, idx: PackedInt32Array, materiau: Material, sortie: String, cible: int, taille_texture: int, avant: int) -> String:
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var img: Image = null
	if materiau is BaseMaterial3D and (materiau as BaseMaterial3D).albedo_texture:
		img = (materiau as BaseMaterial3D).albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		if maxi(img.get_width(), img.get_height()) > taille_texture:
			img.resize(taille_texture, taille_texture * img.get_height() / img.get_width())
	var couleurs := PackedColorArray()
	couleurs.resize(pos.size())
	for i in pos.size():
		if img and i < uv.size():
			var u := uv[i]
			couleurs[i] = img.get_pixel(int(fposmod(u.x, 1.0) * (img.get_width() - 1)), int(fposmod(u.y, 1.0) * (img.get_height() - 1)))
		else:
			couleurs[i] = Color(0.7, 0.7, 0.7)
	var mini := Vector3.INF
	var maxi_ := -Vector3.INF
	for p in pos:
		mini = mini.min(p)
		maxi_ = maxi_.max(p)
	var longueur := (maxi_ - mini)[(maxi_ - mini).max_axis_index()]

	var resolution := 90.0
	var resultat := []
	for essai in 5:
		var cellule := longueur / resolution
		var cles := {}
		var groupe := PackedInt32Array()
		groupe.resize(pos.size())
		var somme := PackedVector3Array()
		var somme_c := PackedColorArray()
		var nb := PackedInt32Array()
		for i in pos.size():
			var q := Vector3i(((pos[i] - mini) / cellule).floor())
			var k := q.x + (q.y << 11) + (q.z << 22)
			var c: int = cles.get(k, -1)
			if c == -1:
				c = somme.size()
				cles[k] = c
				somme.append(Vector3.ZERO)
				somme_c.append(Color(0, 0, 0, 0))
				nb.append(0)
			groupe[i] = c
			somme[c] += pos[i]
			somme_c[c] += couleurs[i]
			nb[c] += 1
		var vus := {}
		var tri := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var a := groupe[idx[t]]
			var b := groupe[idx[t + 1]]
			var c := groupe[idx[t + 2]]
			if a == b or b == c or a == c:
				continue
			var s0 := mini_i(a, b, c)
			var s2 := maxi_i(a, b, c)
			var s1 := a + b + c - s0 - s2
			var cle := (s0 << 42) | (s1 << 21) | s2
			if vus.has(cle):
				continue
			vus[cle] = true
			tri.append(a); tri.append(b); tri.append(c)
		var nb_tri := tri.size() / 3
		resultat = [somme, somme_c, nb, tri]
		print("   grappe : résolution %d -> %d triangles" % [int(resolution), nb_tri])
		if nb_tri <= cible * 1.15 or essai == 4:
			break
		resolution *= sqrt(float(cible) / nb_tri) * 0.97

	var somme: PackedVector3Array = resultat[0]
	var somme_c: PackedColorArray = resultat[1]
	var nb: PackedInt32Array = resultat[2]
	var tri: PackedInt32Array = resultat[3]
	var p_out := PackedVector3Array()
	var c_out := PackedColorArray()
	p_out.resize(somme.size())
	c_out.resize(somme.size())
	for i in somme.size():
		p_out[i] = somme[i] / nb[i]
		var c := somme_c[i] / nb[i]
		c.a = 1.0
		c_out[i] = c
	var n_out := PackedVector3Array()
	n_out.resize(somme.size())
	for t in range(0, tri.size(), 3):
		var n := (p_out[tri[t + 1]] - p_out[tri[t]]).cross(p_out[tri[t + 2]] - p_out[tri[t]])
		for j in 3:
			n_out[tri[t + j]] += n
	for i in n_out.size():
		n_out[i] = n_out[i].normalized() if n_out[i].length_squared() > 0.0 else Vector3.UP
	var a_out := []
	a_out.resize(Mesh.ARRAY_MAX)
	a_out[Mesh.ARRAY_VERTEX] = p_out
	a_out[Mesh.ARRAY_NORMAL] = n_out
	a_out[Mesh.ARRAY_COLOR] = c_out
	a_out[Mesh.ARRAY_INDEX] = tri

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a_out, [], {}, mat)
	im.generate_lods(60.0, 0.0, [])
	var mesh := im.get_mesh()
	var err := ResourceSaver.save(mesh, sortie, ResourceSaver.FLAG_COMPRESS)
	var ko := FileAccess.get_file_as_bytes(sortie).size() / 1024
	return "%s : %d -> %d triangles (%d niveaux de détail), %d Ko%s" % [sortie.get_file(), avant, tri.size() / 3, mesh.surface_get_lod_count(0) if mesh.has_method("surface_get_lod_count") else 0, ko, "" if err == OK else " ERREUR %d" % err]


func mini_i(a: int, b: int, c: int) -> int:
	return mini(a, mini(b, c))


func maxi_i(a: int, b: int, c: int) -> int:
	return maxi(a, maxi(b, c))


## Ne garde que les sommets utilisés par les triangles retenus.
func _compacter(arrays: Array, indices: PackedInt32Array) -> Array:
	var correspondance := {}
	var nouveaux_indices := PackedInt32Array()
	nouveaux_indices.resize(indices.size())
	var garde := PackedInt32Array()
	for i in indices.size():
		var v := indices[i]
		if not correspondance.has(v):
			correspondance[v] = garde.size()
			garde.append(v)
		nouveaux_indices[i] = correspondance[v]
	var sortie := []
	sortie.resize(Mesh.ARRAY_MAX)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var p := PackedVector3Array()
	p.resize(garde.size())
	for i in garde.size():
		p[i] = pos[garde[i]]
	sortie[Mesh.ARRAY_VERTEX] = p
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var src: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var n := PackedVector3Array()
		n.resize(garde.size())
		for i in garde.size():
			n[i] = src[garde[i]]
		sortie[Mesh.ARRAY_NORMAL] = n
	if arrays[Mesh.ARRAY_TEX_UV] != null:
		var src: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var u := PackedVector2Array()
		u.resize(garde.size())
		for i in garde.size():
			u[i] = src[garde[i]]
		sortie[Mesh.ARRAY_TEX_UV] = u
	if arrays[Mesh.ARRAY_COLOR] != null:
		var src: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var c := PackedColorArray()
		c.resize(garde.size())
		for i in garde.size():
			c[i] = src[garde[i]]
		sortie[Mesh.ARRAY_COLOR] = c
	sortie[Mesh.ARRAY_INDEX] = nouveaux_indices
	return sortie


func _reduire_textures(m: BaseMaterial3D, taille: int) -> void:
	for propriete in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "orm_texture", "emission_texture", "ao_texture"]:
		if not propriete in m:
			continue
		var tex = m.get(propriete)
		if tex is Texture2D:
			var img: Image = tex.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			if maxi(img.get_width(), img.get_height()) > taille:
				var f := float(taille) / maxi(img.get_width(), img.get_height())
				img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
			m.set(propriete, ImageTexture.create_from_image(img))
