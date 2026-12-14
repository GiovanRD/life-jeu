extends SceneTree
## Vérifie un lieu et en exporte la géométrie, sans fenêtre ; outils/voir_lieu.py en fait ensuite une image.
##   outils\tester.ps1 -Script "res://outils/voir_lieu.gd -- lac"         (jardin, lac, roue, gardiens, bibliotheque, promenade)
## Sortie : %TEMP%\life_lieu_<id>.bin, et un bilan (temps, lots, triangles, lumières, collisions).

func _initialize() -> void:
	# Une erreur de script empêche d'arriver à quit() : sans ce délai, l'essai garderait le verrou Godot.
	create_timer(90.0).timeout.connect(quit.bind(1))
	_voir.call_deferred()


func _voir() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	Relief.preparer()
	Batisseur.garder_lots = true
	var debut := Time.get_ticks_msec()
	var lieu: Lieu = load(Lieux.SCRIPTS.get(id, "res://outils/%s.gd" % id)).new()
	lieu.id = id
	lieu.construire()
	var duree := Time.get_ticks_msec() - debut
	root.add_child(lieu)
	for i in 5:
		await process_frame
	var f := FileAccess.open(OS.get_environment("TEMP") + "/life_lieu_%s.bin" % id, FileAccess.WRITE)
	var total := 0
	var lots := 0
	var lumieres := 0
	var sans_lumiere := ["flamme", "liseuse"]
	for n: GeometryInstance3D in lieu.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree() or n.visibility_range_begin > 0.0:
			continue
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mm := (n as MultiMeshInstance3D).multimesh
			var t: Array[Transform3D] = []
			var c: Array[Color] = []
			var notes: Array = n.get_meta("lots", [[], []])
			for i in notes[0].size():
				t.append(n.global_transform * notes[0][i])
				c.append((notes[1][i] as Color).linear_to_srgb() if i < notes[1].size() else Color.WHITE)
			total += _ecrire(f, mm.mesh, n, t, c)
			lots += 1
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh:
			total += _ecrire(f, (n as MeshInstance3D).mesh, n, [n.global_transform] as Array[Transform3D], [Color.WHITE] as Array[Color])
			lots += 1
	f.close()
	lumieres = lieu.find_children("*", "Light3D", true, false).size()
	print("%s : construit en %d ms, %d appels de dessin, %d k triangles, %d lumières, %d collisions, %d émetteurs" % [id, duree, lots, total / 1000,
			lumieres, lieu.get_node("Collisions").get_child_count(), lieu.find_children("*", "CPUParticles3D", true, false).size()
			+ lieu.find_children("*", "GPUParticles3D", true, false).size()])
	lieu.free()
	quit(0)


## Écrit un maillage et ses instances. Renvoie le nombre de triangles (instances comprises).
func _ecrire(f: FileAccess, m: Mesh, n: GeometryInstance3D, t: Array[Transform3D], c: Array[Color]) -> int:
	var total := 0
	for s in m.get_surface_count():
		var a: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(s)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(p.size()))
		var mat: Material = n.material_override if n.material_override else (m.surface_get_material(s))
		var couleur := Color(0.7, 0.7, 0.7)
		var lueur := 0.0
		var carte := 0
		if mat is BaseMaterial3D:
			couleur = (mat as BaseMaterial3D).albedo_color
			if (mat as BaseMaterial3D).emission_enabled:
				couleur = (mat as BaseMaterial3D).emission
				lueur = minf((mat as BaseMaterial3D).emission_energy_multiplier, 1.0)
		elif mat is ShaderMaterial:
			var nom := (mat as ShaderMaterial).shader.resource_path.get_file().get_basename()
			couleur = {"eau": Color("5a6f8c"), "cascade": Color("dfeaff"), "etendard": Color("5a1a66"), "vitrail": Color("e08a3c"),
					"dalles": Color("dccab8"), "glycine": Color("a070d8"), "fleur": Color.WHITE, "papillon": Color("ffc657")}.get(nom, Color("b8a8c0"))
			lueur = 0.8 if nom in ["vitrail", "papillon"] else 0.0
			if nom == "glycine":
				carte = 1
				if (mat as ShaderMaterial).get_shader_parameter("floraison") == 0.0:
					couleur = Color("5f8a45")
			if nom == "vitrail" and (mat as ShaderMaterial).get_shader_parameter("mode") == 0:
				carte = 2
			if nom == "vitrail" and (mat as ShaderMaterial).get_shader_parameter("mode") == 2:
				couleur = Color("b866c8")
		f.store_32(p.size())
		f.store_32(idx.size())
		f.store_32(t.size())
		f.store_32(carte)
		f.store_float(lueur)
		f.store_buffer(p.to_byte_array())
		f.store_buffer(idx.to_byte_array())
		var d := PackedFloat32Array()
		for i in t.size():
			var b := t[i].basis
			var o := t[i].origin
			var k := couleur * c[i]
			d.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, k.r, k.g, k.b])
		f.store_buffer(d.to_byte_array())
		total += idx.size() / 3 * t.size()
	return total
