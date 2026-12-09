extends SceneTree
## Vérifie le kit modulaire : pièces chargées, maisons posées, triangles.

func _initialize() -> void:
	print("kit présent : ", MaisonKit.kit_present())
	var m := MaisonKit.piece("Wall_Plaster_Straight")
	print("pièce mur : ", m, " surfaces ", m.get_surface_count() if m else 0)
	var v := Ville.new()
	v.etape = 3
	root.add_child(v)
	var debut := Time.get_ticks_msec()
	v.construire()
	print("Ville construite en %d ms" % (Time.get_ticks_msec() - debut))
	if v._kit:
		print("maisons du kit : %d (dont %d meublées)" % [v._kit.nb_maisons, v._kit.nb_meublees])
	var tri := 0
	var nb := 0
	for mm in v.find_children("*", "MultiMeshInstance3D", true, false):
		var multi: MultiMesh = mm.multimesh
		var t := 0
		for s in multi.mesh.get_surface_count():
			var a := multi.mesh.surface_get_arrays(s)
			t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		tri += t * multi.instance_count
		nb += 1
	print("MultiMesh : %d, triangles au total : %d k, collisions : %d" % [nb, tri / 1000, v.get_node("Collisions").get_child_count()])
	quit()
