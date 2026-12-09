extends SceneTree

## Vérification sans fenêtre : construit chaque lieu à chaque étape, compte ce qui est créé
## et mesure le temps de construction (sur PC ; compter 3 à 5 fois plus sur iPhone).
## godot --headless --path projet --script res://outils/verifier_place.gd

func _process(_delta: float) -> bool:
	Relief.preparer()
	for classe in [Ville, GrandePlace, Passages, ZoneForet, ZoneJardins]:
		for etape in [1, 2, 3]:
			var lieu: Batisseur = classe.new()
			lieu.etape = etape
			var debut := Time.get_ticks_msec()
			lieu.construire()
			var duree := Time.get_ticks_msec() - debut
			root.add_child(lieu)
			var lots := 0
			var instances := 0
			var lumieres := 0
			var particules := 0
			var modeles := 0
			var triangles := 0
			for n in lieu.find_children("*", "", true, false):
				if n is MultiMeshInstance3D:
					lots += 1
					instances += (n as MultiMeshInstance3D).multimesh.instance_count
				elif n is MeshInstance3D and (n as MeshInstance3D).visibility_range_begin == 0.0 and (n as MeshInstance3D).mesh is ArrayMesh:
					modeles += 1
					var am := (n as MeshInstance3D).mesh as ArrayMesh
					for s in am.get_surface_count():
						triangles += am.surface_get_array_index_len(s) / 3
				elif n is OmniLight3D:
					lumieres += 1
				elif n is CPUParticles3D:
					particules += 1
			var collisions := lieu.get_node("Collisions").get_child_count()
			print("%-12s étape %d : %4d ms · %2d lots (%5d objets) · %3d modèles (%d k triangles de près) · %3d collisions · %2d lumières · %2d émetteurs"
					% [classe.get_global_name(), etape, duree, lots, instances, modeles, triangles / 1000, collisions, lumieres, particules])
			if lieu is Ville and etape == 3:
				print("   maisons et jardins : ", Ville.plan_maisons.size())
			lieu.free()
	return true
