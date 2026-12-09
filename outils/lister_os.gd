extends SceneTree
## Outil : liste les os du personnage et leur position (repère du squelette), pour écrire les poses.
## Lancer : Godot_console --headless --path projet --script res://outils/lister_os.gd

func _initialize() -> void:
	_lister.call_deferred()


func _lister() -> void:
	var racine: Node3D = load("res://modeles/yuston.glb").instantiate()
	root.add_child(racine)
	var sq: Skeleton3D = racine.find_children("*", "Skeleton3D", true, false)[0]
	print("squelette ", racine.get_path_to(sq), " transform ", sq.global_transform)
	for i in sq.get_bone_count():
		var g := sq.get_bone_global_rest(i)
		print("%2d %-28s parent %2d  pos %s" % [i, sq.get_bone_name(i), sq.get_bone_parent(i), (sq.global_transform * g.origin).snappedf(0.01)])
	quit()
