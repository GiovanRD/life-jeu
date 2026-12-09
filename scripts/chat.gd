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
## Le modèle est un seul bloc (sans squelette) : il est animé en bougeant tout le corps
## (petits bonds en marchant, respiration, battements des ailes en vol).
##
## Mode photo : `attache` place le chat dans les bras du joueur, sur son épaule, sur sa tête,
## sur ses genoux, le fait voler autour de lui, s'asseoir à côté, ou le cache.

const MODELE := "res://modeles/personnages/chat.glb"
const HAUTEUR := 0.52                  # hauteur du chat (oreilles et ailes comprises), en mètres
const DISTANCE_SUIVI := 1.9            # retard le long du chemin du joueur
const VITESSE_MAX := 10.0
const DISTANCE_TELEPORT := 22.0

var joueur: Joueur
## "" (suit le joueur), "bras", "epaule", "tete", "genoux", "vole", "assis_cote", "cache".
var attache := "":
	set(valeur):
		attache = valeur
		visible = valeur != "cache"

var _corps: Node3D           # pivot animé (bonds, assis…)
var _maillage: MeshInstance3D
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


func _ready() -> void:
	_corps = Node3D.new()
	add_child(_corps)
	var m := Batisseur.maillage_modele(MODELE)
	_maillage = MeshInstance3D.new()
	if m:
		_maillage.mesh = m
		var boite := m.get_aabb()
		var s := HAUTEUR / boite.size.y
		# Pattes à y = 0, centré ; le modèle regarde vers +Z.
		_maillage.transform = Transform3D(Basis.from_scale(Vector3.ONE * s),
				-Vector3(boite.get_center().x, boite.position.y, boite.get_center().z) * s)
	else:
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.15
		capsule.height = 0.5
		_maillage.mesh = capsule
		_maillage.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.18, 0))
	_corps.add_child(_maillage)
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
	var bond := absf(sin(_phase_pas)) * 0.06 * clampf(vitesse / 2.0, 0.0, 1.0) * (1.0 - _vol)
	var respiration := sin(_temps * 2.4) * 0.012
	var t := Transform3D()
	# Assis : l'arrière-train se pose, le buste se relève.
	t.basis = Basis(Vector3.RIGHT, -0.2 * _assis + sin(_phase_pas * 2.0) * 0.05 * clampf(vitesse / 3.0, 0.0, 1.0))
	t.origin = Vector3(0, bond - 0.03 * _assis + _vol * (0.12 + sin(_temps * 3.0) * 0.08), 0)
	# En vol : battements d'ailes rapides (le corps entier « vibre » sur la largeur).
	var battement := 1.0 + _vol * sin(_temps * 26.0) * 0.07
	t.basis = t.basis * Basis.from_scale(Vector3(battement, 1.0 + respiration, 1.0 - 0.05 * _assis))
	_corps.transform = t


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
