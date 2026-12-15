class_name ReglesMachine
extends RefCounted
## Les règles de la machine à sous, sans aucun affichage : cinq rouleaux identiques, une seule ligne (celle du
## milieu). On gagne avec 3, 4 ou 5 symboles pareils sur la ligne, où qu'ils soient.
##
## Taux de retour exact (toutes les combinaisons comptées, voir `taux_retour`) : 95 %.

const SYMBOLES: Array[String] = ["papillon", "palais", "chat", "fontaine", "fleur"]
const NOMS: Array[String] = ["Papillon", "Palais", "Chat", "Fontaine", "Fleur"]
## Nombre de cases de chaque symbole sur une bande de 50.
const CASES: Array[int] = [4, 7, 10, 13, 16]
## Gain en nombre de fois la mise pour 3, 4 et 5 symboles pareils.
const GAINS: Array[Array] = [[10, 80, 1000], [4, 25, 150], [2, 8, 60], [2, 4, 25], [1, 3, 12]]
const MISES: Array[int] = [5, 10, 25, 50]
const ROULEAUX := 5

static var _bande: PackedInt32Array


## La bande d'un rouleau : 50 symboles bien mélangés, toujours la même.
static func bande() -> PackedInt32Array:
	if _bande.is_empty():
		var b := PackedInt32Array()
		var dette: Array[float] = []
		for c in CASES:
			dette.append(c / 100.0)
		# À chaque case, le symbole le plus en retard sur sa part : ils sont ainsi bien répartis.
		for i in 50:
			var choix := 0
			for s in CASES.size():
				dette[s] += CASES[s] / 50.0
				if dette[s] > dette[choix]:
					choix = s
			dette[choix] -= 1.0
			b.append(choix)
		_bande = b
	return _bande


## Position d'arrêt de chaque rouleau, tirée au début du tour.
static func tirer(hasard: RandomNumberGenerator) -> PackedInt32Array:
	var arrets := PackedInt32Array()
	for i in ROULEAUX:
		arrets.append(hasard.randi_range(0, 49))
	return arrets


static func symboles(arrets: PackedInt32Array) -> PackedInt32Array:
	var s := PackedInt32Array()
	for a in arrets:
		s.append(bande()[posmod(a, 50)])
	return s


## Résultat de la ligne : {"symbole": -1 ou 0…4, "nombre": 0, 3, 4 ou 5, "fois": gain en nombre de mises}.
static func resultat(ligne: PackedInt32Array) -> Dictionary:
	for s in SYMBOLES.size():
		var n := ligne.count(s)
		if n >= 3:
			return {"symbole": s, "nombre": n, "fois": GAINS[s][n - 3]}
	return {"symbole": -1, "nombre": 0, "fois": 0}


static func paiement(mise: int, ligne: PackedInt32Array) -> int:
	return mise * int(resultat(ligne)["fois"])


## Part des mises rendue en moyenne, calculée exactement (3 125 lignes possibles et leur probabilité).
static func taux_retour() -> float:
	var somme := 0.0
	for code in 3125:
		var ligne := PackedInt32Array()
		var p := 1.0
		var c := code
		for i in ROULEAUX:
			ligne.append(c % 5)
			p *= CASES[c % 5] / 50.0
			c /= 5
		somme += p * float(resultat(ligne)["fois"])
	return somme
