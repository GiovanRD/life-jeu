class_name Intro
extends Node3D
## Cinématique d'ouverture, calée sur la voix (audio/intro/narration_intro.mp3, 63 s) et sur sa musique
## (audio/intro/musique_intro.wav, composée par outils/composer_musique_intro.py).
##
## Un papillon doré traverse le royaume au coucher du soleil pendant que la voix raconte l'histoire des
## LIFE. Chaque passage tombe sur sa phrase :
##   · « Le nôtre s'appelle Aurélia » : il passe les remparts, la Cité apparaît ;
##   · « … ils se retrouvent. Ceux qu'on appelle… les LIFE » : il plonge sur la Grande Place et frôle
##     le banc où le personnage est assis (gerbe d'or) ;
##   · « … devient un papillon d'or » : une nuée de papillons dorés s'envole de lui ;
##   · « Cela fait un an… » : il remonte le grand escalier et la façade du monument ;
##   · « Mais au nord… l'Oubli » : les couleurs du monde se fanent, un vent froid se lève ;
##   · il se pose sur la pointe de la flèche : éclat de lumière, onde dorée, les couleurs reviennent.
## La caméra recule alors d'un seul mouvement jusqu'au personnage, assis sur son banc. Titre, puis le
## joueur prend la main : il se lève dès qu'il bouge.
##
## Un appui long (1 s : clic, toucher ou touche) passe la scène. « -- --sans-intro » l'évite.
## Une seconde voix facultative (audio/intro/narration_intro_fin.mp3, la « partie 2 » du LISEZMOI)
## est jouée pendant que le papillon se pose.

signal terminee

const CHEMIN_VOIX := "res://audio/intro/narration_intro"
const CHEMIN_VOIX_FIN := "res://audio/intro/narration_intro_fin"
const CHEMIN_MUSIQUE := "res://audio/intro/musique_intro"
const MODELE_PAPILLON := "res://modeles/personnages/papillon_dore.scn"
const DUREE_REFERENCE := 63.16   # durée de la voix sur laquelle sont calés les repères ci-dessous
const POSE := 66.5               # le papillon se pose (juste après « l'Oubli »)
const MAINTIEN := 3.0            # papillon posé, en gros plan, avant le recul
const DEZOOM := 10.0             # durée du recul jusqu'au personnage
const TITRE := 4.5
const PLAN_LARGE := 3.0          # au début, la caméra reste fixe et regarde le papillon s'éloigner…
const RACCORD := 5.0             # … puis se met à le suivre
const APPUI_PASSER := 1.0
const GERBE_LIFE := 22.9         # « … les LIFE »
const NUEE := 42.5               # « … un papillon d'or »
const OMBRE_DEBUT := 53.3        # « Mais au nord… »
const OMBRE_FIN := 62.9          # « … l'Oubli »

## Trajet du papillon : [point (mètres depuis le centre de la place, -Z = vers le monument), instant].
const TRAJET := [
	[Vector3(-170, 28, 130), 0.0],     # la campagne au sud-ouest
	[Vector3(-140, 26, 95), 6.0],
	[Vector3(-75, 22, 48), 13.0],      # les remparts et les toits : « Aurélia »
	[Vector3(-25, 14, 24), 19.5],      # au-dessus de la place
	[Vector3(9, 7, 3), 23.2],          # au ras du banc du joueur : « les LIFE »
	[Vector3(14, 9, -14), 27.0],       # tour de la fontaine
	[Vector3(-2, 11, -27), 31.0],
	[Vector3(-16, 9, -12), 35.0],
	[Vector3(-8, 8, 12), 39.0],
	[Vector3(10, 10, -4), 43.0],       # « un papillon d'or »
	[Vector3(0, 16, -32), 48.0],       # le grand escalier
	[Vector3(18, 30, -46), 53.0],      # la façade et ses ailes
	[Vector3(0, 42, -44), 57.0],
	[Vector3(-16, 50, -50), 61.0],
	[Vector3(-4, 57, -56), 64.5],
]

## Sous-titres : [début, fin, texte], d'après les phrases repérées dans la voix.
const RECIT := [
	[0.06, 3.21, "Il existe des royaumes… qu'on ne trouve sur aucune carte."],
	[3.92, 6.13, "Ils naissent d'un rire partagé tard dans la nuit."],
	[6.63, 8.46, "D'une voix familière, au bout d'un écran."],
	[8.82, 11.74, "D'une main tendue… à quelqu'un qu'on ne connaissait pas encore."],
	[12.34, 13.8, "Le nôtre s'appelle Aurélia."],
	[14.19, 19.03, "En son cœur s'élève la Cité de la Chrysalide, sous un ciel qui n'en finit jamais de rougir."],
	[19.51, 21.45, "Et chaque soir, sur sa Grande Place, ils se retrouvent."],
	[21.75, 23.77, "Ceux qu'on appelle… les LIFE."],
	[24.14, 26.9, "Au début, ce n'étaient que des inconnus."],
	[26.9, 30.73, "Des pseudos, des messages, des voix qui se croisaient par hasard."],
	[31.27, 34.79, "Puis les soirées se sont allongées. Les fous rires sont devenus des souvenirs…"],
	[35.13, 36.8, "et les souvenirs, une famille."],
	[37.23, 40.46, "Car ici, rien de ce qu'on partage ne se perd jamais tout à fait."],
	[40.77, 43.0, "Chaque instant vécu ensemble devient un papillon d'or…"],
	[43.0, 46.64, "qui garde en lui un éclat de lumière. Pour toujours."],
	[47.17, 49.9, "Cela fait un an que les LIFE écrivent leur histoire."],
	[49.9, 52.87, "Un an de rencontres, de nuits blanches… et de promesses."],
	[53.34, 55.8, "Mais au nord, au-delà des Jardins du Crépuscule, quelque chose s'éveille."],
	[56.1, 61.0, "Une ombre, née de tous les moments que personne n'a pris le temps de partager."],
	[61.5, 62.9, "On l'appelle… l'Oubli."],
]
## Sous-titres de la seconde voix facultative, répartis sur sa durée.
const RECIT_FIN := [
	"Ce soir, la Cité fête sa première année.",
	"Les lanternes s'allument… le papillon se pose…",
	"et quelque part sur la place, une histoire attend qu'on vienne l'écrire.",
	"La tienne.",
]

var joueur: Joueur
var place: GrandePlace
var chat: Chat
var interface: CanvasLayer
var environnement: Environment

var _t := 0.0
var _e := 1.0                 # échelle des repères (1 avec la voix de référence)
var _vol := POSE              # fin du vol, à l'échelle
var _phase := "vol"           # vol, pose, recul, titre, attente
var _voix: AudioStreamPlayer
var _voix_fin: AudioStreamPlayer
var _musique: AudioStreamPlayer
var _camera: Camera3D
var _evenements := {}         # nom -> déjà joué

var _courbe: Curve3D
var _longueur := 0.0
var _instants := PackedFloat32Array()
var _distances := PackedFloat32Array()
var _pentes := PackedFloat32Array()
var _pose_papillon := Vector3.ZERO
var _camera_depart := Vector3.ZERO
var _vise_depart := Vector3.ZERO
var _gros_plan := Vector3.ZERO
var _cam_suivi := Vector3.ZERO
var _vise_suivi := Vector3.ZERO
var _cap_camera := Vector3.FORWARD
var _pos_route := Vector3.ZERO
var _debut_recul := Transform3D()
var _fov_recul := 40.0
var _saturation := 1.0
var _luminosite := 1.0

var _papillon: Node3D
var _ailes: Array[Node3D] = []
var _traine: CPUParticles3D
var _halo: OmniLight3D
var _mat_point: StandardMaterial3D
var _cap := Vector3.FORWARD
var _phase_ailes := 0.0
var _roulis := 0.0
var _vitesse := 0.0

var _calque: CanvasLayer
var _bande_haut: ColorRect
var _bande_bas: ColorRect
var _voile: ColorRect
var _sous_titre: Label
var _titre: Control
var _aide: Label
var _bandes := 0.0
var _repliques: Array = []    # [début, fin, texte]
var _appui := false
var _maintenu := 0.0
var _aide_visible := 0.0
var _passe := false


func _ready() -> void:
	_installer_joueur()
	_creer_papillon()
	_creer_calque()

	_camera = Camera3D.new()
	_camera.fov = 55.0
	_camera.far = 3200.0
	add_child(_camera)
	_camera.make_current()

	_voix = _lecteur(CHEMIN_VOIX, _bus_recit(), 0.0)
	_voix_fin = _lecteur(CHEMIN_VOIX_FIN, _bus_recit(), 0.0)
	_musique = _lecteur(CHEMIN_MUSIQUE, "Master", -3.0)
	if _voix:
		_e = _voix.stream.get_length() / DUREE_REFERENCE
	_vol = POSE * _e
	for r: Array in RECIT:
		_repliques.append([r[0] * _e, r[1] * _e, r[2]])
	if _voix_fin:
		_planifier(RECIT_FIN, _vol - 2.0, _vol - 2.0 + _voix_fin.stream.get_length())
	if environnement:
		_saturation = environnement.adjustment_saturation
		_luminosite = environnement.adjustment_brightness
	_construire_trajet()

	_cam_suivi = _camera_depart
	_placer_papillon(0.0, 0.0)
	_cap_camera = _cap
	_vise_suivi = _pos_route + _cap * 0.8
	_camera.look_at_from_position(_camera_depart, _vise_depart, Vector3.UP)
	if _voix:
		_voix.play()
	if _musique:
		_musique.play()
	create_tween().tween_property(self, "_bandes", 1.0, 1.5).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_voile, "color:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)


## Le personnage s'assoit sur un banc de la place, face à la fontaine ; sa caméra regarde le monument,
## un peu par en dessous. L'interface et le chat disparaissent le temps de la scène.
func _installer_joueur() -> void:
	var banc := Transform3D(Basis(), Vector3(8.0, 0.0, 0.0))
	if not place.bancs.is_empty():
		banc = place.bancs[0]
	var tb := place.global_transform * banc
	var face := Vector3(tb.basis.z.x, 0.0, tb.basis.z.z).normalized()
	var pied := tb.origin - face * 0.03 + Vector3(0, 0.03, 0)
	joueur.controle_actif = false
	joueur.asseoir(pied, face)
	var vers := place.to_global(place.sommet_monument) - pied
	joueur.regler_camera(atan2(-vers.x, -vers.z), 0.2)
	if interface:
		interface.visible = false
		interface.process_mode = Node.PROCESS_MODE_DISABLED
	if chat:
		chat.attache = "cache"


# ---------------------------------------------------------------- sons

func _charger_son(base: String) -> AudioStream:
	for extension in ["mp3", "ogg", "wav"]:
		var chemin: String = base + "." + extension
		if ResourceLoader.exists(chemin):
			return load(chemin)
		# Fichier déposé mais pas encore importé par l'éditeur : on le lit directement.
		if FileAccess.file_exists(chemin):
			match extension:
				"mp3":
					return AudioStreamMP3.load_from_file(chemin)
				"ogg":
					return AudioStreamOggVorbis.load_from_file(chemin)
				"wav":
					return AudioStreamWAV.load_from_file(chemin)
	return null


func _lecteur(base: String, bus: String, volume_db: float) -> AudioStreamPlayer:
	var flux := _charger_son(base)
	if flux == null:
		return null
	var l := AudioStreamPlayer.new()
	l.stream = flux
	l.bus = bus
	l.volume_db = volume_db
	add_child(l)
	return l


## Bus « Récit » : la voix passe dans une légère réverbération de grande salle, comme un conte qu'on
## raconterait sous la voûte du monument.
func _bus_recit() -> String:
	if AudioServer.get_bus_index("Recit") == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Recit")
		AudioServer.set_bus_send(i, "Master")
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.55
		reverb.damping = 0.6
		reverb.spread = 0.8
		reverb.predelay_msec = 30.0
		reverb.dry = 1.0
		reverb.wet = 0.14
		AudioServer.add_bus_effect(i, reverb)
	return "Recit"


# ---------------------------------------------------------------- trajet

## Courbe lisse (Catmull-Rom) par les points du trajet jusqu'à la pointe de la flèche ; la distance
## parcourue suit les instants de passage, avec une vitesse qui varie sans à-coups.
func _construire_trajet() -> void:
	var o := place.global_position
	var points: Array[Vector3] = []
	for etape: Array in TRAJET:
		var p: Vector3 = etape[0]
		var g := o + p
		if Vector2(p.x, p.z).length() > 60.0:
			g.y = maxf(g.y, Relief.hauteur(g.x, g.z) + 14.0)   # jamais au ras des collines
		points.append(g)
		_instants.append(float(etape[1]) * _e)
	_pose_papillon = place.to_global(place.sommet_monument) + Vector3(0, 0.04, 0)
	points.append(_pose_papillon)
	_instants.append(_vol)

	_courbe = Curve3D.new()
	_courbe.bake_interval = 0.5
	for i in points.size():
		var avant := points[maxi(i - 1, 0)]
		var apres := points[mini(i + 1, points.size() - 1)]
		var poignee := (apres - avant) / 6.0
		_courbe.add_point(points[i], -poignee, poignee)
	_longueur = _courbe.get_baked_length()
	for p in points:
		_distances.append(_courbe.get_closest_offset(p))
	_distances[0] = 0.0
	_distances[_distances.size() - 1] = _longueur
	for i in range(1, _distances.size()):
		_distances[i] = maxf(_distances[i], _distances[i - 1] + 0.1)

	# Pentes (vitesses) aux points de passage, sans dépassement (Fritsch-Carlson) ; départ et arrivée à
	# l'arrêt.
	var n := points.size()
	_pentes.resize(n)
	for i in n:
		if i == 0 or i == n - 1:
			_pentes[i] = 0.0
			continue
		var a := (_distances[i] - _distances[i - 1]) / (_instants[i] - _instants[i - 1])
		var b := (_distances[i + 1] - _distances[i]) / (_instants[i + 1] - _instants[i])
		_pentes[i] = minf((a + b) * 0.5, 3.0 * minf(a, b))

	# Premier plan : la caméra est juste derrière le papillon, tournée vers la Cité au loin.
	var depart := (points[1] - points[0]).normalized()
	_camera_depart = points[0] - depart * 1.8 + Vector3(0, 0.4, 0)
	_vise_depart = o + Vector3(0, 20, -20)
	# Gros plan final : du côté du personnage, un peu au-dessus du papillon, le couchant derrière lui.
	var vers_joueur := joueur.global_position - _pose_papillon
	vers_joueur.y = 0.0
	_gros_plan = _pose_papillon + vers_joueur.normalized() * 1.7 + Vector3(0, 0.3, 0)


## Distance parcourue sur le trajet au temps t (interpolation d'Hermite entre les points de passage).
func _distance(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= _vol:
		return _longueur
	var i := 0
	while i < _instants.size() - 2 and t > _instants[i + 1]:
		i += 1
	var h := _instants[i + 1] - _instants[i]
	var u := (t - _instants[i]) / h
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * _distances[i] + (u3 - 2 * u2 + u) * h * _pentes[i] \
			+ (-2 * u3 + 3 * u2) * _distances[i + 1] + (u3 - u2) * h * _pentes[i + 1]


func _process(delta: float) -> void:
	# Le temps suit la voix quand elle joue : images et sous-titres restent calés sur elle.
	# L'horloge avance à la cadence de l'image ; la position audio (qui avance par paquets)
	# ne sert qu'à la recaler en douceur, sinon le papillon et la caméra tremblent.
	_t += delta
	if _voix and _voix.playing:
		var audio := _voix.get_playback_position() + AudioServer.get_time_since_last_mix() \
				- AudioServer.get_output_latency()
		var ecart_audio := audio - _t
		if absf(ecart_audio) > 0.3:
			_t = audio
		else:
			_t += ecart_audio * minf(1.0, 0.8 * delta)
	_gerer_appui(delta)
	_mettre_a_jour_calque()
	if not _passe:
		_moments_magiques()

	match _phase:
		"vol", "pose":
			_placer_papillon(_t, delta)
			_cadrer_vol(delta)
			if _t >= _vol + MAINTIEN:
				_phase = "recul"
				_debut_recul = _camera.global_transform
				_fov_recul = _camera.fov
			elif _t >= _vol:
				_phase = "pose"
		"recul":
			_placer_papillon(_t, delta)
			_cadrer_recul()
		"titre":
			_placer_papillon(_t, delta)
		"attente":
			_placer_papillon(_t, delta)
			var entree := Input.get_vector("gauche", "droite", "avancer", "reculer")
			if entree.length() > 0.3 or joueur.direction_joystick.length() > 0.3 \
					or Input.is_action_just_pressed("sauter"):
				joueur.se_lever()
				if chat:
					chat.attache = ""
				if _musique:
					create_tween().tween_property(_musique, "volume_db", -40.0, 3.0)
				terminee.emit()
				_partir.call_deferred()


## Le papillon et la musique s'effacent doucement avant de libérer la scène.
func _partir() -> void:
	_phase = "fin"
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_callback(queue_free)


# ---------------------------------------------------------------- moments magiques

func _moments_magiques() -> void:
	if _une_fois("life", GERBE_LIFE * _e):
		_gerbe(60, 0.9, 2.5)
	if _une_fois("nuee", NUEE * _e):
		_nuee()
	if _voix_fin and _une_fois("voix_fin", _vol - 2.0):
		_voix_fin.play()
	if _une_fois("pose", _vol):
		_gerbe(140, 2.2, 3.0)
		_onde_doree()
		var t := create_tween().set_parallel()
		t.tween_property(_halo, "light_energy", 9.0, 0.25).set_trans(Tween.TRANS_EXPO)
		t.tween_property(_halo, "omni_range", 16.0, 0.25)
		t.chain().tween_property(_halo, "light_energy", 1.8, 2.5).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(_halo, "omni_range", 4.5, 2.5)
	# L'Oubli : les couleurs du monde se fanent, puis le papillon les rend en se posant.
	if environnement:
		var fane := smoothstep(OMBRE_DEBUT * _e, OMBRE_FIN * _e, _t) * (1.0 - smoothstep(_vol, _vol + 2.5, _t))
		environnement.adjustment_saturation = lerpf(_saturation, _saturation * 0.4, fane)
		environnement.adjustment_brightness = lerpf(_luminosite, _luminosite * 0.8, fane)


func _une_fois(nom: String, instant: float) -> bool:
	if _t < instant or _evenements.has(nom):
		return false
	_evenements[nom] = true
	return true


## Gerbe de poussière d'or autour du papillon.
func _gerbe(nombre: int, vitesse: float, duree: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = nombre
	p.lifetime = duree
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = vitesse * 0.3
	p.initial_velocity_max = vitesse
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.gravity = Vector3(0, -0.15, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.scale_amount_curve = _courbe_fondu()
	p.color = Color(1.8, 1.25, 0.55)
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	q.material = _mat_point
	p.mesh = q
	add_child(p)
	p.global_position = _papillon.global_position
	p.emitting = true
	get_tree().create_timer(duree + 0.5).timeout.connect(p.queue_free)


## « Chaque instant vécu ensemble devient un papillon d'or » : une nuée de papillons dorés s'envole.
func _nuee() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 36
	p.lifetime = 7.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.12, 0)
	p.damping_min = 0.2
	p.damping_max = 0.5
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var fondu := Curve.new()
	fondu.add_point(Vector2(0, 0.2))
	fondu.add_point(Vector2(0.1, 1))
	fondu.add_point(Vector2(0.8, 1))
	fondu.add_point(Vector2(1, 0))
	p.scale_amount_curve = fondu
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/papillon.gdshader")
	mat.set_shader_parameter("energie", 3.0)
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.28)
	q.material = mat
	p.mesh = q
	add_child(p)
	p.global_position = _papillon.global_position
	p.emitting = true
	get_tree().create_timer(8.0).timeout.connect(p.queue_free)


## Onde dorée qui part de la flèche et s'étend sur toute la Cité.
func _onde_doree() -> void:
	var anneau := MeshInstance3D.new()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.97
	tore.outer_radius = 1.0
	tore.rings = 96
	tore.ring_segments = 6
	anneau.mesh = tore
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(2.2, 1.5, 0.6, 0.9)
	mat.disable_fog = true
	anneau.material_override = mat
	anneau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anneau)
	anneau.global_position = _pose_papillon
	anneau.scale = Vector3.ONE * 0.5
	var t := create_tween().set_parallel()
	t.tween_property(anneau, "scale", Vector3.ONE * 160.0, 3.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(anneau.queue_free)


# ---------------------------------------------------------------- caméra

func _cadrer_vol(delta: float) -> void:
	# La caméra suit la trajectoire (sans le petit rebond des battements d'ailes),
	# avec un cap et une visée amortis : un travelling fluide, pas une caméra à l'épaule.
	var pos := _pos_route
	_cap_camera = _cap_camera.slerp(_cap, 1.0 - exp(-1.2 * delta)).normalized()
	var horizontal := Vector3(_cap_camera.x, 0.0, _cap_camera.z)
	horizontal = horizontal.normalized() if horizontal.length() > 0.01 else Vector3.FORWARD
	var droite := horizontal.cross(Vector3.UP)
	# Derrière le papillon, un peu au-dessus, en tournant lentement d'un côté à l'autre.
	var voulu := pos - horizontal * 2.6 + Vector3.UP * 0.7 + droite * 0.9 * sin(_t * 0.13)
	_cam_suivi = _cam_suivi.lerp(voulu, 1.0 - exp(-2.0 * delta))
	_vise_suivi = _vise_suivi.lerp(pos + _cap_camera * 0.8, 1.0 - exp(-3.0 * delta))
	var w := smoothstep(PLAN_LARGE, PLAN_LARGE + RACCORD, _t)
	var cam := _camera_depart.lerp(_cam_suivi, w)
	var vise := _vise_depart.lerp(_vise_suivi, w)
	# À l'arrivée, gros plan sur le papillon qui se pose.
	var b := smoothstep(_vol - 4.0, _vol, _t)
	cam = cam.lerp(_gros_plan, b)
	vise = vise.lerp(_pose_papillon + Vector3(0, 0.05, 0), b)
	_camera.fov = lerpf(55.0, 40.0, b)
	_camera.look_at_from_position(cam, vise, Vector3.UP)


## Recul d'un seul mouvement, du gros plan jusqu'à la caméra du joueur (qui regarde le monument) :
## le personnage entre dans l'image par le bas, assis sur son banc.
func _cadrer_recul() -> void:
	var u := clampf((_t - _vol - MAINTIEN) / DEZOOM, 0.0, 1.0)
	var k := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var fin := joueur.camera.global_transform
	var pos := _debut_recul.origin.lerp(fin.origin, k) + Vector3.UP * sin(k * PI) * 4.0
	var base := _debut_recul.basis.orthonormalized().slerp(fin.basis.orthonormalized(), k)
	_camera.global_transform = Transform3D(base, pos)
	_camera.fov = lerpf(_fov_recul, joueur.camera.fov, k)
	if u >= 1.0:
		joueur.camera.make_current()
		_montrer_titre()


# ---------------------------------------------------------------- papillon

func _placer_papillon(t: float, delta: float) -> void:
	var s := _distance(t)
	var pos := _courbe.sample_baked(s, true)
	_pos_route = pos
	var devant := _courbe.sample_baked(minf(s + 0.6, _longueur), true)
	var ecart := devant - pos
	var vitesse_avant := _vitesse
	_vitesse = 0.0 if delta <= 0.0 else _papillon.global_position.distance_to(pos) / delta
	if ecart.length() > 0.05:
		var nouveau := ecart.normalized()
		# Inclinaison dans les virages, selon la vitesse à laquelle le cap tourne.
		if delta > 0.0:
			var lacet := angle_difference(atan2(-_cap.x, -_cap.z), atan2(-nouveau.x, -nouveau.z)) / delta
			_roulis = lerpf(_roulis, clampf(lacet * 0.35, -0.6, 0.6), minf(1.0, 4.0 * delta))
		_cap = nouveau
	var en_vol := clampf(minf(_vitesse, vitesse_avant) / 1.2, 0.0, 1.0) if t < _vol else 0.0
	_roulis *= en_vol

	# Posé, il se tient à plat (seul le cap reste).
	var regard := _cap.lerp(Vector3(_cap.x, 0.0, _cap.z), 1.0 - en_vol).normalized()
	var base := Basis.looking_at(regard, Vector3.UP) * Basis(Vector3.BACK, _roulis)

	# Battements : rapides en vol, avec des moments de vol plané ; posé, il ouvre et referme lentement
	# les ailes, comme un vrai papillon au repos.
	_phase_ailes += delta * TAU * 6.5
	var plane := clampf(0.6 + 0.6 * sin(t * 0.8), 0.25, 1.0)
	var angle_vol := 0.3 + 0.8 * sin(_phase_ailes) * plane
	var angle_pose := lerpf(0.2, 1.35, 0.5 + 0.5 * sin(t * 1.3))
	var angle := lerpf(angle_pose, angle_vol, en_vol)
	_ailes[0].rotation.z = angle
	_ailes[1].rotation.z = -angle

	_papillon.global_transform = Transform3D(base, pos + base.y * sin(_phase_ailes) * 0.025 * en_vol)
	_traine.emitting = en_vol > 0.2


func _creer_papillon() -> void:
	_papillon = Node3D.new()
	_papillon.name = "PapillonDore"
	add_child(_papillon)
	# Le papillon modélisé (outils/animer_modeles.gd) : corps et deux ailes sur charnière.
	if ResourceLoader.exists(MODELE_PAPILLON):
		var modele: Node3D = (load(MODELE_PAPILLON) as PackedScene).instantiate()
		_papillon.add_child(modele)
		for nom in ["AileD", "AileG"]:
			var pivot := modele.find_child(nom, true, false) as Node3D
			if pivot:
				_ailes.append(pivot)
	if _ailes.size() < 2:
		_ailes.clear()
		_papillon_dessine()
	_creer_halo_et_traine()


## Papillon de secours, dessiné par programme (si le modèle manque).
func _papillon_dessine() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/papillon_heros.gdshader")
	var aile := _maillage_aile(0.21, 0.3)
	for cote: float in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position.x = cote * 0.012
		_papillon.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = aile
		mi.material_override = mat
		mi.scale = Vector3(cote, 1, 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		_ailes.append(pivot)

	# Corps et antennes d'or sombre, légèrement lumineux.
	var or_sombre := StandardMaterial3D.new()
	or_sombre.albedo_color = Color("7a4a12")
	or_sombre.emission_enabled = true
	or_sombre.emission = Color("ffb547")
	or_sombre.emission_energy_multiplier = 1.2
	var corps := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.016
	capsule.height = 0.16
	corps.mesh = capsule
	corps.material_override = or_sombre
	corps.rotation.x = PI * 0.5
	corps.position.z = 0.01
	corps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_papillon.add_child(corps)
	for cote: float in [1.0, -1.0]:
		var tige := CylinderMesh.new()
		tige.top_radius = 0.0025
		tige.bottom_radius = 0.003
		tige.height = 0.09
		tige.radial_segments = 6
		tige.rings = 1
		var antenne := MeshInstance3D.new()
		antenne.mesh = tige
		antenne.material_override = or_sombre
		antenne.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sens := Vector3(cote * 0.35, 0.55, -1.0).normalized()
		antenne.transform = Transform3D(Basis(Quaternion(Vector3.UP, sens)), Vector3(0, 0.008, -0.075) + sens * 0.045)
		_papillon.add_child(antenne)


func _creer_halo_et_traine() -> void:
	# Sa lumière dorée (elle éclaire la pierre de la flèche quand il s'y pose).
	_halo = OmniLight3D.new()
	_halo.light_color = Color("ffc060")
	_halo.light_energy = 1.3
	_halo.omni_range = 3.5
	_papillon.add_child(_halo)

	# Traînée de poussière d'or.
	_mat_point = StandardMaterial3D.new()
	_mat_point.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_point.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_point.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_point.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat_point.vertex_color_use_as_albedo = true
	_mat_point.albedo_texture = _point_lumineux()
	_traine = CPUParticles3D.new()
	_traine.amount = 80
	_traine.lifetime = 1.8
	_traine.local_coords = false
	_traine.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_traine.emission_sphere_radius = 0.1
	_traine.direction = Vector3.UP
	_traine.spread = 180.0
	_traine.initial_velocity_min = 0.02
	_traine.initial_velocity_max = 0.15
	_traine.gravity = Vector3(0, -0.2, 0)
	_traine.scale_amount_min = 0.5
	_traine.scale_amount_max = 1.2
	_traine.scale_amount_curve = _courbe_fondu()
	_traine.color = Color(1.6, 1.1, 0.5)
	var point := QuadMesh.new()
	point.size = Vector2(0.07, 0.07)
	point.material = _mat_point
	_traine.mesh = point
	_papillon.add_child(_traine)


func _courbe_fondu() -> Curve:
	var fondu := Curve.new()
	fondu.add_point(Vector2(0, 1))
	fondu.add_point(Vector2(1, 0))
	return fondu


## Une aile : quadrilatère à plat, attache sur l'axe du corps (x = 0), pointe vers +x, avant vers -z.
func _maillage_aile(largeur: float, profondeur: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := -profondeur * 0.45
	var z1 := profondeur * 0.55
	var coins := [Vector3(0, 0, z0), Vector3(largeur, 0, z0), Vector3(largeur, 0, z1), Vector3(0, 0, z1)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[i])
		st.add_vertex(coins[i])
	return st.commit()


func _point_lumineux() -> GradientTexture2D:
	var degrade := Gradient.new()
	degrade.set_color(0, Color(1, 1, 1, 1))
	degrade.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = degrade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex


# ---------------------------------------------------------------- bandes noires, sous-titres, titre

func _creer_calque() -> void:
	_calque = CanvasLayer.new()
	_calque.layer = 20
	add_child(_calque)

	_bande_haut = _rect_noir()
	_bande_haut.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bande_bas = _rect_noir()
	_bande_bas.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)

	_sous_titre = Label.new()
	_sous_titre.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sous_titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sous_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sous_titre.add_theme_font_size_override("font_size", 22)
	_sous_titre.add_theme_color_override("font_color", Color("fff3c8"))
	_sous_titre.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_sous_titre.add_theme_constant_override("outline_size", 6)
	_sous_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(_sous_titre)

	_titre = CenterContainer.new()
	_titre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titre.modulate.a = 0.0
	var colonne := VBoxContainer.new()
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	_titre.add_child(colonne)
	for ligne in [["L  I  F  E", 76, Color("fff3c8")], ["Les Fragments d'Aurélia", 30, Color("e8b44c")]]:
		var l := Label.new()
		l.text = ligne[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", ligne[1])
		l.add_theme_color_override("font_color", ligne[2])
		l.add_theme_color_override("font_outline_color", Color(0.09, 0.05, 0.16, 0.85))
		l.add_theme_constant_override("outline_size", 10)
		colonne.add_child(l)
	_calque.add_child(_titre)

	_aide = Label.new()
	_aide.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_aide.offset_left = -340
	_aide.offset_right = -20
	_aide.offset_top = 14
	_aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_aide.add_theme_font_size_override("font_size", 15)
	_aide.add_theme_color_override("font_color", Color("fff3c8"))
	_aide.modulate.a = 0.0
	_calque.add_child(_aide)

	_voile = _rect_noir()
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _rect_noir() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(r)
	return r


## Répartit des répliques entre deux instants, selon leur longueur (plus une petite pause chacune).
func _planifier(lignes: Array, debut: float, fin: float) -> void:
	var total := 0.0
	for l: String in lignes:
		total += l.length() + 25.0
	var t := debut
	for l: String in lignes:
		var d := (fin - debut) * (l.length() + 25.0) / total
		_repliques.append([t, t + d, l])
		t += d


func _mettre_a_jour_calque() -> void:
	var hauteur := get_viewport().get_visible_rect().size.y * 0.11
	_bande_haut.offset_bottom = hauteur * _bandes
	_bande_bas.offset_top = -hauteur * _bandes
	_sous_titre.offset_top = -hauteur
	_sous_titre.offset_left = 60
	_sous_titre.offset_right = -60
	var texte := ""
	var alpha := 0.0
	if _phase in ["vol", "pose", "recul"]:
		for r: Array in _repliques:
			if _t >= r[0] - 0.1 and _t < r[1] + 0.35:
				texte = r[2]
				alpha = clampf(minf(_t - r[0] + 0.1, r[1] + 0.35 - _t) / 0.25, 0.0, 1.0)
				break
	_sous_titre.text = texte
	_sous_titre.modulate.a = alpha
	_aide.modulate.a = clampf(_aide_visible, 0.0, 1.0)


func _montrer_titre() -> void:
	_phase = "titre"
	var t := create_tween()
	t.tween_property(_titre, "modulate:a", 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	t.tween_interval(TITRE - 2.5)
	t.tween_property(_titre, "modulate:a", 0.0, 1.3).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(self, "_bandes", 0.0, 1.3).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_rendre_la_main)


## Le joueur reprend la main, toujours assis : il se lèvera dès qu'il bougera.
func _rendre_la_main() -> void:
	_phase = "attente"
	_calque.visible = false
	joueur.controle_actif = true
	if interface:
		interface.process_mode = Node.PROCESS_MODE_INHERIT
		interface.visible = true


# ---------------------------------------------------------------- passer la scène

func _input(e: InputEvent) -> void:
	if _phase in ["titre", "attente", "fin"] or _passe:
		return
	var appui := -1
	if e is InputEventKey and not (e as InputEventKey).echo:
		appui = 1 if e.is_pressed() else 0
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		appui = 1 if e.is_pressed() else 0
	if appui >= 0:
		_appui = appui == 1
		_aide_visible = 3.0


func _gerer_appui(delta: float) -> void:
	_aide_visible = maxf(0.0, _aide_visible - delta)
	if _phase in ["titre", "attente", "fin"] or _passe:
		return
	_maintenu = _maintenu + delta if _appui else 0.0
	var reste := ceili((APPUI_PASSER - _maintenu) * 3.0)
	_aide.text = "Maintenir pour passer " + "●".repeat(3 - clampi(reste, 0, 3)) + "○".repeat(clampi(reste, 0, 3))
	if _maintenu >= APPUI_PASSER:
		_passer()


## Fondu au noir, papillon posé, couleurs rendues, caméra du joueur, retour de l'image.
func _passer() -> void:
	_passe = true
	_appui = false
	var t := create_tween()
	t.tween_property(_voile, "color:a", 1.0, 0.4)
	t.tween_callback(func() -> void:
		for lecteur in [_voix, _voix_fin]:
			if lecteur:
				lecteur.stop()
		if environnement:
			environnement.adjustment_saturation = _saturation
			environnement.adjustment_brightness = _luminosite
		_t = _vol + MAINTIEN + DEZOOM + 1.0
		_placer_papillon(_t, 0.0)
		joueur.camera.make_current()
		_phase = "titre"
		_bandes = 0.0)
	t.tween_property(_voile, "color:a", 0.0, 0.8)
	t.tween_callback(_rendre_la_main)
