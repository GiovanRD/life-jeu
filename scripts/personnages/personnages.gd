class_name Personnages
extends RefCounted
## Les personnages jouables : leur liste, leur création (modèle, animations, cape ou robe) et le dernier
## choix du joueur. Pour en ajouter un : une ligne dans LISTE et son modèle dans modeles/personnages/
## (préparé par outils/preparer_personnages.py). Tant que le fichier manque, l'écran affiche « Bientôt ».

const DEFAUT := "yuston"
const FICHIER_CHOIX := "user://personnage.cfg"
const LISTE: Array[Dictionary] = [
	{"id": "yuston", "nom": "Yuston", "titre": "L'Officier", "fichier": "res://modeles/yuston.glb"},
	{"id": "niham", "nom": "Niham", "titre": "La Souveraine d'émeraude", "fichier": "res://modeles/personnages/niham.glb"},
	{"id": "seigneur", "nom": "Snaky", "titre": "Le Souverain doré", "fichier": "res://modeles/personnages/seigneur.glb"},
	{"id": "miss_tea", "nom": "Miss Tea", "titre": "La Dame aux chandelles", "fichier": "res://modeles/personnages/miss_tea.glb"},
]
## Clips que tous les personnages n'ont pas -> clip qui les remplace.
const CLIPS_DE_SECOURS := {
	"Long_Breathe_and_Look_Around": "Short_Breathe_and_Look_Around",
}


static func fiche(id: String) -> Dictionary:
	for p in LISTE:
		if p["id"] == id:
			return p
	return {}


static func disponible(id: String) -> bool:
	var f := fiche(id)
	return not f.is_empty() and ResourceLoader.exists(f["fichier"])


## Ramène un identifiant inconnu (message réseau, vieux réglage) à un personnage qui existe.
static func valider(id: String) -> String:
	return id if disponible(id) else DEFAUT


## Le personnage prêt à jouer : regarde vers -Z comme le joueur, clips complets et en boucle, tissu installé,
## tenue qui brille.
static func creer(id: String) -> Node3D:
	var p: Node3D = (load(fiche(valider(id))["fichier"]) as PackedScene).instantiate()
	p.rotation.y = PI                  # les modèles Mixamo regardent vers +Z, le joueur avance vers -Z
	var anim := lecteur(p)
	var bibliotheque := anim.get_animation_library(anim.get_animation_library_list()[0])
	for nom: String in CLIPS_DE_SECOURS:
		if not anim.has_animation(nom):
			bibliotheque.add_animation(nom, anim.get_animation(CLIPS_DE_SECOURS[nom]).duplicate())
	for nom in ["Walking", "Running"]:
		anim.get_animation(nom).loop_mode = Animation.LOOP_LINEAR
	Tissu.installer(squelette(p))
	Tenue.installer(p, valider(id))
	return p


static func lecteur(p: Node3D) -> AnimationPlayer:
	return p.find_children("*", "AnimationPlayer", true, false)[0]


static func squelette(p: Node3D) -> Skeleton3D:
	return p.find_children("*", "Skeleton3D", true, false)[0]


static func dernier_choix() -> String:
	var f := ConfigFile.new()
	return valider(str(f.get_value("personnage", "id", DEFAUT))) if f.load(FICHIER_CHOIX) == OK else DEFAUT


static func retenir(id: String) -> void:
	var f := ConfigFile.new()
	f.set_value("personnage", "id", id)
	f.save(FICHIER_CHOIX)
