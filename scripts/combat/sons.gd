class_name Sons
## Bruitages du combat, fabriqués en code (aucun fichier son) : souffle de la lame, impact, bouclier,
## parade parfaite, roulade, givre, montée de niveau, et les cris du monstre.
## Chaque son est calculé une fois puis gardé en mémoire.

const FREQ := 22050

static var _cache := {}


static func jouer(nom: String, ou: Vector3, hauteur := 1.0, volume_db := 0.0) -> void:
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre == null or arbre.current_scene == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	if not _cache.has(nom):
		_cache[nom] = _fabriquer(nom)
	var lecteur := AudioStreamPlayer3D.new()
	lecteur.stream = _cache[nom]
	lecteur.pitch_scale = hauteur
	lecteur.volume_db = volume_db
	lecteur.unit_size = 8.0
	lecteur.max_distance = 60.0
	arbre.current_scene.add_child(lecteur)
	lecteur.global_position = ou
	lecteur.finished.connect(lecteur.queue_free)
	lecteur.play()


static func _fabriquer(nom: String) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(nom)
	match nom:
		"fendre":   # souffle : bruit filtré dont la « couleur » monte puis descend
			s = _bruit_balaye(hasard, 0.28, 600.0, 3200.0, 0.55)
		"roulade":
			s = _bruit_balaye(hasard, 0.35, 300.0, 900.0, 0.4)
		"impact":   # choc sourd + craquement
			s = _melange(_coup_sourd(0.25, 90.0, 40.0, 0.9), _bruit_balaye(hasard, 0.12, 2500.0, 800.0, 0.6))
		"bouclier":   # métal : quelques partiels qui s'éteignent
			s = _melange(_metal([523.0, 1187.0, 1840.0, 2650.0], 0.5, 0.5), _bruit_balaye(hasard, 0.05, 4000.0, 2000.0, 0.5))
		"parade_parfaite":
			s = _melange(_metal([880.0, 1320.0, 1760.0, 2640.0, 3520.0], 0.9, 0.55), _coup_sourd(0.2, 140.0, 70.0, 0.5))
		"givre":
			s = _melange(_bruit_balaye(hasard, 0.6, 5000.0, 1500.0, 0.35), _metal([1568.0, 2093.0, 2637.0], 0.7, 0.25))
		"niveau":
			s = _arpege([523.25, 659.25, 783.99, 1046.5], 0.11, 0.9)
		"aie":
			s = _coup_sourd(0.22, 160.0, 90.0, 0.6)
		"rugissement":   # grondement : basse rugueuse modulée
			s = _grondement(hasard, 1.3, 70.0, 0.85)
		"grogne":
			s = _grondement(hasard, 0.45, 95.0, 0.6)
		"fracas":   # le sol qui tremble
			s = _melange(_coup_sourd(0.7, 55.0, 25.0, 1.0), _bruit_balaye(hasard, 0.5, 900.0, 150.0, 0.7))
		"mort_monstre":
			s = _grondement(hasard, 1.0, 55.0, 0.8)
		_:
			s = _coup_sourd(0.1, 200.0, 100.0, 0.5)
	return _vers_wav(s)


static func _bruit_balaye(h: RandomNumberGenerator, duree: float, f0: float, f1: float, volume: float) -> PackedFloat32Array:
	var n := int(duree * FREQ)
	var r := PackedFloat32Array()
	r.resize(n)
	var bas := 0.0
	var bas2 := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, sin(t * PI * 0.5))
		var a := clampf(TAU * f / FREQ, 0.0, 1.0)
		bas += (h.randf_range(-1.0, 1.0) - bas) * a
		bas2 += (bas - bas2) * a
		var enveloppe := sin(t * PI) * (1.0 - t * 0.3)
		r[i] = (bas - bas2 * 0.5) * enveloppe * volume * 2.2
	return r


static func _coup_sourd(duree: float, f0: float, f1: float, volume: float) -> PackedFloat32Array:
	var n := int(duree * FREQ)
	var r := PackedFloat32Array()
	r.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(f0, f1, t) / FREQ
		r[i] = sin(phase) * exp(-t * 6.0) * volume * minf(1.0, i / 40.0)
	return r


static func _metal(partiels: Array, duree: float, volume: float) -> PackedFloat32Array:
	var n := int(duree * FREQ)
	var r := PackedFloat32Array()
	r.resize(n)
	for i in n:
		var t := float(i) / FREQ
		var v := 0.0
		for k in partiels.size():
			v += sin(TAU * float(partiels[k]) * t) * exp(-t * (5.0 + k * 3.0)) / (1.0 + k * 0.6)
		r[i] = v * volume * 0.45 * minf(1.0, i / 20.0)
	return r


static func _arpege(notes: Array, pas: float, volume: float) -> PackedFloat32Array:
	var duree := pas * notes.size() + 0.6
	var n := int(duree * FREQ)
	var r := PackedFloat32Array()
	r.resize(n)
	for k in notes.size():
		var debut := int(k * pas * FREQ)
		for i in range(debut, n):
			var t := float(i - debut) / FREQ
			var f: float = notes[k]
			r[i] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-t * 3.5) * volume * 0.3
	return r


static func _grondement(h: RandomNumberGenerator, duree: float, f: float, volume: float) -> PackedFloat32Array:
	var n := int(duree * FREQ)
	var r := PackedFloat32Array()
	r.resize(n)
	var phase := 0.0
	var bruit := 0.0
	for i in n:
		var t := float(i) / n
		var vib := 1.0 + 0.08 * sin(TAU * 7.0 * i / FREQ) + 0.05 * sin(TAU * 13.0 * i / FREQ)
		phase += TAU * f * vib * (1.0 + 0.25 * sin(t * PI)) / FREQ
		bruit += (h.randf_range(-1.0, 1.0) - bruit) * 0.08
		var dent := fposmod(phase / TAU, 1.0) * 2.0 - 1.0
		var enveloppe := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.6, 1.0, t))
		r[i] = (dent * 0.55 + sin(phase * 0.5) * 0.4 + bruit * 1.6) * enveloppe * volume * 0.6
	return r


static func _melange(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var n := maxi(a.size(), b.size())
	var r := PackedFloat32Array()
	r.resize(n)
	for i in n:
		r[i] = (a[i] if i < a.size() else 0.0) + (b[i] if i < b.size() else 0.0)
	return r


static func _vers_wav(s: PackedFloat32Array) -> AudioStreamWAV:
	var octets := PackedByteArray()
	octets.resize(s.size() * 2)
	for i in s.size():
		octets.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = octets
	return w
