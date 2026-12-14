class_name Bestiaire
extends RefCounted
## Toutes les espèces qu'on peut attraper, et leurs variantes plus ou moins rares.
##
## difficulte : nombre de joueurs qu'il faut pour l'encercler (1 = on peut l'attraper seul).
## zones : où il apparaît — "prairie" (autour de la Cité et entre les régions), "foret", "jardins".
## alerte : à cette distance il nous remarque et s'enfuit ; fuite : sa vitesse de course (le joueur
## court à 7,5 m/s) ; endurance : secondes de course avant d'être essoufflé (il ralentit alors).
## brute : hauteur du modèle à l'échelle 1 (sert à la mise à l'échelle) ; f : nom féminin.

const A := "res://modeles/animaux/"

const ESPECES := {
	"poussin": {"nom": "Poussin", "modele": "poussin.glb", "h": 0.25, "brute": 1.04, "zones": ["prairie"], "difficulte": 1, "rarete": "commune", "alerte": 5.0, "vitesse": 0.6, "fuite": 4.0, "endurance": 3.0},
	"poule": {"nom": "Poule", "f": true, "modele": "poule.glb", "h": 0.5, "brute": 1.24, "zones": ["prairie"], "difficulte": 1, "rarete": "commune", "alerte": 6.0, "vitesse": 0.8, "fuite": 5.2, "endurance": 4.0},
	"poule_naine": {"nom": "Poule dodue", "f": true, "modele": "poule_naine.glb", "h": 0.55, "brute": 2.35, "zones": ["prairie", "jardins"], "difficulte": 1, "rarete": "peu commune", "alerte": 6.0, "vitesse": 0.8, "fuite": 5.0, "endurance": 4.0},
	"pigeon": {"nom": "Pigeon", "modele": "pigeon.glb", "h": 0.3, "brute": 1.80, "zones": ["prairie", "jardins"], "difficulte": 1, "rarete": "commune", "alerte": 5.0, "vitesse": 0.7, "fuite": 5.5, "endurance": 3.0},
	"chat_tigre": {"nom": "Chat tigré", "modele": "chat_tigre.glb", "h": 0.42, "brute": 1.87, "zones": ["prairie", "jardins"], "difficulte": 1, "rarete": "commune", "alerte": 7.0, "vitesse": 1.0, "fuite": 6.6, "endurance": 4.0},
	"chat_gris": {"nom": "Chat des bois", "modele": "chat_gris.glb", "h": 0.45, "brute": 1.94, "zones": ["foret", "jardins"], "difficulte": 1, "rarete": "peu commune", "alerte": 7.0, "vitesse": 1.0, "fuite": 6.6, "endurance": 4.0},
	"carlin": {"nom": "Carlin", "modele": "carlin.glb", "h": 0.45, "brute": 2.66, "zones": ["prairie"], "difficulte": 1, "rarete": "peu commune", "alerte": 6.0, "vitesse": 0.9, "fuite": 5.5, "endurance": 4.0},
	"chauve_souris": {"nom": "Chauve-souris", "f": true, "modele": "chauve_souris.glb", "h": 0.5, "brute": 4.08, "zones": ["foret"], "difficulte": 1, "rarete": "rare", "alerte": 8.0, "vitesse": 1.6, "fuite": 6.8, "endurance": 5.0, "vol": 2.2},
	"cochon": {"nom": "Cochon", "modele": "cochon.glb", "h": 0.85, "brute": 4.59, "zones": ["prairie"], "difficulte": 2, "rarete": "commune", "alerte": 8.0, "vitesse": 0.8, "fuite": 7.8, "endurance": 5.0},
	"mouton": {"nom": "Mouton", "modele": "mouton.glb", "h": 1.0, "brute": 4.36, "zones": ["prairie"], "difficulte": 2, "rarete": "commune", "alerte": 8.0, "vitesse": 0.8, "fuite": 7.6, "endurance": 5.0},
	"vache": {"nom": "Vache", "f": true, "modele": "vache.glb", "h": 1.45, "brute": 4.59, "zones": ["prairie"], "difficulte": 2, "rarete": "commune", "alerte": 7.0, "vitesse": 0.7, "fuite": 7.6, "endurance": 4.0},
	"renard": {"nom": "Renard", "modele": "renard.glb", "h": 0.55, "brute": 2.72, "zones": ["foret"], "difficulte": 2, "rarete": "commune", "alerte": 11.0, "vitesse": 1.4, "fuite": 9.0, "endurance": 5.0},
	"biche": {"nom": "Biche", "f": true, "modele": "biche.glb", "h": 1.4, "brute": 4.28, "zones": ["foret", "jardins"], "difficulte": 2, "rarete": "commune", "alerte": 13.0, "vitesse": 0.9, "fuite": 9.5, "endurance": 6.0},
	"chien_shiba": {"nom": "Shiba", "modele": "chien_shiba.glb", "h": 0.6, "brute": 3.10, "zones": ["prairie", "jardins"], "difficulte": 2, "rarete": "peu commune", "alerte": 10.0, "vitesse": 1.3, "fuite": 9.0, "endurance": 5.0},
	"ane": {"nom": "Âne", "modele": "ane.glb", "h": 1.35, "brute": 3.98, "zones": ["prairie"], "difficulte": 2, "rarete": "peu commune", "alerte": 8.0, "vitesse": 0.9, "fuite": 8.0, "endurance": 5.0},
	"alpaga": {"nom": "Alpaga", "modele": "alpaga.glb", "h": 1.5, "brute": 5.41, "zones": ["jardins", "prairie"], "difficulte": 2, "rarete": "peu commune", "alerte": 9.0, "vitesse": 0.9, "fuite": 8.2, "endurance": 5.0},
	"lama": {"nom": "Lama", "modele": "lama.glb", "h": 1.7, "brute": 5.85, "zones": ["jardins"], "difficulte": 2, "rarete": "rare", "alerte": 9.0, "vitesse": 0.9, "fuite": 8.2, "endurance": 5.0},
	"vache_ronde": {"nom": "Vache des collines", "f": true, "modele": "vache_ronde.glb", "h": 1.5, "brute": 5.15, "zones": ["prairie"], "difficulte": 3, "rarete": "peu commune", "alerte": 9.0, "vitesse": 0.8, "fuite": 8.6, "endurance": 6.0},
	"chien_husky": {"nom": "Husky", "modele": "chien_husky.glb", "h": 0.75, "brute": 3.21, "zones": ["foret"], "difficulte": 3, "rarete": "peu commune", "alerte": 12.0, "vitesse": 1.4, "fuite": 9.6, "endurance": 7.0},
	"cerf": {"nom": "Cerf", "modele": "cerf.glb", "h": 1.9, "brute": 5.46, "zones": ["foret"], "difficulte": 3, "rarete": "peu commune", "alerte": 15.0, "vitesse": 1.0, "fuite": 10.0, "endurance": 7.0},
	"cheval_brun": {"nom": "Mustang", "modele": "cheval_brun.glb", "h": 2.1, "brute": 6.91, "zones": ["prairie"], "difficulte": 3, "rarete": "peu commune", "alerte": 12.0, "vitesse": 1.1, "fuite": 10.5, "endurance": 7.0},
	"loup": {"nom": "Loup", "modele": "loup.glb", "h": 0.85, "brute": 2.71, "zones": ["foret"], "difficulte": 3, "rarete": "rare", "alerte": 14.0, "vitesse": 1.4, "fuite": 10.0, "endurance": 8.0},
	"cheval_blanc": {"nom": "Cheval blanc", "modele": "cheval_blanc.glb", "h": 2.1, "brute": 4.86, "zones": ["jardins", "prairie"], "difficulte": 3, "rarete": "rare", "alerte": 12.0, "vitesse": 1.1, "fuite": 10.5, "endurance": 7.0},
	"zebre": {"nom": "Zèbre", "modele": "zebre.glb", "h": 2.1, "brute": 7.07, "zones": ["prairie", "jardins"], "difficulte": 4, "rarete": "rare", "alerte": 13.0, "vitesse": 1.1, "fuite": 10.5, "endurance": 8.0},
	"taureau": {"nom": "Taureau", "modele": "taureau.glb", "h": 1.65, "brute": 4.63, "zones": ["prairie"], "difficulte": 4, "rarete": "rare", "alerte": 10.0, "vitesse": 0.8, "fuite": 9.2, "endurance": 8.0},
}

## Variantes : n'importe quelle espèce peut apparaître ainsi. difficulte = joueurs en plus.
const VARIANTES := {
	"commun": {"nom": "", "nom_f": "", "rarete": "commune", "poids": 64.0},
	"pale": {"nom": "pâle", "nom_f": "pâle", "rarete": "peu commune", "poids": 13.0},
	"sombre": {"nom": "sombre", "nom_f": "sombre", "rarete": "peu commune", "poids": 12.0},
	"nain": {"nom": "nain", "nom_f": "naine", "rarete": "rare", "poids": 4.0, "echelle": 0.6, "vitesse": 1.12},
	"geant": {"nom": "géant", "nom_f": "géante", "rarete": "rare", "poids": 4.0, "echelle": 1.6, "difficulte": 1},
	"albinos": {"nom": "albinos", "nom_f": "albinos", "rarete": "rare", "poids": 3.0},
	"dore": {"nom": "doré", "nom_f": "dorée", "rarete": "légendaire", "poids": 1.2, "difficulte": 1},
	"lunaire": {"nom": "lunaire", "nom_f": "lunaire", "rarete": "légendaire", "poids": 0.8, "difficulte": 1},
}

const POIDS_RARETE := {"commune": 10.0, "peu commune": 5.0, "rare": 2.0, "légendaire": 0.6}
const COULEUR_RARETE := {
	"commune": Color(0.95, 0.95, 0.95), "peu commune": Color(0.55, 0.95, 0.5),
	"rare": Color(0.5, 0.75, 1.0), "légendaire": Color(1.0, 0.8, 0.3),
}
const ORDRE_RARETE := ["commune", "peu commune", "rare", "légendaire"]
const NOMS_ZONES := {"prairie": "Prairies", "foret": "Forêt", "jardins": "Jardins"}


static func nom(espece: String, variante := "commun") -> String:
	var e: Dictionary = ESPECES[espece]
	var v: Dictionary = VARIANTES.get(variante, VARIANTES["commun"])
	var suffixe: String = v["nom_f"] if e.get("f", false) else v["nom"]
	return e["nom"] if suffixe == "" else "%s %s" % [e["nom"], suffixe]


## La plus rare des deux raretés (espèce, variante) : c'est elle qu'on affiche.
static func rarete(espece: String, variante: String) -> String:
	var a: String = ESPECES[espece]["rarete"]
	var b: String = VARIANTES[variante]["rarete"]
	return a if ORDRE_RARETE.find(a) >= ORDRE_RARETE.find(b) else b


static func difficulte(espece: String, variante: String) -> int:
	return clampi(int(ESPECES[espece]["difficulte"]) + int(VARIANTES[variante].get("difficulte", 0)), 1, 4)


## Tire une espèce de la zone (selon sa rareté), ou "" s'il n'y en a pas.
static func tirer_espece(zone: String, hasard: RandomNumberGenerator) -> String:
	var total := 0.0
	for id: String in ESPECES:
		if zone in ESPECES[id]["zones"]:
			total += POIDS_RARETE[ESPECES[id]["rarete"]]
	var t := hasard.randf() * total
	for id: String in ESPECES:
		if zone in ESPECES[id]["zones"]:
			t -= POIDS_RARETE[ESPECES[id]["rarete"]]
			if t <= 0.0:
				return id
	return ""


static func tirer_variante(hasard: RandomNumberGenerator) -> String:
	var total := 0.0
	for v: String in VARIANTES:
		total += VARIANTES[v]["poids"]
	var t := hasard.randf() * total
	for v: String in VARIANTES:
		t -= VARIANTES[v]["poids"]
		if t <= 0.0:
			return v
	return "commun"
