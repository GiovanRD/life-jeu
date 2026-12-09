extends SceneTree
## Mesure les animaux et habitants animés (taille réelle une fois posés, animations disponibles),
## pour régler leur échelle dans scripts/vie/figurant.gd.
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/mesurer_figurants.gd

const DOSSIERS := ["res://modeles/animaux/", "res://modeles/habitants/"]


func _initialize() -> void:
	_mesurer.call_deferred()


func _mesurer() -> void:
	for dossier in DOSSIERS:
		if not DirAccess.dir_exists_absolute(dossier):
			continue
		for f in DirAccess.get_files_at(dossier):
			if not f.ends_with(".glb"):
				continue
			var scene: Node3D = load(dossier + f).instantiate()
			root.add_child(scene)
			await process_frame
			await process_frame
			var boite := Figurant.boite_visible(scene)
			var anims := []
			for ap: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
				for a in ap.get_animation_list():
					anims.append(String(a).get_slice("|", String(a).get_slice_count("|") - 1))
			print("%-18s taille %5.2f x %5.2f x %5.2f  (bas %5.2f)  anims: %s" % [f.get_basename(), boite.size.x, boite.size.y, boite.size.z,
					boite.position.y, ", ".join(PackedStringArray(anims))])
			scene.queue_free()
	quit(0)
