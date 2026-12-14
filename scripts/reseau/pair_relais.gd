class_name PairRelais
extends MultiplayerPeerExtension
## Connexion au relais LIFE (serveur_relais/relais.py) : jouer par Internet avec un code de partie,
## sans ouvrir de port sur sa box. Pour Godot, c'est un « pair réseau » comme ENet : l'hôte reste le
## serveur (identifiant 1) et les invités ne parlent qu'à lui (le relais intégré de Godot fait le reste).
##
## Tout passe par une seule connexion TCP vers le relais ; voir le protocole en tête de relais.py.

const VERSION := 1
const TAILLE_MAX := 64 * 1024
const PING_TOUTES := 5.0
const DELAI_CONNEXION := 10.0

enum { HEBERGER = 1, REJOINDRE = 2, ENVOI = 3, RECU = 4, ARRIVEE = 5, DEPART = 6, FERMEE = 7, EXPULSER = 8, PING = 9, PRET = 0x10, ERREUR = 0x11 }

## Code de la partie (donné par le relais à l'hôte, ou celui qu'on a rejoint).
var code := ""
## Dernier message d'erreur du relais (« Aucune partie avec le code … »), vide sinon.
var message_erreur := ""

var _tcp := StreamPeerTCP.new()
var _hote := false
var _id := 0
var _statut := MultiplayerPeer.CONNECTION_DISCONNECTED
var _demande := PackedByteArray()     # message HEBERGER / REJOINDRE à envoyer dès la connexion
var _demande_envoyee := false
var _recu := PackedByteArray()
var _paquets: Array[Array] = []       # [source, canal, mode, données]
var _pairs := {}                      # id -> true
var _cible := 0
var _canal := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refuse := false
var _dernier_ping := 0
var _debut := 0


## Ouvre une partie sur le relais (on en est l'hôte). Le code arrive ensuite dans `code`.
func heberger(adresse: String, port: int) -> Error:
	_hote = true
	_id = 1
	_demande = PackedByteArray([HEBERGER, VERSION])
	return _connecter(adresse, port)


## Rejoint la partie `code_partie` sur le relais.
func rejoindre(adresse: String, port: int, code_partie: String) -> Error:
	_hote = false
	_id = randi_range(2, 0x7FFFFFFE)
	code = code_partie.strip_edges().to_upper()
	var b := StreamPeerBuffer.new()
	b.put_u8(REJOINDRE)
	b.put_u8(VERSION)
	b.put_32(_id)
	b.put_data(code.to_ascii_buffer())
	_demande = b.data_array
	return _connecter(adresse, port)


func _connecter(adresse: String, port: int) -> Error:
	var e := _tcp.connect_to_host(adresse, port)
	if e != OK:
		return e
	_statut = MultiplayerPeer.CONNECTION_CONNECTING
	_debut = Time.get_ticks_msec()
	return OK


# ---------------------------------------------------------------- interface MultiplayerPeer

func _poll() -> void:
	if _statut == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_tcp.poll()
	var etat := _tcp.get_status()
	if etat == StreamPeerTCP.STATUS_ERROR or etat == StreamPeerTCP.STATUS_NONE:
		if message_erreur == "":
			message_erreur = "Serveur injoignable" if _statut == MultiplayerPeer.CONNECTION_CONNECTING else "Connexion perdue"
		_perdu()
		return
	if etat == StreamPeerTCP.STATUS_CONNECTING:
		if Time.get_ticks_msec() - _debut > DELAI_CONNEXION * 1000:
			message_erreur = "Le serveur ne répond pas"
			_perdu()
		return
	if not _demande_envoyee:
		_demande_envoyee = true
		_tcp.set_no_delay(true)          # petits messages fréquents : pas d'attente de regroupement
		_ecrire(_demande)
	var n := _tcp.get_available_bytes()
	if n > 0:
		var r := _tcp.get_data(n)
		if r[0] == OK:
			_recu.append_array(r[1])
	_lire_messages()
	if _statut == MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec() - _debut > DELAI_CONNEXION * 1000:
		message_erreur = "Le serveur ne répond pas"
		_perdu()
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - _dernier_ping > PING_TOUTES * 1000:
		_dernier_ping = maintenant
		_ecrire(PackedByteArray([PING]))


func _lire_messages() -> void:
	while _recu.size() >= 4:
		var taille := _recu.decode_u32(0)
		if taille < 1 or taille > TAILLE_MAX + 16:
			message_erreur = "Réponse invalide du serveur"
			_perdu()
			return
		if _recu.size() < 4 + taille:
			return
		var m := _recu.slice(4, 4 + taille)
		_recu = _recu.slice(4 + taille)
		_traiter(m)
		if _statut == MultiplayerPeer.CONNECTION_DISCONNECTED:
			return


func _traiter(m: PackedByteArray) -> void:
	match m[0]:
		RECU:
			if m.size() >= 7 and _statut == MultiplayerPeer.CONNECTION_CONNECTED:
				var source := m.decode_s32(1)
				if _hote and not _pairs.has(source):
					return
				_paquets.append([source, m[5], m[6], m.slice(7)])
		PRET:
			code = m.slice(1).get_string_from_ascii()
			_statut = MultiplayerPeer.CONNECTION_CONNECTED
			if not _hote:
				_pairs[1] = true
				peer_connected.emit(1)
		ERREUR:
			message_erreur = m.slice(1).get_string_from_utf8()
			_perdu()
		ARRIVEE:
			if _hote and m.size() >= 5:
				var id := m.decode_s32(1)
				if _refuse:
					_expulser(id)
				elif id > 1 and not _pairs.has(id):
					_pairs[id] = true
					peer_connected.emit(id)
		DEPART:
			if _hote and m.size() >= 5:
				var id := m.decode_s32(1)
				if _pairs.erase(id):
					peer_disconnected.emit(id)
		FERMEE:
			message_erreur = "L'hôte a fermé la partie"
			_perdu()


func _perdu() -> void:
	var avant := _statut
	_statut = MultiplayerPeer.CONNECTION_DISCONNECTED
	_tcp.disconnect_from_host()
	_paquets.clear()
	if avant == MultiplayerPeer.CONNECTION_CONNECTED:
		for id in _pairs.keys():
			peer_disconnected.emit(id)
	_pairs.clear()


func _ecrire(contenu: PackedByteArray) -> void:
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var tete := PackedByteArray()
	tete.resize(4)
	tete.encode_u32(0, contenu.size())
	_tcp.put_data(tete + contenu)


func _expulser(id: int) -> void:
	var b := PackedByteArray([EXPULSER, 0, 0, 0, 0])
	b.encode_s32(1, id)
	_ecrire(b)


func _put_packet_script(donnees: PackedByteArray) -> Error:
	if _statut != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	if donnees.size() > TAILLE_MAX:
		return ERR_OUT_OF_MEMORY
	var tete := PackedByteArray([ENVOI, 0, 0, 0, 0, _canal, _mode])
	tete.encode_s32(1, _cible if _hote else 1)
	_ecrire(tete + donnees)
	return OK


func _get_available_packet_count() -> int:
	return _paquets.size()


func _get_packet_script() -> PackedByteArray:
	if _paquets.is_empty():
		return PackedByteArray()
	return _paquets.pop_front()[3]


func _get_packet_peer() -> int:
	return _paquets[0][0] if not _paquets.is_empty() else 0


func _get_packet_channel() -> int:
	return _paquets[0][1] if not _paquets.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _paquets[0][2] if not _paquets.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return TAILLE_MAX


func _set_transfer_channel(canal: int) -> void:
	_canal = clampi(canal, 0, 255)


func _get_transfer_channel() -> int:
	return _canal


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_target_peer(pair: int) -> void:
	_cible = pair


func _is_server() -> bool:
	return _hote


func _is_server_relay_supported() -> bool:
	return true


func _get_unique_id() -> int:
	return _id


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _statut


func _set_refuse_new_connections(oui: bool) -> void:
	_refuse = oui


func _is_refusing_new_connections() -> bool:
	return _refuse


func _disconnect_peer(pair: int, _force: bool) -> void:
	if _hote and _pairs.erase(pair):
		_expulser(pair)
		peer_disconnected.emit(pair)


func _close() -> void:
	_statut = MultiplayerPeer.CONNECTION_DISCONNECTED
	_tcp.disconnect_from_host()
	_paquets.clear()
	_pairs.clear()
