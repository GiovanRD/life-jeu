class_name Nuee
extends Node3D
## La nuée des papillons de lumière (voir docs/DEMO.md) : apparitions, réassort, captures, et les
## lumières qui volent en arc jusqu'au monument (l'énergie n'est comptée qu'à leur arrivée).
##
## Densité : ~30 papillons visibles (plus à plusieurs). Au début, beaucoup de dorés lents près du joueur ;
## les irisés deviennent plus fréquents à chaque palier ; un seul légendaire à la fois, à partir du palier 1.
##
## Multijoueur (comme Faune) : l'hôte décide de tout (apparitions, vol, captures, énergie) et envoie la
## position des papillons 10 fois par seconde. Un invité qui attrape envoie sa demande à l'hôte, qui la
## vérifie (position du joueur connue, valeurs finies, débit limité) et annonce la capture à tous : la
## capture n'existe que si l'hôte l'annonce, donc deux joueurs sur le même papillon = un seul gagnant.
## Hors ligne, tout se fait en local.
##
## Paquet d'états (non fiable, ordonné) : en-tête de 16 octets (temps de l'hôte, origine), puis 11 octets
## par papillon (identifiant u32, position en s16 au 1/400 m autour de l'origine, drapeaux u8). Les invités
## affichent les papillons RETARD_AFFICHAGE s dans le passé de l'hôte, en interpolant (courbe cubique)
## entre les deux états qui encadrent cet instant : mouvement continu malgré les 10 envois par seconde.
## Un invité qui devient seul (l'hôte part) garde ses papillons, qui reprennent leur vol sans coupure.

signal coup_legendaire(coups: int, position: Vector3)

const ENVOIS_PAR_SECONDE := 10.0
const RETARD_AFFICHAGE := 0.12
const ECHELLE_POSITION := 400.0
const TAILLE_ENTETE := 16
const TAILLE_PAPILLON := 11
const MAX_PAPILLONS_RECUS := 160
const DEMANDES_PAR_SECONDE := 20.0       # anti-inondation (hôte) : jetons rendus par seconde…
const DEMANDES_RAFALE := 8.0             # … et réserve maximale par invité
const INTERVALLE_ELAN_MS := 50           # un invité en élan envoie au plus 20 demandes par seconde
const INTERVALLE_COMPAGNON_MS := 600
const DISTANCE_DEMANDE := 4.0
const TOLERANCE_INVITE := 1.1            # un peu de marge pour le retard du réseau
const PORTEE := 2.6
const PORTEE_LEGENDAIRE := 3.3
const DEMI_CONE := deg_to_rad(38.0)      # cône d'environ 75° devant le joueur
const TOUJOURS := 1.15                   # tout près, l'angle ne compte plus
const RAYON_ELAN := 1.45
const FENETRE_LEGENDAIRE := 4.0
const COUPS_LEGENDAIRE := 3
const ENCERCLEMENT := 5.5                # distance des joueurs au légendaire pour l'encercler
const DUREE_LEGENDAIRE := 70.0           # il repart s'il n'est pas attrapé à temps
const ENERGIE := {"dore": 1.0, "irise": 3.0, "legendaire": 15.0}
## Équilibrage : part de l'énergie de chaque capture vraiment transmise au monument (voir le compte
## rendu : une partie solo dure ainsi 8 à 12 minutes).
const GAIN_ENERGIE := 0.14
const POINTS := {"dore": 10, "irise": 40, "legendaire": 300}

var partie: Partie
var place_eveil: PlaceEveil
var joueur: Joueur
var reseau: Reseau

## Points où un papillon peut se poser (coordonnées globales) ; obstacles (x, z, rayon, hauteur).
var perchoirs: Array[Vector3] = []
var obstacles: Array[Vector4] = []

var papillons := {}                      # id -> PapillonLumiere
var _prochain_id := 1
var _autorite := true
var _temps := 0.0
var _attente_apparition := 0.0
var _attente_envoi := 0.0
var _attente_legendaire := 0.0
var _perchoirs_pris := {}                # indice -> papillon
var _lumieres: Array[Dictionary] = []    # lumières en vol vers le monument
var _perchoirs_prets := false
var _zone := AABB(Vector3(-30, 0.8, -20), Vector3(60, 5, 50))
var _jetons := {}                        # id invité -> [jetons, instant (s)] (anti-inondation)
var _dernier_compagnon := {}             # id invité -> instant (ms)
var _derniere_demande_elan := -100000    # (invité) instant de la dernière demande en élan (ms)
var _horloge := -1.0                     # (invité) temps de l'hôte estimé, au rythme des paquets reçus
var _dernier_t := -1.0                   # (invité) temps de l'hôte du dernier paquet d'états
var _partants: Array[PapillonLumiere] = []   # papillons qui s'envolent vers le monument (final)


func _ready() -> void:
	add_to_group("nuee")
	multiplayer.peer_connected.connect(_sur_arrivee)
	multiplayer.peer_disconnected.connect(_sur_depart)
	if partie:
		partie.etat_change.connect(_sur_etat)
		partie.resynchro.connect(_sur_resynchro)
	_lire_zone()


func _exit_tree() -> void:
	PapillonLumiere.vider_caches()


func _est_autorite() -> bool:
	var pair := multiplayer.multiplayer_peer
	if pair == null or pair is OfflineMultiplayerPeer \
			or pair.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return true
	return multiplayer.is_server()


func _en_ligne() -> bool:
	return reseau != null and reseau.en_ligne()


func _moi() -> int:
	return multiplayer.get_unique_id() if _en_ligne() else 1


func _lire_zone() -> void:
	if place_eveil:
		var z := place_eveil.zone_de_vol()
		if z.size.x > 1.0 and z.size.z > 1.0 and z.position.is_finite():
			_zone = z


func zone() -> AABB:
	return _zone


# ---------------------------------------------------------------- boucle

func _physics_process(delta: float) -> void:
	_actualiser_autorite()
	if not _perchoirs_prets:
		_preparer_perchoirs()
	_simuler_partants(delta)
	if not _autorite:
		return
	simuler(delta)


## Changement de rôle (connexion à un hôte, départ de l'hôte, « Quitter la partie »). Appelé à chaque
## image et avant de traiter un message de l'hôte, qui peut arriver avant la première image.
func _actualiser_autorite() -> void:
	var auto := _est_autorite()
	if auto == _autorite:
		return
	_autorite = auto
	if auto:
		# L'hôte est parti : on garde ses papillons, qui reprennent leur vol ici.
		var plus_grand := 0
		for id: int in papillons:
			var p := papillons[id] as PapillonLumiere
			if is_instance_valid(p):
				p.prendre_la_main()
				plus_grand = maxi(plus_grand, id)
		_prochain_id = maxi(_prochain_id, plus_grand + 1)
	else:
		# On rejoint un hôte : nos papillons s'envolent, les siens vont arriver.
		for id: int in papillons.keys():
			_retirer_local(id)
		papillons.clear()
		_perchoirs_pris.clear()
	_horloge = -1.0
	_dernier_t = -1.0
	_jetons.clear()
	_dernier_compagnon.clear()


## Final : les papillons partent vers le monument (simulé chez chacun, c'est purement visuel).
func _simuler_partants(delta: float) -> void:
	for i in range(_partants.size() - 1, -1, -1):
		var p := _partants[i]
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			_partants.remove_at(i)
		else:
			p.simuler(delta, {}, [], _zone, _temps)


## Une étape de l'hôte (appelée aussi directement par les tests sans fenêtre).
func simuler(delta: float) -> void:
	_temps += delta
	_lire_zone()
	var joueurs := _positions_joueurs()
	var liste := papillons.values()
	for p: PapillonLumiere in liste:
		if is_instance_valid(p):
			p.simuler(delta, joueurs, liste, _zone, _temps)
	# Nettoyage : papillons partis (final) ou sortis de la zone par accident.
	for id: int in papillons.keys():
		var p := papillons[id] as PapillonLumiere
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			papillons.erase(id)
		elif p.etat != PapillonLumiere.Etat.FINAL and not _zone.grow(8.0).has_point(p.position):
			_retirer_partout(id)
	_gerer_legendaire(delta, joueurs)
	_attente_apparition -= delta
	if _attente_apparition <= 0.0:
		_attente_apparition = 0.35
		_reassort(joueurs)
	_envoyer_etats(delta)


func _process(delta: float) -> void:
	if not _autorite and _horloge >= 0.0:
		# L'horloge avance avec le temps, sans trop dépasser le dernier paquet (hôte figé, paquets perdus).
		_horloge = minf(_horloge + delta, _dernier_t + 0.2)
	_avancer_lumieres(delta)


## (Invité) L'instant de l'hôte que les papillons montrent en ce moment (un peu dans le passé).
func temps_affiche() -> float:
	return _horloge - RETARD_AFFICHAGE


func _positions_joueurs() -> Dictionary:
	if reseau:
		var p := reseau.positions_joueurs()
		if not p.is_empty():
			return p
	return {1: joueur.global_position} if joueur else {}


func _etat_partie() -> int:
	return partie.etat if partie else Partie.Etat.JEU


# ---------------------------------------------------------------- apparitions

## Combien de papillons on veut voir en ce moment.
func cible_population(nb_joueurs: int) -> int:
	match _etat_partie():
		Partie.Etat.TITRE, Partie.Etat.RESULTATS:
			return 26
		Partie.Etat.FINAL:
			return 0
	var palier := partie.palier if partie else 0
	return mini(30 + palier * 2 + (nb_joueurs - 1) * 6, 50)


func _reassort(joueurs: Dictionary) -> void:
	var cible := cible_population(maxi(joueurs.size(), 1))
	var compte := 0
	for p: PapillonLumiere in papillons.values():
		if is_instance_valid(p) and p.type != "legendaire" and p.etat != PapillonLumiere.Etat.FINAL:
			compte += 1
	if compte >= cible:
		return
	# Gros manque (début de partie) : plusieurs à la fois.
	var n := 1 if cible - compte < 8 else 3
	for k in n:
		var type := _tirer_type()
		var pos := _point_apparition(joueurs, type)
		creer_et_annoncer(type, pos)


func _tirer_type() -> String:
	if _etat_partie() != Partie.Etat.JEU:
		return "irise" if randf() < 0.12 else "dore"
	var palier := partie.palier if partie else 0
	var energie := partie.energie if partie else 0.0
	var chance := 0.0 if energie < 4.0 else 0.07 + 0.035 * palier
	return "irise" if randf() < chance else "dore"


func _point_apparition(joueurs: Dictionary, type: String) -> Vector3:
	var z := _zone
	var bande: Vector2 = PapillonLumiere.PROFILS[type]["bande"]
	var y := z.position.y + randf_range(bande.x, bande.y)
	y = clampf(y, z.position.y + 0.1, z.end.y - 0.2)
	# Début de partie : les papillons faciles naissent près des joueurs (mais pas dans leurs mains).
	var energie := partie.energie if partie else 0.0
	var pres := _etat_partie() == Partie.Etat.JEU and type == "dore" and not joueurs.is_empty() \
			and randf() < (0.7 if energie < 15.0 else 0.35)
	if pres:
		var ids := joueurs.keys()
		var c: Vector3 = joueurs[ids[randi() % ids.size()]]
		for essai in 6:
			var a := randf() * TAU
			var r := randf_range(3.5, 11.0)
			var p := Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)
			if z.grow(-1.5).has_point(Vector3(p.x, z.get_center().y, p.z)) and not _dans_obstacle(p):
				return p
	for essai in 10:
		var p := Vector3(randf_range(z.position.x + 2, z.end.x - 2), y, randf_range(z.position.z + 2, z.end.z - 2))
		if not _dans_obstacle(p):
			return p
	return z.get_center()


func _dans_obstacle(p: Vector3) -> bool:
	for o in obstacles:
		if Vector2(p.x - o.x, p.z - o.y).length() < o.z and p.y < o.w:
			return true
	return false


func creer_et_annoncer(type: String, pos: Vector3) -> PapillonLumiere:
	var id := _prochain_id
	_prochain_id += 1
	var p := _creer(id, type, pos)
	if _en_ligne():
		_apparaitre.rpc(id, PapillonLumiere.TYPES.find(type), pos)
	return p


func _creer(id: int, type: String, pos: Vector3) -> PapillonLumiere:
	if papillons.has(id):
		return papillons[id]
	var p := PapillonLumiere.new()
	p.name = "Papillon_%d" % id
	p.id = id
	p.type = type
	p.nuee = self
	p.autorite = _autorite
	p.position = pos
	papillons[id] = p
	add_child(p)
	return p


func _retirer_partout(id: int) -> void:
	_retirer_local(id)
	if _en_ligne():
		_retirer.rpc(id)


func _retirer_local(id: int) -> void:
	var p := papillons.get(id) as PapillonLumiere
	papillons.erase(id)
	if p and is_instance_valid(p):
		p.s_envoler()


func _gerer_legendaire(delta: float, joueurs: Dictionary) -> void:
	var leg: PapillonLumiere = null
	for p: PapillonLumiere in papillons.values():
		if is_instance_valid(p) and p.type == "legendaire":
			leg = p
	if _etat_partie() != Partie.Etat.JEU or partie == null or partie.palier < 1:
		return
	if leg:
		if leg.age > DUREE_LEGENDAIRE and leg.coups == 0:
			_retirer_partout(leg.id)
			_attente_legendaire = 20.0
		return
	_attente_legendaire -= delta
	if _attente_legendaire > 0.0:
		return
	_attente_legendaire = 30.0
	# Il arrive haut, au-dessus de la place, du côté opposé au monument.
	var z := _zone
	var c := z.get_center()
	if not joueurs.is_empty():
		var j: Vector3 = joueurs.values()[0]
		c = Vector3(clampf(j.x + randf_range(-8, 8), z.position.x + 4, z.end.x - 4), c.y,
				clampf(j.z + randf_range(-8, 8), z.position.z + 4, z.end.z - 4))
	creer_et_annoncer("legendaire", Vector3(c.x, z.end.y - 0.5, c.z))


## Appelé par Partie quand on atteint le palier 1 : le premier légendaire arrive peu après.
func preparer_legendaire(delai: float) -> void:
	_attente_legendaire = delai


# ---------------------------------------------------------------- perchoirs

## Les perchoirs : la margelle de la fontaine et les balustrades autour de la place. La hauteur exacte
## est trouvée en lançant un rayon vers le bas (la place peut évoluer).
func _preparer_perchoirs() -> void:
	_perchoirs_prets = true
	perchoirs.clear()
	obstacles.clear()
	var origine := Vector3.ZERO
	if place_eveil and place_eveil.place:
		origine = place_eveil.place.global_position
	var espace: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	var fontaine := origine + GrandePlace.FONTAINE
	var r := GrandePlace.DIAMETRE_FONTAINE * 0.47
	obstacles.append(Vector4(fontaine.x, fontaine.z, GrandePlace.DIAMETRE_FONTAINE * 0.24, fontaine.y + 7.0))
	var candidats: Array[Vector3] = []
	for i in 12:
		var a := TAU * (i + 0.25) / 12.0
		candidats.append(fontaine + Vector3(cos(a) * r, 1.2, sin(a) * r))
	for s: float in [-1.0, 1.0]:
		for z: float in [28.0, 22.0, 6.0, 0.0, -6.0, -12.0, -18.0]:
			candidats.append(origine + Vector3(s * 34.5, 1.06, z))
		for x: float in [9.0, 15.0, 21.0, 27.0]:
			candidats.append(origine + Vector3(s * x, 1.06, 33.5))
	var large := _zone.grow(5.0)
	for c in candidats:
		if not large.has_point(Vector3(c.x, large.get_center().y, c.z)):
			continue
		var y := c.y
		if espace:
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 6, 0), c + Vector3(0, -3, 0))
			var hit := espace.intersect_ray(q)
			if not hit.is_empty():
				y = hit.position.y
		perchoirs.append(Vector3(c.x, y + 0.04, c.z))


func reserver_perchoir(depuis: Vector3, p: PapillonLumiere) -> int:
	var meilleur := -1
	var d_min := 16.0
	for i in perchoirs.size():
		if _perchoirs_pris.has(i):
			continue
		var d := perchoirs[i].distance_to(depuis)
		if d < d_min:
			d_min = d
			meilleur = i
	if meilleur >= 0:
		_perchoirs_pris[meilleur] = p
	return meilleur


func liberer_perchoir(i: int) -> void:
	_perchoirs_pris.erase(i)


# ---------------------------------------------------------------- attraper

## Le papillon que le joueur attraperait d'ici (null s'il n'y en a pas) : le plus proche dans le cône
## devant lui, ou n'importe lequel tout près ; pendant un élan, tout ce qu'on touche.
func meilleure_cible(depuis: Vector3, direction: Vector3, elan: bool, tolerance := 1.0) -> PapillonLumiere:
	var dir := Vector3(direction.x, 0.0, direction.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var meilleur: PapillonLumiere = null
	var score_min := INF
	for p: PapillonLumiere in papillons.values():
		if not is_instance_valid(p) or not p.capturable():
			continue
		var d := p.global_position - depuis
		var l := d.length()
		var grand := p.type == "legendaire"
		if elan:
			if l > (RAYON_ELAN + (0.6 if grand else 0.0)) * tolerance:
				continue
			if l < score_min:
				score_min = l
				meilleur = p
			continue
		var portee := (PORTEE_LEGENDAIRE if grand else PORTEE) * tolerance
		if p.etat == PapillonLumiere.Etat.POSE:
			portee += 0.3
		if l > portee:
			continue
		var plat := Vector3(d.x, 0.0, d.z)
		var angle := dir.angle_to(plat) if plat.length() > 0.05 else 0.0
		if angle > DEMI_CONE * tolerance and l > TOUJOURS:
			continue
		var score := l + angle * 1.4
		if score < score_min:
			score_min = score
			meilleur = p
	return meilleur


## Appelé par Joueur (geste ou élan). Hors ligne et chez l'hôte : décide tout de suite. Chez un invité :
## envoie la demande à l'hôte si un papillon semble à portée. Rend vrai si quelque chose est touché.
func attraper(depuis: Vector3, direction: Vector3, elan: bool) -> bool:
	if not depuis.is_finite() or not direction.is_finite():
		return false
	if _etat_partie() != Partie.Etat.JEU:
		return false
	_actualiser_autorite()
	if _autorite:
		return _resoudre(_moi(), depuis, direction, elan)
	var p := meilleure_cible(depuis, direction, elan, 1.15)
	if p == null:
		return false
	# (Pendant un élan, Joueur appelle à chaque image : on espace les demandes.)
	var maintenant := Time.get_ticks_msec()
	if not elan or maintenant - _derniere_demande_elan >= INTERVALLE_ELAN_MS:
		if elan:
			_derniere_demande_elan = maintenant
		_demander.rpc_id(1, depuis, direction, elan)
	return true


## Le compagnon attrape un doré tout près de lui (`ou`).
func attraper_par_compagnon(ou: Vector3) -> bool:
	if not ou.is_finite() or _etat_partie() != Partie.Etat.JEU:
		return false
	_actualiser_autorite()
	if _autorite:
		return _resoudre_compagnon(_moi(), ou)
	_demander_compagnon.rpc_id(1, ou)
	return true


## Le doré le plus proche de `ou` dans un rayon donné (pour le compagnon), ou null.
func dore_proche(ou: Vector3, rayon: float) -> PapillonLumiere:
	var meilleur: PapillonLumiere = null
	var d_min := rayon
	for p: PapillonLumiere in papillons.values():
		if is_instance_valid(p) and p.type == "dore" and p.capturable():
			var d := p.global_position.distance_to(ou)
			if d < d_min:
				d_min = d
				meilleur = p
	return meilleur


func _resoudre(par: int, depuis: Vector3, direction: Vector3, elan: bool, tolerance := 1.0) -> bool:
	if _etat_partie() != Partie.Etat.JEU:
		return false
	var p := meilleure_cible(depuis, direction, elan, tolerance)
	if p == null:
		return false
	if p.type == "legendaire":
		return _toucher_legendaire(p, par)
	_annoncer_capture(p, par)
	return true


func _resoudre_compagnon(par: int, ou: Vector3) -> bool:
	if _etat_partie() != Partie.Etat.JEU:
		return false
	var p := dore_proche(ou, 1.3)
	if p == null:
		return false
	_annoncer_capture(p, par)
	return true


## Un coup sur le légendaire : capturé tout de suite s'il est encerclé par au moins deux joueurs ;
## sinon il faut 3 coups en moins de 4 s (il ralentit à chaque coup).
func _toucher_legendaire(p: PapillonLumiere, par: int) -> bool:
	var dernier: float = p.derniers_coups.get(par, -10.0)
	if _temps - dernier < 0.4:
		return true     # le même élan ne compte qu'une fois
	p.derniers_coups[par] = _temps
	if est_encercle(p, _positions_joueurs()):
		_annoncer_capture(p, par)
		return true
	if _temps - p.premier_coup > FENETRE_LEGENDAIRE:
		p.coups = 0
		p.lent = 1.0
		p.premier_coup = _temps
	p.coups += 1
	p.lent *= 0.6
	if p.coups >= COUPS_LEGENDAIRE:
		_annoncer_capture(p, par)
		return true
	if _en_ligne():
		_coup.rpc(p.id, p.coups, par)
	else:
		_coup(p.id, p.coups, par)
	return true


## Au moins deux joueurs près du légendaire, de deux côtés différents (écart d'au moins 100°).
func est_encercle(p: PapillonLumiere, joueurs: Dictionary) -> bool:
	var angles: Array[float] = []
	for j: int in joueurs:
		var q: Vector3 = joueurs[j]
		var d := Vector2(q.x - p.position.x, q.z - p.position.z)
		if d.length() < ENCERCLEMENT:
			angles.append(d.angle())
	for i in angles.size():
		for k in range(i + 1, angles.size()):
			if absf(angle_difference(angles[i], angles[k])) >= deg_to_rad(100.0):
				return true
	return false


func _annoncer_capture(p: PapillonLumiere, par: int) -> void:
	var type := PapillonLumiere.TYPES.find(p.type)
	if _en_ligne():
		_capture.rpc(p.id, par, p.global_position, type)
	else:
		_capture(p.id, par, p.global_position, type)


# ---------------------------------------------------------------- effets de capture

func _effet_capture(type: String, ou: Vector3, par_moi: bool, combo: int) -> void:
	var c: Dictionary = PapillonLumiere.COULEURS.get(type, PapillonLumiere.COULEURS["dore"])
	var grand := type == "legendaire"
	# Éclat d'étincelles.
	var eclats := PapillonLumiere.creer_etincelles(70 if grand else (34 if type == "irise" else 22),
			c["trainee"], 1.4 if grand else 0.75, 0.16 if grand else 0.09)
	eclats.one_shot = true
	eclats.explosiveness = 1.0
	eclats.initial_velocity_min = 2.0 if grand else 1.2
	eclats.initial_velocity_max = 7.0 if grand else 3.6
	eclats.damping_min = 2.0
	eclats.damping_max = 4.0
	eclats.gravity = Vector3(0, -1.2, 0)
	eclats.emission_sphere_radius = 0.1
	add_child(eclats)
	eclats.global_position = ou
	eclats.emitting = true
	get_tree().create_timer(2.0).timeout.connect(eclats.queue_free)
	# Flash et onde de choc.
	_flash(ou, PapillonLumiere.materiau_halo(type, "etoile"), 0.4, 2.6 if grand else 1.4, 0.28)
	_flash(ou, PapillonLumiere.materiau_halo(type, "anneau"), 0.2, 5.0 if grand else (2.4 + combo * 0.03), 0.4)
	if grand:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.45)
		l.light_energy = 10.0
		l.omni_range = 14.0
		add_child(l)
		l.global_position = ou
		var t := l.create_tween()
		t.tween_property(l, "light_energy", 0.0, 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		t.tween_callback(l.queue_free)
	if Son.instance:
		var nom := "attraper_legendaire" if grand else ("attraper_irise" if type == "irise" else "attraper")
		Son.instance.jouer(nom, ou, 1.0, 0.0 if par_moi else -6.0)
		Son.instance.jouer("lumiere_vers_monument", ou, randf_range(0.95, 1.08), -8.0)
	if par_moi and Juice.instance:
		Juice.instance.capture(type, combo)


func _flash(ou: Vector3, materiau: Material, debut: float, fin: float, duree: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = PapillonLumiere.quad_halo()
	m.material_override = materiau
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = ou
	m.scale = Vector3.ONE * debut
	var t := m.create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "scale", Vector3.ONE * fin, duree)
	t.tween_method(func(a: float) -> void: m.set_instance_shader_parameter("opacite", a), 1.5, 0.0, duree)
	t.chain().tween_callback(m.queue_free)


## Une lumière part du papillon attrapé et monte en arc jusqu'au monument ; à son arrivée (chez l'hôte),
## l'énergie est ajoutée.
func _lancer_lumiere(type: String, depart: Vector3) -> void:
	var cible := place_eveil.cible_monument() if place_eveil else depart + Vector3(0, 30, -40)
	var noeud := Node3D.new()
	add_child(noeud)
	noeud.global_position = depart
	var halo := MeshInstance3D.new()
	halo.mesh = PapillonLumiere.quad_halo()
	halo.material_override = PapillonLumiere.materiau_halo(type)
	halo.scale = Vector3.ONE * (2.2 if type == "legendaire" else 0.9)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	noeud.add_child(halo)
	var trace := PapillonLumiere.creer_etincelles(40 if type == "legendaire" else 18,
			PapillonLumiere.COULEURS[type]["trainee"], 0.7, 0.12 if type == "legendaire" else 0.07)
	noeud.add_child(trace)
	trace.emitting = true
	var distance := depart.distance_to(cible)
	# Arc : on part d'abord un peu de côté et vers le haut, puis on fond sur le monument.
	var cote := (cible - depart).cross(Vector3.UP).normalized() * randf_range(-1.0, 1.0) * distance * 0.25
	var controle := depart.lerp(cible, 0.35) + Vector3(0, distance * 0.35 + 4.0, 0) + cote
	_lumieres.append({"noeud": noeud, "depart": depart, "controle": controle, "cible": cible, "t": 0.0,
			"duree": clampf(0.9 + distance / 60.0, 1.0, 2.0), "type": type})


func _avancer_lumieres(delta: float) -> void:
	for i in range(_lumieres.size() - 1, -1, -1):
		var l := _lumieres[i]
		l["t"] = float(l["t"]) + delta / float(l["duree"])
		var u := minf(float(l["t"]), 1.0)
		var k := u * u * (2.2 - 1.2 * u)       # départ doux, accélération vers le monument
		var a: Vector3 = l["depart"]
		var b: Vector3 = l["controle"]
		var c: Vector3 = l["cible"]
		var pos := a.lerp(b, k).lerp(b.lerp(c, k), k)
		var noeud := l["noeud"] as Node3D
		if is_instance_valid(noeud):
			noeud.global_position = pos
		if u >= 1.0:
			_lumieres.remove_at(i)
			_arrivee_lumiere(String(l["type"]), c)
			if is_instance_valid(noeud):
				noeud.queue_free()


func _arrivee_lumiere(type: String, ou: Vector3) -> void:
	_flash(ou, PapillonLumiere.materiau_halo(type, "etoile"), 1.0, 6.0 if type == "legendaire" else 3.0, 0.5)
	if _est_autorite() and partie:
		partie.ajouter_energie(float(ENERGIE.get(type, 1.0)) * GAIN_ENERGIE * partie.rattrapage())


## Nombre de lumières encore en vol (tests).
func lumieres_en_vol() -> int:
	return _lumieres.size()


# ---------------------------------------------------------------- états de la partie

func _sur_etat(e: int) -> void:
	match e:
		Partie.Etat.JEU:
			# (Partie commencée au-delà du palier 1, par exemple avec --energie : le légendaire arrive vite.)
			_attente_legendaire = 25.0 if partie == null or partie.palier < 1 else 3.0
			# On commence avec une bande de dorés tout près du joueur.
			if _est_autorite():
				var joueurs := _positions_joueurs()
				for k in 8:
					creer_et_annoncer("dore", _point_apparition(joueurs, "dore"))
		Partie.Etat.FINAL:
			# La caméra de PlaceEveil prend la main : le joueur ne bouge plus.
			if joueur:
				joueur.controle_actif = false
			var cible := place_eveil.cible_monument() if place_eveil else Vector3(0, 40, -50)
			var i := 0
			for p: PapillonLumiere in papillons.values():
				if is_instance_valid(p):
					p.partir_au_final(cible + Vector3(randf_range(-3, 3), randf_range(-3, 3), 0), 0.4 + i * 0.12)
					_partants.append(p)
					i += 1
			papillons.clear()
			_perchoirs_pris.clear()


# ---------------------------------------------------------------- réseau

func _envoyer_etats(delta: float) -> void:
	if not _en_ligne() or multiplayer.get_peers().is_empty():
		return
	_attente_envoi -= delta
	if _attente_envoi > 0.0:
		return
	_attente_envoi = 1.0 / ENVOIS_PAR_SECONDE
	_etats.rpc(paquet_etats())


## Le paquet d'états de tous les papillons (voir l'en-tête du fichier).
func paquet_etats() -> PackedByteArray:
	var o := _zone.get_center()
	var d := PackedByteArray()
	d.resize(TAILLE_ENTETE + mini(papillons.size(), MAX_PAPILLONS_RECUS) * TAILLE_PAPILLON)
	d.encode_float(0, _temps)
	d.encode_float(4, o.x)
	d.encode_float(8, o.y)
	d.encode_float(12, o.z)
	var k := TAILLE_ENTETE
	for id: int in papillons:
		var p := papillons[id] as PapillonLumiere
		if k >= d.size() or not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var r := (p.position - o) * ECHELLE_POSITION
		d.encode_u32(k, id)
		d.encode_s16(k + 4, clampi(roundi(r.x), -32767, 32767))
		d.encode_s16(k + 6, clampi(roundi(r.y), -32767, 32767))
		d.encode_s16(k + 8, clampi(roundi(r.z), -32767, 32767))
		d.encode_u8(k + 10, int(p.etat) | (4 if p.lent < 0.99 else 0))
		k += TAILLE_PAPILLON
	d.resize(k)
	return d


func _sur_arrivee(id_pair: int) -> void:
	if not _est_autorite():
		return
	# Le nouvel arrivant reçoit tous les papillons déjà là (légendaire compris) ; leurs positions et leur
	# état (posé, ralenti) suivent avec le prochain paquet d'états.
	for id: int in papillons:
		var p := papillons[id] as PapillonLumiere
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_apparaitre.rpc_id(id_pair, id, PapillonLumiere.TYPES.find(p.type), p.position)


func _sur_depart(id_pair: int) -> void:
	# (Son personnage a déjà quitté la liste des positions : il ne compte plus pour l'encerclement.)
	_jetons.erase(id_pair)
	_dernier_compagnon.erase(id_pair)
	for p: PapillonLumiere in papillons.values():
		if is_instance_valid(p):
			p.derniers_coups.erase(id_pair)


## Invité qui rejoint une partie en cours : la place montre tout de suite les paliers déjà éveillés.
func _sur_resynchro(n: int) -> void:
	if place_eveil:
		place_eveil.palier(clampi(n, 0, 4))


@rpc("authority", "call_remote", "reliable")
func _apparaitre(id: int, type: int, pos: Vector3) -> void:
	_actualiser_autorite()
	if _autorite or type < 0 or type >= PapillonLumiere.TYPES.size() or id <= 0 or not pos.is_finite() \
			or not _zone.grow(40.0).has_point(pos) or papillons.size() >= MAX_PAPILLONS_RECUS:
		return
	_creer(id, PapillonLumiere.TYPES[type], pos)


@rpc("authority", "call_remote", "reliable")
func _retirer(id: int) -> void:
	_actualiser_autorite()
	if not _autorite:
		_retirer_local(id)


@rpc("authority", "call_remote", "unreliable_ordered")
func _etats(d: PackedByteArray) -> void:
	_actualiser_autorite()
	if _autorite:
		return
	var n := d.size() - TAILLE_ENTETE
	if n < 0 or n % TAILLE_PAPILLON != 0 or n > MAX_PAPILLONS_RECUS * TAILLE_PAPILLON:
		return
	var t := d.decode_float(0)
	var o := Vector3(d.decode_float(4), d.decode_float(8), d.decode_float(12))
	if not is_finite(t) or t <= _dernier_t or not o.is_finite() or not _zone.grow(40.0).has_point(o):
		return
	# Horloge : recalée en douceur sur le temps de l'hôte (d'un coup si l'écart est trop grand).
	if _horloge < 0.0 or absf(t - _horloge) > 0.35:
		_horloge = t
	else:
		_horloge += (t - _horloge) * 0.15
	_dernier_t = t
	for k in range(TAILLE_ENTETE, d.size(), TAILLE_PAPILLON):
		var p := papillons.get(d.decode_u32(k)) as PapillonLumiere
		if p and is_instance_valid(p):
			var r := Vector3(d.decode_s16(k + 4), d.decode_s16(k + 6), d.decode_s16(k + 8))
			p.recevoir(t, o + r / ECHELLE_POSITION, d.decode_u8(k + 10))


@rpc("authority", "call_local", "reliable")
func _capture(id: int, par: int, ou: Vector3, type_n: int) -> void:
	if not ou.is_finite() or type_n < 0 or type_n >= PapillonLumiere.TYPES.size():
		return
	var p := papillons.get(id) as PapillonLumiere
	var type: String = PapillonLumiere.TYPES[type_n]
	if p and is_instance_valid(p):
		type = p.type
		p.eclater()
	elif par != _moi():
		return      # papillon inconnu ici, attrapé par un autre : rien à montrer
	papillons.erase(id)
	if partie:
		partie.enregistrer_capture(type, ou, par)
	_effet_capture(type, ou, par == _moi(), partie.combo if partie else 0)
	_lancer_lumiere(type, ou)


@rpc("authority", "call_local", "reliable")
func _coup(id: int, coups: int, par: int) -> void:
	var p := papillons.get(id) as PapillonLumiere
	if p == null or not is_instance_valid(p):
		return
	coups = clampi(coups, 0, COUPS_LEGENDAIRE)
	p.flasher(1.0)
	p.lent = pow(0.6, coups)
	_flash(p.global_position, PapillonLumiere.materiau_halo("legendaire", "anneau"), 0.5, 3.5, 0.35)
	coup_legendaire.emit(coups, p.global_position)
	if par == _moi():
		if Juice.instance:
			Juice.instance.micro_arret(0.06)
			Juice.instance.secousse(0.3)
			Juice.instance.vibrer(30)
		if Son.instance:
			Son.instance.jouer("attraper_irise", p.global_position, 0.8 + 0.15 * coups)


## Un invité demande à attraper : l'hôte vérifie que c'est plausible depuis la position connue du joueur.
## Une demande ne vaut que pour le joueur qui l'envoie (`par` vient du réseau, pas du message) : elle
## ne peut donner une capture qu'à lui, et ne touche ni l'énergie ni l'état (décidés par l'hôte).
@rpc("any_peer", "call_remote", "reliable")
func _demander(depuis: Vector3, direction: Vector3, elan: bool) -> void:
	_actualiser_autorite()
	if not _autorite:
		return
	var par := multiplayer.get_remote_sender_id()
	if not direction.is_finite() or direction.length() > 1000.0 or not _demande_valable(par, depuis):
		return
	_resoudre(par, depuis, direction, elan, TOLERANCE_INVITE)


@rpc("any_peer", "call_remote", "reliable")
func _demander_compagnon(ou: Vector3) -> void:
	_actualiser_autorite()
	if not _autorite:
		return
	var par := multiplayer.get_remote_sender_id()
	if not ou.is_finite():
		return
	var joueurs := _positions_joueurs()
	if not joueurs.has(par) or (joueurs[par] as Vector3).distance_to(ou) > 12.0:
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - int(_dernier_compagnon.get(par, -INTERVALLE_COMPAGNON_MS)) < INTERVALLE_COMPAGNON_MS:
		return
	_dernier_compagnon[par] = maintenant
	_resoudre_compagnon(par, ou)


func _demande_valable(par: int, depuis: Vector3) -> bool:
	if not depuis.is_finite():
		return false
	var joueurs := _positions_joueurs()
	if not joueurs.has(par):
		return false
	# Le point de départ doit être près de là où l'hôte voit ce joueur (retard du réseau compris).
	if (joueurs[par] as Vector3).distance_to(depuis) > DISTANCE_DEMANDE:
		return false
	return _prendre_jeton(par)


## Anti-inondation : chaque invité a une réserve de DEMANDES_RAFALE demandes, rendue au rythme de
## DEMANDES_PAR_SECONDE (un élan de 0,25 s passe en entier, un déluge non).
func _prendre_jeton(par: int) -> bool:
	var maintenant := Time.get_ticks_msec() / 1000.0
	var j: Array = _jetons.get(par, [DEMANDES_RAFALE, maintenant])
	var n := minf(DEMANDES_RAFALE, float(j[0]) + (maintenant - float(j[1])) * DEMANDES_PAR_SECONDE)
	if n < 1.0:
		_jetons[par] = [n, maintenant]
		return false
	_jetons[par] = [n - 1.0, maintenant]
	return true
