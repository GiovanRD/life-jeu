class_name Juice
extends Node
## Le « juice » de la démo : tout ce qui rend une action satisfaisante, au même endroit.
## - micro-arrêt : le jeu se fige 40 à 80 ms (impact) ;
## - secousse : la caméra tremble selon un « traumatisme » qui s'amortit (bruit continu, pas de hasard pur) ;
## - vibration du téléphone (et de la manette) ;
## - ralenti : le temps ralentit puis revient en douceur ;
## - coup de FOV : la caméra s'ouvre un instant (lu par Joueur, voir `fov_extra`).
##
## En ligne, Engine.time_scale (global) n'est jamais touché : le micro-arrêt et le ralenti de l'un figeraient
## les papillons de tout le monde. Il reste la secousse, le FOV et la vibration (et un FOV plus marqué à la
## place du ralenti).
##
## Tout est compté en temps réel (horloge du système) : `Engine.time_scale` ne ralentit pas le juice lui-même.
## Les autres scripts l'utilisent par `Juice.instance` (qui peut être nul dans les tests sans fenêtre).

static var instance: Juice

## Réglage global (0 = aucun effet, 1 = normal), par exemple pour une option « effets réduits ».
var force := 1.0
## Ajout au champ de vision de la caméra du joueur (degrés), lu à chaque image par Joueur.
var fov_extra := 0.0

const SECOUSSE_MAX := 0.35          # décalage maximal de la caméra (m) à traumatisme 1
const SECOUSSE_FREQUENCE := 28.0    # vitesse du bruit
const AMORTI := 1.6                 # traumatisme perdu par seconde
const ECHELLE_ARRET := 0.02         # pendant le micro-arrêt, le temps n'est pas tout à fait nul

var _horloge := 0.0                 # temps réel écoulé (s)
var _dernier_us := 0
var _fin_arret := 0.0
var _ralenti_facteur := 1.0
var _ralenti_debut := 0.0
var _ralenti_fin := 0.0
var _trauma := 0.0
var _bruit := FastNoiseLite.new()
var _fov_pics: Array[Vector3] = []  # [degrés, début, durée] des coups de FOV en cours
var _camera_secouee: Camera3D


func _enter_tree() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100   # avant les autres : le time_scale est à jour pour toute l'image
	_bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bruit.frequency = 1.0
	_dernier_us = Time.get_ticks_usec()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if instance == self:
		instance = null


## Le jeu se fige un court instant (en secondes, 0,04 à 0,08 pour une capture).
func micro_arret(duree: float) -> void:
	if force <= 0.0 or en_ligne():
		return
	_fin_arret = maxf(_fin_arret, _horloge + clampf(duree, 0.0, 0.2))
	_appliquer_temps()


## Secousse de caméra : `force` de 0 (rien) à 1 (très forte). Les secousses s'additionnent.
func secousse(f: float) -> void:
	_trauma = clampf(_trauma + f * force, 0.0, 1.0)


func vibrer(ms: int) -> void:
	if force <= 0.0 or ms <= 0:
		return
	Input.vibrate_handheld(ms)
	var faible := clampf(ms / 60.0, 0.2, 1.0)
	for manette in Input.get_connected_joypads():
		Input.start_joy_vibration(manette, faible, faible * 0.6, ms / 1000.0)


## Le temps ralentit (facteur 0,2 à 1) pendant `duree` secondes réelles ; il revient en douceur
## sur le dernier tiers.
func ralenti(facteur: float, duree: float) -> void:
	if force <= 0.0:
		return
	if en_ligne():
		coup_fov((1.0 - clampf(facteur, 0.0, 1.0)) * 6.0, duree)   # à la place du ralenti
		return
	facteur = clampf(facteur, 0.05, 1.0)
	if _horloge < _ralenti_fin and facteur > _ralenti_facteur:
		_ralenti_fin = maxf(_ralenti_fin, _horloge + duree)
		return
	_ralenti_facteur = facteur
	_ralenti_debut = _horloge
	_ralenti_fin = _horloge + maxf(duree, 0.05)
	_appliquer_temps()


## La caméra s'ouvre de `degres` puis revient (montée rapide, retour doux).
func coup_fov(degres: float, duree: float) -> void:
	if force <= 0.0:
		return
	_fov_pics.append(Vector3(degres * force, _horloge, maxf(duree, 0.05)))


## Annule tout (changement d'état, rejouer).
func calmer() -> void:
	_fin_arret = 0.0
	_ralenti_fin = 0.0
	_trauma = 0.0
	_fov_pics.clear()
	fov_extra = 0.0
	_appliquer_temps()


## Effets combinés d'une capture, selon le type et le combo (utilisé par Nuee).
func capture(type: String, combo: int) -> void:
	var c := clampf(combo / 25.0, 0.0, 1.0)
	match type:
		"legendaire":
			micro_arret(0.11)
			secousse(0.75)
			vibrer(90)
			ralenti(0.25, 1.3)
			coup_fov(14.0, 1.2)
		"irise":
			micro_arret(0.07)
			secousse(0.32 + 0.2 * c)
			vibrer(35)
			coup_fov(5.0, 0.35)
		_:
			micro_arret(0.04 + 0.03 * c)
			secousse(0.14 + 0.2 * c)
			vibrer(18 + int(18 * c))
			coup_fov(1.5 + 3.0 * c, 0.25)


func _process(_delta: float) -> void:
	var maintenant := Time.get_ticks_usec()
	var dt := clampf((maintenant - _dernier_us) / 1_000_000.0, 0.0, 0.1)
	_dernier_us = maintenant
	_horloge += dt
	_appliquer_temps()

	# Secousse : décalage = trauma² × bruit (deux axes), le trauma s'amortit avec le temps réel.
	_trauma = maxf(0.0, _trauma - AMORTI * dt)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if _camera_secouee and _camera_secouee != camera and is_instance_valid(_camera_secouee):
		_camera_secouee.h_offset = 0.0
		_camera_secouee.v_offset = 0.0
	_camera_secouee = camera
	if camera:
		var k := _trauma * _trauma * SECOUSSE_MAX
		var t := _horloge * SECOUSSE_FREQUENCE
		camera.h_offset = k * _bruit.get_noise_2d(t, 0.0)
		camera.v_offset = k * _bruit.get_noise_2d(0.0, t + 100.0)

	# Coups de FOV : montée en 12 % de la durée, retour en douceur (cubique).
	var total := 0.0
	for i in range(_fov_pics.size() - 1, -1, -1):
		var p := _fov_pics[i]
		var u := (_horloge - p.y) / p.z
		if u >= 1.0:
			_fov_pics.remove_at(i)
			continue
		var forme := u / 0.12 if u < 0.12 else pow(1.0 - (u - 0.12) / 0.88, 3.0)
		total += p.x * clampf(forme, 0.0, 1.0)
	fov_extra = clampf(total, -20.0, 25.0)


func _appliquer_temps() -> void:
	var echelle := 1.0
	if en_ligne():
		_fin_arret = 0.0
		_ralenti_fin = 0.0
		if Engine.time_scale != 1.0:
			Engine.time_scale = 1.0
		return
	if _horloge < _ralenti_fin:
		var duree := _ralenti_fin - _ralenti_debut
		var u := clampf((_horloge - _ralenti_debut) / duree, 0.0, 1.0)
		# Entrée immédiate, maintien, puis retour progressif sur le dernier tiers.
		var retour := smoothstep(0.66, 1.0, u)
		echelle = lerpf(_ralenti_facteur, 1.0, retour)
	if _horloge < _fin_arret:
		echelle = ECHELLE_ARRET
	Engine.time_scale = echelle


## Vrai quand une partie en réseau est ouverte (même test que Reseau.en_ligne()).
func en_ligne() -> bool:
	if not is_inside_tree():
		return false
	return Reseau.pair_connecte(multiplayer.multiplayer_peer)


## Vrai pendant un micro-arrêt (pour ne pas compter ce temps-là, par exemple).
func en_arret() -> bool:
	return _horloge < _fin_arret
