class_name CatalogueArcade
extends RefCounted
## Les jeux de la salle d'arcade de Méphisto. Ajouter un jeu : une fiche ici, un ReglesArcade et un EcranArcade.
##
## `bots` : on peut affronter l'ordinateur. `seul` : le bouton « Jouer seul » lance une partie à un joueur.
## `options` : réglages choisis avant de commencer, {nom: {titre, defaut, choix: [[valeur, texte]]}}.

const JEUX := {
	"puissance4": {
		"titre": "Puissance 4", "min": 2, "max": 2, "bots": true, "seul": false,
		"resume": "Alignez quatre jetons avant votre adversaire.",
		"regles": "res://scripts/arcade/regles_puissance4.gd", "ecran": "res://scripts/arcade/ecran_puissance4.gd",
	},
	"enchere": {
		"titre": "Enchère royale", "min": 2, "max": 2, "bots": true, "seul": false,
		"resume": "Misez en secret sur trois cases et alignez exactement cinq jetons.",
		"regles": "res://scripts/arcade/regles_enchere.gd", "ecran": "res://scripts/arcade/ecran_enchere.gd",
	},
	"topcap": {
		"titre": "TopCap", "min": 2, "max": 2, "bots": true, "seul": false,
		"resume": "Posez une capsule sur la bouteille adverse.",
		"regles": "res://scripts/arcade/regles_topcap.gd", "ecran": "res://scripts/arcade/ecran_topcap.gd",
	},
	"snake": {
		"titre": "Snake", "min": 1, "max": 4, "bots": false, "seul": true,
		"resume": "Avalez les fruits sans toucher les murs ni votre queue.",
		"regles": "res://scripts/arcade/regles_snake.gd", "ecran": "res://scripts/arcade/ecran_snake.gd",
	},
	"slitherlink": {
		"titre": "Slitherlink", "min": 1, "max": 4, "bots": false, "seul": true,
		"resume": "Tracez une seule boucle en suivant les chiffres.",
		"regles": "res://scripts/arcade/regles_slitherlink.gd", "ecran": "res://scripts/arcade/ecran_slitherlink.gd",
		"options": {"difficulte": {"titre": "Grille", "defaut": "facile", "choix": [
			["facile", "5 × 5"], ["moyen", "7 × 7"], ["difficile", "10 × 10"], ["expert", "20 × 20"], ["chrono", "Chrono"]]}},
	},
}


static func existe(id: String) -> bool:
	return JEUX.has(id) and ResourceLoader.exists(JEUX[id]["regles"]) and ResourceLoader.exists(JEUX[id]["ecran"])
