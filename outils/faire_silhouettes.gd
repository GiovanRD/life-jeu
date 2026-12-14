extends SceneTree
## Fabrique la silhouette très légère des arbres de décor (environ cent triangles au lieu de 1 300),
## pour ceux qu'on ne voit que de loin. Les sommets du modèle « loin » sont regroupés dans une grille, et leur
## couleur est lue dans la texture : même forme générale, mêmes couleurs, sans texture à afficher.
##   outils\tester.ps1 -Script res://outils/faire_silhouettes.gd

const MODELES := ["chene", "cerisier"]
const TRIANGLES_MAX := 340


func _initialize() -> void:
	create_timer(60.0).timeout.connect(quit.bind(1))
	for nom: String in MODELES:
		var source := load("res://modeles/nature/%s_loin.res" % nom) as Mesh
		var a := source.surface_get_arrays(0)
		var mat := source.surface_get_material(0) as BaseMaterial3D
		var image: Image = mat.albedo_texture.get_image() if mat.albedo_texture else null
		if image and image.is_compressed():
			image.decompress()
		print(nom, " : couleurs dans les sommets ", a[Mesh.ARRAY_COLOR] != null, ", sRVB ", mat.vertex_color_is_srgb)
		# On prend la grille la plus fine qui reste sous la limite.
		for cases in range(12, 3, -1):
			var m := _regrouper(a, image, source.get_aabb(), cases)
			if m[1] <= TRIANGLES_MAX:
				var chemin := "res://modeles/nature/%s_silhouette.res" % nom
				ResourceSaver.save(m[0], chemin, ResourceSaver.FLAG_COMPRESS)
				print(chemin, " : ", m[1], " triangles (grille ", cases, "), boîte ", m[0].get_aabb().size, " au lieu de ", source.get_aabb().size,
						", couleur moyenne ", m[2].to_html(false))
				break
	quit(0)


func _regrouper(a: Array, image: Image, boite: AABB, cases: int) -> Array:
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if image else PackedVector2Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var pas := boite.size / float(cases)
	var groupes := {}
	var de := PackedInt32Array()
	de.resize(p.size())
	var somme_p: Array[Vector3] = []
	var somme_c: Array[Color] = []
	var nb: Array[int] = []
	for i in p.size():
		var c := Vector3i(((p[i] - boite.position) / pas).clamp(Vector3.ZERO, Vector3.ONE * (cases - 0.001)))
		if not groupes.has(c):
			groupes[c] = nb.size()
			somme_p.append(Vector3.ZERO)
			somme_c.append(Color(0, 0, 0))
			nb.append(0)
		var g: int = groupes[c]
		de[i] = g
		somme_p[g] += p[i]
		if image:
			var q := Vector2i(posmod(int(uv[i].x * image.get_width()), image.get_width()), posmod(int(uv[i].y * image.get_height()), image.get_height()))
			somme_c[g] += image.get_pixelv(q).srgb_to_linear()
		else:
			somme_c[g] += (a[Mesh.ARRAY_COLOR] as PackedColorArray)[i].srgb_to_linear()
		nb[g] += 1
	var centre := boite.position + boite.size * Vector3(0.5, 0.6, 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var moyenne := Color(0, 0, 0)
	for g in nb.size():
		var s := somme_p[g] / nb[g]
		# Le regroupement rétrécit l'arbre : on repousse un peu les bords.
		s = centre + (s - centre) * Vector3(1.10, 1.05, 1.10)
		var c := somme_c[g] / float(nb[g])
		c.a = 1.0
		moyenne += c / nb.size()
		st.set_color(c.linear_to_srgb())
		st.set_normal((s - centre + Vector3(0, boite.size.y * 0.1, 0)).normalized())
		st.add_vertex(s)
	var vus := {}
	var total := 0
	for i in range(0, idx.size(), 3):
		var t := [de[idx[i]], de[idx[i + 1]], de[idx[i + 2]]]
		if t[0] == t[1] or t[1] == t[2] or t[0] == t[2]:
			continue
		var cle := t.duplicate()
		cle.sort()
		if vus.has(cle):
			continue
		vus[cle] = true
		for k in t:
			st.add_index(k)
		total += 1
	# Le tronc, trop fin, disparaît dans le regroupement : on le remet (une colonne à quatre côtés).
	var bas := boite.position.y
	var axe := Vector3.ZERO
	var ecorce := Color(0, 0, 0)
	var pied := 0
	for i in p.size():
		if p[i].y < bas + boite.size.y * 0.12:
			axe += p[i]
			ecorce += (a[Mesh.ARRAY_COLOR] as PackedColorArray)[i].srgb_to_linear() if not image else Color(0.1, 0.06, 0.04)
			pied += 1
	axe /= maxi(pied, 1)
	ecorce = (ecorce / float(maxi(pied, 1))).linear_to_srgb()
	ecorce.a = 1.0
	var premier := nb.size()
	for haut in 2:
		for k in 4:
			var d := Vector3(cos(TAU * k / 4.0), 0, sin(TAU * k / 4.0))
			st.set_color(ecorce)
			st.set_normal(d)
			st.add_vertex(Vector3(axe.x, bas + boite.size.y * 0.5 * haut, axe.z) + d * boite.size.y * (0.022 if haut else 0.035))
	for k in 4:
		for i in [k, k + 4, (k + 1) % 4, (k + 1) % 4, k + 4, (k + 1) % 4 + 4]:
			st.add_index(premier + i)
	total += 8
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	st.set_material(mat)
	return [st.commit(), total, moyenne.linear_to_srgb()]
