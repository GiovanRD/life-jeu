class_name ReglesRegicide
extends RefCounted
## Les règles de Régicide, sans affichage ni réseau : reprises de la web app (webapps/regicide/js/engine.js).
## Coopératif, 1 à 4 joueurs : abattre les 12 figures du Château avant de ne plus pouvoir encaisser une riposte.
##
## Une carte est un entier : famille * 13 + rang (familles CŒUR, CARREAU, TRÈFLE, PIQUE ; rang 0 = as … 12 = roi).
## 52 et 53 sont les Bouffons. -1 est une carte qu'on ne connaît pas (main d'un autre joueur, pioche).
##
## L'hôte garde la partie entière ; chaque joueur ne reçoit que `vue(sa place)`, où les cartes cachées ne
## sont que des nombres. `depuis_vue` en refait une partie utilisable pour l'aperçu des coups et le conseil.

enum { COEUR, CARREAU, TREFLE, PIQUE }

const JOUER := "jouer"
const DEFAUSSER := "defausser"
const DESIGNER := "designer"        # un Bouffon vient d'être joué : on choisit qui joue ensuite
const GAGNE := "gagne"
const PERDU := "perdu"

const PLACES := 4
const INCONNUE := -1
const BOUFFON := 52
const RANGS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R"]
const NOMS_FAMILLES := ["Cœur", "Carreau", "Trèfle", "Pique"]
const NOMS_FIGURES := ["Valet", "Dame", "Roi"]
## Points de vie et attaque des Valets, Dames et Rois.
const VIES := [20, 30, 40]
const ATTAQUES := [10, 15, 20]
const TAILLE_MAIN := [0, 8, 7, 6, 5]
const BOUFFONS := [0, 0, 0, 1, 2]
const LIGNES_JOURNAL := 40

var seq := 0
var noms := PackedStringArray()
var ennemi := {}                    # {carte, degats, piques, bouffon, jouees} ; vide après la victoire
var chateau: Array[int] = []
var taverne: Array[int] = []
var defausse: Array[int] = []
var mains: Array = []               # une Array[int] par joueur
var tour := 0
var phase := JOUER
var besoin := 0                     # valeur à défausser pendant la riposte
var passes := 0
var secours := 0                    # Bouffons de secours (en solo)
var vaincus := 0
var journal := PackedStringArray()
var dernier := {}                   # dernière action, pour les animations
var hasard := RandomNumberGenerator.new()


# ---------------------------------------------------------------- les cartes

static func est_bouffon(c: int) -> bool:
	return c >= BOUFFON


static func famille(c: int) -> int:
	return -1 if c < 0 or c >= BOUFFON else c / 13


static func rang(c: int) -> int:
	return -1 if c < 0 or c >= BOUFFON else c % 13


static func est_figure(c: int) -> bool:
	return rang(c) >= 10


static func valeur(c: int) -> int:
	if c < 0:
		return 5                    # carte inconnue : la moyenne de la Taverne
	if c >= BOUFFON:
		return 0
	var r := rang(c)
	return [10, 15, 20][r - 10] if r >= 10 else r + 1


static func total(cartes: Array) -> int:
	var t := 0
	for c: int in cartes:
		t += valeur(c)
	return t


static func nom_carte(c: int) -> String:
	if est_bouffon(c):
		return "Bouffon"
	var r := rang(c)
	var quoi: String = NOMS_FIGURES[r - 10] if r >= 10 else ("As" if r == 0 else RANGS[r])
	return "%s de %s" % [quoi, NOMS_FAMILLES[famille(c)]]


static func pluriel(n: int, mot: String) -> String:
	return "%d %s%s" % [n, mot, "s" if n > 1 else ""]


# ---------------------------------------------------------------- mise en place

func nombre() -> int:
	return noms.size()


func finie() -> bool:
	return phase == GAGNE or phase == PERDU


func _melanger(t: Array[int]) -> void:
	for i in range(t.size() - 1, 0, -1):
		var j := hasard.randi_range(0, i)
		var garde := t[i]
		t[i] = t[j]
		t[j] = garde


func commencer(joueurs: PackedStringArray, graine := -1) -> void:
	if graine >= 0:
		hasard.seed = graine
	else:
		hasard.randomize()
	noms = joueurs.slice(0, PLACES)
	var n := noms.size()
	chateau.clear()
	for figure in 3:
		var rangee: Array[int] = []
		for f in 4:
			rangee.append(f * 13 + 10 + figure)
		_melanger(rangee)
		chateau.append_array(rangee)
	taverne.clear()
	for f in 4:
		for r in 10:
			taverne.append(f * 13 + r)
	for i: int in BOUFFONS[n]:
		taverne.append(BOUFFON + i)
	_melanger(taverne)
	defausse.clear()
	mains.clear()
	for i in n:
		mains.append(_piocher(TAILLE_MAIN[n]))
	ennemi = _entrer()
	tour = hasard.randi_range(0, n - 1)
	phase = JOUER
	besoin = 0
	passes = 0
	secours = 2 if n == 1 else 0
	vaincus = 0
	seq = 0
	dernier = {}
	journal.clear()
	_noter("La bataille commence ! %s défend le château." % nom_carte(ennemi["carte"]))


func _piocher(n: int) -> Array[int]:
	var t: Array[int] = []
	while t.size() < n and not taverne.is_empty():
		t.append(taverne.pop_front())
	return t


func _entrer() -> Dictionary:
	return {"carte": chateau.pop_front(), "degats": 0, "piques": 0, "bouffon": false, "jouees": []}


func _noter(texte: String) -> void:
	journal.append(texte)
	if journal.size() > LIGNES_JOURNAL:
		journal = journal.slice(journal.size() - LIGNES_JOURNAL)


# ---------------------------------------------------------------- lire la situation

## {vie, reste, degats, attaque_base, attaque, bouclier, immunite (-1 = aucune), famille}, ou vide sans ennemi.
func etat_ennemi() -> Dictionary:
	if ennemi.is_empty():
		return {}
	var c: int = ennemi["carte"]
	var figure := rang(c) - 10
	var f := famille(c)
	var bouclier: int = 0 if f == PIQUE and not ennemi["bouffon"] else ennemi["piques"]
	return {
		"vie": VIES[figure],
		"reste": maxi(0, VIES[figure] - int(ennemi["degats"])),
		"degats": ennemi["degats"],
		"attaque_base": ATTAQUES[figure],
		"attaque": maxi(0, ATTAQUES[figure] - bouclier),
		"bouclier": bouclier,
		"immunite": -1 if ennemi["bouffon"] else f,
		"famille": f,
	}


func peut_passer() -> bool:
	return nombre() > 1 and passes < nombre() - 1


## "" si ces cartes se jouent ensemble, sinon la raison.
static func verifier(cartes: Array) -> String:
	if cartes.is_empty():
		return "Choisissez au moins une carte."
	for i in cartes.size():
		if cartes.find(cartes[i]) != i:
			return "Cartes en double."
	if cartes.size() == 1:
		return ""
	var r := rang(cartes[0])
	var as_presents := false
	var memes := true
	for c: int in cartes:
		if est_bouffon(c):
			return "Le Bouffon se joue seul."
		as_presents = as_presents or rang(c) == 0
		memes = memes and rang(c) == r
	if cartes.size() == 2 and as_presents:
		return ""
	if memes and r != 0 and r < 10:
		return "" if total(cartes) <= 10 else "Un combo ne peut pas dépasser 10."
	return "Il faut des cartes de même valeur (total 10 au plus) ou un As et une carte."


## Ce que donnerait ce coup : {erreur} ou {bouffon, degats, pouvoirs: [{famille, bloque, valeur}], fatal, pile, riposte}.
func apercu(cartes: Array) -> Dictionary:
	var erreur := verifier(cartes)
	if erreur != "":
		return {"erreur": erreur}
	if est_bouffon(cartes[0]):
		return {"bouffon": true, "degats": 0, "pouvoirs": [], "fatal": false, "pile": false, "riposte": 0}
	var e := etat_ennemi()
	var t := total(cartes)
	var degats := t
	var bouclier: int = e["bouclier"]
	var pouvoirs := []
	for f in 4:
		if not cartes.any(func(c: int) -> bool: return famille(c) == f):
			continue
		var bloque: bool = e["immunite"] == f
		pouvoirs.append({"famille": f, "bloque": bloque, "valeur": t})
		if f == TREFLE and not bloque:
			degats *= 2
		if f == PIQUE and not bloque:
			bouclier += t
	var apres: int = e["degats"] + degats
	var fatal: bool = apres >= e["vie"]
	return {"bouffon": false, "degats": degats, "pouvoirs": pouvoirs, "fatal": fatal, "pile": apres == e["vie"],
			"riposte": 0 if fatal else maxi(0, int(e["attaque_base"]) - bouclier)}


# ---------------------------------------------------------------- jouer

## Joue l'action de `place`. Renvoie "" si elle est faite, sinon la raison du refus (rien n'a changé).
## Actions : {type: "jouer" | "defausser", cartes}, {type: "passer"}, {type: "designer", joueur}, {type: "secours"}.
func agir(action: Dictionary, place: int) -> String:
	if finie():
		return "La partie est terminée."
	if place != tour:
		return "Ce n'est pas votre tour."
	var refus := ""
	match action.get("type"):
		"jouer":
			refus = _jouer(action.get("cartes", []))
		"passer":
			if phase != JOUER:
				refus = "Action impossible maintenant."
			elif not peut_passer():
				refus = "Impossible de passer en solo." if nombre() == 1 else "Tous les autres ont déjà passé : vous devez jouer."
			else:
				passes += 1
				_noter("%s passe son tour." % noms[tour])
				dernier = {"place": tour, "type": "passer"}
				_subir()
		"defausser":
			refus = _defausser(action.get("cartes", []))
		"designer":
			var p := int(action.get("joueur", -1))
			if phase != DESIGNER:
				refus = "Action impossible maintenant."
			elif p < 0 or p >= nombre():
				refus = "Joueur invalide."
			else:
				_noter("%s désigne %s." % [noms[tour], noms[p]])
				dernier = {"place": tour, "type": "designer", "joueur": p}
				tour = p
				phase = JOUER
				_verifier_bloque()
		"secours":
			refus = _bouffon_de_secours()
		_:
			refus = "Action inconnue."
	if refus == "":
		seq += 1
	return refus


func _refus_cartes(cartes: Array) -> String:
	for i in cartes.size():
		if not mains[tour].has(cartes[i]):
			return "Carte absente de votre main."
		if cartes.find(cartes[i]) != i:
			return "Cartes en double."
	return ""


func _retirer(cartes: Array) -> void:
	for c: int in cartes:
		mains[tour].erase(c)


func _jouer(cartes: Array) -> String:
	if phase != JOUER:
		return "Action impossible maintenant."
	var refus := _refus_cartes(cartes)
	if refus == "":
		refus = verifier(cartes)
	if refus != "":
		return refus
	_retirer(cartes)
	passes = 0
	var qui := noms[tour]
	ennemi["jouees"].append_array(cartes)
	dernier = {"place": tour, "type": "jouer", "cartes": cartes.duplicate()}
	if est_bouffon(cartes[0]):
		ennemi["bouffon"] = true
		dernier["bouffon"] = true
		_noter("%s joue le Bouffon : l'immunité de %s est levée !" % [qui, nom_carte(ennemi["carte"])])
		phase = DESIGNER
		return ""

	var t := total(cartes)
	var immunite: int = etat_ennemi()["immunite"]
	var familles := [false, false, false, false]
	for c: int in cartes:
		familles[famille(c)] = true
	var notes := PackedStringArray()
	if familles[COEUR]:
		if immunite == COEUR:
			notes.append("Cœur bloqué")
		else:
			_melanger(defausse)
			var k := mini(t, defausse.size())
			for i in k:
				taverne.append(defausse.pop_front())
			dernier["soin"] = k
			notes.append("%s en Taverne" % pluriel(k, "carte"))
	if familles[CARREAU]:
		if immunite == CARREAU:
			notes.append("Carreau bloqué")
		else:
			var piochees := _distribuer(t)
			dernier["pioche"] = piochees
			notes.append("%s" % pluriel(piochees, "carte") + (" piochées" if piochees > 1 else " piochée"))
	if familles[PIQUE]:
		ennemi["piques"] = int(ennemi["piques"]) + t
		dernier["bouclier"] = 0 if immunite == PIQUE else t
		notes.append("Pique bloqué jusqu'au Bouffon" if immunite == PIQUE else "bouclier +%d" % t)
	var degats := t
	if familles[TREFLE]:
		if immunite == TREFLE:
			notes.append("Trèfle bloqué")
		else:
			degats *= 2
			notes.append("dégâts doublés")
	ennemi["degats"] = int(ennemi["degats"]) + degats
	dernier["degats"] = degats
	var jouees := PackedStringArray()
	for c: int in cartes:
		jouees.append(nom_carte(c))
	_noter("%s joue %s : %s%s." % [qui, " + ".join(jouees), pluriel(degats, "dégât"), " (" + ", ".join(notes) + ")" if not notes.is_empty() else ""])
	var e := etat_ennemi()
	if e["degats"] >= e["vie"]:
		dernier["vaincu"] = ennemi["carte"]
		dernier["pile"] = e["degats"] == e["vie"]
		_vaincre(dernier["pile"])
	else:
		_subir()
	return ""


## Le Carreau : une carte chacun, en commençant par celui qui joue, sans dépasser la main maximale.
func _distribuer(t: int) -> int:
	var n := nombre()
	var piochees := 0
	var i := tour
	var pleines := 0
	while piochees < t and not taverne.is_empty() and pleines < n:
		if mains[i].size() < TAILLE_MAIN[n]:
			mains[i].append(taverne.pop_front())
			piochees += 1
			pleines = 0
		else:
			pleines += 1
		i = (i + 1) % n
	return piochees


func _vaincre(pile: bool) -> void:
	var c: int = ennemi["carte"]
	defausse.append_array(Array(ennemi["jouees"], TYPE_INT, "", null))
	if pile:
		taverne.push_front(c)
		_noter("%s est vaincu pile ! Il se rallie à vous, sur la Taverne." % nom_carte(c))
	else:
		defausse.append(c)
		_noter("%s est vaincu !" % nom_carte(c))
	vaincus += 1
	besoin = 0
	if chateau.is_empty():
		ennemi = {}
		phase = GAGNE
		_noter("Le dernier Roi est tombé. Victoire !")
		return
	ennemi = _entrer()
	_noter("%s entre dans la bataille." % nom_carte(ennemi["carte"]))
	phase = JOUER
	_verifier_bloque()


func _subir() -> void:
	var attaque: int = etat_ennemi()["attaque"]
	if attaque <= 0:
		_noter("Le bouclier de %s absorbe toute l'attaque." % noms[tour])
		_suivant()
		return
	besoin = attaque
	phase = DEFAUSSER
	if total(mains[tour]) < attaque and secours == 0:
		_perdre("%s ne peut pas encaisser %s." % [noms[tour], pluriel(attaque, "dégât")])


func _defausser(cartes: Array) -> String:
	if phase != DEFAUSSER:
		return "Action impossible maintenant."
	var refus := _refus_cartes(cartes)
	if refus != "":
		return refus
	var v := total(cartes)
	if v < besoin:
		return "Il faut défausser au moins %d (sélection : %d)." % [besoin, v]
	_retirer(cartes)
	for c: int in cartes:
		defausse.append(c)
	_noter("%s encaisse %s en défaussant %s." % [noms[tour], pluriel(besoin, "dégât"), pluriel(cartes.size(), "carte")])
	dernier = {"place": tour, "type": "defausser", "cartes": cartes.duplicate(), "besoin": besoin}
	_suivant()
	return ""


func _bouffon_de_secours() -> String:
	if nombre() != 1 or secours <= 0:
		return "Plus de Bouffon disponible."
	if phase != JOUER and phase != DEFAUSSER:
		return "Action impossible maintenant."
	for c: int in mains[0]:
		defausse.append(c)
	mains[0] = _piocher(TAILLE_MAIN[1])
	secours -= 1
	_noter("Bouffon de secours : nouvelle main de %s." % pluriel(mains[0].size(), "carte"))
	dernier = {"place": 0, "type": "secours"}
	if phase == DEFAUSSER:
		if total(mains[0]) < besoin and secours == 0:
			_perdre("Impossible d'encaisser %s." % pluriel(besoin, "dégât"))
	else:
		_verifier_bloque()
	return ""


func _suivant() -> void:
	tour = (tour + 1) % nombre()
	phase = JOUER
	besoin = 0
	_verifier_bloque()


func _verifier_bloque() -> void:
	if phase == JOUER and mains[tour].is_empty() and not peut_passer() and secours == 0:
		_perdre("%s n'a plus de cartes et ne peut pas passer." % noms[tour])


func _perdre(raison: String) -> void:
	phase = PERDU
	_noter(raison + " Le château résiste… Défaite.")


## "or", "argent" ou "bronze" pour une victoire en solo, sinon "".
func medaille() -> String:
	return ["bronze", "argent", "or"][secours] if phase == GAGNE and nombre() == 1 else ""


# ---------------------------------------------------------------- copies et vues

func copie() -> ReglesRegicide:
	var r := ReglesRegicide.new()
	r.seq = seq
	r.noms = noms
	r.ennemi = ennemi.duplicate(true)
	r.chateau = chateau.duplicate()
	r.taverne = taverne.duplicate()
	r.defausse = defausse.duplicate()
	r.mains = mains.duplicate(true)
	r.tour = tour
	r.phase = phase
	r.besoin = besoin
	r.passes = passes
	r.secours = secours
	r.vaincus = vaincus
	r.dernier = dernier.duplicate(true)
	r.hasard.randomize()
	return r


## Ce que voit le joueur assis à `place` (-1 = spectateur) : ses cartes, et seulement le nombre des autres.
func vue(place: int) -> Dictionary:
	var tailles := []
	for m: Array in mains:
		tailles.append(m.size())
	return {
		"seq": seq, "noms": noms, "ennemi": ennemi.duplicate(true), "chateau": chateau.size(), "taverne": taverne.size(),
		"defausse": defausse.size(), "mains": tailles, "main": mains[place].duplicate() if place >= 0 and place < mains.size() else [],
		"place": place, "tour": tour, "phase": phase, "besoin": besoin, "passes": passes, "secours": secours,
		"vaincus": vaincus, "journal": journal, "dernier": dernier.duplicate(true),
	}


static func _cachees(n: int) -> Array[int]:
	var t: Array[int] = []
	t.resize(clampi(n, 0, 54))
	t.fill(INCONNUE)
	return t


static func depuis_vue(v: Dictionary) -> ReglesRegicide:
	var r := ReglesRegicide.new()
	r.seq = v["seq"]
	r.noms = v["noms"]
	r.ennemi = (v["ennemi"] as Dictionary).duplicate(true)
	r.chateau = _cachees(v["chateau"])
	r.taverne = _cachees(v["taverne"])
	r.defausse = _cachees(v["defausse"])
	for i: int in (v["mains"] as Array).size():
		r.mains.append(Array(v["main"], TYPE_INT, "", null) if i == v["place"] else _cachees(v["mains"][i]))
	r.tour = v["tour"]
	r.phase = v["phase"]
	r.besoin = v["besoin"]
	r.passes = v["passes"]
	r.secours = v["secours"]
	r.vaincus = v["vaincus"]
	r.journal = v["journal"]
	r.dernier = (v["dernier"] as Dictionary).duplicate(true)
	return r
