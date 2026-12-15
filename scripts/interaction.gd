class_name Interaction
extends Node
## « E : Jouer à la roulette » : trouve l'objet utilisable le plus proche du joueur, l'annonce à l'interface,
## et ouvre les écrans de jeu (table, machine) par-dessus le monde.
##
## Un objet utilisable est un Node3D du groupe `GROUPE` qui possède :
##   - `func texte_interaction() -> String` : « Jouer à la roulette » ("" = pas utilisable en ce moment) ;
##   - `func interagir(joueur: Node3D) -> void` : ce qui se passe quand on appuie ;
##   - (facultatif) `var portee_interaction := 2.6` : distance, en mètres, depuis le nœud.
##
## Un écran de jeu est un Control plein écran : `Interaction.ouvrir(ecran, camera)`. Le joueur ne bouge plus,
## la caméra donnée (facultative) prend la main, et `Interaction.fermer()` (ou Échap) rend tout. Le monde n'est
## pas en pause : les autres joueurs continuent.
##
## L'écran peut avoir :
##   - `func peut_fermer() -> bool` : faux pendant un tour en cours. Échap attend alors la fin du tour ;
##   - `func abandonner() -> void` : la partie se termine ou l'on revient au titre, l'écran est fermé tout de
##     suite quoi qu'il arrive : payer le résultat déjà tiré, ou rendre la mise. Sans cette fonction, ce que le
##     tour en cours a coûté est rendu ici (le solde revient à ce qu'il était quand `peut_fermer()` était vrai).
##
## Le compteur de pièces de l'interface reste visible en haut à gauche (`RESERVE`, en plus de
## `Interaction.marges`), sauf sur un `EcranCasino`, qui affiche lui-même le solde.

## Texte à afficher ("" = rien à portée).
signal proposition(texte: String)
signal ecran_ouvert(ecran: Control)
signal ecran_ferme()

const GROUPE := "interactif"
const PORTEE := 2.6
const INTERVALLE := 0.12
## Place du compteur de pièces pendant un écran de jeu, depuis le coin haut gauche.
const RESERVE := Vector2(236, 84)

static var instance: Interaction
## Marges de sécurité de l'écran (encoche, barre d'accueil), tenues à jour par l'interface :
## gauche, haut, droite, bas, en unités de l'interface.
static var marges := Vector4.ZERO

var joueur: Joueur
## Calque où les écrans sont ajoutés (posé par l'interface ; sinon un calque est créé).
var calque: Node
var ecran: Control
## Faux hors du jeu (titre, final, résultats) : plus rien n'est proposé (posé par l'interface).
var actif := true
## Image où le dernier écran s'est fermé : l'appui sur Échap qui l'a fermé n'ouvre pas aussi la pause.
var image_fermeture := -10

var _proche: Node3D
var _texte := ""
var _attente := 0.0
var _camera_ecran: Camera3D
var _solde_libre := 0          # solde la dernière fois que l'écran acceptait de se fermer


func _ready() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func ouvert() -> bool:
	return instance != null and instance.ecran != null


static func ouvrir(nouvel_ecran: Control, camera: Camera3D = null) -> void:
	if instance:
		instance._ouvrir(nouvel_ecran, camera)


## Ferme l'écran en cours. Faux s'il n'y en a pas, ou s'il refuse de se fermer maintenant.
## `force` : fermer même au milieu d'un tour (fin de partie, retour au titre), sans perte pour le joueur.
static func fermer(force := false) -> bool:
	return instance._fermer(force) if instance else false


## Vrai s'il y a quelque chose à portée et que le joueur peut s'en servir maintenant.
static func possible() -> bool:
	return instance != null and instance.actif and instance.ecran == null and instance._texte != "" \
			and is_instance_valid(instance._proche) and instance.joueur != null and instance.joueur.controle_actif


## Appui sur « interagir » (clavier) ou sur le bouton d'action (tactile).
static func agir() -> bool:
	if not possible():
		return false
	instance._proche.interagir(instance.joueur)
	instance._absorber_appui()
	return true


func _process(delta: float) -> void:
	if ecran and _peut_fermer():
		_solde_libre = Monnaie.solde()
	_attente -= delta
	if _attente > 0.0 or joueur == null:
		return
	_attente = INTERVALLE
	_chercher()


func _chercher() -> void:
	var texte := ""
	var meilleur: Node3D = null
	if actif and ecran == null and joueur.controle_actif and joueur.cheval.is_empty():
		var mieux := INF
		for n in get_tree().get_nodes_in_group(GROUPE):
			var objet := n as Node3D
			if objet == null or not objet.is_visible_in_tree():
				continue
			var d := objet.global_position.distance_to(joueur.global_position)
			var portee: Variant = objet.get("portee_interaction")
			if d > (float(portee) if portee != null else PORTEE) or d >= mieux:
				continue
			var t: String = objet.texte_interaction()
			if t != "":
				mieux = d
				meilleur = objet
				texte = t
	_proche = meilleur
	if texte != _texte:
		_texte = texte
		proposition.emit(texte)


## E sert aussi à attraper et à monter à cheval : après une interaction qui n'a pas ouvert d'écran (ni pris
## elle-même la main sur le joueur), celui-ci ignore cet appui-là.
func _absorber_appui() -> void:
	if ecran or not joueur.controle_actif:
		return
	joueur.controle_actif = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	if ecran == null and actif and is_instance_valid(joueur):
		joueur.controle_actif = true


func _peut_fermer() -> bool:
	return not ecran.has_method("peut_fermer") or bool(ecran.call("peut_fermer"))


func _ouvrir(nouvel_ecran: Control, camera: Camera3D) -> void:
	if ecran or not actif:
		nouvel_ecran.queue_free()
		return
	ecran = nouvel_ecran
	_solde_libre = Monnaie.solde()
	if calque == null:
		calque = CanvasLayer.new()
		add_child(calque)
	calque.add_child(ecran)
	if joueur:
		joueur.controle_actif = false
	_camera_ecran = camera
	if camera:
		camera.make_current()
	_chercher()
	ecran_ouvert.emit(ecran)


func _fermer(force: bool) -> bool:
	if ecran == null:
		return false
	if not _peut_fermer():
		if not force:
			return false
		if ecran.has_method("abandonner"):
			ecran.call("abandonner")
		else:
			Monnaie.gagner(_solde_libre - Monnaie.solde(), "mise rendue")
	if ecran == null:
		return true      # l'écran s'est fermé lui-même en abandonnant
	ecran.queue_free()
	ecran = null
	image_fermeture = Engine.get_process_frames()
	if joueur:
		joueur.controle_actif = true
		# (La caméra du final ou du titre a pu prendre la main entre-temps : on ne la lui reprend pas.)
		if is_instance_valid(_camera_ecran) and _camera_ecran.current:
			joueur.camera.make_current()
	_camera_ecran = null
	ecran_ferme.emit()
	return true
