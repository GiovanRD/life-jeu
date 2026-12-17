class_name ToileCasino
extends Control
## Un dessin à l'écran : `dessiner.call(ci)` est appelé quand il faut le refaire (`queue_redraw()`).
## Il laisse passer la souris.

var dessiner: Callable

## Les maillages du dessin en cours. Godot n'en retient que le numéro : sans cette liste, un maillage fait pour
## l'occasion serait effacé avant d'être affiché, et le plateau resterait invisible.
var _gardes: Array[Mesh] = []


func _init(fonction := Callable()) -> void:
	dessiner = fonction
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	_gardes.clear()
	if dessiner.is_valid():
		dessiner.call(self)


## Dessine une trace faite pour l'occasion. Toujours passer par ici plutôt que `ci.draw_mesh(t.maillage(), null)`.
static func tracer(ci: Variant, t: TraceCasino) -> void:
	var m := t.maillage()
	if ci is ToileCasino:
		(ci as ToileCasino)._gardes.append(m)
	ci.draw_mesh(m, null)
