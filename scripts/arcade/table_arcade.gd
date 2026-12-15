class_name TableArcade
extends Node
## Une table de la salle d'arcade : qui est assis, et la partie en cours. Il y en a une par jeu, partagée par tous
## les joueurs de la partie LIFE (enfants de Demo, même chemin chez tout le monde), et l'écran en crée une petite,
## rien qu'à lui, pour jouer seul ou contre l'ordinateur (`reseau` vide).
##
## L'hôte décide de tout : les autres lui envoient une demande, il la vérifie, la joue et renvoie à chacun sa
## `vue`. Les secrets des autres ne quittent jamais sa machine. Les règles sont dans un ReglesArcade.

## Une nouvelle vue est arrivée (voir `vue`).
signal change
signal reaction(place: int, numero: int)
signal refus(message: String)

const REACTIONS := ["Bien joué !", "Oh non…", "Bonne chance !", "Revanche ?", "Haha !", "Merci !"]
const NIVEAUX := ["", "facile", "moyen", "difficile"]
const ATTENTE_BOT := 0.9
## Un joueur qui a fermé son écran en pleine partie a ce temps pour revenir.
const ABSENCE := 45.0
const TAILLE_DEMANDE := 24000

## Les tables partagées : identifiant du jeu -> table.
static var tables := {}

var jeu_id := ""
var reseau: Reseau
## Ce que ce joueur voit : {partie, places: [{nom, niveau, id, present}], maitre, ma_place, options, jeu}.
var vue := {}
var ecran_ouvert := false

# Chez celui qui décide seulement.
var _places: Array[Dictionary] = []
var _jeu: ReglesArcade
var _partie := 0
var _options := {}
var _attente := 0.0
var _reflexion := {}                # place -> secondes
var _absence := {}                  # place -> secondes
var _reactions := {}
var _penseur: ReglesArcade          # la copie sur laquelle un automate réfléchit
var _pense := {}                    # {place, action} une fois la réflexion finie
var _tache := -1
var _cle_tache := ""

var _invite := false
var _payee := -1


static func creer(id: String, lien: Reseau = null) -> TableArcade:
	var t := TableArcade.new()
	t.name = "Table_" + id
	t.jeu_id = id
	t.reseau = lien
	return t


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # le menu de l'hôte n'arrête pas la partie des autres
	if reseau:
		tables[jeu_id] = self
		multiplayer.peer_connected.connect(_sur_arrivee)
		multiplayer.peer_disconnected.connect(_sur_depart)
	_options_par_defaut()
	_diffuser()


func _exit_tree() -> void:
	_attendre_tache()
	if tables.get(jeu_id) == self:
		tables.erase(jeu_id)


func fiche() -> Dictionary:
	return CatalogueArcade.JEUX[jeu_id]


func _en_ligne() -> bool:
	return reseau != null and reseau.en_ligne()


func _autorite() -> bool:
	return not _en_ligne() or multiplayer.is_server()


func _moi() -> int:
	return multiplayer.get_unique_id() if _en_ligne() else 1


# ---------------------------------------------------------------- pour l'écran et la borne

func ma_place() -> int:
	return vue.get("ma_place", -1)


func places() -> Array:
	return vue.get("places", [])


func en_partie() -> bool:
	return not (vue.get("jeu", {}) as Dictionary).is_empty()


## Vrai si un vrai joueur est devant la table en ce moment.
func quelqu_un() -> bool:
	return places().any(func(p: Dictionary) -> bool: return p["niveau"] == 0 and p["present"])


func regarder(oui: bool) -> void:
	if oui == ecran_ouvert:
		return
	ecran_ouvert = oui
	demander("venir" if oui else "sortir")


## Demande quelque chose à la table : "venir", "sortir", "asseoir", "quitter", "bot" (niveau 1 à 3), "renvoyer" (place),
## "option" ([nom, valeur]), "commencer", "recommencer", "liberer", "agir" (action) ou "reagir" (numéro du mot).
func demander(quoi: String, detail: Variant = null) -> void:
	if _autorite():
		_traiter(_moi(), quoi, detail)
	else:
		_demande.rpc_id(1, quoi, detail)


# ---------------------------------------------------------------- réseau

@rpc("any_peer", "call_remote", "reliable")
func _demande(quoi: String, detail: Variant) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _en_ligne() and multiplayer.is_server() and multiplayer.get_peers().has(id) and quoi.length() < 16 \
			and (not (detail is Array or detail is Dictionary or detail is String) or var_to_bytes(detail).size() < TAILLE_DEMANDE):
		_traiter(id, quoi, detail)


@rpc("authority", "call_remote", "reliable")
func _recevoir(v: Dictionary) -> void:
	if not _autorite() and v.has_all(["partie", "places", "maitre", "ma_place", "options", "jeu"]):
		_montrer(v)


@rpc("authority", "call_remote", "reliable")
func _recevoir_reaction(place: int, numero: int) -> void:
	if numero >= 0 and numero < REACTIONS.size():
		reaction.emit(place, numero)


@rpc("authority", "call_remote", "reliable")
func _recevoir_refus(message: String) -> void:
	refus.emit(message.left(120))


func _refuser(id: int, message: String) -> void:
	if id == _moi():
		refus.emit(message)
	elif _en_ligne() and multiplayer.get_peers().has(id):
		_recevoir_refus.rpc_id(id, message)


func _sur_arrivee(id: int) -> void:
	if _en_ligne() and multiplayer.is_server():
		_recevoir.rpc_id(id, _vue_de(id))


func _sur_depart(id: int) -> void:
	_reactions.erase(id)
	if _autorite() and _place_de(id) >= 0:
		_traiter(id, "quitter", null)


## Passer d'une partie à l'autre change celui qui décide : l'invité oublie sa table, puis reçoit celle de l'hôte.
func _suivre_role() -> void:
	var invite := _en_ligne() and not multiplayer.is_server()
	if invite == _invite:
		return
	_invite = invite
	_vider()
	if invite:
		if ecran_ouvert:
			demander("venir")
	else:
		if ecran_ouvert:
			_traiter(_moi(), "venir", null)
		_diffuser()


# ---------------------------------------------------------------- chez celui qui décide

func _options_par_defaut() -> void:
	_options = {}
	for nom: String in fiche().get("options", {}):
		_options[nom] = fiche()["options"][nom]["defaut"]


func _vider() -> void:
	_places.clear()
	_jeu = null
	_reactions.clear()
	_absence.clear()
	_reflexion.clear()


func _place_de(id: int) -> int:
	for i in _places.size():
		if _places[i]["niveau"] == 0 and _places[i]["id"] == id:
			return i
	return -1


func _nom_de(id: int) -> String:
	if reseau == null:
		return "Vous"
	return reseau.pseudo if id == _moi() else reseau.pseudo_de(id)


## Celui qui règle et lance la partie : le premier vrai joueur encore assis.
func _maitre() -> int:
	for p in _places:
		if p["niveau"] == 0 and p["present"] and p["id"] > 0:
			return p["id"]
	return 0


func _nettoyer() -> void:
	if not _places.any(func(p: Dictionary) -> bool: return p["niveau"] == 0 and p["id"] > 0):
		_vider()


func _asseoir(id: int) -> void:
	if _place_de(id) >= 0 or _jeu or _places.size() >= int(fiche()["max"]):
		return
	_places.append({"nom": _nom_unique(_nom_de(id)), "niveau": 0, "id": id, "present": true})


func _nom_unique(nom: String) -> String:
	var essai := nom
	var n := 2
	while _places.any(func(p: Dictionary) -> bool: return p["nom"] == essai):
		essai = "%s %d" % [nom, n]
		n += 1
	return essai


func _traiter(id: int, quoi: String, detail: Variant) -> void:
	var i := _place_de(id)
	var maitre := i >= 0 and _maitre() == id
	match quoi:
		"venir":
			if i >= 0:
				_places[i]["present"] = true
				_absence.erase(i)
			else:
				if _jeu and _jeu.termine and _maitre() == 0:
					_vider()
				_asseoir(id)
		"asseoir":
			_asseoir(id)
		"sortir":
			if i < 0:
				return
			_places[i]["present"] = false
			if _jeu == null:
				_places.remove_at(i)
			elif _jeu.termine:
				_places[i]["id"] = 0
			_nettoyer()
		"quitter":
			if i < 0:
				return
			_partir(i)
		"bot":
			if not maitre or _jeu or _places.size() >= int(fiche()["max"]) or not fiche()["bots"] or not detail is int or detail < 1 or detail > 3:
				return
			_places.append({"nom": _nom_unique("Méphisto"), "niveau": detail, "id": 0, "present": true})
		"renvoyer":
			if not maitre or _jeu or not detail is int or detail < 0 or detail >= _places.size() or _places[detail]["niveau"] == 0:
				return
			_places.remove_at(detail)
		"option":
			if not maitre or _jeu or not detail is Array or detail.size() != 2 or not detail[0] is String:
				return
			var o: Dictionary = fiche().get("options", {}).get(detail[0], {})
			if o.is_empty() or not o["choix"].any(func(c: Array) -> bool: return typeof(c[0]) == typeof(detail[1]) and c[0] == detail[1]):
				return
			_options[detail[0]] = detail[1]
		"commencer":
			if not maitre or _jeu or _places.size() < int(fiche()["min"]):
				return
			_commencer()
		"recommencer":
			if not maitre or _jeu == null or not _jeu.termine:
				return
			_places = _places.filter(func(p: Dictionary) -> bool: return p["niveau"] > 0 or (p["present"] and p["id"] > 0))
			_jeu = null
			if _places.size() >= int(fiche()["min"]):
				_commencer()
		"liberer":
			# Une partie abandonnée (personne devant la table) ne bloque pas les autres.
			if _jeu == null or _maitre() != 0:
				return
			_vider()
			_asseoir(id)
		"agir":
			if _jeu == null or _jeu.termine or i < 0 or not detail is Dictionary or not detail.get("type") is String:
				return
			var message := _jeu.agir(detail, i)
			if message != "":
				_refuser(id, message)
				return
			_apres_action()
		"reagir":
			if i < 0 or not detail is int or detail < 0 or detail >= REACTIONS.size():
				return
			var t := Time.get_ticks_msec()
			if t - int(_reactions.get(id, -10000)) < 700:
				return
			_reactions[id] = t
			reaction.emit(i, detail)
			if _en_ligne() and multiplayer.is_server():
				_recevoir_reaction.rpc(i, detail)
			return
		_:
			return
	_diffuser()


## Ce joueur ne reviendra pas : la partie en tient compte (à deux, l'autre gagne).
func _partir(i: int) -> void:
	_absence.erase(i)
	if _jeu == null:
		_places.remove_at(i)
	else:
		_places[i]["present"] = false
		_places[i]["id"] = 0
		if not _jeu.termine:
			_jeu.abandonner(i)
			_apres_action()
	_nettoyer()


func _commencer() -> void:
	var niveaux: Array[int] = []
	for p in _places:
		niveaux.append(p["niveau"])
	_absence.clear()
	_jeu = (load(fiche()["regles"]) as GDScript).new()
	_jeu.commencer(_places.size(), _options.duplicate(), niveaux)
	_partie = randi() % 1000000000 + 1
	_apres_action()


func _apres_action() -> void:
	_attente = ATTENTE_BOT
	_reflexion.clear()


func _process(delta: float) -> void:
	_suivre_role()
	if _jeu == null or _jeu.termine or not _autorite():
		return
	if _maitre() == 0 and not _places.any(func(p: Dictionary) -> bool: return p["niveau"] == 0 and p["id"] > 0):
		return
	var bouge := _jeu.avancer(delta)
	# Les absents, et ceux qui réfléchissent trop longtemps quand un autre joueur attend.
	var humains := _places.filter(func(p: Dictionary) -> bool: return p["niveau"] == 0 and p["id"] > 0).size()
	var attendus := _jeu.attendus()
	for i in _places.size():
		var p := _places[i]
		if p["niveau"] > 0 or p["id"] == 0 or _jeu.termine:
			continue
		if not p["present"]:
			_absence[i] = float(_absence.get(i, 0.0)) + delta
			if _absence[i] > ABSENCE and humains > 1:
				_partir(i)
				_diffuser()
				return
		elif humains > 1 and attendus.has(i):
			_reflexion[i] = float(_reflexion.get(i, 0.0)) + delta
			if _reflexion[i] > _jeu.patience():
				_jeu.abandonner(i)
				_jeu.raison = "temps"
				bouge = true
	if not _jeu.termine:
		bouge = _faire_jouer_automate(delta) or bouge
	if bouge and _jeu:
		_diffuser()


## Un automate réfléchit dans un autre fil, sur une copie de la partie, puis son coup est joué comme les autres.
func _faire_jouer_automate(delta: float) -> bool:
	_attente -= delta
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return false
		_attendre_tache()
	if not _pense.is_empty():
		if _cle_tache != "%d:%d" % [_partie, _jeu.seq]:
			_pense = {}                 # la partie a avancé pendant ce temps : on recommence
		elif _attente > 0.0:
			return false
		else:
			var message := _jeu.agir(_pense["action"], _pense["place"])
			if message != "":
				push_error("%s : coup d'automate refusé (%s)" % [jeu_id, message])
				_jeu.abandonner(_pense["place"])
			_pense = {}
			_apres_action()
			return true
	for i in _jeu.attendus():
		if _places[i]["niveau"] > 0:
			_cle_tache = "%d:%d" % [_partie, _jeu.seq]
			_penseur = _jeu.copier()
			_tache = WorkerThreadPool.add_task(_reflechir.bind(_penseur, i, int(_places[i]["niveau"])))
			break
	return false


func _reflechir(copie: ReglesArcade, place: int, niveau: int) -> void:
	var action := copie.bot(place, niveau)
	_pense = {"place": place, "action": action}


func _attendre_tache() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_penseur = null


func _vue_de(id: int) -> Dictionary:
	var place := _place_de(id)
	return {"partie": _partie, "places": _places.duplicate(true), "maitre": _maitre(), "ma_place": place, "options": _options.duplicate(),
			"jeu": _jeu.vue(place) if _jeu else {}}


func _diffuser() -> void:
	if not _autorite():
		return
	_montrer(_vue_de(_moi()))
	if _en_ligne():
		for id in multiplayer.get_peers():
			_recevoir.rpc_id(id, _vue_de(id))


func _montrer(v: Dictionary) -> void:
	vue = v
	var jeu: Dictionary = v["jeu"]
	# Les pièces, une seule fois par partie.
	if not jeu.is_empty() and jeu.get("fini", false) and ma_place() >= 0 and _payee != v["partie"]:
		_payee = v["partie"]
		Monnaie.gagner(clampi(int(jeu.get("gain", 0)), 0, 100), fiche()["titre"])
	change.emit()
