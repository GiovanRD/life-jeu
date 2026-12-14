class_name Chat
extends Node3D
## Le chat-papillon qui accompagne le joueur partout.
##
## Il suit le joueur en marchant dans ses pas (il garde la trace du chemin parcouru par le joueur et
## la suit avec un peu de retard) : il ne traverse donc pas les murs et prend les mêmes escaliers.
## Quand le joueur s'arrête, il vient s'asseoir à côté de lui. S'il n'y a plus de sol sous ses pattes
## (saut, chute, pont), il vole avec ses ailes de papillon. S'il est trop loin, il réapparaît
## dans un nuage d'étincelles.
##
## Le compagnon se choisit (`espece`) : le chat ailé ou le serpent ailé. Les deux portent les mêmes ailes
## de papillon (outils/animer_modeles.gd), qui battent par programme : vite en vol, doucement au repos.
##   - le chat a un squelette et les animations du chat tigré (repos, marche, course, saut) ;
##   - le serpent a son propre squelette, animé par programme (il ondule en avançant, se balance au repos).
##
## Mode photo : `attache` place le compagnon dans les bras du joueur, sur son épaule, sur sa tête,
## sur ses genoux, le fait voler autour de lui, s'asseoir à côté, ou le cache.

const ESPECES := {
	"chat": {"nom": "Chat", "modele": "res://modeles/personnages/chat_anime.scn", "brute": 1.867, "hauteur": 0.52},
	"serpent": {"nom": "Serpent", "modele": "res://modeles/personnages/serpent.scn", "brute": 1.9, "hauteur": 0.62},
}
const AILE := "res://modeles/personnages/aile_chat.res"
const OPTIONS := "user://options.cfg"
const DISTANCE_SUIVI := 1.9            # retard le long du chemin du joueur
const VITESSE_MAX := 10.0
const DISTANCE_TELEPORT := 22.0

var joueur: Joueur
## "chat" ou "serpent" (le choix est gardé d'une partie à l'autre).
var espece := "":
	set(valeur):
		if not ESPECES.has(valeur) or valeur == espece:
			return
		espece = valeur
		if is_inside_tree() and _corps:
			_construire_apparence()
			var options := ConfigFile.new()
			options.load(OPTIONS)
			options.set_value("compagnon", "espece", espece)
			options.save(OPTIONS)
## "" (suit le joueur), "bras", "epaule", "tete", "genoux", "vole", "assis_cote", "cache".
var attache := "":
	set(valeur):
		attache = valeur
		visible = valeur != "cache"

var _corps: Node3D           # pivot animé (bonds, assis…)
var _apparence: Node3D       # le modèle de l'espèce choisie
var _anim: AnimationPlayer
var _noms_anim := {}         # rôle (repos, marche, course, vol) -> nom réel de l'animation
var _ailes: Array[Node3D] = []
var _bases_ailes: Array[Transform3D] = []
var _squelette: Skeleton3D
var _chaines: Array = []     # serpent : [{os, queue, repos, axe_haut, axe_cote}]
var _phase_serpent := 0.0
var _trace: Array[Vector3] = []
var _vitesse := Vector3.ZERO
var _temps := 0.0
var _phase_pas := 0.0
var _immobile := 0.0         # depuis combien de temps le joueur ne bouge plus
var _assis := 0.0            # 0 = debout, 1 = assis (transition douce)
var _vol := 0.0              # 0 = au sol, 1 = en vol
var _sol_y := 0.0
var _etincelles: CPUParticles3D
var _pouf: CPUParticles3D
var _rayon := PhysicsRayQueryParameters3D.new()
# Démo : chasse aux papillons dorés.
const CHASSE_ATTENTE := Vector2(10.0, 18.0)
const CHASSE_RAYON := 6.0
var _proie: PapillonLumiere
var _attente_chasse := 8.0
var _duree_chasse := 0.0


func _ready() -> void:
	if espece == "":
		var options := ConfigFile.new()
		options.load(OPTIONS)
		espece = options.get_value("compagnon", "espece", "chat")
	_corps = Node3D.new()
	add_child(_corps)
	_construire_apparence()
	_etincelles = _creer_etincelles(24, 0.9, false)
	_pouf = _creer_etincelles(40, 0.8, true)
	_rayon.collision_mask = 1
	if joueur:
		global_position = joueur.global_position - joueur.regard() * DISTANCE_SUIVI
		_rayon.exclude = [joueur.get_rid()]


func _physics_process(delta: float) -> void:
	if joueur == null:
		return
	_temps += delta
	var p := joueur.global_position
	if _trace.is_empty() or p.distance_to(_trace[-1]) > 0.3:
		if not _trace.is_empty() and p.distance_to(_trace[-1]) > DISTANCE_TELEPORT:
			_trace.clear()   # le joueur a été déplacé d'un coup
		_trace.append(p)
		if _trace.size() > 300:
			_trace.pop_front()

	var vitesse_joueur := Vector2(joueur.velocity.x, joueur.velocity.z).length()
	_immobile = _immobile + delta if vitesse_joueur < 0.3 and joueur.is_on_floor() else 0.0

	match attache:
		"bras", "epaule", "tete", "genoux":
			_porte(delta)
			return
		"vole":
			_voler_autour(delta)
			return
		"cache":
			global_position = p
			return

	scale = Vector3.ONE
	if _chasser(delta):
		return
	# Où aller : s'asseoir à côté du joueur s'il attend, sinon le suivre dans ses pas.
	var cible := _point_sur_trace(DISTANCE_SUIVI)
	var assis_voulu := false
	if _immobile > 0.7 or attache == "assis_cote":
		var cote := joueur.regard().cross(Vector3.UP)   # à droite du joueur
		var place := p + cote * 0.95 - joueur.regard() * 0.15
		var sol := _sol_sous(place, p.y + 1.0)
		if not is_nan(sol) and absf(sol - p.y) < 0.6:
			cible = Vector3(place.x, sol, place.z)
			assis_voulu = global_position.distance_to(cible) < 0.35

	var ecart := cible - global_position
	var distance := ecart.length()
	if distance > DISTANCE_TELEPORT:
		_teleporter(cible)
		return
	var v_voulue := Vector3.ZERO
	if distance > 0.08:
		v_voulue = ecart / distance * minf(distance * 3.2, VITESSE_MAX)
	_vitesse = _vitesse.lerp(v_voulue, minf(1.0, 10.0 * delta))
	global_position += _vitesse * delta

	# Sol sous le chat : s'il n'y en a pas (ou s'il est loin dessous), il vole.
	var sol_ici := _sol_sous(global_position, global_position.y + 0.8)
	var en_l_air := is_nan(sol_ici) or global_position.y - sol_ici > 0.5
	_vol = move_toward(_vol, 1.0 if en_l_air else 0.0, delta * 3.0)
	_assis = move_toward(_assis, 1.0 if assis_voulu else 0.0, delta * 2.5)
	_etincelles.emitting = _vol > 0.5

	# Orientation : vers où il marche ; assis, il regarde dans le même sens que le joueur.
	var horizontale := Vector2(_vitesse.x, _vitesse.z)
	var angle := rotation.y
	if horizontale.length() > 0.25:
		angle = atan2(horizontale.x, horizontale.y)
	elif _assis > 0.5:
		angle = joueur.orientation_corps() + PI
	rotation.y = lerp_angle(rotation.y, angle, minf(1.0, 8.0 * delta))
	_animer_corps(delta, horizontale.length())


## Démo : de temps en temps, le compagnon s'envole attraper un papillon doré tout proche (bonus d'aide).
## Rend vrai tant qu'il chasse (il ne suit alors plus le joueur).
func _chasser(delta: float) -> bool:
	var nuee := get_tree().get_first_node_in_group("nuee") as Nuee
	if nuee == null or nuee.partie == null or nuee.partie.etat != Partie.Etat.JEU:
		_proie = null
		return false
	if _proie == null or not is_instance_valid(_proie) or not _proie.capturable():
		_proie = null
		_attente_chasse -= delta
		if _attente_chasse > 0.0:
			return false
		_attente_chasse = randf_range(CHASSE_ATTENTE.x, CHASSE_ATTENTE.y)
		_proie = nuee.dore_proche(global_position + Vector3(0, 1.0, 0), CHASSE_RAYON)
		_duree_chasse = 0.0
		if _proie == null:
			_attente_chasse = 2.0
			return false
	_duree_chasse += delta
	var cible := _proie.global_position
	var ecart := cible - global_position
	if ecart.length() < 0.6:
		nuee.attraper_par_compagnon(cible)
		_proie = null
		_teleporter_doux()
		return false
	if _duree_chasse > 3.5 or joueur.global_position.distance_to(global_position) > 14.0:
		_proie = null
		return false
	_vitesse = _vitesse.lerp(ecart.normalized() * 7.5, minf(1.0, 6.0 * delta))
	global_position += _vitesse * delta
	_vol = move_toward(_vol, 1.0, delta * 5.0)
	_assis = 0.0
	_etincelles.emitting = true
	rotation.y = lerp_angle(rotation.y, atan2(_vitesse.x, _vitesse.z), minf(1.0, 10.0 * delta))
	_animer_corps(delta, _vitesse.length())
	return true


## Petit nuage d'étincelles après une prise (il redescend ensuite tout seul vers le joueur).
func _teleporter_doux() -> void:
	_pouf.global_position = global_position + Vector3(0, 0.25, 0)
	_pouf.restart()


## Point de la trace du joueur situé `retard` mètres derrière lui.
func _point_sur_trace(retard: float) -> Vector3:
	var reste := retard
	var precedent := joueur.global_position
	for i in range(_trace.size() - 1, -1, -1):
		var d := precedent.distance_to(_trace[i])
		if d >= reste:
			return precedent.lerp(_trace[i], reste / d)
		reste -= d
		precedent = _trace[i]
	return global_position if _trace.size() < 2 else _trace[0]


func _sol_sous(point: Vector3, depuis: float) -> float:
	_rayon.from = Vector3(point.x, depuis, point.z)
	_rayon.to = Vector3(point.x, depuis - 6.0, point.z)
	var r := get_world_3d().direct_space_state.intersect_ray(_rayon)
	return r.position.y if r else NAN


func _animer_corps(delta: float, vitesse: float) -> void:
	_phase_pas += delta * (4.0 + vitesse * 2.6)
	var respiration := sin(_temps * 2.4) * 0.012
	var t := Transform3D()
	var envol := _vol * (0.12 + sin(_temps * 3.0) * 0.08)
	if espece == "serpent":
		# Le serpent glisse : pas de bonds, il se dresse un peu plus quand il vole.
		t.origin = Vector3(0, envol, 0)
		t.basis = Basis.from_scale(Vector3(1.0, 1.0 + respiration, 1.0))
		_animer_serpent(delta, vitesse)
	else:
		# Assis : l'arrière-train se pose, le buste se relève.
		t.basis = Basis(Vector3.RIGHT, -0.2 * _assis)
		t.origin = Vector3(0, -0.03 * _assis + envol, 0)
		t.basis = t.basis * Basis.from_scale(Vector3(1.0, 1.0 + respiration, 1.0 - 0.05 * _assis))
		_animer_chat(vitesse)
	_corps.transform = t
	_battre_des_ailes()


# ---------------------------------------------------------------- apparence

## Construit (ou reconstruit, si on change de compagnon) le modèle de l'espèce choisie.
func _construire_apparence() -> void:
	if _apparence:
		_apparence.queue_free()
	_apparence = null
	_anim = null
	_noms_anim = {}
	_ailes.clear()
	_bases_ailes.clear()
	_squelette = null
	_chaines.clear()
	var donnees: Dictionary = ESPECES[espece]
	var scene: PackedScene = load(donnees["modele"]) if ResourceLoader.exists(donnees["modele"]) else null
	if scene == null:
		push_warning("Compagnon : modèle introuvable " + String(donnees["modele"]))
		return
	_apparence = scene.instantiate()
	_apparence.scale = Vector3.ONE * (float(donnees["hauteur"]) / float(donnees["brute"]))
	_corps.add_child(_apparence)
	for mi: MeshInstance3D in _apparence.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mi.name == "Corps" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var squelettes := _apparence.find_children("*", "Skeleton3D", true, false)
	_squelette = squelettes[0] if not squelettes.is_empty() else null

	var lecteurs := _apparence.find_children("*", "AnimationPlayer", true, false)
	if not lecteurs.is_empty():
		_anim = lecteurs[0]
		# (Godot retire le suffixe « _Loop » des noms à l'import : « Jump_Loop » devient « Jump ».)
		var voulus := {"repos": ["Idle"], "marche": ["Walk"], "course": ["Run"], "vol": ["Jump_Loop", "Jump"]}
		for a in _anim.get_animation_list():
			var court := String(a).get_slice("|", String(a).get_slice_count("|") - 1)
			for role: String in voulus:
				if court in voulus[role] and not _noms_anim.has(role):
					_noms_anim[role] = a
					_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR

	# Ailes : déjà dans le modèle du chat ; on les accroche au serpent.
	if espece == "serpent" and _squelette:
		_preparer_serpent()
	for nom in ["AileD", "AileG"]:
		var pivot := _apparence.find_child(nom, true, false) as Node3D
		if pivot:
			_ailes.append(pivot)
			_bases_ailes.append(pivot.transform)


func _jouer(role: String, fondu := 0.25) -> void:
	if _anim and _noms_anim.has(role) and _anim.current_animation != _noms_anim[role]:
		_anim.play(_noms_anim[role], fondu)


func _animer_chat(vitesse: float) -> void:
	if _anim == null:
		return
	if _vol > 0.5:
		_jouer("vol", 0.3)
		_anim.speed_scale = 0.6
	elif vitesse > 2.8:
		_jouer("course", 0.25)
		_anim.speed_scale = clampf(vitesse / 5.0, 0.7, 1.6)
	elif vitesse > 0.25:
		_jouer("marche", 0.25)
		_anim.speed_scale = clampf(vitesse / 1.4, 0.6, 1.8)
	else:
		_jouer("repos", 0.4)
		_anim.speed_scale = 1.0


## Battements : rapides et amples en vol, lents et légers au repos (les ailes respirent).
func _battre_des_ailes() -> void:
	var angle := 0.0
	if _vol > 0.01:
		angle = lerpf(0.0, sin(_temps * 22.0) * 0.75 + 0.15, _vol)
	angle += (1.0 - _vol) * (sin(_temps * 1.6) * 0.07 + maxf(0.0, sin(_temps * 0.45)) * 0.12)
	for i in _ailes.size():
		_ailes[i].transform = _bases_ailes[i] * Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO)


## Serpent : retrouve les chaînes d'os (la queue, et les deux chaînes du buste jusqu'à la tête)
## et lui accroche les ailes du chat dans le dos.
func _preparer_serpent() -> void:
	var sq := _squelette
	var depart := sq.find_bone("Bone_000")
	if depart < 0:
		return
	var plus_basse := INF
	for enfant in sq.get_bone_children(depart):
		var os := PackedInt32Array()
		var b := enfant
		while b >= 0:
			os.append(b)
			var suivants := sq.get_bone_children(b)
			b = suivants[0] if not suivants.is_empty() else -1
		var chaine := {"os": os, "queue": false, "repos": [], "axe_haut": [], "axe_cote": []}
		for o in os:
			var g := sq.get_bone_global_rest(o)
			chaine["repos"].append(sq.get_bone_rest(o).basis.get_rotation_quaternion())
			# Axes du squelette (le cobra regarde vers +X) exprimés dans le repère de chaque os.
			chaine["axe_haut"].append((g.basis.inverse() * Vector3.UP).normalized())
			chaine["axe_cote"].append((g.basis.inverse() * Vector3.BACK).normalized())
		_chaines.append(chaine)
		var fin_y := sq.get_bone_global_rest(os[os.size() - 1]).origin.y
		if fin_y < plus_basse:
			plus_basse = fin_y
	for chaine: Dictionary in _chaines:
		var os: PackedInt32Array = chaine["os"]
		chaine["queue"] = is_equal_approx(sq.get_bone_global_rest(os[os.size() - 1]).origin.y, plus_basse)

	# Les ailes, dans le dos du buste dressé (au tiers de la chaîne qui monte vers la tête).
	var buste: Dictionary = {}
	for chaine: Dictionary in _chaines:
		if not chaine["queue"]:
			buste = chaine
			break
	if buste.is_empty() or not ResourceLoader.exists(AILE):
		return
	var os_dos: int = buste["os"][int(buste["os"].size() * 0.35)]
	var attache := BoneAttachment3D.new()
	attache.name = "AttacheAiles"
	attache.bone_name = sq.get_bone_name(os_dos)
	sq.add_child(attache)
	var repere := sq.get_bone_global_rest(os_dos)
	var maillage: Mesh = load(AILE)
	for cote in [1.0, -1.0]:
		# Repère de l'aile : X vers l'extérieur, Y en haut, Z vers l'avant (+X du cobra).
		var base := Basis(Vector3(0, 0, -cote), Vector3.UP, Vector3.RIGHT).scaled(Vector3.ONE * 1.5)
		var pivot := Node3D.new()
		pivot.name = "AileD" if cote > 0.0 else "AileG"
		pivot.transform = repere.affine_inverse() * Transform3D(base, repere.origin + Vector3(-0.09, 0.02, 0))
		attache.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = maillage
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)


## Le serpent ondule : la queue en vague qui court vers l'arrière quand il avance,
## le buste se balance doucement et la tête suit en regardant autour d'elle.
func _animer_serpent(delta: float, vitesse: float) -> void:
	if _squelette == null or _chaines.is_empty():
		return
	var mouvement := clampf(vitesse / 3.0, 0.0, 1.0)
	_phase_serpent += delta * (1.2 + vitesse * 2.2)
	for chaine: Dictionary in _chaines:
		var os: PackedInt32Array = chaine["os"]
		var n := os.size()
		for k in n:
			var t := float(k + 1) / n
			var lacet := 0.0
			var tangage := 0.0
			if chaine["queue"]:
				lacet = (0.02 + 0.11 * mouvement + 0.04 * _vol) * sin(_phase_serpent - t * 7.0)
			else:
				lacet = (0.012 + 0.02 * mouvement) * sin(_temps * 1.1 - t * 2.6) \
						+ 0.01 * sin(_temps * 0.37 + 1.3) * t
				tangage = 0.008 * sin(_temps * 1.7 - t * 3.0) + 0.006 * _assis * t
			var q: Quaternion = chaine["repos"][k]
			q = q * Quaternion(chaine["axe_haut"][k], lacet) * Quaternion(chaine["axe_cote"][k], tangage)
			_squelette.set_bone_pose_rotation(os[k], q)


## Dans les bras, sur l'épaule, sur la tête ou sur les genoux du joueur (mode photo).
func _porte(delta: float) -> void:
	var sq := joueur.repere_squelette()
	var avant := sq.basis.z.normalized()
	var haut := sq.basis.y.normalized()
	var gauche := sq.basis.x.normalized()
	var pos := Vector3.ZERO
	var echelle := 0.8
	match attache:
		"bras":
			pos = joueur.os_global("mixamorig_Spine2").origin + avant * 0.3 - haut * 0.3
		"epaule":
			pos = joueur.os_global("mixamorig_LeftShoulder").origin + gauche * 0.14 + haut * 0.06 - avant * 0.04
			echelle = 0.6
		"tete":
			pos = joueur.os_global("mixamorig_Head").origin + haut * 0.2
			echelle = 0.62
		"genoux":
			pos = joueur.os_global("mixamorig_Hips").origin + avant * 0.32 - haut * 0.02
	var b := Basis.looking_at(-avant, Vector3.UP).scaled(Vector3.ONE * echelle)
	global_transform = global_transform.interpolate_with(Transform3D(b, pos), minf(1.0, 14.0 * delta))
	_vol = 0.0
	_assis = 1.0 if attache in ["genoux", "epaule", "tete"] else 0.4
	_etincelles.emitting = false
	_animer_corps(delta, 0.0)


func _voler_autour(delta: float) -> void:
	var centre := joueur.global_position + Vector3(0, 2.3, 0)
	var a := _temps * 1.3
	var pos := centre + Vector3(cos(a) * 1.3, sin(_temps * 2.1) * 0.2, sin(a) * 1.3)
	var tangente := Vector3(-sin(a), 0, cos(a))
	global_transform = global_transform.interpolate_with(Transform3D(Basis.looking_at(-tangente, Vector3.UP), pos), minf(1.0, 6.0 * delta))
	_vol = 1.0
	_assis = 0.0
	_etincelles.emitting = true
	_animer_corps(delta, 0.0)


## Remet le chat à sa taille normale et à côté du joueur (sortie du mode photo).
func revenir() -> void:
	attache = ""
	var p := joueur.global_position - joueur.regard() * 1.2
	_teleporter(p)


func _teleporter(p: Vector3) -> void:
	_pouf.global_position = global_position + Vector3(0, 0.25, 0)
	_pouf.restart()
	global_transform = Transform3D(Basis(Vector3.UP, rotation.y), p)
	_vitesse = Vector3.ZERO
	var pouf2 := _pouf.duplicate() as CPUParticles3D
	get_parent().add_child(pouf2)
	pouf2.global_position = p + Vector3(0, 0.25, 0)
	pouf2.restart()
	get_tree().create_timer(1.5).timeout.connect(pouf2.queue_free)


func _creer_etincelles(nombre: int, duree: float, explosion: bool) -> CPUParticles3D:
	var halo := GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	halo.gradient = g
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = halo
	mat.albedo_color = Color(2.0, 1.5, 0.8)
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	q.material = mat
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = nombre
	p.lifetime = duree
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gravity = Vector3(0, -0.4, 0)
	p.spread = 180.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	if explosion:
		p.one_shot = true
		p.explosiveness = 1.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.2
		p.emitting = false
		add_child(p)
		p.top_level = true
	else:
		p.initial_velocity_min = 0.05
		p.initial_velocity_max = 0.3
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.2
		p.position = Vector3(0, 0.3, 0)
		p.emitting = false
		_corps.add_child(p)
	return p
