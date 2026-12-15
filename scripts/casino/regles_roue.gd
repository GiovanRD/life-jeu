class_name ReglesRoue
extends RefCounted
## Les règles de la roue de la fortune : douze parts de même taille, un tour gratuit par jour, puis un petit prix.
## Aucune part ne vaut zéro : le tour gratuit du jour permet toujours de repartir.

## Pièces de chaque part, dans le sens des aiguilles d'une montre. Moyenne : 23,75 (95 % du prix d'un tour).
const PARTS: Array[int] = [75, 10, 25, 5, 30, 15, 50, 10, 20, 10, 20, 15]
const PRIX := 25
const FICHIER := "user://casino.cfg"

## Les essais en utilisent un autre, pour ne pas prendre le tour gratuit du joueur.
static var fichier := FICHIER


static func tirer(hasard: RandomNumberGenerator) -> int:
	return hasard.randi_range(0, PARTS.size() - 1)


static func aujourdhui() -> String:
	return Time.get_date_string_from_system()


static func gratuit_disponible(jour := aujourdhui()) -> bool:
	var f := ConfigFile.new()
	return f.load(fichier) != OK or str(f.get_value("roue", "dernier_gratuit", "")) != jour


## Note que le tour gratuit du jour est pris (au lancement, pas à l'arrivée).
static func prendre_gratuit(jour := aujourdhui()) -> bool:
	if not gratuit_disponible(jour):
		return false
	var f := ConfigFile.new()
	f.load(fichier)
	f.set_value("roue", "dernier_gratuit", jour)
	return f.save(fichier) == OK


static func taux_retour() -> float:
	var somme := 0
	for p in PARTS:
		somme += p
	return float(somme) / PARTS.size() / PRIX
