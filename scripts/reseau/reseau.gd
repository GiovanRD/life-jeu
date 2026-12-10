class_name Reseau
extends Node
## Jeu à plusieurs (réseau local ou VPN) : un joueur « héberge » la partie, les autres la « rejoignent »
## avec son adresse IP. Jusqu'à 8 joueurs.
##
## Chacun reste maître de son propre personnage : il envoie 20 fois par seconde sa position,
## son orientation et son animation ; les autres l'affichent sous forme de JoueurDistant.
## L'hôte relaie les messages entre les invités (relais intégré de Godot).
## Le monde (Cité, forêt, jardins, habitants) est construit de la même façon chez tout le monde.
##
## Lancement direct (tests) : « -- --heberger » ou « -- --rejoindre 192.168.1.20 », et « --pseudo Nom ».

signal etat_change

const PORT := 7777
const MAX_JOUEURS := 8
const ENVOIS_PAR_SECONDE := 20.0
const DELAI_CONNEXION := 10.0
const LONGUEUR_PSEUDO := 16
const FICHIER_REGLAGES := "user://reseau.cfg"

var joueur: Joueur
var pseudo := "":
	set(valeur):
		pseudo = Reseau.nettoyer_pseudo(valeur)
var derniere_adresse := ""
## Texte d'état lisible (« Partie ouverte », « Connexion… », message d'erreur…).
var statut := "Hors ligne"

var _distants := {}          # id réseau -> JoueurDistant
var _attente_envoi := 0.0
var _connexion_depuis := -1.0


func _ready() -> void:
	_charger_reglages()
	multiplayer.peer_connected.connect(_sur_arrivee)
	multiplayer.peer_disconnected.connect(_sur_depart)
	multiplayer.connected_to_server.connect(_sur_connecte)
	multiplayer.connection_failed.connect(_sur_echec)
	multiplayer.server_disconnected.connect(_sur_hote_parti)


static func nettoyer_pseudo(texte: String) -> String:
	var t := texte.strip_edges().replace("\n", " ").left(LONGUEUR_PSEUDO)
	return t if t != "" else "Voyageur"


func en_ligne() -> bool:
	var pair := multiplayer.multiplayer_peer
	return pair is ENetMultiplayerPeer \
			and pair.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func est_hote() -> bool:
	return en_ligne() and multiplayer.is_server()


func en_connexion() -> bool:
	return _connexion_depuis >= 0.0


func nombre_joueurs() -> int:
	return _distants.size() + 1 if en_ligne() else 1


func noms_joueurs() -> PackedStringArray:
	var noms := PackedStringArray([pseudo + " (toi)"])
	for id in _distants:
		noms.append((_distants[id] as JoueurDistant).pseudo)
	return noms


## Adresses de cette machine sur le réseau local (à donner aux amis qui veulent rejoindre).
static func adresses_locales() -> PackedStringArray:
	var liste := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.contains(".") and not a.begins_with("127.") and not a.begins_with("169.254."):
			liste.append(a)
	return liste


func heberger() -> Error:
	quitter()
	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_server(PORT, MAX_JOUEURS)
	if erreur != OK:
		_changer_statut("Impossible d'ouvrir la partie (port %d déjà pris ?)" % PORT)
		return erreur
	multiplayer.multiplayer_peer = pair
	_sauver_reglages()
	_changer_statut("Partie ouverte : en attente d'amis")
	print("Réseau : partie ouverte sur le port ", PORT, " ", adresses_locales())
	return OK


func rejoindre(adresse: String) -> Error:
	quitter()
	adresse = adresse.strip_edges()
	if adresse == "":
		_changer_statut("Entre l'adresse de l'hôte")
		return ERR_INVALID_PARAMETER
	derniere_adresse = adresse
	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_client(adresse, PORT)
	if erreur != OK:
		_changer_statut("Adresse invalide : " + adresse)
		return erreur
	multiplayer.multiplayer_peer = pair
	_connexion_depuis = 0.0
	_sauver_reglages()
	_changer_statut("Connexion à %s…" % adresse)
	return OK


func quitter() -> void:
	_connexion_depuis = -1.0
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in _distants.keys():
		_retirer(id)
	_changer_statut("Hors ligne")


func _physics_process(delta: float) -> void:
	if en_connexion():
		_connexion_depuis += delta
		if _connexion_depuis > DELAI_CONNEXION:
			quitter()
			_changer_statut("Pas de réponse de %s (même réseau ? pare-feu ?)" % derniere_adresse)
		return
	if not en_ligne() or joueur == null:
		return
	_attente_envoi += delta
	if _attente_envoi < 1.0 / ENVOIS_PAR_SECONDE:
		return
	_attente_envoi = 0.0
	var anim := joueur.etat_animation()
	var pose := joueur.pose if joueur.pose != "__retour" else ""
	_etat.rpc(joueur.global_position, joueur.orientation_corps(), anim[0], anim[1], anim[2], pose, joueur.etat_monture())


# ---------------------------------------------------------------- messages reçus

## Position, animation, pose et cheval d'un autre joueur (envoyé en continu, sans garantie :
## seul le plus récent compte).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _etat(p: Vector3, lacet: float, anim: StringName, temps: float, cadence: float, pose: String, monture: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not p.is_finite():
		return
	_distant(id).recevoir(p, lacet, anim, temps, cadence, pose.left(24), monture)


## Son nom, envoyé une fois à chaque nouvel arrivant.
@rpc("any_peer", "call_remote", "reliable")
func _presenter(nom: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	_distant(id).pseudo = Reseau.nettoyer_pseudo(nom)
	_changer_statut(statut)


# ---------------------------------------------------------------- arrivées et départs

func _sur_arrivee(id: int) -> void:
	_distant(id)
	_presenter.rpc_id(id, pseudo)
	print("Réseau : arrivée du joueur ", id)
	if est_hote():
		_changer_statut("Partie ouverte")
	else:
		_changer_statut(statut)


func _sur_depart(id: int) -> void:
	print("Réseau : départ du joueur ", id)
	_retirer(id)
	_changer_statut(statut)


func _sur_connecte() -> void:
	_connexion_depuis = -1.0
	print("Réseau : connecté à ", derniere_adresse)
	_changer_statut("Connecté à " + derniere_adresse)


func _sur_echec() -> void:
	quitter()
	_changer_statut("Connexion impossible à " + derniere_adresse)


func _sur_hote_parti() -> void:
	quitter()
	_changer_statut("L'hôte a fermé la partie")


func _distant(id: int) -> JoueurDistant:
	if not _distants.has(id):
		var d := JoueurDistant.new()
		d.name = "Joueur_%d" % id
		d.pseudo = "…"
		_distants[id] = d
		get_parent().add_child(d)
	return _distants[id]


func _retirer(id: int) -> void:
	if _distants.has(id):
		(_distants[id] as Node).queue_free()
		_distants.erase(id)


func _changer_statut(texte: String) -> void:
	statut = texte
	etat_change.emit()


# ---------------------------------------------------------------- réglages mémorisés

func _charger_reglages() -> void:
	var f := ConfigFile.new()
	if f.load(FICHIER_REGLAGES) == OK:
		pseudo = f.get_value("reseau", "pseudo", "")
		derniere_adresse = f.get_value("reseau", "adresse", "")
	else:
		pseudo = ""


func _sauver_reglages() -> void:
	var f := ConfigFile.new()
	f.set_value("reseau", "pseudo", pseudo)
	f.set_value("reseau", "adresse", derniere_adresse)
	f.save(FICHIER_REGLAGES)
