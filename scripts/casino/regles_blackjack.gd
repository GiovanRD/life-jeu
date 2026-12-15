class_name ReglesBlackjack
extends RefCounted
## Les règles du blackjack, sans aucun affichage ni argent : cartes, mains, choix permis et paiements.
## L'écran paie les mises (voir TourCasino) avant d'appeler `distribuer`, `doubler`, `partager` ou `assurer`.
##
## Sabot de six jeux, remélangé aux trois quarts. Le croupier tire jusqu'à 17 et reste à tous les 17. Blackjack
## payé 3 pour 2. On double sur deux cartes, même après un partage. On partage deux cartes de même valeur,
## jusqu'à trois mains ; des as partagés ne reçoivent qu'une carte chacun. L'assurance coûte une demi-mise et
## paie 2 pour 1 si le croupier a un blackjack.

enum Phase { MISE, ASSURANCE, JOUEUR, FINI }

const JEUX := 6
const MAINS_MAX := 3
## Les mises sont paires : un blackjack (3 pour 2) et une assurance (la moitié) tombent toujours juste.
const JETONS: Array[int] = [10, 20, 50, 100]
const MISE_MAX := 500
const RANGS: Array[String] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


class Main:
	extends RefCounted
	var cartes: Array[int] = []
	var mise := 0
	var doublee := false
	var partagee := false
	var finie := false

	func total() -> int:
		return ReglesBlackjack.valeur(cartes)

	func blackjack() -> bool:
		return cartes.size() == 2 and not partagee and total() == 21

	func brulee() -> bool:
		return total() > 21


var phase := Phase.MISE
var mains: Array[Main] = []
var croupier: Array[int] = []
var active := 0
var mise_base := 0
var assurance := 0
var sabot: Array[int] = []
var hasard := RandomNumberGenerator.new()


func _init(graine := -1) -> void:
	if graine < 0:
		hasard.randomize()
	else:
		hasard.seed = graine
	melanger()


static func rang(carte: int) -> int:
	return carte % 13


## Famille de papillons : 0 orange, 1 violet, 2 bleu, 3 rose.
static func famille(carte: int) -> int:
	return carte / 13


## Valeur d'une carte : 1 pour un as, 10 pour une figure.
static func points(carte: int) -> int:
	return mini(carte % 13 + 1, 10)


## Total d'une main ; un as vaut 11 tant que cela ne dépasse pas 21.
static func valeur(cartes: Array[int]) -> int:
	var somme := 0
	var as_present := false
	for c in cartes:
		somme += points(c)
		as_present = as_present or points(c) == 1
	return somme + 10 if as_present and somme + 10 <= 21 else somme


static func souple(cartes: Array[int]) -> bool:
	var somme := 0
	for c in cartes:
		somme += points(c)
	return valeur(cartes) != somme


func melanger() -> void:
	sabot.clear()
	for j in JEUX:
		for c in 52:
			sabot.append(c)
	for i in range(sabot.size() - 1, 0, -1):      # Fisher-Yates
		var k := hasard.randi_range(0, i)
		var t := sabot[i]
		sabot[i] = sabot[k]
		sabot[k] = t


func _piocher() -> int:
	if sabot.is_empty():
		melanger()
	return sabot.pop_back()


func distribuer(mise: int) -> void:
	if not phase in [Phase.MISE, Phase.FINI] or mise <= 0:
		return
	if sabot.size() < JEUX * 52 / 4:
		melanger()
	mise_base = mise
	assurance = 0
	active = 0
	croupier.clear()
	mains.clear()
	var m := Main.new()
	m.mise = mise
	mains.append(m)
	m.cartes.append(_piocher())
	croupier.append(_piocher())
	m.cartes.append(_piocher())
	croupier.append(_piocher())      # la deuxième carte du croupier reste cachée jusqu'à son tour
	if points(croupier[0]) == 1:
		phase = Phase.ASSURANCE
	else:
		_apres_assurance()


func croupier_blackjack() -> bool:
	return croupier.size() == 2 and valeur(croupier) == 21


func peut_assurer() -> bool:
	return phase == Phase.ASSURANCE


func cout_assurance() -> int:
	return mise_base / 2


func assurer(oui: bool) -> void:
	if phase != Phase.ASSURANCE:
		return
	assurance = cout_assurance() if oui else 0
	_apres_assurance()


func _apres_assurance() -> void:
	# Le croupier regarde sa carte cachée : s'il a un blackjack, la main s'arrête là.
	if croupier_blackjack() or mains[0].blackjack():
		mains[0].finie = true
		phase = Phase.FINI
	else:
		phase = Phase.JOUEUR


func main_active() -> Main:
	return mains[active] if phase == Phase.JOUEUR else null


func peut_tirer() -> bool:
	return phase == Phase.JOUEUR


func peut_doubler() -> bool:
	var m := main_active()
	return m != null and m.cartes.size() == 2


func peut_partager() -> bool:
	var m := main_active()
	return m != null and m.cartes.size() == 2 and mains.size() < MAINS_MAX and points(m.cartes[0]) == points(m.cartes[1])


func tirer() -> void:
	var m := main_active()
	if m == null:
		return
	m.cartes.append(_piocher())
	if m.total() >= 21:
		m.finie = true
		_suivante()


func rester() -> void:
	var m := main_active()
	if m:
		m.finie = true
		_suivante()


func doubler() -> void:
	if not peut_doubler():
		return
	var m := main_active()
	m.mise *= 2
	m.doublee = true
	m.cartes.append(_piocher())
	m.finie = true
	_suivante()


func partager() -> void:
	if not peut_partager():
		return
	var m := main_active()
	var n := Main.new()
	n.mise = m.mise
	n.partagee = true
	m.partagee = true
	n.cartes.append(m.cartes.pop_back())
	mains.insert(active + 1, n)
	m.cartes.append(_piocher())
	n.cartes.append(_piocher())
	if points(m.cartes[0]) == 1:
		m.finie = true
		n.finie = true
	for x: Main in [m, n]:
		if x.total() == 21:
			x.finie = true
	_suivante()


func _suivante() -> void:
	while active < mains.size() and mains[active].finie:
		active += 1
	if active < mains.size():
		return
	active = mains.size() - 1
	phase = Phase.FINI
	# Le croupier ne tire que s'il reste une main à battre.
	if mains.any(func(m: Main) -> bool: return not m.brulee()):
		while valeur(croupier) < 17:
			croupier.append(_piocher())


## Termine la partie sans plus rien choisir : pas d'assurance, et on reste sur chaque main (écran fermé en cours).
func terminer() -> void:
	assurer(false)
	while phase == Phase.JOUEUR:
		rester()


## "blackjack", "gagne", "egalite", "perdu" ou "brule" pour une main, une fois la partie finie.
func issue(m: Main) -> String:
	if m.brulee():
		return "brule"
	var c := valeur(croupier)
	if m.blackjack():
		return "egalite" if croupier_blackjack() else "blackjack"
	if croupier_blackjack():
		return "perdu"
	if c > 21 or m.total() > c:
		return "gagne"
	return "egalite" if m.total() == c else "perdu"


static func rendu(issue_main: String, mise: int) -> int:
	match issue_main:
		"blackjack":
			return mise + mise * 3 / 2
		"gagne":
			return mise * 2
		"egalite":
			return mise
	return 0


## Total rendu au joueur, mises comprises. Zéro tant que la partie n'est pas finie.
func paiement() -> int:
	if phase != Phase.FINI:
		return 0
	var somme := assurance * 3 if croupier_blackjack() else 0
	for m in mains:
		somme += rendu(issue(m), m.mise)
	return somme


## Total misé, tout compris.
func total_mise() -> int:
	var somme := assurance
	for m in mains:
		somme += m.mise
	return somme
