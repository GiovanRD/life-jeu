class_name ToileCasino
extends Control
## Un dessin à l'écran : `dessiner.call(ci)` est appelé quand il faut le refaire (`queue_redraw()`).
## Il laisse passer la souris.

var dessiner: Callable


func _init(fonction := Callable()) -> void:
	dessiner = fonction
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if dessiner.is_valid():
		dessiner.call(self)
