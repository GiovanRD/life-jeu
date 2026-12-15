class_name TableRegicide
extends Node
## La table de Régicide, partagée par tous les joueurs de la partie LIFE : qui est assis, et la bataille en cours.
##
## L'hôte (ou le joueur seul) décide de tout : les autres lui envoient une demande, il la vérifie, la joue et
## renvoie à chacun sa `vue`. Les cartes des autres et l'ordre de la pioche ne quittent jamais sa machine.
##
## Un joueur qui ferme l'écran pendant une bataille garde sa place : un allié automatique joue pour lui jusqu'à
## son retour. Même chose s'il se déconnecte, ou s'il réfléchit plus de `PATIENCE` secondes.
## Le nœud a le même chemin chez tout le monde (enfant de Demo), comme Reseau.

## Une nouvelle vue est arrivée (voir `vue`).
signal change
## Un joueur réagit : sa place, et le numéro du mot dans `REACTIONS`.
signal reaction(place: int, numero: int)
signal refus(message: String)

const REACTIONS := ["Bravo !", "Aïe…", "À l'aide !", "Courage !", "Merci !", "Oups"]
const NOMS_ALLIES := ["Sire Gauvain", "Dame Iseult", "Baron Roland"]
const ATTENTE_JEU := 1.5            # secondes avant qu'un allié joue
const ATTENTE_RIPOSTE := 1.1
const PATIENCE := 90.0
const PIECES_FIGURE := 2
const PIECES_VICTOIRE := 40

static var instance: TableRegicide

var reseau: Reseau
## Ce que ce joueur voit : {partie, places: [{nom, allie, id, present}], maitre, ma_place, jeu (vue ou {})}.
var vue := {}
var ecran_ouvert := false

# Chez celui qui décide seulement.
var _places: Array[Dictionary] = []
var _jeu: ReglesRegicide
var _partie := 0
var _attente := 0.0
var _reflexion := 0.0
var _reactions := {}                # joueur -> moment de sa dernière réaction

var _invite := false                # en ligne chez quelqu'un d'autre
var _payee := -1                    # dernière partie récompensée ici


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS      # le menu de l'hôte ne doit pas arrêter la bataille des autres
	multiplayer.peer_connected.connect(_sur_arrivee)
	multiplayer.peer_disconnected.connect(_sur_depart)
	_diffuser()


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _en_ligne() -> bool:
	return reseau != null and reseau.en_ligne()


func _autorite() -> bool:
	return not _en_ligne() or multiplayer.is_server()


func _moi() -> int:
	return multiplayer.get_unique_id() if _en_ligne() else 1


# ---------------------------------------------------------------- pour l'écran et la table

func ma_place() -> int:
	return vue.get("ma_place", -1)


func en_bataille() -> bool:
	return not (vue.get("jeu", {}) as Dictionary).is_empty()


## Ce que propose la table quand on s'en approche.
func texte() -> String:
	var assis := (vue.get("places", []) as Array).size()
	if en_bataille():
		if ma_place() >= 0:
			return "Reprendre la partie de Régicide"
		return "Regarder la partie de Régicide" if quelqu_un() else "Jouer à Régicide"
	return "Rejoindre la table de Régicide (%d/%d)" % [assis, ReglesRegicide.PLACES] if assis > 0 else "Jouer à Régicide"


## Vrai si un vrai joueur est devant la table en ce moment.
func quelqu_un() -> bool:
	return (vue.get("places", []) as Array).any(func(p: Dictionary) -> bool: return not p["allie"] and p["present"])


## L'écran s'ouvre ou se ferme.
func regarder(oui: bool) -> void:
	ecran_ouvert = oui
	demander("venir" if oui else "sortir")


## Demande quelque chose à la table : "venir", "sortir", "asseoir", "quitter", "allie", "renvoyer", "commencer",
## "recommencer", "liberer", "agir" (avec l'action) ou "reagir" (avec le numéro du mot).
func demander(quoi: String, detail: Variant = null) -> void:
	if _autorite():
		_traiter(_moi(), quoi, detail)
	else:
		_demande.rpc_id(1, quoi, detail)


# ---------------------------------------------------------------- réseau

@rpc("any_peer", "call_remote", "reliable")
func _demande(quoi: String, detail: Variant) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _en_ligne() and multiplayer.is_server() and multiplayer.get_peers().has(id) and quoi.length() < 16:
		_traiter(id, quoi, detail)


@rpc("authority", "call_remote", "reliable")
func _recevoir(v: Dictionary) -> void:
	if not _autorite() and v.has_all(["partie", "places", "maitre", "ma_place", "jeu"]):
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
	if not _autorite():
		return
	var i := _place_de(id)
	_reactions.erase(id)
	if i < 0:
		return
	if _jeu:
		_places[i]["present"] = false
		_places[i]["id"] = 0           # parti pour de bon : un allié le remplace
	else:
		_places.remove_at(i)
	_nettoyer()
	_diffuser()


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

func _vider() -> void:
	_places.clear()
	_jeu = null
	_reactions.clear()


func _place_de(id: int) -> int:
	for i in _places.size():
		if not _places[i]["allie"] and _places[i]["id"] == id:
			return i
	return -1


func _nom_de(id: int) -> String:
	if id == _moi():
		return reseau.pseudo if reseau else "Voyageur"
	return reseau.pseudo_de(id) if reseau else "Voyageur"


## Celui qui ajoute les alliés et lance la bataille : le premier vrai joueur encore assis.
func _maitre() -> int:
	for p in _places:
		if not p["allie"] and p["present"] and p["id"] > 0:
			return p["id"]
	return 0


func _humains() -> int:
	return _places.filter(func(p: Dictionary) -> bool: return not p["allie"] and p["id"] > 0).size()


## Plus aucun vrai joueur à la table : elle redevient libre.
func _nettoyer() -> void:
	if _humains() == 0:
		_vider()


func _asseoir(id: int) -> void:
	if _place_de(id) >= 0 or _jeu or _places.size() >= ReglesRegicide.PLACES:
		return
	_places.append({"nom": _nom_unique(_nom_de(id)), "allie": false, "id": id, "present": true})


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
				_reflexion = 0.0
			elif not (_jeu and _jeu.finie() and _maitre() == 0):
				_asseoir(id)
			else:
				_vider()
				_asseoir(id)
		"asseoir":
			_asseoir(id)
		"sortir":
			if i < 0:
				return
			if _jeu and not _jeu.finie():
				_places[i]["present"] = false
			else:
				if _jeu:
					_liberer_place(i)
				else:
					_places.remove_at(i)
				_nettoyer()
		"quitter":
			if i < 0:
				return
			if _jeu:
				_liberer_place(i)
			else:
				_places.remove_at(i)
			_nettoyer()
		"allie":
			if not maitre or _jeu or _places.size() >= ReglesRegicide.PLACES:
				return
			for nom: String in NOMS_ALLIES:
				if not _places.any(func(p: Dictionary) -> bool: return p["nom"] == nom):
					_places.append({"nom": nom, "allie": true, "id": 0, "present": true})
					break
		"renvoyer":
			if not maitre or _jeu or not detail is int or detail < 0 or detail >= _places.size() or not _places[detail]["allie"]:
				return
			_places.remove_at(detail)
		"commencer":
			if not maitre or _jeu or _places.is_empty():
				return
			_commencer()
		"recommencer":
			# Les mêmes joueurs, sans ceux qui sont partis.
			if not maitre or _jeu == null or not _jeu.finie():
				return
			_places = _places.filter(func(p: Dictionary) -> bool: return p["allie"] or (p["present"] and p["id"] > 0))
			_jeu = null
		"liberer":
			# Une bataille abandonnée (personne devant la table) ne bloque pas les autres.
			if _jeu == null or _maitre() != 0:
				return
			_vider()
			_asseoir(id)
		"agir":
			if _jeu == null or i < 0:
				return
			var action := _action_propre(detail)
			var message := _jeu.agir(action, i) if not action.is_empty() else "Action inconnue."
			if message != "":
				_refuser(id, message)
				return
			_places[i]["present"] = true
			_apres_action()
		"reagir":
			if i < 0 or not detail is int or detail < 0 or detail >= REACTIONS.size():
				return
			var t := Time.get_ticks_msec()
			if t - int(_reactions.get(id, -10000)) < 700:
				return
			_reactions[id] = t
			_diffuser_reaction(i, detail)
			return
		_:
			return
	_diffuser()


## Ce joueur abandonne sa place pendant la bataille : un allié la reprend.
func _liberer_place(i: int) -> void:
	_places[i]["present"] = false
	_places[i]["id"] = 0


## Ne garde d'une action reçue que ce qui est attendu : cartes entières et connues, joueur entier.
static func _action_propre(detail: Variant) -> Dictionary:
	if not detail is Dictionary or not detail.get("type") is String:
		return {}
	var a := {"type": detail["type"]}
	if detail.has("cartes"):
		if not detail["cartes"] is Array or detail["cartes"].size() > 8:
			return {}
		for c: Variant in detail["cartes"]:
			if not c is int or c < 0 or c > ReglesRegicide.BOUFFON + 1:
				return {}
		a["cartes"] = detail["cartes"].duplicate()
	if detail.has("joueur"):
		if not detail["joueur"] is int:
			return {}
		a["joueur"] = detail["joueur"]
	return a


func _commencer() -> void:
	var noms := PackedStringArray()
	for p in _places:
		noms.append(p["nom"])
	_jeu = ReglesRegicide.new()
	_jeu.commencer(noms)
	_partie = randi() % 1000000000
	_apres_action()


func _apres_action() -> void:
	_attente = ATTENTE_RIPOSTE if _jeu.phase == ReglesRegicide.DEFAUSSER else ATTENTE_JEU
	_reflexion = 0.0


func _process(delta: float) -> void:
	_suivre_role()
	if _jeu == null or _jeu.finie() or not _autorite():
		return
	var p := _places[_jeu.tour]
	if _maitre() == 0:
		return                          # personne devant la table : la bataille attend
	if not p["allie"] and p["present"]:
		_reflexion += delta
		if _reflexion < PATIENCE or _humains() < 2:
			return
		_jeu.journal.append("%s hésite trop longtemps : un allié joue à sa place." % p["nom"])
	else:
		_attente -= delta
		if _attente > 0.0:
			return
	var action := AllieRegicide.action(_jeu, _jeu.tour)
	var message := _jeu.agir(action, _jeu.tour)
	if message != "":
		push_error("Régicide : l'allié a joué un coup refusé (%s)" % message)
		_vider()
	else:
		_apres_action()
		_humeur()
	_diffuser()


## Les alliés réagissent de temps en temps.
func _humeur() -> void:
	var d := _jeu.dernier
	if d.is_empty() or not _places[d["place"]]["allie"] or randf() > 0.45:
		return
	if d.has("vaincu"):
		_diffuser_reaction(d["place"], 0)
	elif d["type"] == "defausser" and d["besoin"] >= 12:
		_diffuser_reaction(d["place"], 1)
	elif int(d.get("pioche", 0)) >= 5:
		_diffuser_reaction(d["place"], 3)


func _diffuser_reaction(place: int, numero: int) -> void:
	reaction.emit(place, numero)
	if _en_ligne() and multiplayer.is_server():
		_recevoir_reaction.rpc(place, numero)


func _vue_de(id: int) -> Dictionary:
	var place := _place_de(id)
	return {"partie": _partie, "places": _places.duplicate(true), "maitre": _maitre(), "ma_place": place,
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
	_recompenser()
	change.emit()


## Quelques pièces pour les figures abattues, une seule fois par bataille, à ceux qui sont restés jusqu'au bout.
func _recompenser() -> void:
	var jeu: Dictionary = vue["jeu"]
	if jeu.is_empty() or ma_place() < 0 or _payee == vue["partie"] or not jeu["phase"] in [ReglesRegicide.GAGNE, ReglesRegicide.PERDU]:
		return
	_payee = vue["partie"]
	Monnaie.gagner(recompense(jeu), "Régicide")


static func recompense(jeu: Dictionary) -> int:
	return int(jeu["vaincus"]) * PIECES_FIGURE + (PIECES_VICTOIRE if jeu["phase"] == ReglesRegicide.GAGNE else 0)
