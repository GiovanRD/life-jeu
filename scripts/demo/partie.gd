class_name Partie
extends Node
## Le déroulement d'une partie de la démo (voir docs/DEMO.md) : états (titre, jeu, final, résultats),
## score, combo et multiplicateur, énergie et paliers, temps de jeu, statistiques par type de papillon,
## records (user://demo_records.cfg).
##
## Combo : chaque capture à moins de 2,5 s de la précédente l'augmente ; multiplicateur x1, x2 (5),
## x3 (12), x4 (25). Énergie de 0 à 100, paliers à 15, 35, 55, 78 et 100 (le 5e lance le final).
##
## Multijoueur : l'hôte décide de l'énergie, des paliers et de l'état, et les envoie à tous ;
## chacun garde son propre score et son propre combo. Un invité « suit » la partie de l'hôte dès qu'il a
## commencé (ou s'il jouait déjà en se connectant) : il entre en jeu avec l'énergie et les paliers de
## l'hôte, vit le final et les résultats avec lui, et repart avec lui quand l'hôte rejoue. Un invité qui
## arrive en pleine partie voit tout de suite la place éveillée au bon palier (signal `resynchro`).
## Aucun message d'invité ne change l'énergie, l'état ou le score : il peut seulement demander à
## l'hôte de commencer (accepté depuis l'écran titre, ou après ATTENTE_REJOUER_INVITE s de résultats).

enum Etat { TITRE, JEU, FINAL, RESULTATS }

signal etat_change(etat: int)
signal capture(type: String, position: Vector3, combo: int, points: int, par_moi: bool)
signal combo_change(combo: int, multiplicateur: int)
signal combo_perdu(combo: int)
signal energie_change(energie: float, palier: int)      # energie 0..100
signal palier_atteint(palier: int)                      # 1..5 (5 = final)
signal resultats(stats: Dictionary)   # score, meilleur_combo, temps, par_type{dore,irise,legendaire}, record_score, record_combo, nouveau_record
## (Réseau) La place doit montrer ce palier sans fanfare : invité qui rejoint une partie en cours.
signal resynchro(palier: int)

const PALIERS := [15.0, 35.0, 55.0, 78.0, 100.0]
## Résultats affichés depuis au moins ce temps (s) : la demande « Rejouer » d'un invité relance tout le monde.
const ATTENTE_REJOUER_INVITE := 8.0
const INTERVALLE_DEMANDE_MS := 500
const MULTIPLICATEURS := [[25, 4], [12, 3], [5, 2]]     # [combo minimal, multiplicateur]
const DELAI_COMBO := 2.5
const FICHIER_RECORDS := "user://demo_records.cfg"
const RATTRAPAGE_DEBUT := 360.0
const RATTRAPAGE_PLEIN := 600.0

var reseau: Reseau
## Emplacement des records ("" = rien n'est lu ni gardé : lancements automatiques, voir Monnaie).
var fichier_records := FICHIER_RECORDS
var energie_depart := 0.0
var etat: int = Etat.TITRE
var score := 0
var combo := 0
var energie := 0.0
var palier := 0
var meilleur_combo := 0
var multiplicateur := 1
## Temps de jeu (s), compté pendant l'état JEU.
var temps := 0.0
var par_type := {"dore": 0, "irise": 0, "legendaire": 0}
var dernieres_stats := {}

var _depuis_capture := 0.0

# Réseau (invité) : dernier état connu de l'hôte (-1 : rien reçu de cet hôte), et si l'on suit sa partie.
var _invite := false
var _hote_etat := -1
var _hote_energie := 0.0
var _hote_palier := 0
var _suit_hote := false
# Réseau (hôte)
var _depuis_resultats := 0.0
var _rejouer_demande := false
var _force := false              # partie terminée par forcer_final / forcer_resultats
var _demandes := {}            # id invité -> instant de sa dernière demande (ms)


func _ready() -> void:
	if fichier_records == FICHIER_RECORDS and Monnaie.lancement_automatique():
		fichier_records = ""
	multiplayer.peer_connected.connect(_sur_arrivee)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: _demandes.erase(id))


func _process(delta: float) -> void:
	_verifier_role()
	avancer(delta)
	if etat == Etat.RESULTATS:
		_depuis_resultats += delta
		if _rejouer_demande and _depuis_resultats >= ATTENTE_REJOUER_INVITE and _autorite():
			_rejouer_demande = false
			rejouer()


## Le temps passe (appelé à chaque image ; directement par les tests sans fenêtre).
func avancer(delta: float) -> void:
	if etat != Etat.JEU:
		return
	temps += delta
	if combo > 0:
		_depuis_capture += delta
		if _depuis_capture > DELAI_COMBO:
			perdre_combo()


func _autorite() -> bool:
	return reseau == null or not reseau.en_ligne() or multiplayer.is_server()


func _moi() -> int:
	return multiplayer.get_unique_id() if reseau and reseau.en_ligne() else 1


static func multiplicateur_pour(c: int) -> int:
	for m: Array in MULTIPLICATEURS:
		if c >= int(m[0]):
			return int(m[1])
	return 1


static func palier_pour(e: float) -> int:
	var n := 0
	for s: float in PALIERS:
		if e >= s - 0.0001:
			n += 1
	return n


# ---------------------------------------------------------------- états

func montrer_titre() -> void:
	_suit_hote = false
	_rejouer_demande = false
	_remettre_a_zero(0.0)
	_changer_etat(Etat.TITRE)


func commencer() -> void:
	_verifier_role()
	if not _autorite():
		# Un invité suit la partie de l'hôte : il la rejoint si elle est en cours, sinon il demande à
		# l'hôte de commencer et attend (sur l'écran titre) que la partie parte.
		_suit_hote = true
		if _hote_etat == Etat.JEU or _hote_etat == Etat.FINAL:
			_rejoindre_hote()
		else:
			_demander_commencer.rpc_id(1)
		return
	_remettre_a_zero(clampf(energie_depart, 0.0, 99.0))
	palier = palier_pour(energie)
	_changer_etat(Etat.JEU)
	energie_change.emit(energie, palier)
	if palier > 0:
		# Départ avec de l'énergie (--energie) : la place s'éveille d'un coup jusqu'au palier atteint.
		resynchro.emit(mini(palier, 4))
	_diffuser()


func rejouer(direct := true) -> void:
	montrer_titre()
	if direct:
		commencer()


func fin_du_final() -> void:
	# (Seulement depuis le final : une cinématique qui se termine après un « Rejouer » ne compte pas.)
	if etat != Etat.FINAL:
		return
	_changer_etat(Etat.RESULTATS)
	dernieres_stats = _stats_et_records()
	resultats.emit(dernieres_stats)   # (le son « record » est joué par l'écran de résultats)


func forcer_final() -> void:
	_force = true     # outil de test : la partie ne compte pas pour les records
	energie = 100.0
	palier = 5
	energie_change.emit(energie, palier)
	_changer_etat(Etat.FINAL)
	palier_atteint.emit(5)
	_diffuser()


func forcer_resultats() -> void:
	_force = true
	if etat != Etat.FINAL:
		_changer_etat(Etat.FINAL)
	fin_du_final()


func _changer_etat(e: int) -> void:
	etat = e
	_depuis_resultats = 0.0
	if e != Etat.JEU and combo > 0:
		combo = 0
		multiplicateur = 1
		combo_change.emit(0, 1)
	etat_change.emit(e)
	if _autorite():
		_diffuser()


func _remettre_a_zero(e: float) -> void:
	score = 0
	combo = 0
	multiplicateur = 1
	meilleur_combo = 0
	temps = 0.0
	_depuis_capture = 0.0
	energie = e
	palier = palier_pour(e)
	par_type = {"dore": 0, "irise": 0, "legendaire": 0}
	_force = false
	if Juice.instance:
		Juice.instance.calmer()


# ---------------------------------------------------------------- captures et énergie

## Une capture annoncée par Nuee (chez tout le monde). `par` = id réseau du joueur (1 hors ligne).
## Seules les captures du joueur local comptent pour son score, son combo et ses statistiques.
## L'énergie, elle, arrive plus tard, avec la lumière (voir `ajouter_energie`).
func enregistrer_capture(type: String, position: Vector3, par: int) -> void:
	if not par_type.has(type) or etat != Etat.JEU:
		return
	var par_moi := par == _moi()
	if not par_moi:
		capture.emit(type, position, combo, 0, false)
		return
	combo += 1
	_depuis_capture = 0.0
	meilleur_combo = maxi(meilleur_combo, combo)
	var ancien := multiplicateur
	multiplicateur = multiplicateur_pour(combo)
	par_type[type] = int(par_type[type]) + 1
	var points := int(Nuee.POINTS.get(type, 10)) * multiplicateur
	score += points
	combo_change.emit(combo, multiplicateur)
	capture.emit(type, position, combo, points, true)
	if Son.instance:
		Son.instance.note_combo(combo)
	if multiplicateur > ancien and Juice.instance:
		Juice.instance.coup_fov(4.0, 0.5)
		Juice.instance.vibrer(25)


func perdre_combo() -> void:
	if combo <= 0:
		return
	var ancien := combo
	combo = 0
	multiplicateur = 1
	_depuis_capture = 0.0
	combo_perdu.emit(ancien)
	combo_change.emit(0, 1)
	if Son.instance:
		Son.instance.combo_perdu()


## Temps restant avant que le combo retombe (0..1), pour l'interface.
func reste_combo() -> float:
	return clampf(1.0 - _depuis_capture / DELAI_COMBO, 0.0, 1.0) if combo > 0 else 0.0


## Rattrapage : passé 6 minutes de jeu, chaque lumière compte un peu plus (jusqu'à x2 à 10 minutes),
## pour qu'une partie lente se termine quand même vers 12 minutes.
func rattrapage() -> float:
	return 1.0 + clampf((temps - RATTRAPAGE_DEBUT) / (RATTRAPAGE_PLEIN - RATTRAPAGE_DEBUT), 0.0, 1.0)


## L'énergie d'une lumière arrivée au monument (hôte ou hors ligne seulement).
func ajouter_energie(points: float) -> void:
	if not _autorite() or etat != Etat.JEU or not is_finite(points) or points <= 0.0:
		return
	_regler_energie(minf(energie + points, 100.0))
	_diffuser()


func _regler_energie(e: float) -> void:
	var ancien := palier
	energie = clampf(e, 0.0, 100.0)
	palier = maxi(palier, palier_pour(energie))
	energie_change.emit(energie, palier)
	for n in range(ancien + 1, palier + 1):
		_atteindre_palier(n)


## Un palier franchi (chez l'hôte et chez les invités : mêmes effets pour tous).
func _atteindre_palier(n: int) -> void:
	if n == 1 and _autorite():
		var nuee := get_tree().get_first_node_in_group("nuee") as Nuee if is_inside_tree() else null
		if nuee:
			nuee.preparer_legendaire(12.0)
	if Juice.instance:
		if n >= 5:
			Juice.instance.ralenti(0.3, 2.5)
			Juice.instance.secousse(0.6)
			Juice.instance.vibrer(120)
			Juice.instance.coup_fov(12.0, 2.0)
		else:
			Juice.instance.secousse(0.35)
			Juice.instance.vibrer(60)
			Juice.instance.coup_fov(6.0, 0.9)
			Juice.instance.ralenti(0.6, 0.6)
	if n >= 5:
		palier_atteint.emit(5)
		_changer_etat(Etat.FINAL)
	else:
		palier_atteint.emit(n)


# ---------------------------------------------------------------- résultats et records

func _stats_et_records() -> Dictionary:
	var f := ConfigFile.new()
	if fichier_records != "":
		f.load(fichier_records)
	var record_score: int = f.get_value("records", "score", 0)
	var record_combo: int = f.get_value("records", "combo", 0)
	var record_temps: float = f.get_value("records", "temps", 0.0)
	var nouveau := false
	if _force:
		# forcer_final / forcer_resultats (outils de test) : on montre les records sans rien écrire.
		return {
			"score": score, "meilleur_combo": meilleur_combo, "temps": temps, "par_type": par_type.duplicate(),
			"record_score": record_score, "record_combo": record_combo, "record_temps": record_temps,
			"nouveau_record": false,
		}
	if score > record_score:
		record_score = score
		nouveau = true
	if meilleur_combo > record_combo:
		record_combo = meilleur_combo
		nouveau = true
	var termine := energie >= 99.9 and temps > 1.0
	if termine and (record_temps <= 0.0 or temps < record_temps):
		record_temps = temps
		nouveau = true
	f.set_value("records", "score", record_score)
	f.set_value("records", "combo", record_combo)
	f.set_value("records", "temps", record_temps)
	f.set_value("records", "parties", int(f.get_value("records", "parties", 0)) + 1)
	if fichier_records != "":
		f.save(fichier_records)
	return {
		"score": score, "meilleur_combo": meilleur_combo, "temps": temps, "par_type": par_type.duplicate(),
		"record_score": record_score, "record_combo": record_combo, "record_temps": record_temps,
		"nouveau_record": nouveau,
	}


# ---------------------------------------------------------------- réseau

func _diffuser() -> void:
	if reseau and reseau.en_ligne() and multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_recevoir.rpc(energie, palier, etat)


func _sur_arrivee(id: int) -> void:
	if reseau and reseau.en_ligne() and multiplayer.is_server():
		_recevoir.rpc_id(id, energie, palier, etat)


## Devient-on invité (connexion) ou redevient-on maître de sa partie (départ de l'hôte, « Quitter ») ?
## Appelé à chaque image et avant de traiter un message (qui peut arriver avant la première image).
func _verifier_role() -> void:
	var invite := not _autorite()
	if invite == _invite:
		return
	_invite = invite
	_hote_etat = -1
	_rejouer_demande = false
	if invite:
		# On jouait déjà en se connectant : on suit la partie de l'hôte.
		_suit_hote = etat != Etat.TITRE
	else:
		# L'hôte est parti : on continue seul. Si l'on attendait sa partie, on la commence tout de suite.
		var attendait := _suit_hote and etat == Etat.TITRE
		_suit_hote = false
		if attendait:
			commencer()


## L'invité entre dans la partie de l'hôte, telle qu'elle est (énergie, paliers déjà éveillés, final).
func _rejoindre_hote() -> void:
	if etat == Etat.FINAL or etat == Etat.RESULTATS:
		# Comme le « Rejouer » de l'hôte : on repasse par le titre (l'interface ferme les résultats).
		_remettre_a_zero(0.0)
		_changer_etat(Etat.TITRE)
	_remettre_a_zero(_hote_energie)
	palier = mini(_hote_palier, 4)
	resynchro.emit(palier)
	_changer_etat(Etat.JEU)
	energie_change.emit(energie, palier)
	if _hote_etat == Etat.FINAL or _hote_palier >= 5:
		_suivre_energie(100.0, 5)


## Énergie et palier reçus de l'hôte pendant le jeu : les paliers franchis font leur effet ici aussi.
func _suivre_energie(e: float, p: int) -> void:
	var ancien := palier
	energie = e
	palier = maxi(palier, p)
	energie_change.emit(energie, palier)
	for n in range(ancien + 1, palier + 1):
		_atteindre_palier(n)


@rpc("authority", "call_remote", "reliable")
func _recevoir(e: float, p: int, et: int) -> void:
	_verifier_role()
	if _autorite() or not is_finite(e) or p < 0 or p > 5 or et < Etat.TITRE or et > Etat.RESULTATS:
		return
	e = clampf(e, 0.0, 100.0)
	var premier := _hote_etat == -1
	# Nouvelle partie chez l'hôte sans passage par le titre (ne devrait pas arriver, mais on s'y recale).
	var nouvelle := not premier and (p < _hote_palier or (et == Etat.JEU and _hote_etat != Etat.JEU))
	_hote_etat = et
	_hote_energie = e
	_hote_palier = p
	if etat == Etat.TITRE:
		# Sur l'écran titre, on ne bouge pas, sauf si l'on attend la partie de l'hôte.
		if _suit_hote and (et == Etat.JEU or et == Etat.FINAL):
			_rejoindre_hote()
		return
	if et == Etat.TITRE:
		# L'hôte revient au titre (ou rejoue : son « JEU » suit aussitôt, et on le suivra).
		_remettre_a_zero(0.0)
		_changer_etat(Etat.TITRE)
		return
	if premier or nouvelle:
		if et == Etat.RESULTATS:
			_remettre_a_zero(0.0)
			_changer_etat(Etat.TITRE)     # on attend la partie suivante de l'hôte
		else:
			_rejoindre_hote()
		return
	match etat:
		Etat.JEU:
			_suivre_energie(e, p)
			if etat == Etat.JEU and et != Etat.JEU:
				_suivre_energie(100.0, 5)
		Etat.FINAL:
			if et == Etat.RESULTATS:
				fin_du_final()


## Un invité demande de commencer : accepté depuis l'écran titre, ou pour rejouer quand les résultats
## sont affichés depuis assez longtemps (sinon la demande attend jusque-là).
@rpc("any_peer", "call_remote", "reliable")
func _demander_commencer() -> void:
	if not _autorite():
		return
	var par := multiplayer.get_remote_sender_id()
	var maintenant := Time.get_ticks_msec()
	if maintenant - int(_demandes.get(par, -INTERVALLE_DEMANDE_MS)) < INTERVALLE_DEMANDE_MS:
		return
	_demandes[par] = maintenant
	match etat:
		Etat.TITRE:
			commencer()
		Etat.RESULTATS:
			if _depuis_resultats >= ATTENTE_REJOUER_INVITE:
				rejouer()
			else:
				_rejouer_demande = true
