class_name Son
extends Node
## Effets sonores et musique adaptative de la démo (sons fabriqués par outils/composer_demo.py).
##
## Musique : 5 pistes de même longueur jouées ensemble en boucle ; chaque palier en fait entrer une de
## plus (nappe → harpe → basse et percussions → flûte → cordes et chœur), puis le final.
## Effets : `jouer("attraper", position)` ; avec une position, le son est placé dans l'espace.
## Les captures enchaînées montent la gamme pentatonique (`note_combo`).

static var instance: Son

const DOSSIER := "res://audio/demo/"
const PISTES := 5
const VOLUME_PISTE := [-4.0, -7.0, -6.0, -6.0, -7.0]
const PENTATONIQUE := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const NOMS := ["attraper", "attraper_irise", "attraper_legendaire", "elan", "saut", "double_saut", "planer",
		"atterrir", "pas", "palier", "lumiere_vers_monument", "ui_clic", "ui_apparition", "banniere",
		"feu_artifice", "eclaboussure", "combo_perdu", "record", "note"]
## Volume propre à chaque effet (dB), pour équilibrer le mélange.
const VOLUMES := {"pas": -14.0, "planer": -8.0, "ui_clic": -8.0, "ui_apparition": -6.0, "saut": -6.0,
		"atterrir": -4.0, "elan": -3.0, "note": -5.0, "lumiere_vers_monument": -9.0, "combo_perdu": -6.0}

var _sons := {}
var _pistes: Array[AudioStreamPlayer] = []
var _final: AudioStreamPlayer
var _vent: AudioStreamPlayer
var _fontaine: AudioStreamPlayer3D
var _lecteurs: Array[AudioStreamPlayer] = []
var _lecteurs_3d: Array[AudioStreamPlayer3D] = []
var _suivant := 0
var _suivant_3d := 0
var _palier := -1
var _tweens := {}


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # la musique continue pendant la pause
	_creer_bus("Musique", -2.0)
	_creer_bus("Effets", 0.0)
	_creer_bus("Ambiance", -6.0)
	for nom: String in NOMS:
		var s := load(DOSSIER + nom + ".wav") as AudioStream
		if s:
			_sons[nom] = s
	for i in PISTES:
		var p := _lecteur("Musique", _en_boucle(load(DOSSIER + "musique_%d.wav" % i)))
		p.volume_db = -80.0
		_pistes.append(p)
	_final = _lecteur("Musique", load(DOSSIER + "musique_final.wav"))
	_vent = _lecteur("Ambiance", _en_boucle(load(DOSSIER + "vent.wav")))
	_vent.volume_db = -10.0
	for i in 14:
		_lecteurs.append(_lecteur("Effets", null))
	for i in 10:
		var l := AudioStreamPlayer3D.new()
		l.bus = "Effets"
		l.unit_size = 8.0
		l.max_distance = 70.0
		l.attenuation_filter_cutoff_hz = 9000.0
		add_child(l)
		_lecteurs_3d.append(l)
	# La fontaine chante dès que l'eau repart (palier 2).
	_fontaine = AudioStreamPlayer3D.new()
	_fontaine.stream = _en_boucle(load(DOSSIER + "fontaine.wav"))
	_fontaine.bus = "Ambiance"
	_fontaine.unit_size = 10.0
	_fontaine.max_distance = 60.0
	_fontaine.volume_db = -80.0
	add_child(_fontaine)
	# Toutes les pistes démarrent ensemble pour rester calées ; on ne joue que sur leur volume.
	for p in _pistes:
		p.play()
	_vent.play()
	_fontaine.play()


## Joue un effet. `position` : Vector3 pour un son placé dans la scène, null pour un son « dans la tête ».
func jouer(nom: String, position: Variant = null, hauteur := 1.0, volume_db := 0.0) -> void:
	var s: AudioStream = _sons.get(nom)
	if s == null:
		return
	var v: float = VOLUMES.get(nom, 0.0) + volume_db
	var variation := randf_range(0.96, 1.04) if nom != "note" else 1.0
	if position is Vector3:
		var l := _lecteurs_3d[_suivant_3d]
		_suivant_3d = (_suivant_3d + 1) % _lecteurs_3d.size()
		l.stream = s
		l.global_position = position
		l.volume_db = v
		l.pitch_scale = hauteur * variation
		l.play()
	else:
		var l := _lecteurs[_suivant]
		_suivant = (_suivant + 1) % _lecteurs.size()
		l.stream = s
		l.volume_db = v
		l.pitch_scale = hauteur * variation
		l.play()


## Une note de plus en plus aiguë à chaque capture enchaînée (gamme pentatonique de ré majeur).
func note_combo(combo: int) -> void:
	var degre: int = PENTATONIQUE[clampi(combo - 1, 0, PENTATONIQUE.size() - 1)]
	jouer("note", null, pow(2.0, (degre - 7) / 12.0))


func combo_perdu() -> void:
	jouer("combo_perdu")


func musique_titre() -> void:
	_palier = -1
	_fondre_final(false)
	for i in PISTES:
		_volume(_pistes[i], VOLUME_PISTE[0] - 2.0 if i == 0 else -80.0, 2.5)
	_volume(_vent, -10.0, 2.0)
	_volume_3d(_fontaine, -80.0, 1.5)


func musique_palier(palier: int) -> void:
	# Le son de palier lui-même est joué par la bannière (« banniere ») et par PlaceEveil (vitraux) :
	# ici, seulement la musique.
	_palier = palier
	_fondre_final(false)
	for i in PISTES:
		_volume(_pistes[i], VOLUME_PISTE[i] if i <= palier else -80.0, 3.0 if i == palier else 2.0)
	_volume(_vent, -12.0 if palier >= 2 else -10.0, 2.0)
	# La place est construite après le son : on place la fontaine au premier palier joué.
	var place := get_parent().get("place") as Node3D
	if place:
		_fontaine.global_position = place.global_position + GrandePlace.FONTAINE + Vector3.UP * 2.0
	_volume_3d(_fontaine, -4.0 if palier >= 2 else -80.0, 3.0)


func musique_final() -> void:
	for p in _pistes:
		_volume(p, -80.0, 1.5)
	_fondre_final(true)


func _fondre_final(oui: bool) -> void:
	if oui:
		_final.volume_db = -2.0
		_final.play()
	elif _final.playing:
		_volume(_final, -80.0, 1.5)


# ---------------------------------------------------------------- outils

func _lecteur(bus: String, flux: AudioStream) -> AudioStreamPlayer:
	var l := AudioStreamPlayer.new()
	l.bus = bus
	l.stream = flux
	add_child(l)
	return l


func _volume(l: Node, cible: float, duree: float) -> void:
	if _tweens.has(l) and (_tweens[l] as Tween).is_valid():
		(_tweens[l] as Tween).kill()
	var t := create_tween()
	t.tween_property(l, "volume_db", cible, duree).set_trans(Tween.TRANS_SINE)
	_tweens[l] = t


func _volume_3d(l: AudioStreamPlayer3D, cible: float, duree: float) -> void:
	_volume(l, cible, duree)


static func _en_boucle(flux: AudioStream) -> AudioStream:
	var w := flux as AudioStreamWAV
	if w:
		w = w.duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		return w
	return flux


static func _creer_bus(nom: String, volume_db: float) -> void:
	if AudioServer.get_bus_index(nom) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nom)
	AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, volume_db)
