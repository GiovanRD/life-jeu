class_name TourCasino
extends RefCounted
## L'argent d'un tour de jeu : la mise est payée au début, le gain est promis dès que le tirage est connu,
## puis versé une seule fois. Si l'écran se ferme pendant l'animation, `encaisser()` verse ce qui est dû ;
## l'appeler deux fois ne verse rien de plus.

var raison := ""
## Total payé pour ce tour (mise, plus ce qui est ajouté en cours de route : double, partage, assurance).
var mise := 0
var gain := 0
var _du := false
var _verse := false


## Paie la mise et ouvre le tour. null si le solde ne suffit pas (rien n'est pris). `montant` 0 = tour gratuit.
static func engager(montant: int, raison_tour: String) -> TourCasino:
	if montant < 0 or (montant > 0 and not Monnaie.depenser(montant, raison_tour)):
		return null
	var t := TourCasino.new()
	t.raison = raison_tour
	t.mise = montant
	return t


## Ajoute une mise au tour en cours. Faux si le solde ne suffit pas.
func ajouter(montant: int) -> bool:
	if montant <= 0 or not Monnaie.depenser(montant, raison):
		return false
	mise += montant
	return true


## Le tirage est connu : `montant` (mise comprise) sera versé par `encaisser()`.
func promettre(montant: int) -> void:
	if _verse:
		return      # déjà payé : une promesse tardive ne peut pas faire payer deux fois
	gain = maxi(montant, 0)
	_du = gain > 0


func en_attente() -> bool:
	return _du


## Verse le gain s'il ne l'a pas déjà été. Renvoie ce qui vient d'être versé.
func encaisser() -> int:
	if not _du:
		return 0
	_du = false
	_verse = true
	Monnaie.gagner(gain, raison)
	return gain
