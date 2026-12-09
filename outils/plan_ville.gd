extends SceneTree
## Outil : construit la ville et écrit son plan (rues, maisons) en JSON, pour le vérifier sur une image.
## godot --headless --path projet --script res://outils/plan_ville.gd -- sortie.json

func _initialize() -> void:
	_ecrire.call_deferred()


func _ecrire() -> void:
	Relief.preparer()
	var v := Ville.new()
	v.construire()
	var maisons := []
	for r in Ville.plan_maisons:
		maisons.append([r.position.x, r.position.y, r.size.x, r.size.y])
	var rues := []
	for r in Ville.RUES:
		rues.append([r[1].x, r[1].y, r[2].x, r[2].y, r[3]])
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"maisons": maisons, "rues": rues}))
	f.close()
	v.free()
	quit()
