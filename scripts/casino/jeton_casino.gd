class_name JetonCasino
extends BaseButton
## Un gros jeton sur lequel on appuie pour choisir la valeur de sa mise.

var valeur := 10
var choisi := false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	peindre(self)


func peindre(ci: Variant) -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	if choisi or has_focus():
		ci.draw_circle(c, r, Color(ThemeLife.OR_CLAIR, 0.95 if choisi else 0.45))
	DessinCasino.jeton(ci, c, r * 0.96 if not choisi else r * 0.93, valeur, Color(1, 1, 1, 0.35) if disabled else Color.WHITE)


func griser(oui: bool) -> void:
	if disabled != oui:
		disabled = oui
		queue_redraw()
