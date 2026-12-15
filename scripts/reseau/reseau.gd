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
## Par Internet : `heberger_en_ligne()` ouvre la partie sur le relais LIFE (serveur_relais/relais.py, sur la
## machine Google Cloud), qui donne un code de 5 lettres ; les amis font `rejoindre_code(code)`.
## Personne n'a de port à ouvrir. L'hôte reste celui qui décide, le relais ne fait que transmettre.
##
## Lancement direct (tests) : « -- --heberger » ou « -- --rejoindre 192.168.1.20 », et « --pseudo Nom » ;
## « --relais adresse[:port] » remplace l'adresse du relais (« --relais 127.0.0.1 » pour un relais local).

signal etat_change

## Adresse du relais LIFE sur Internet (machine Google Cloud « mephisto »), et son port TCP.
const SERVEUR_RELAIS := "34.58.36.40"
const PORT_RELAIS := 7778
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
var dernier_code := ""
## Texte d'état lisible (« Partie ouverte », « Connexion… », message d'erreur…).
var statut := "Hors ligne"

var _distants := {}          # id réseau -> JoueurDistant
var _attente_envoi := 0.0
var _connexion_depuis := -1.0
## Connexion au relais en cours de suivi (pour annoncer le code, ou une erreur du serveur).
var _relais_suivi: PairRelais


func _ready() -> void:
	# Le menu « Jouer à plusieurs » met le jeu en pause : la connexion doit être suivie quand même
	# (sinon le code de la partie en ligne n'apparaît jamais).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_charger_reglages()
	multiplayer.peer_connected.connect(_sur_arrivee)
	multiplayer.peer_disconnected.connect(_sur_depart)
	multiplayer.connected_to_server.connect(_sur_connecte)
	multiplayer.connection_failed.connect(_sur_echec)
	multiplayer.server_disconnected.connect(_sur_hote_parti)
	if joueur:
		joueur.personnage_change.connect(func(id: String) -> void:
			if en_ligne():
				_personnage.rpc(id))


static func nettoyer_pseudo(texte: String) -> String:
	var t := texte.strip_edges().replace("\n", " ").left(LONGUEUR_PSEUDO)
	return t if t != "" else "Voyageur"


func en_ligne() -> bool:
	return Reseau.pair_connecte(multiplayer.multiplayer_peer)


## Vrai si `pair` est une vraie connexion réseau ouverte (réseau local ENet ou relais Internet).
static func pair_connecte(pair: MultiplayerPeer) -> bool:
	return (pair is ENetMultiplayerPeer or pair is PairRelais) \
			and pair.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Code de la partie en ligne (vide si on joue en réseau local ou hors ligne).
func code_partie() -> String:
	var pair := multiplayer.multiplayer_peer as PairRelais
	return pair.code if pair and pair.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED else ""


## Ouvre une partie par Internet : le relais renvoie un code à donner aux amis.
func heberger_en_ligne() -> Error:
	quitter()
	var pair := PairRelais.new()
	var r := _adresse_relais()
	var erreur := pair.heberger(r[0], r[1])
	if erreur != OK:
		_changer_statut("Serveur en ligne introuvable")
		return erreur
	multiplayer.multiplayer_peer = pair
	_relais_suivi = pair
	_connexion_depuis = 0.0
	_sauver_reglages()
	_changer_statut("Ouverture de la partie en ligne…")
	return OK


## Rejoint par Internet la partie dont on a reçu le code.
func rejoindre_code(code: String) -> Error:
	quitter()
	code = code.strip_edges().to_upper().replace(" ", "")
	if code.length() < 4:
		_changer_statut("Entre le code de la partie (5 lettres)")
		return ERR_INVALID_PARAMETER
	dernier_code = code
	var pair := PairRelais.new()
	var r := _adresse_relais()
	var erreur := pair.rejoindre(r[0], r[1], code)
	if erreur != OK:
		_changer_statut("Serveur en ligne introuvable")
		return erreur
	multiplayer.multiplayer_peer = pair
	_relais_suivi = pair
	_connexion_depuis = 0.0
	_sauver_reglages()
	_changer_statut("Connexion à la partie %s…" % code)
	return OK


func _adresse_relais() -> Array:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--relais")
	var texte := args[i + 1] if i >= 0 and i + 1 < args.size() else SERVEUR_RELAIS
	var morceaux := texte.split(":")
	return [morceaux[0], int(morceaux[1]) if morceaux.size() > 1 else PORT_RELAIS]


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


## Le nom d'un autre joueur de la partie (celui de la table de Régicide, par exemple).
func pseudo_de(id: int) -> String:
	var d := _distants.get(id) as JoueurDistant
	return d.pseudo if d and d.pseudo != "…" else "Voyageur"


## Position de chaque joueur de la partie (soi compris), par identifiant réseau. Un joueur dont on n'a
## encore reçu aucune position (il reste invisible jusque-là) n'y figure pas : il n'est pas à l'origine.
func positions_joueurs() -> Dictionary:
	var p := {}
	if joueur:
		p[multiplayer.get_unique_id() if en_ligne() else 1] = joueur.global_position
	if en_ligne():
		for id in _distants:
			var d := _distants[id] as JoueurDistant
			if is_instance_valid(d) and d.is_inside_tree() and d.visible:
				p[id] = d.global_position
	return p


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
	_relais_suivi = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer or multiplayer.multiplayer_peer is PairRelais:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in _distants.keys():
		_retirer(id)
	_changer_statut("Hors ligne")


func _physics_process(delta: float) -> void:
	if _relais_suivi and _suivre_relais():
		return
	if en_connexion():
		_connexion_depuis += delta
		if _connexion_depuis > DELAI_CONNEXION + 1.0:
			var par_relais := _relais_suivi != null
			quitter()
			_changer_statut("Le serveur en ligne ne répond pas" if par_relais \
					else "Pas de réponse de %s (même réseau ? pare-feu ?)" % derniere_adresse)
		return
	if not en_ligne() or joueur == null or get_tree().paused:
		return
	_attente_envoi += delta
	if _attente_envoi < 1.0 / ENVOIS_PAR_SECONDE:
		return
	_attente_envoi = 0.0
	var anim := joueur.etat_animation()
	var pose := joueur.pose if joueur.pose != "__retour" else ""
	_etat.rpc(joueur.global_position, joueur.orientation_corps(), anim[0], anim[1], anim[2], pose, joueur.etat_monture())


## Suit la connexion au relais : code reçu (hôte), erreur du serveur, connexion perdue.
## Renvoie vrai si la connexion vient de se terminer.
func _suivre_relais() -> bool:
	var pair := _relais_suivi
	if multiplayer.multiplayer_peer != pair:
		_relais_suivi = null
		return false
	var etat := pair.get_connection_status()
	if etat == MultiplayerPeer.CONNECTION_DISCONNECTED:
		var message := pair.message_erreur if pair.message_erreur != "" else "Connexion perdue"
		quitter()
		_changer_statut(message)
		return true
	if etat == MultiplayerPeer.CONNECTION_CONNECTED and pair._is_server() and en_connexion():
		_connexion_depuis = -1.0
		print("Réseau : partie en ligne ouverte, code ", pair.code)
		_changer_statut("Partie en ligne ouverte")
	return false


# ---------------------------------------------------------------- messages reçus

## Position, animation, pose et cheval d'un autre joueur (envoyé en continu, sans garantie :
## seul le plus récent compte).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _etat(p: Vector3, lacet: float, anim: StringName, temps: float, cadence: float, pose: String, monture: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	# (Un paquet en retard d'un joueur parti ne doit pas faire réapparaître son personnage.)
	if not _pair_connu(id) or not p.is_finite() or p.length() > 100000.0 or not is_finite(lacet) \
			or not is_finite(temps) or not is_finite(cadence) or String(anim).length() > 64:
		return
	_distant(id).recevoir(p, lacet, anim, clampf(temps, 0.0, 600.0), cadence, pose.left(24),
			monture if monture.size() <= 6 else [])


## Son nom, envoyé une fois à chaque nouvel arrivant.
@rpc("any_peer", "call_remote", "reliable")
func _presenter(nom: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not _pair_connu(id):
		return
	_distant(id).pseudo = Reseau.nettoyer_pseudo(nom)
	_changer_statut(statut)


## Le personnage qu'il joue, envoyé à chaque nouvel arrivant et à chaque changement.
@rpc("any_peer", "call_remote", "reliable")
func _personnage(id_personnage: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _pair_connu(id):
		_distant(id).changer_personnage(Personnages.valider(id_personnage.left(24)))


# ---------------------------------------------------------------- arrivées et départs

func _sur_arrivee(id: int) -> void:
	_distant(id)
	_presenter.rpc_id(id, pseudo)
	if joueur:
		_personnage.rpc_id(id, joueur.personnage_id)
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
	var code := code_partie()
	print("Réseau : connecté à ", code if code != "" else derniere_adresse)
	_changer_statut("Connecté à la partie " + code if code != "" else "Connecté à " + derniere_adresse)


func _sur_echec() -> void:
	var message := _message_relais()
	quitter()
	_changer_statut(message if message != "" else "Connexion impossible à " + derniere_adresse)


func _sur_hote_parti() -> void:
	var message := _message_relais()
	quitter()
	_changer_statut(message if message != "" and message != "Connexion perdue" else "L'hôte a fermé la partie")


## Message d'erreur du relais (« Aucune partie avec le code … »), vide hors relais.
func _message_relais() -> String:
	var pair := multiplayer.multiplayer_peer as PairRelais
	return pair.message_erreur if pair else ""


func _pair_connu(id: int) -> bool:
	return en_ligne() and id > 0 and (_distants.has(id) or multiplayer.get_peers().has(id))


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
		dernier_code = f.get_value("reseau", "code", "")
	else:
		pseudo = ""


func _sauver_reglages() -> void:
	var f := ConfigFile.new()
	f.set_value("reseau", "pseudo", pseudo)
	f.set_value("reseau", "adresse", derniere_adresse)
	f.set_value("reseau", "code", dernier_code)
	f.save(FICHIER_REGLAGES)
