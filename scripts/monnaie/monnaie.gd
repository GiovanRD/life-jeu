class_name Monnaie
extends Node
## Le porte-monnaie du joueur : des « pièces papillon », gardées d'une partie à l'autre (user://monnaie.cfg).
## C'est une monnaie de jeu : elle se gagne en jouant, ne s'achète jamais avec de l'argent réel et ne se
## change en rien de réel. Chaque joueur a la sienne : rien ne passe par le réseau.
##
## Un seul nœud, créé par Demo. Partout ailleurs : `Monnaie.solde()`, `Monnaie.gagner(50, "capture")`,
## `if Monnaie.depenser(10, "roulette"): …`, et `Monnaie.instance.change` pour suivre le solde.
## Ce que rapporte le jeu est décidé dans `Gains`. Les lieux déjà découverts sont gardés dans le même fichier.
##
## Les lancements automatiques (sans fenêtre, ou pour une capture) ne lisent et n'écrivent aucun fichier,
## sauf si l'essai donne lui-même un autre `fichier` avant d'ajouter le nœud.

## Solde après le mouvement, montant (négatif = dépense), raison (« capture », « roulette »…).
signal change(solde: int, montant: int, raison: String)

const FICHIER := "user://monnaie.cfg"
const DEPART := 200
const MAXIMUM := 9_999_999
const DELAI_SAUVEGARDE := 2.0

static var instance: Monnaie

## Emplacement de la sauvegarde (les essais en utilisent un autre, pour ne pas toucher au vrai solde ;
## "" = rien n'est gardé).
var fichier := FICHIER
var _solde := DEPART
var _lieux := PackedStringArray()      # identifiants des lieux découverts
var _a_sauver := -1.0


## Vrai pour un lancement de vérification (tester.ps1, GitHub, capture d'écran) : il ne doit pas toucher aux
## sauvegardes du joueur.
static func lancement_automatique() -> bool:
	return DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has("--capture")


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	if fichier == FICHIER and Monnaie.lancement_automatique():
		fichier = ""
	var f := ConfigFile.new()
	if fichier != "" and f.load(fichier) == OK:
		_solde = clampi(int(f.get_value("monnaie", "solde", DEPART)), 0, MAXIMUM)
		for id: Variant in f.get_value("decouvertes", "lieux", PackedStringArray()):
			_lieux.append(str(id))


func _exit_tree() -> void:
	_sauver_si_besoin()
	if instance == self:
		instance = null


## Sur téléphone, l'application peut être fermée sans prévenir dès qu'elle passe en arrière-plan.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_PAUSED or quoi == NOTIFICATION_WM_CLOSE_REQUEST \
			or quoi == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_sauver_si_besoin()


func _process(delta: float) -> void:
	if _a_sauver >= 0.0:
		_a_sauver -= delta
		if _a_sauver < 0.0:
			_sauver()


static func solde() -> int:
	return instance._solde if instance else 0


static func gagner(montant: int, raison := "") -> void:
	if instance and montant > 0:
		instance._bouger(montant, raison)


## Vrai si la somme a été payée ; faux (et rien n'est pris) si le joueur n'a pas assez.
static func depenser(montant: int, raison := "") -> bool:
	if instance == null or montant <= 0 or instance._solde < montant:
		return false
	instance._bouger(-montant, raison)
	return true


static func lieu_connu(id: String) -> bool:
	return instance != null and instance._lieux.has(id)


## Retient qu'un lieu a été visité ; vrai la première fois seulement.
static func decouvrir(id: String) -> bool:
	if instance == null or id == "" or instance._lieux.has(id):
		return false
	instance._lieux.append(id)
	instance._programmer()
	return true


func _bouger(montant: int, raison: String) -> void:
	_solde = clampi(_solde + montant, 0, MAXIMUM)
	_programmer()
	change.emit(_solde, montant, raison)


## Des gains coup sur coup ne repoussent pas la sauvegarde : elle a lieu au plus tard après le délai.
func _programmer() -> void:
	if _a_sauver < 0.0:
		_a_sauver = DELAI_SAUVEGARDE


func _sauver_si_besoin() -> void:
	if _a_sauver >= 0.0:
		_sauver()


func _sauver() -> void:
	_a_sauver = -1.0
	if fichier == "":
		return
	var f := ConfigFile.new()
	f.load(fichier)
	f.set_value("monnaie", "solde", _solde)
	f.set_value("decouvertes", "lieux", _lieux)
	f.save(fichier)
