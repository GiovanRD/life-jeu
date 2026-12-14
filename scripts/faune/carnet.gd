class_name Carnet
extends RefCounted
## Le carnet des animaux (façon encyclopédie) : les espèces aperçues et, pour chacune,
## les variantes attrapées et combien de fois. Gardé sur l'appareil (user://carnet.cfg).

const FICHIER := "user://carnet.cfg"

static var _vus := {}          # espece -> true
static var _captures := {}     # espece -> {variante: nombre}
static var _charge := false


static func _charger() -> void:
	if _charge:
		return
	_charge = true
	var f := ConfigFile.new()
	if f.load(FICHIER) == OK:
		_vus = f.get_value("carnet", "vus", {})
		_captures = f.get_value("carnet", "captures", {})


static func _sauver() -> void:
	var f := ConfigFile.new()
	f.set_value("carnet", "vus", _vus)
	f.set_value("carnet", "captures", _captures)
	f.save(FICHIER)


static func vu(espece: String) -> bool:
	_charger()
	return _vus.has(espece) or _captures.has(espece)


## Vrai si c'est la première fois qu'on l'aperçoit.
static func noter_vu(espece: String) -> bool:
	_charger()
	if _vus.has(espece):
		return false
	_vus[espece] = true
	_sauver()
	return true


## Ajoute une capture ; vrai si cette variante est nouvelle dans le carnet.
static func noter_capture(espece: String, variante: String) -> bool:
	_charger()
	_vus[espece] = true
	var liste: Dictionary = _captures.get(espece, {})
	var nouvelle := not liste.has(variante)
	liste[variante] = int(liste.get(variante, 0)) + 1
	_captures[espece] = liste
	_sauver()
	return nouvelle


static func captures(espece: String) -> Dictionary:
	_charger()
	return _captures.get(espece, {})


static func nombre_especes_attrapees() -> int:
	_charger()
	return _captures.size()


static func nombre_variantes_attrapees() -> int:
	_charger()
	var n := 0
	for e in _captures:
		n += (_captures[e] as Dictionary).size()
	return n
