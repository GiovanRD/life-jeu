class_name RecordsArcade
extends RefCounted
## Les records de ce joueur dans la salle d'arcade, gardés dans user://arcade.cfg. Les lancements de vérification
## (sans fenêtre) n'écrivent rien.

const FICHIER := "user://arcade.cfg"

static var _f: ConfigFile


static func _fichier() -> ConfigFile:
	if _f == null:
		_f = ConfigFile.new()
		if not Monnaie.lancement_automatique():
			_f.load(FICHIER)
	return _f


static func lire(jeu: String, cle := "record", defaut: Variant = 0) -> Variant:
	var v: Variant = _fichier().get_value(jeu, cle, defaut)
	return v if typeof(v) == typeof(defaut) else defaut


static func ecrire(jeu: String, cle: String, valeur: Variant) -> void:
	_fichier().set_value(jeu, cle, valeur)
	if not Monnaie.lancement_automatique():
		_f.save(FICHIER)


## Retient `score` s'il est meilleur ; vrai si c'est un nouveau record. `bas` : le plus petit gagne (un temps).
static func proposer(jeu: String, score: int, cle := "record", bas := false) -> bool:
	var avant: int = lire(jeu, cle, 0)
	if score <= 0 or (avant > 0 and (score >= avant if bas else score <= avant)):
		return false
	ecrire(jeu, cle, score)
	return true
