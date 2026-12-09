extends SceneTree
## Outil : liste les animations d'un modèle et mesure la vitesse « naturelle » des cycles de marche/course
## (longueur de foulée du pied / durée), pour régler les vitesses du joueur sans que les pieds glissent.
## Lancer : Godot_console --headless --path projet --script res://outils/mesurer_animations.gd

const MODELE := "res://modeles/yuston.glb"

var _fait := false

func _process(_delta: float) -> bool:
	if not _fait:
		_fait = true
		_mesurer()
	return true

func _mesurer() -> void:
	var racine: Node3D = load(MODELE).instantiate()
	root.add_child(racine)
	var lecteur: AnimationPlayer = racine.find_children("*", "AnimationPlayer", true, false)[0]
	var squelette: Skeleton3D = racine.find_children("*", "Skeleton3D", true, false)[0]
	print("Lecteur : ", racine.get_path_to(lecteur), " | squelette : ", racine.get_path_to(squelette), " (", squelette.get_bone_count(), " os)")
	var pied := squelette.find_bone("mixamorig_LeftFoot")
	var hanches := squelette.find_bone("mixamorig_Hips")
	print("os pied gauche = ", pied, ", hanches = ", hanches)
	for nom in lecteur.get_animation_list():
		var anim := lecteur.get_animation(nom)
		var zmin := 1e9
		var zmax := -1e9
		var ymin := 1e9
		var ymax := -1e9
		var n := 60
		lecteur.play(nom)
		for i in n + 1:
			var t := anim.length * i / n
			lecteur.seek(t, true)
			var pos := squelette.global_transform * squelette.get_bone_global_pose(pied).origin
			var h := squelette.global_transform * squelette.get_bone_global_pose(hanches).origin
			zmin = minf(zmin, pos.z)
			zmax = maxf(zmax, pos.z)
			ymin = minf(ymin, h.y)
			ymax = maxf(ymax, h.y)
		# Un cycle = deux pas ; le pied gauche parcourt (zmax - zmin) vers l'arrière pendant l'appui, soit ~la moitié du cycle.
		var vitesse := 2.0 * (zmax - zmin) / anim.length
		print("%-32s %5.2f s  pistes %3d  foulee pied %.2f m  vitesse ~%.2f m/s  hanches y %.2f..%.2f" % [nom, anim.length, anim.get_track_count(), zmax - zmin, vitesse, ymin, ymax])
	var echelle := racine.scale
	print("echelle racine ", echelle, " | enfants : ", racine.get_children())
	quit()
