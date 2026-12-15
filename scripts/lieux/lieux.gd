class_name Lieux
extends Node3D
## Les cinq lieux autour de la Cité et la promenade qui les relie (voir PlanLieux).
## Tout est construit dans un autre fil pendant l'écran titre, puis ajouté lieu par lieu.
## Un lieu loin du joueur ne s'anime plus ; l'arrivée dans un lieu l'annonce une fois (`entree_lieu`).

signal entree_lieu(nom: String)
signal pret

const SCRIPTS := {
	"promenade": "res://scripts/lieux/promenade.gd",
	"jardin": "res://scripts/lieux/jardin_glycines.gd",
	"lac": "res://scripts/lieux/lac_papillons.gd",
	"roue": "res://scripts/lieux/grande_roue.gd",
	"gardiens": "res://scripts/lieux/sentier_gardiens.gd",
	"bibliotheque": "res://scripts/lieux/bibliotheque.gd",
	"casino": "res://scripts/lieux/casino.gd",
}

## Le joueur suivi (posé par Demo).
var joueur: Node3D
var lieux := {}

var _tache := -1
var _classes := {}
var _lieu_courant := ""
var _attente := 0.0


func _ready() -> void:
	for id: String in SCRIPTS:
		if ResourceLoader.exists(SCRIPTS[id]):
			_classes[id] = load(SCRIPTS[id])
	_tache = WorkerThreadPool.add_task(_construire, false, "Lieux")


func _construire() -> void:
	for id: String in _classes:
		var l: Lieu = _classes[id].new()
		l.id = id
		l.name = id.capitalize()
		l.construire()
		Portee.automatique(l)
		_ajouter.call_deferred(id, l)
	_fini.call_deferred()


func _ajouter(id: String, l: Lieu) -> void:
	lieux[id] = l
	add_child(l)


func _fini() -> void:
	if _tache != -1:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	pret.emit()


func tout_pret() -> bool:
	return _tache == -1


func _exit_tree() -> void:
	if _tache != -1:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


func _process(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0 or joueur == null:
		return
	_attente = 0.4
	var p := Vector2(joueur.global_position.x, joueur.global_position.z)
	for id: String in lieux:
		if PlanLieux.LIEUX.has(id):
			var proche := p.distance_to(PlanLieux.centre(id)) < Lieu.PORTEE_VIE
			(lieux[id] as Lieu).set_process(proche)
			(lieux[id] as Lieu).set_physics_process(proche)
	var ici := PlanLieux.lieu(p)
	if ici != _lieu_courant:
		_lieu_courant = ici
		if ici != "":
			entree_lieu.emit(PlanLieux.LIEUX[ici]["nom"])
