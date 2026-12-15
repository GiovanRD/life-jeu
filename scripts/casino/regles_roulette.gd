class_name ReglesRoulette
extends RefCounted
## Les règles de la roulette européenne (0 à 36), sans aucun affichage.
##
## Une mise est désignée par un texte : "17" (plein), "rouge", "noir", "pair", "impair", "manque" (1 à 18),
## "passe" (19 à 36), "douzaine1" à "douzaine3", "colonne1" à "colonne3" (colonne1 = 1, 4, 7…).

## Ordre des numéros sur la roue, dans le sens des aiguilles d'une montre.
const ROUE: Array[int] = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33,
		1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const ROUGES: Array[int] = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const MISE_MAX_CASE := 500


static func tirer(hasard: RandomNumberGenerator) -> int:
	return hasard.randi_range(0, 36)


static func couleur(numero: int) -> String:
	return "vert" if numero == 0 else ("rouge" if numero in ROUGES else "noir")


static func valide(pari: String) -> bool:
	return rapport(pari) > 0


## Ce que rapporte la case, en plus de la mise rendue : 35 pour un plein, 2 pour une douzaine, 1 pour rouge…
static func rapport(pari: String) -> int:
	if pari.is_valid_int():
		return 35 if str(pari.to_int()) == pari and pari.to_int() >= 0 and pari.to_int() <= 36 else 0
	match pari:
		"rouge", "noir", "pair", "impair", "manque", "passe":
			return 1
		"douzaine1", "douzaine2", "douzaine3", "colonne1", "colonne2", "colonne3":
			return 2
	return 0


static func gagne(pari: String, numero: int) -> bool:
	if pari.is_valid_int():
		return pari.to_int() == numero
	if numero == 0:
		return false      # le zéro fait perdre toutes les mises simples
	match pari:
		"rouge", "noir":
			return couleur(numero) == pari
		"pair":
			return numero % 2 == 0
		"impair":
			return numero % 2 == 1
		"manque":
			return numero <= 18
		"passe":
			return numero >= 19
	if pari.begins_with("douzaine"):
		return (numero - 1) / 12 + 1 == pari.right(1).to_int()
	if pari.begins_with("colonne"):
		return (numero - 1) % 3 + 1 == pari.right(1).to_int()
	return false


## Total rendu au joueur (mises gagnantes comprises). `mises` : pari -> montant.
static func paiement(mises: Dictionary, numero: int) -> int:
	var total := 0
	for pari: String in mises:
		if gagne(pari, numero):
			total += int(mises[pari]) * (rapport(pari) + 1)
	return total


static func total(mises: Dictionary) -> int:
	var somme := 0
	for pari: String in mises:
		somme += int(mises[pari])
	return somme
