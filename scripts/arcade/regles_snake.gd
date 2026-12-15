class_name ReglesSnake
extends ReglesDefi
## Défi de Snake : l'hôte rejoue la partie reçue (graine et virages) pour en tirer lui-même le score.


func _verifier(action: Dictionary) -> int:
	var p: Variant = action.get("preuve")
	if not p is PackedInt32Array or not action.get("pas") is int:
		return -1
	var s := SerpentArcade.rejouer(graine, p, action["pas"])
	return s if s == action["score"] else -1


func gain(place: int) -> int:
	options["points_par_piece"] = 30
	return super(place)
