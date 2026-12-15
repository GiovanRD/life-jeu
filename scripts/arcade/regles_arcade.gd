class_name ReglesArcade
extends RefCounted
## Ce que toute partie de la salle d'arcade sait faire (voir TableArcade). Une partie ne vit que chez l'hôte ;
## les joueurs ne reçoivent que leur `vue`. Chaque jeu surcharge ce dont il a besoin.

## Nombre de joueurs, automates compris.
var nombre := 1
## Réglages choisis avant de commencer (difficulté…).
var options := {}
## Niveau de chaque place : 0 = vrai joueur, 1 à 3 = automate.
var niveaux: Array[int] = []
## Augmente à chaque coup : l'écran sait ainsi s'il a manqué quelque chose.
var seq := 0
var termine := false
## Places gagnantes (vide = match nul).
var gagnants: Array[int] = []
var raison := ""
var hasard := RandomNumberGenerator.new()


func commencer(n: int, reglages := {}, niveaux_places: Array[int] = []) -> void:
	nombre = n
	options = reglages
	niveaux = niveaux_places.duplicate()
	while niveaux.size() < n:
		niveaux.append(0)
	hasard.randomize()
	_preparer()


## À surcharger : la situation de départ.
func _preparer() -> void:
	pass


## Joue une action. "" si elle est acceptée, sinon la raison du refus. Tout ce qui arrive ici peut venir du
## réseau : types et bornes sont à vérifier.
func agir(_action: Dictionary, _place: int) -> String:
	return "Action inconnue."


## Les places dont on attend un coup.
func attendus() -> Array[int]:
	return []


## Le coup d'un automate. Appelé sur une copie, dans un autre fil.
func bot(_place: int, _niveau: int) -> Dictionary:
	return {}


## Le temps qui passe, chez l'hôte. Vrai si quelque chose a changé.
func avancer(_delta: float) -> bool:
	return false


## Secondes avant qu'un joueur qui ne joue pas soit déclaré forfait (INF = jamais).
func patience() -> float:
	return 120.0


## Ce que voit une place (-1 = spectateur).
func vue(place: int) -> Dictionary:
	var v := {"seq": seq, "fini": termine, "gagnants": gagnants.duplicate(), "raison": raison, "attendus": attendus(),
			"gain": gain(place) if termine and place >= 0 else 0}
	return v


## Un joueur part : à deux, l'autre gagne.
func abandonner(place: int) -> void:
	if termine:
		return
	var reste: Array[int] = []
	for i in nombre:
		if i != place:
			reste.append(i)
	_finir(reste, "abandon")


func _finir(qui: Array[int], pourquoi: String) -> void:
	termine = true
	gagnants = qui
	raison = pourquoi
	seq += 1


## Pièces gagnées par cette place : un peu plus contre un adversaire fort ou un vrai joueur.
func gain(place: int) -> int:
	if place >= niveaux.size() or niveaux[place] > 0:
		return 0
	if gagnants.is_empty():
		return 5
	if not gagnants.has(place):
		return 2 if raison != "abandon" else 0
	var fort := 0
	for i in nombre:
		if i != place:
			fort = maxi(fort, [20, 6, 12, 25][niveaux[i]])
	return fort if raison != "abandon" else fort / 4


## Une copie indépendante, pour réfléchir dans un autre fil.
func copier() -> ReglesArcade:
	var c: ReglesArcade = (get_script() as GDScript).new()
	for p in get_property_list():
		if not p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var v: Variant = get(p["name"])
		if v is Object:
			continue
		if v is Array or v is Dictionary:
			v = v.duplicate(true)
		c.set(p["name"], v)
	c.hasard.randomize()
	return c


## La liste d'entiers reçue, si elle a `n` valeurs entre `mini_` et `maxi_` ; sinon une liste vide.
static func entiers(v: Variant, n: int, mini_: int, maxi_: int) -> Array[int]:
	var r: Array[int] = []
	if not v is Array or v.size() != n:
		return r
	for x: Variant in v:
		if not x is int or x < mini_ or x > maxi_:
			return [] as Array[int]
		r.append(x)
	return r
