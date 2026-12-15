class_name AllieRegicide
extends RefCounted
## Les alliés automatiques de Régicide, et le bouton « Conseil » : essaie chaque coup sur une copie de la partie
## et garde le meilleur. Repris de la web app (webapps/regicide/js/bot.js).

const R := preload("res://scripts/regicide/regles_regicide.gd")


## L'action que jouerait un allié assis à `place`.
static func action(p: ReglesRegicide, place: int) -> Dictionary:
	if p.phase == R.DEFAUSSER:
		if p.secours > 0 and R.total(p.mains[0]) < p.besoin:
			return {"type": "secours"}
		return {"type": "defausser", "cartes": meilleure_defausse(p.mains[place], p.besoin)}
	if p.phase == R.DESIGNER:
		return {"type": "designer", "joueur": _meilleur_suivant(p)}
	return _meilleur_coup(p, place)


static func _prix(c: int) -> int:
	return 45 if R.est_bouffon(c) else R.valeur(c) + 6


## La défausse la moins coûteuse qui atteint `besoin` (toute la main si c'est impossible).
static func meilleure_defausse(cartes: Array, besoin: int) -> Array:
	var n := cartes.size()
	var valeurs := PackedInt32Array()
	var couts := PackedInt32Array()
	for c: int in cartes:
		valeurs.append(R.valeur(c))
		couts.append(R.valeur(c) + 5 + (80 if R.est_bouffon(c) else 0) + (2 if R.rang(c) == 0 else 0) + (1 if R.famille(c) == R.CARREAU else 0))
	var meilleur := -1
	var mieux := 1 << 30
	for m in range(1, 1 << n):
		var somme := 0
		var cout := 0
		for i in n:
			if (m >> i) & 1:
				somme += valeurs[i]
				cout += couts[i]
		if somme >= besoin and cout < mieux:
			meilleur = m
			mieux = cout
	if meilleur < 0:
		return cartes.duplicate()
	var choix := []
	for i in n:
		if (meilleur >> i) & 1:
			choix.append(cartes[i])
	return choix


## Toutes les combinaisons jouables d'une main.
static func coups(cartes: Array) -> Array:
	var liste := []
	for c: int in cartes:
		liste.append([c])
	for i in cartes.size():
		for k in cartes.size():
			if R.rang(cartes[i]) != 0 or i == k or R.est_bouffon(cartes[k]) or (R.rang(cartes[k]) == 0 and k < i):
				continue
			liste.append([cartes[i], cartes[k]])
	for r in range(1, 5):
		var memes := cartes.filter(func(c: int) -> bool: return R.rang(c) == r)
		for m in range(1, 1 << memes.size()):
			var choix := []
			for i in memes.size():
				if (m >> i) & 1:
					choix.append(memes[i])
			if choix.size() >= 2 and R.verifier(choix) == "":
				liste.append(choix)
	return liste


static func _note(p: ReglesRegicide, a: Dictionary, place: int) -> float:
	var apres := p.copie()
	if apres.agir(a, place) != "":
		return -INF
	if apres.phase == R.GAGNE:
		return 1e7
	if apres.phase == R.PERDU:
		return -1e7
	var avant := p.etat_ennemi()
	var jouees: Array = a.get("cartes", [])
	var note := 0.0
	for c: int in jouees:
		note -= _prix(c)
	if not jouees.is_empty() and R.est_bouffon(jouees[0]):
		return note - 20.0 + (int(p.ennemi["piques"]) * 6 if avant["famille"] == R.PIQUE else 0) + (25 if avant["famille"] == R.TREFLE else 0)
	var dernier := apres.dernier
	if apres.vaincus > p.vaincus:
		note += 1000.0
		if dernier.get("pile", false):
			note += 220.0
		note -= maxi(0, int(dernier.get("degats", 0)) - int(avant["reste"])) * 4
	else:
		var e := apres.etat_ennemi()
		note += (int(e["degats"]) - int(avant["degats"])) * 6
		note += (int(e["bouclier"]) - int(avant["bouclier"])) * 6
		if apres.phase == R.DEFAUSSER:
			if R.total(apres.mains[place]) < apres.besoin:
				note -= 4000.0 if apres.secours > 0 else 1e6
			else:
				for c: int in meilleure_defausse(apres.mains[place], apres.besoin):
					note -= _prix(c)
	note += int(dernier.get("pioche", 0)) * 9
	note += int(dernier.get("soin", 0)) * (5 if apres.taverne.size() < 12 else 2)
	return note


static func _meilleur_coup(p: ReglesRegicide, place: int) -> Dictionary:
	var options := []
	for c: Array in coups(p.mains[place]):
		options.append({"type": "jouer", "cartes": c})
	if p.peut_passer():
		options.append({"type": "passer"})
	var meilleur := {}
	var mieux := -INF
	for a: Dictionary in options:
		var note := _note(p, a, place)
		if note > mieux:
			mieux = note
			meilleur = a
	if p.secours > 0 and mieux < -3000.0:
		return {"type": "secours"}
	return meilleur if not meilleur.is_empty() else {"type": "passer"}


static func _meilleur_suivant(p: ReglesRegicide) -> int:
	var meilleur := 0
	var mieux := -1
	for i in p.nombre():
		var v: int = R.total(p.mains[i]) + p.mains[i].size() * 3
		if v > mieux:
			mieux = v
			meilleur = i
	return meilleur
