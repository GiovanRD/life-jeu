class_name Faune
extends Node3D
## Les animaux sauvages : ils apparaissent au hasard autour des joueurs (selon la zone : prairies,
## forêt, jardins), vivent leur vie, s'enfuient, et disparaissent quand plus personne n'est près d'eux.
##
## À plusieurs, c'est l'hôte qui décide de tout (apparitions, fuites, captures) et qui envoie
## aux invités la position de chaque animal 10 fois par seconde : tout le monde voit les mêmes
## animaux au même endroit, et une capture compte pour chaque joueur qui encerclait l'animal.

signal attrape(espece: String, variante: String, par_moi: bool, nouvelle: bool)
signal apercu(espece: String)

const MAX_TOTAL := 20
const PAR_JOUEUR := 7
const APPARITION := Vector2(38.0, 72.0)     # distance au joueur où ils apparaissent
const PAS_TROP_PRES := 30.0                  # jamais sous les yeux d'un joueur
const DISPARITION := 115.0
const DISTANCE_VU := 25.0
const ENVOIS_PAR_SECONDE := 10.0
const TROUPEAUX := ["poule", "poussin", "mouton", "vache", "biche", "cochon", "pigeon"]

var joueur: Node3D
var reseau: Reseau

var _animaux := {}                # id -> Animal
var _prochain_id := 1
var _autorite := true
var _attente_apparition := 1.0
var _attente_envoi := 0.0
var _attente_vu := 0.0
var _hasard := RandomNumberGenerator.new()

static var _materiaux := {}


func _ready() -> void:
	_hasard.randomize()
	multiplayer.peer_connected.connect(_sur_arrivee)


func _est_autorite() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()


func _en_ligne() -> bool:
	return reseau != null and reseau.en_ligne()


func _physics_process(delta: float) -> void:
	# On devient invité (ou on quitte une partie) : on repart de zéro.
	var auto := _est_autorite()
	if auto != _autorite:
		_autorite = auto
		_vider()
	_noter_vus(delta)
	if not auto or joueur == null:
		return
	var joueurs: Dictionary = reseau.positions_joueurs() if reseau else {1: joueur.global_position}

	for id: int in _animaux.keys():
		var a := _animaux[id] as Animal
		var ids := a.simuler(delta, joueurs)
		if not ids.is_empty():
			if _en_ligne():
				_capture.rpc(id, ids)
			else:
				_capture(id, ids)

	_attente_apparition -= delta
	if _attente_apparition <= 0.0:
		_attente_apparition = 0.7
		_faire_disparaitre(joueurs)
		_faire_apparaitre(joueurs)

	if _en_ligne() and multiplayer.get_peers().size() > 0:
		_attente_envoi -= delta
		if _attente_envoi <= 0.0:
			_attente_envoi = 1.0 / ENVOIS_PAR_SECONDE
			var d := PackedFloat32Array()
			for id: int in _animaux:
				var a := _animaux[id] as Animal
				if a.en_disparition:
					continue
				d.append_array([id, a.position.x, a.position.z, a._lacet, a.etat, a.progres])
			_etats.rpc(d)


# ---------------------------------------------------------------- apparitions et départs

func _faire_apparaitre(joueurs: Dictionary) -> void:
	if _animaux.size() >= MAX_TOTAL or joueurs.is_empty():
		return
	var ids := joueurs.keys()
	var centre: Vector3 = joueurs[ids[_hasard.randi() % ids.size()]]
	var autour := 0
	for a: Animal in _animaux.values():
		if a.position.distance_to(centre) < APPARITION.y + 15.0:
			autour += 1
	if autour >= PAR_JOUEUR:
		return
	for essai in 8:
		var ang := _hasard.randf() * TAU
		var r := _hasard.randf_range(APPARITION.x, APPARITION.y)
		var x := centre.x + cos(ang) * r
		var z := centre.z + sin(ang) * r
		if not terrain_ok(x, z) or _trop_pres(joueurs, x, z):
			continue
		var espece := Bestiaire.tirer_espece(zone_de(x, z), _hasard)
		if espece == "":
			continue
		_creer_et_annoncer(espece, Bestiaire.tirer_variante(_hasard), x, z)
		# Certains vivent en petits groupes.
		if espece in TROUPEAUX and _hasard.randf() < 0.45:
			for k in 1 + _hasard.randi() % 2:
				var px := x + _hasard.randf_range(-4.0, 4.0)
				var pz := z + _hasard.randf_range(-4.0, 4.0)
				if terrain_ok(px, pz) and _animaux.size() < MAX_TOTAL:
					_creer_et_annoncer(espece, Bestiaire.tirer_variante(_hasard), px, pz)
		return


func _trop_pres(joueurs: Dictionary, x: float, z: float) -> bool:
	for j in joueurs:
		var p: Vector3 = joueurs[j]
		if Vector2(p.x - x, p.z - z).length() < PAS_TROP_PRES:
			return true
	return false


func _faire_disparaitre(joueurs: Dictionary) -> void:
	for id: int in _animaux.keys():
		var a := _animaux[id] as Animal
		if a.progres > 0.0:
			continue
		var loin := true
		for j in joueurs:
			if (joueurs[j] as Vector3).distance_to(a.position) < DISPARITION:
				loin = false
				break
		if loin:
			_retirer_local(id)
			if _en_ligne():
				_retirer.rpc(id)


func _creer_et_annoncer(espece: String, variante: String, x: float, z: float) -> void:
	var id := _prochain_id
	_prochain_id += 1
	_creer(id, espece, variante, x, z)
	if _en_ligne():
		_apparaitre.rpc(id, espece, variante, x, z)


func _creer(id: int, espece: String, variante: String, x: float, z: float) -> void:
	if _animaux.has(id):
		return
	var a := Animal.new()
	a.name = "Animal_%d" % id
	a.id = id
	a.espece = espece
	a.variante = variante
	a.joueur = joueur
	a.autorite = _autorite
	a.position = Vector3(x, Relief.hauteur(x, z), z)
	_animaux[id] = a
	add_child(a)


func _retirer_local(id: int) -> void:
	if _animaux.has(id):
		(_animaux[id] as Animal).disparaitre(false)
		_animaux.erase(id)


func _vider() -> void:
	for id: int in _animaux.keys():
		(_animaux[id] as Animal).queue_free()
	_animaux.clear()


## Un nouvel invité : l'hôte lui envoie tous les animaux présents.
func _sur_arrivee(id_pair: int) -> void:
	if not _est_autorite():
		return
	for id: int in _animaux:
		var a := _animaux[id] as Animal
		if not a.en_disparition:
			_apparaitre.rpc_id(id_pair, id, a.espece, a.variante, a.position.x, a.position.z)


## Le carnet note chaque espèce aperçue de près.
func _noter_vus(delta: float) -> void:
	_attente_vu -= delta
	if _attente_vu > 0.0 or joueur == null:
		return
	_attente_vu = 0.5
	for a: Animal in _animaux.values():
		if not a.en_disparition and a.global_position.distance_to(joueur.global_position) < DISTANCE_VU:
			if Carnet.noter_vu(a.espece):
				apercu.emit(a.espece)


# ---------------------------------------------------------------- messages de l'hôte

@rpc("authority", "call_remote", "reliable")
func _apparaitre(id: int, espece: String, variante: String, x: float, z: float) -> void:
	if not Bestiaire.ESPECES.has(espece) or not Bestiaire.VARIANTES.has(variante):
		return
	if not (is_finite(x) and is_finite(z)):
		return
	_creer(id, espece, variante, x, z)


@rpc("authority", "call_remote", "reliable")
func _retirer(id: int) -> void:
	_retirer_local(id)


@rpc("authority", "call_remote", "unreliable_ordered")
func _etats(d: PackedFloat32Array) -> void:
	for i in range(0, d.size() - 5, 6):
		var a := _animaux.get(int(d[i])) as Animal
		if a and is_finite(d[i + 1]) and is_finite(d[i + 2]):
			a.recevoir(d[i + 1], d[i + 2], d[i + 3], clampi(int(d[i + 4]), 0, 3), clampf(d[i + 5], 0.0, 1.0))


@rpc("authority", "call_local", "reliable")
func _capture(id: int, ids: PackedInt32Array) -> void:
	var a := _animaux.get(id) as Animal
	if a == null:
		return
	_animaux.erase(id)
	var moi := multiplayer.get_unique_id() if _en_ligne() else 1
	var par_moi := ids.has(moi)
	var nouvelle := false
	if par_moi:
		nouvelle = Carnet.noter_capture(a.espece, a.variante)
	a.disparaitre(true)
	attrape.emit(a.espece, a.variante, par_moi, nouvelle)


# ---------------------------------------------------------------- outils

## Un animal peut-il se trouver là ? (dans la zone jouable, hors des remparts, de la rivière,
## de la mare et de la falaise des Jardins)
static func terrain_ok(x: float, z: float) -> bool:
	if Relief.distance_hors_jeu(x, z) > -6.0:
		return false
	if absf(x) < 112.0 and absf(z) < 112.0:
		return false
	if absf(x - Relief.riviere_x(z)) < 42.0:
		return false
	if Vector2(x, z).distance_to(Relief.MARE) < Relief.MARE_RAYON + 3.0:
		return false
	var ej := Relief.exces("jardins", Vector2(x, z))
	return not (ej > -10.0 and ej < 30.0)


static func zone_de(x: float, z: float) -> String:
	match Relief.region(x, z, 6.0):
		"foret":
			return "foret"
		"jardins":
			return "jardins"
	return "prairie"


## Matériau recoloré pour une variante (partagé par tous les animaux qui portent le même).
static func materiau(m: BaseMaterial3D, variante: String) -> Material:
	var cle := "%d_%s" % [m.get_instance_id(), variante]
	if _materiaux.has(cle):
		return _materiaux[cle]
	var t: BaseMaterial3D = m.duplicate()
	var c := t.albedo_color
	match variante:
		"pale":
			t.albedo_color = c.lerp(Color(1, 0.98, 0.94), 0.5)
			t.emission_enabled = true
			t.emission = Color(1, 0.97, 0.9)
			t.emission_energy_multiplier = 0.15
		"sombre":
			t.albedo_color = c * Color(0.33, 0.3, 0.3)
		"albinos":
			t.albedo_color = Color(1, 0.96, 0.95)
			t.emission_enabled = true
			t.emission = Color(1, 0.9, 0.9)
			t.emission_energy_multiplier = 0.35
		"dore":
			t.albedo_color = Color(1.0, 0.78, 0.28)
			t.metallic = 0.75
			t.roughness = 0.3
			t.emission_enabled = true
			t.emission = Color(1.0, 0.7, 0.2)
			t.emission_energy_multiplier = 0.4
		"lunaire":
			t.albedo_color = Color(0.62, 0.78, 1.0, 0.72)
			t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			t.emission_enabled = true
			t.emission = Color(0.45, 0.7, 1.0)
			t.emission_energy_multiplier = 0.7
	_materiaux[cle] = t
	return t
