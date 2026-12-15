class_name ReglesDefi
extends ReglesArcade
## Un défi au score (Snake, flippers) : chacun joue sur son écran, avec le même tirage au sort, et le meilleur score
## gagne. Seul, c'est une partie ordinaire.
##
## Actions : {"type": "direct", "score"} pendant la partie, puis {"type": "fini", "score", "preuve"}.

const JOUE := 0
const FINI := 1
const PARTI := 2
const SCORE_MAX := 9_999_999

var graine := 0
var scores: Array[int] = []
var etats: Array[int] = []
var temps := 0.0


func _preparer() -> void:
	graine = hasard.randi() & 0x7FFFFFFF
	for i in nombre:
		scores.append(0)
		etats.append(JOUE)


## Le score à retenir pour une partie finie, ou -1 s'il ne tient pas debout. Les jeux qui peuvent être rejoués à
## partir d'une preuve la vérifient (voir ReglesSnake).
func _verifier(action: Dictionary) -> int:
	return action["score"]


func patience() -> float:
	return INF


func attendus() -> Array[int]:
	var r: Array[int] = []
	if not termine:
		for i in nombre:
			if etats[i] == JOUE:
				r.append(i)
	return r


func avancer(delta: float) -> bool:
	temps += delta
	return false


func agir(action: Dictionary, place: int) -> String:
	if etats[place] != JOUE or not action.get("score") is int or action["score"] < 0 or action["score"] > SCORE_MAX:
		return "Score refusé."
	match action["type"]:
		"direct":
			scores[place] = action["score"]
		"fini":
			var s := _verifier(action)
			if s < 0:
				return "Score refusé."
			scores[place] = s
			etats[place] = FINI
			_conclure()
		_:
			return "Action inconnue."
	seq += 1
	return ""


func abandonner(place: int) -> void:
	if termine or etats[place] != JOUE:
		return
	etats[place] = PARTI
	seq += 1
	_conclure()


func _conclure() -> void:
	if etats.has(JOUE):
		return
	var mieux := -1
	for i in nombre:
		if etats[i] == FINI:
			mieux = maxi(mieux, scores[i])
	var g: Array[int] = []
	for i in nombre:
		if etats[i] == FINI and scores[i] == mieux:
			g.append(i)
	_finir(g, "score")


func gain(place: int) -> int:
	if etats[place] != FINI:
		return 0
	var n := clampi(scores[place] / int(options.get("points_par_piece", 400)), 0, 60)
	return n + (10 if nombre > 1 and gagnants.size() == 1 and gagnants[0] == place else 0)


func vue(place: int) -> Dictionary:
	var v := super(place)
	v.merge({"graine": graine, "scores": scores.duplicate(), "etats": etats.duplicate()})
	return v
