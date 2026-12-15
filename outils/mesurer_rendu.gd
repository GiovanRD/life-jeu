extends SceneTree
## Ce que le jeu demande à la carte graphique, depuis plusieurs endroits, sans fenêtre :
## appels de dessin et triangles dans le champ de la caméra, puis ceux des ombres du soleil.
##   outils\tester.ps1 -Script "res://outils/mesurer_rendu.gd -- 0 1 2"     (niveaux de qualité à comparer)
## C'est un majorant : ni l'occlusion ni les niveaux de détail automatiques ne sont comptés.

const VUES := {
	"Grande Place": [Vector3(0, 2.5, 28), Vector3(0, 8, -60)],
	"Rue vers l'Est": [Vector3(60, 2.5, 13), Vector3(110, 3, 13)],
	"Lac": [Vector3(127, 2.5, -15), Vector3(162, 4, -26)],
	"Jardin": [Vector3(167, 2.5, -116), Vector3(135, 2, -100)],
	"Grande Roue": [Vector3(118, 2.5, 50), Vector3(146, 15, 64)],
	"Gardiens": [Vector3(96, 2.5, 124), Vector3(70, 3, 138)],
	"Bibliotheque": [Vector3(-42, 2.5, 132), Vector3(-42, 5, 157)],
	"Bibliotheque vers Cite": [Vector3(-42, 2.5, 140), Vector3(0, 5, 0)],
	"Casino dehors": [Vector3(20, 2.5, -122), Vector3(20, 5, -150)],
	"Casino dedans": [Vector3(20, 2.5, -143), Vector3(20, 3, -165)],
}


func _initialize() -> void:
	create_timer(240.0).timeout.connect(quit.bind(1))
	_t.call_deferred()


func _t() -> void:
	var d: Demo = load("res://scenes/demo.tscn").instantiate()
	root.add_child(d)
	var debut := Time.get_ticks_msec()
	var vus := {}
	while d.partie == null or d.partie.etat != Partie.Etat.TITRE:
		await process_frame
		for etape: Array in [["scène assemblée", d.hud != null], ["lieux", d.lieux != null and d.lieux.tout_pret()], ["paysage", d.get_node_or_null("Paysage") != null]]:
			if etape[1] and not vus.has(etape[0]):
				vus[etape[0]] = Time.get_ticks_msec() - debut
	print("chargement (ms) : ", vus, ", titre à ", Time.get_ticks_msec() - debut)
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 3200.0
	d.add_child(camera)
	camera.make_current()
	d.joueur.set_physics_process(false)
	var niveaux := OS.get_cmdline_user_args()
	if niveaux.is_empty():
		niveaux = PackedStringArray(["1"])
	for niveau in niveaux:
		d.ambiance.qualite(niveau.to_int())
		print("=== qualité ", niveau)
		for nom: String in VUES:
			d.joueur.global_position = VUES[nom][0]
			camera.look_at_from_position(VUES[nom][0], VUES[nom][1])
			await create_timer(1.2).timeout
			_mesurer(d, camera, nom)
	quit(0)


func _mesurer(d: Demo, camera: Camera3D, nom: String) -> void:
	var plans := camera.get_frustum()
	var o := camera.global_position
	var portee := d.ambiance.soleil.directional_shadow_max_distance if d.ambiance.soleil.shadow_enabled else 0.0
	var cascades := 2 if d.ambiance.soleil.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS else 4
	var par_bloc := {}
	var total := [0, 0, 0, 0]
	for n: GeometryInstance3D in d.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		# Sans fenêtre, Godot ne connaît pas l'étendue des paquets : on prend celle notée à la construction.
		var boite: AABB = n.global_transform * (n.custom_aabb if n.custom_aabb.size != Vector3.ZERO else n.get_meta("boite", n.get_aabb()))
		var dist := o.distance_to(boite.get_center())
		if (n.visibility_range_end > 0.0 and dist > n.visibility_range_end) or dist < n.visibility_range_begin:
			continue
		var t := _triangles(n)
		if t[0] == 0:
			continue
		var bloc := str(d.get_path_to(n)).get_slice("/", 0)
		if bloc == "Lieux":
			bloc += "/" + str(d.get_path_to(n)).get_slice("/", 1)
		elif bloc == "GrandePlace" and "Ville" in str(d.get_path_to(n)):
			bloc = "Ville"
		if not par_bloc.has(bloc):
			par_bloc[bloc] = [0, 0, 0, 0]
		if _dans_le_champ(boite, plans):
			par_bloc[bloc][0] += t[0]
			par_bloc[bloc][1] += t[1]
		# Ombres : ce qui est assez près, dessiné dans une à deux cascades en moyenne.
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and _ecart(boite, o) < portee:
			par_bloc[bloc][2] += t[0]
			par_bloc[bloc][3] += t[1]
	for b: String in par_bloc:
		for i in 4:
			total[i] += par_bloc[b][i]
	print("%-24s image %4d appels %5d k tri | ombres (x%d cascades) %4d appels %5d k tri" % [nom, total[0], total[1] / 1000,
			cascades, total[2], total[3] / 1000])
	var lignes := PackedStringArray()
	var noms := par_bloc.keys()
	noms.sort_custom(func(a: String, b: String) -> bool: return par_bloc[a][1] + par_bloc[a][3] > par_bloc[b][1] + par_bloc[b][3])
	for b: String in noms.slice(0, 5):
		lignes.append("%s %d/%dk+%d/%dk" % [b, par_bloc[b][0], par_bloc[b][1] / 1000, par_bloc[b][2], par_bloc[b][3] / 1000])
	print("      ", "  ".join(lignes))


static func _triangles(n: GeometryInstance3D) -> Array:
	var m: Mesh = null
	var nb := 1
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		m = (n as MultiMeshInstance3D).multimesh.mesh
		nb = (n as MultiMeshInstance3D).multimesh.instance_count
	elif n is MeshInstance3D:
		m = (n as MeshInstance3D).mesh
	if m == null or m is ImmediateMesh or nb == 0:
		return [0, 0]
	var id := m.get_instance_id()
	if not _cache.has(id):
		var t := 0
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			if a.is_empty():
				continue
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			t += ((idx as PackedInt32Array).size() if idx != null and not (idx as PackedInt32Array).is_empty() \
					else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		_cache[id] = t
	return [m.get_surface_count(), _cache[id] * nb]


static var _cache := {}


static func _ecart(b: AABB, p: Vector3) -> float:
	return p.distance_to(p.clamp(b.position, b.end))


static func _dans_le_champ(b: AABB, plans: Array[Plane]) -> bool:
	for plan in plans:
		var dedans := false
		for i in 8:
			if not plan.is_point_over(b.get_endpoint(i)):
				dedans = true
				break
		if not dedans:
			return false
	return true
