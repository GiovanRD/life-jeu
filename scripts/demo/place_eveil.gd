class_name PlaceEveil
extends Node3D
## Ce qui s'éveille sur la Grande Place à chaque palier de la démo, et la cinématique du final.
##
##   palier 0 : place endormie (lanternes éteintes, fontaine arrêtée, glycines en boutons, vitraux gris) ;
##   palier 1 : les lanternes s'allument une à une, en cascade, avec un petit éclat ;
##   palier 2 : la fontaine repart (jets qui montent, rideaux d'eau, eau qui frémit) ;
##   palier 3 : les glycines fleurissent et les pétales tombent ;
##   palier 4 : les vitraux du monument s'illuminent.
##   final    : caméra cinématique, ailes de vitrail qui s'illuminent et s'ouvrent, nuée de papillons dorés,
##              feu d'artifice au-dessus du monument, lumière dorée éclatante ; puis `final_termine`, et une
##              caméra de « beauté » tourne autour de la place pendant les résultats (l'interface rend la
##              caméra du joueur au retour en JEU ; `palier(0)` interrompt tout et la rend aussi).
##
## Les éléments animés sont exposés par GrandePlace (lanternes, verres_lanternes, materiau_monument…).

signal final_termine

var place: GrandePlace
var ambiance: Ambiance

const DUREE_FINAL := 12.0
const ECART_LANTERNES := 0.14       # secondes entre deux lanternes qui s'allument

## Paliers actifs (1..4).
var _actif := [false, false, false, false, false]
var _tweens := {}
var _en_final := false
var _numero_final := 0
var _noeud_final: Node3D
var _camera_joueur: Camera3D
var _camera_beaute: Camera3D
var _shader_artifice: Shader = preload("res://shaders/artifice.gdshader")
var _halo: GradientTexture2D


func _ready() -> void:
	_halo = GradientTexture2D.new()
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.25, Color(1, 1, 1, 0.6))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	_halo.gradient = g
	for k in range(1, 5):
		_eteindre(k)
	_brancher_partie.call_deferred()


## Suit l'état de la partie (si la démo en a une) pour la caméra de beauté des résultats.
func _brancher_partie() -> void:
	var partie: Node = get_parent().get("partie") if get_parent() else null
	if partie and partie.has_signal("etat_change"):
		partie.etat_change.connect(_sur_etat_partie)


## 0 = endormie ; 1..4 : tout ce qui est en dessous du palier est éveillé (appelé aussi avec 0 au démarrage).
func palier(n: int) -> void:
	if place == null:
		return
	if n <= 0:
		interrompre_final()
		_tween("ailes").kill()
		_ailes(0.0, 0.0, 0.0)
	for k in range(1, 5):
		if n >= k and not _actif[k]:
			_allumer(k)
		elif n < k and _actif[k]:
			_eteindre(k)


func _allumer(k: int) -> void:
	_actif[k] = true
	match k:
		1: _lanternes(true)
		2: _fontaine(true)
		3: _glycines(true)
		4: _vitraux(true)


func _eteindre(k: int) -> void:
	_actif[k] = false
	if place == null:
		return
	match k:
		1: _lanternes(false)
		2: _fontaine(false)
		3: _glycines(false)
		4: _vitraux(false)


## Un Tween par élément : en relancer un arrête le précédent.
func _tween(cle: String) -> Tween:
	var t: Tween = _tweens.get(cle)
	if t and t.is_valid():
		t.kill()
	t = create_tween()
	_tweens[cle] = t
	return t


func _son(nom: String, pos: Variant = null, hauteur := 1.0, volume := 0.0) -> void:
	if Son.instance:
		Son.instance.jouer(nom, pos, hauteur, volume)


# ---------------------------------------------------------------- palier 1 : lanternes

func _lanternes(oui: bool) -> void:
	var n := place.lanternes.size()
	if not oui:
		_tween("lanternes").kill()
		for i in n:
			_lanterne(i, 0.0)
		return
	# Ordre : de l'entrée de la place vers le monument, en zigzag gauche-droite.
	var ordre: Array = range(n)
	ordre.sort_custom(func(a: int, b: int) -> bool:
		var pa: Vector3 = place.lanternes[a]["position"]
		var pb: Vector3 = place.lanternes[b]["position"]
		return pa.z + pa.y * 3.0 > pb.z + pb.y * 3.0 if absf(pa.z - pb.z) > 0.5 else pa.x < pb.x)
	var t := _tween("lanternes")
	t.set_parallel(true)
	for rang in ordre.size():
		var i: int = ordre[rang]
		var debut := rang * ECART_LANTERNES
		t.tween_method(_lanterne.bind(i), 0.0, 2.6, 0.14).set_delay(debut).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_method(_lanterne.bind(i), 2.6, 1.0, 0.7).set_delay(debut + 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_callback(_eclat_lanterne.bind(i, rang)).set_delay(debut)


func _lanterne(v: float, i: int) -> void:
	var l: Dictionary = place.lanternes[i]
	if place.verres_lanternes:
		var c := place.verres_lanternes.get_instance_custom_data(i)
		c.r = v
		place.verres_lanternes.set_instance_custom_data(i, c)
	var o: OmniLight3D = l["lumiere"]
	if o:
		o.light_energy = v * 2.2
		o.visible = v > 0.001


func _eclat_lanterne(i: int, rang: int) -> void:
	var pos := place.to_global(place.lanternes[i]["position"])
	_etincelles(pos, Color(2.4, 1.6, 0.6), 26, 2.2, 0.06)
	_son("ui_apparition", pos, 1.0 + 0.035 * rang, -8.0)


## Petit éclat de particules dorées (se libère tout seul).
func _etincelles(pos: Vector3, couleur: Color, nombre: int, vitesse: float, taille: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = nombre
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = vitesse * 0.4
	p.initial_velocity_max = vitesse
	p.gravity = Vector3(0, -2.0, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2.ONE * taille
	q.material = _mat_halo(couleur)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effets().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


func _mat_halo(couleur: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _halo
	m.albedo_color = couleur
	return m


# ---------------------------------------------------------------- palier 2 : fontaine

func _fontaine(oui: bool) -> void:
	var t := _tween("fontaine")
	if not oui:
		t.kill()
		_reglage_fontaine(0.0)
		for j in place.jets_fontaine:
			j.emitting = false
		return
	t.tween_method(_reglage_fontaine, 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Le jet central d'abord, puis les jets de la margelle un à un.
	for i in place.jets_fontaine.size():
		var j := place.jets_fontaine[i]
		get_tree().create_timer(0.25 + (0.0 if i == 0 else 0.6 + i * 0.12)).timeout.connect(func() -> void:
			if _actif[2]:
				j.amount_ratio = 1.0
				j.emitting = true)
	_son("eclaboussure", place.to_global(GrandePlace.FONTAINE + Vector3.UP * 3.0))


func _reglage_fontaine(v: float) -> void:
	if place.eau_fontaine:
		place.eau_fontaine.set_shader_parameter("agitation", v)
	if place.rideaux_fontaine:
		place.rideaux_fontaine.set_shader_parameter("debit", v)
	if place.lumiere_fontaine:
		place.lumiere_fontaine.light_energy = v * float(place.lumiere_fontaine.get_meta("energie", 1.0))


# ---------------------------------------------------------------- palier 3 : glycines

func _glycines(oui: bool) -> void:
	var t := _tween("glycines")
	if not oui:
		t.kill()
		_floraison(0.0)
		if place.petales:
			place.petales.emitting = false
		return
	t.tween_method(_floraison, 0.0, 1.0, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if place.petales:
		place.petales.amount_ratio = 0.0
		place.petales.emitting = true
		t.parallel().tween_property(place.petales, "amount_ratio", 1.0, 4.0)


func _floraison(v: float) -> void:
	for m in place.materiaux_glycine:
		m.set_shader_parameter("floraison", v)


# ---------------------------------------------------------------- palier 4 : vitraux

func _vitraux(oui: bool) -> void:
	var t := _tween("vitraux")
	if not oui:
		t.kill()
		_reglage_vitraux(0.0, "couleur_vitraux")
		for zone in ["lumiere_facade", "lumiere_ailes", "lumiere_cristal"]:
			_reglage_vitraux(0.0, zone)
		_reglage_vitraux(0.0, "pulsation")
		for l in place.lumieres_monument:
			l.light_energy = 0.0
		return
	t.set_parallel(true)
	t.tween_method(_reglage_vitraux.bind("couleur_vitraux"), 0.0, 1.0, 1.6)
	# La façade d'abord, puis les ailes du corps vers les pointes, puis le cristal du sommet.
	t.tween_method(_reglage_vitraux.bind("lumiere_facade"), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	t.tween_method(_reglage_vitraux.bind("lumiere_ailes"), 0.0, 1.0, 2.2).set_delay(0.8).set_trans(Tween.TRANS_SINE)
	t.tween_method(_reglage_vitraux.bind("lumiere_cristal"), 0.0, 1.6, 1.2).set_delay(1.8).set_trans(Tween.TRANS_BACK)
	t.tween_method(_reglage_vitraux.bind("pulsation"), 1.0, 0.0, 3.5).set_delay(0.8)
	for l in place.lumieres_monument:
		t.tween_property(l, "light_energy", float(l.get_meta("energie", 2.0)), 2.5).set_delay(0.6)
	_son("palier", cible_monument())


func _reglage_vitraux(v: float, parametre: String) -> void:
	if place.materiau_monument:
		place.materiau_monument.set_shader_parameter(parametre, v)
	elif parametre == "lumiere_ailes":
		for m in place.vitraux:
			m.set_shader_parameter("energie", v * 2.2)


func _ailes(ouverture: float, pulsation: float, intensite: float) -> void:
	if place and place.materiau_monument:
		place.materiau_monument.set_shader_parameter("ouverture", ouverture)
		place.materiau_monument.set_shader_parameter("pulsation", pulsation)
		if intensite > 0.0:
			place.materiau_monument.set_shader_parameter("energie", 3.0 * intensite)
		else:
			place.materiau_monument.set_shader_parameter("energie", 3.0)


# ---------------------------------------------------------------- final

## Cinématique du final (~12 s) : émet `final_termine` à la fin et rend la caméra du joueur.
## Interrompue par `palier(0)` (voir interrompre_final) : dans ce cas, `final_termine` n'est pas émis.
func lancer_final() -> void:
	if place == null or _en_final:
		await get_tree().process_frame
		final_termine.emit()
		return
	_en_final = true
	_numero_final += 1
	var numero := _numero_final
	palier(4)
	# Tout ce que crée le final vit sous ce nœud (caméra, éclairs, nuée, fusées, et leurs Tweens) :
	# l'interrompre revient à le libérer.
	if _noeud_final and is_instance_valid(_noeud_final):
		_noeud_final.queue_free()
	_noeud_final = Node3D.new()
	_noeud_final.name = "Final"
	add_child(_noeud_final)
	var joueur := get_tree().get_first_node_in_group("joueur")
	_camera_joueur = joueur.get("camera") if joueur else null
	if _camera_joueur == null:
		_camera_joueur = get_viewport().get_camera_3d()

	var cine := Camera3D.new()
	cine.name = "CameraFinal"
	cine.fov = 58.0
	cine.far = 4000.0
	_noeud_final.add_child(cine)
	var centre := cible_monument()
	var depart := _camera_joueur.global_transform if _camera_joueur else Transform3D(Basis(), place.to_global(Vector3(0, 3, 24)))
	var points: Array[Vector3] = [depart.origin, place.to_global(Vector3(-6, 3.5, 12)),
			place.to_global(Vector3(-20, 11, -6)), place.to_global(Vector3(-8, 20, 30)), place.to_global(Vector3(0, 24, 46))]
	var visees: Array[Vector3] = [depart.origin - depart.basis.z * 10.0, centre + Vector3(0, -6, 0),
			centre, centre + Vector3(0, 10, 0), centre + Vector3(0, 12, 0)]
	cine.global_transform = depart
	cine.make_current()
	var t := _noeud_final.create_tween()
	t.tween_method(_cinematique.bind(cine, points, visees), 0.0, 1.0, DUREE_FINAL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 0,8 s : les ailes s'illuminent intensément, s'ouvrent et pulsent ; éclair de lumière.
	if not await _attendre_final(0.8, numero):
		return
	if ambiance:
		ambiance.eveil(1.0)
	_eclair(centre, Color(1.0, 0.75, 0.45), 4.5, 90.0, 1.8)
	var ta := _tween("ailes")
	ta.set_parallel(true)
	ta.tween_method(func(v: float) -> void: _ailes(v, 1.0, 1.0 + v * 0.3), 0.0, 0.3, 2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for zone in ["lumiere_facade", "lumiere_ailes"]:
		ta.tween_method(_reglage_vitraux.bind(zone), 1.0, 1.15, 1.5)
	_son("palier", centre, 0.8)

	# 2,2 s : la grande nuée de papillons dorés jaillit du monument.
	if not await _attendre_final(1.4, numero):
		return
	_nuee(place.to_global(Vector3(0, GrandePlace.T + 4.0, GrandePlace.Z_CATHEDRALE + 10.0)))
	_son("attraper_legendaire", centre)

	# 3,5 s à 11 s : feu d'artifice au-dessus du monument.
	if not await _attendre_final(1.3, numero):
		return
	var couleurs := [Color(1.0, 0.6, 0.16), Color(0.42, 0.12, 1.0), Color(1.0, 0.2, 0.55), Color(1.0, 0.75, 0.25)]
	var genres := ["pivoine", "anneau", "pivoine", "saule", "pivoine", "anneau", "saule", "pivoine", "anneau", "pivoine", "saule", "pivoine"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 12:
		var p := centre + Vector3(rng.randf_range(-26, 26), rng.randf_range(14, 30), rng.randf_range(-8, 10))
		_fusee(p, Color.from_hsv(0.11, 0.85, 1.0) if genres[k] == "saule" else couleurs[k % couleurs.size()], genres[k], k >= 9)
		if not await _attendre_final(0.75 if k < 9 else 0.25, numero):
			return

	if not await _attendre_final(maxf(0.2, DUREE_FINAL - 0.8 - 1.4 - 1.3 - 9 * 0.75 - 3 * 0.25), numero):
		return
	# Fin : les ailes restent entrouvertes et respirent doucement.
	var tf := _tween("ailes")
	tf.tween_method(func(v: float) -> void: _ailes(v, 0.35, 1.0), 0.3, 0.12, 1.5)
	# Pendant les résultats, une caméra de « beauté » tourne autour de la place éveillée ; l'interface
	# rendra la caméra du joueur au retour en JEU (et `palier(0)` aussi).
	lancer_camera_beaute(cine.global_transform)
	cine.queue_free()   # les effets encore en vol (dernières fusées, nuée) finissent seuls sous _noeud_final
	_en_final = false
	final_termine.emit()


## Arrête net la cinématique du final (l'hôte rejoue pendant que l'invité la regarde) : caméra rendue
## au joueur, effets du final supprimés, ailes refermées ; `final_termine` n'est pas émis.
func interrompre_final() -> void:
	_numero_final += 1        # les `await` en cours du final voient qu'ils sont périmés
	if _noeud_final and is_instance_valid(_noeud_final):
		_noeud_final.queue_free()   # caméra, éclairs, nuée, fusées et leurs Tweens
	_noeud_final = null
	var rendre := _en_final or (_camera_beaute != null and is_instance_valid(_camera_beaute) and _camera_beaute.current)
	arreter_camera_beaute(false)
	if rendre:
		_rendre_camera()
	_en_final = false


func _rendre_camera() -> void:
	if _camera_joueur and is_instance_valid(_camera_joueur):
		_camera_joueur.make_current()
	_camera_joueur = null


## Attend `s` secondes ; faux si le final a été interrompu entre-temps.
func _attendre_final(s: float, numero: int) -> bool:
	await get_tree().create_timer(s, false).timeout
	return numero == _numero_final and is_inside_tree()


## Où accrocher les effets : sous le nœud du final s'il tourne (pour pouvoir tout supprimer d'un coup).
func _effets() -> Node:
	return _noeud_final if _noeud_final and is_instance_valid(_noeud_final) else self

func _attendre(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


## Déplacement de la caméra : courbe douce (Catmull-Rom) entre les points, visée qui glisse.
func _cinematique(u: float, cam: Camera3D, points: Array[Vector3], visees: Array[Vector3]) -> void:
	if not is_instance_valid(cam):
		return
	var n := points.size() - 1
	var x := u * n
	var i := mini(int(x), n - 1)
	var f := x - i
	var p0 := points[maxi(i - 1, 0)]
	var p1 := points[i]
	var p2 := points[i + 1]
	var p3 := points[mini(i + 2, n)]
	var pos := p1.cubic_interpolate(p2, p0, p3, f)
	var v := visees[i].lerp(visees[i + 1], smoothstep(0.0, 1.0, f))
	cam.global_position = pos
	if not pos.is_equal_approx(v):
		cam.look_at(v, Vector3.UP)


func _eclair(pos: Vector3, couleur: Color, energie: float, portee: float, duree: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.omni_range = portee
	l.light_energy = 0.0
	l.light_volumetric_fog_energy = 0.5
	_effets().add_child(l)
	l.global_position = pos
	var t := _effets().create_tween()
	t.tween_property(l, "light_energy", energie, 0.12)
	t.tween_property(l, "light_energy", 0.0, duree).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_callback(l.queue_free)


## Grande nuée de papillons dorés qui jaillit et s'élève en tourbillonnant.
func _nuee(pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "Nuee"
	p.amount = 700
	p.lifetime = 7.0
	p.one_shot = true
	p.explosiveness = 0.55
	p.visibility_aabb = AABB(Vector3(-80, -20, -80), Vector3(160, 100, 160))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 6.0
	pm.direction = Vector3(0, 1, 0.6)
	pm.spread = 70.0
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3(0, 1.2, 0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.orbit_velocity_min = -0.06
	pm.orbit_velocity_max = 0.08
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.0
	pm.turbulence_noise_scale = 9.0
	pm.turbulence_influence_min = 0.1
	pm.turbulence_influence_max = 0.25
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	var c := Curve.new()
	c.add_point(Vector2(0, 0.2))
	c.add_point(Vector2(0.1, 1.0))
	c.add_point(Vector2(0.85, 1.0))
	c.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	p.process_material = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/papillon.gdshader")
	mat.set_shader_parameter("energie", 3.2)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.6
	q.material = mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effets().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	_etincelles(pos + Vector3(0, 4, 0), Color(3.0, 2.0, 0.8), 80, 14.0, 0.35)


## Une fusée monte depuis la terrasse et éclate en `pos`. `genre` : "pivoine", "saule" ou "anneau".
func _fusee(pos: Vector3, couleur: Color, genre: String, grande: bool) -> void:
	var depart := place.to_global(Vector3(pos.x - place.global_position.x, GrandePlace.T + 1.0, GrandePlace.Z_CATHEDRALE + 14.0))
	var trainee := CPUParticles3D.new()
	trainee.amount = 40
	trainee.lifetime = 0.5
	trainee.local_coords = false
	trainee.gravity = Vector3(0, -1, 0)
	trainee.initial_velocity_max = 0.3
	trainee.spread = 180.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.25
	q.material = _mat_halo(Color(1.6, 1.1, 0.6))
	trainee.mesh = q
	trainee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effets().add_child(trainee)
	trainee.global_position = depart
	var t := _effets().create_tween()
	t.tween_property(trainee, "global_position", pos, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		trainee.emitting = false
		_eclatement(pos, couleur, genre, grande))
	t.tween_interval(0.6)
	t.tween_callback(trainee.queue_free)


## Éclatement coloré dès le départ : traits étirés selon la vitesse, qui scintillent en s'éteignant.
## Pivoine = boule pleine ; saule = longues retombées dorées ; anneau = cercle incliné.
func _eclatement(pos: Vector3, couleur: Color, genre: String, grande: bool) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.hue_variation_min = -0.03
	pm.hue_variation_max = 0.03
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	var longueur := 3.0
	var v := 12.0 if grande else 10.0
	match genre:
		"saule":
			p.amount = 300 if grande else 220
			p.lifetime = 3.6
			pm.damping_min = 1.6
			pm.damping_max = 2.2
			pm.gravity = Vector3(0, -5.5, 0)
			longueur = 4.5
		"anneau":
			p.amount = 200
			p.lifetime = 2.2
			pm.direction = Vector3(1, 0, 0)
			pm.flatness = 1.0
			pm.damping_min = 3.5
			pm.damping_max = 3.8
			pm.gravity = Vector3(0, -1.5, 0)
			v *= 1.1
		_:
			p.amount = 420 if grande else 300
			p.lifetime = 2.5
			pm.damping_min = 3.8
			pm.damping_max = 4.6
			pm.gravity = Vector3(0, -2.5, 0)
	pm.initial_velocity_min = v * (0.96 if genre == "anneau" else 0.85)
	pm.initial_velocity_max = v
	var g := Gradient.new()
	g.set_color(0, couleur.lerp(Color.WHITE, 0.3))
	g.add_point(0.08, couleur)
	g.add_point(0.7, Color(couleur.r, couleur.g * 0.85, couleur.b * 0.85, 0.9))
	g.set_color(g.get_point_count() - 1, Color(couleur.r, couleur.g * 0.6, couleur.b * 0.6, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, 0.4))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	p.process_material = pm
	var mat := ShaderMaterial.new()
	mat.shader = _shader_artifice
	mat.set_shader_parameter("longueur", longueur)
	mat.set_shader_parameter("energie", 2.2 if grande else 1.9)
	var q := QuadMesh.new()
	q.material = mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effets().add_child(p)
	p.global_position = pos
	if genre == "anneau":
		p.global_basis = Basis.from_euler(Vector3(randf_range(0.9, 1.3), randf() * TAU, 0.0))
	p.emitting = true
	p.finished.connect(p.queue_free)
	_eclair(pos, couleur, 2.0 if grande else 1.2, 70.0, 1.2)
	_son("feu_artifice", pos, randf_range(0.85, 1.15))


# ---------------------------------------------------------------- caméra de « beauté » (résultats)

## Après le final, pendant les résultats : une caméra tourne lentement (va-et-vient) autour de la place
## éveillée. L'interface rend la caméra du joueur au retour en JEU ; `palier(0)` l'arrête aussi.
func lancer_camera_beaute(depart: Transform3D = Transform3D()) -> void:
	arreter_camera_beaute(false)
	if place == null:
		return
	_camera_beaute = Camera3D.new()
	_camera_beaute.name = "CameraBeaute"
	_camera_beaute.fov = 58.0
	_camera_beaute.far = 4000.0
	add_child(_camera_beaute)
	var vise := cible_monument() + Vector3(0, 6, 0)
	var pivot := Vector3(vise.x, 0.0, vise.z)
	var pos0 := place.to_global(Vector3(0, 24, 46))
	if depart != Transform3D():
		pos0 = depart.origin
	var rel := pos0 - pivot
	var rayon := Vector2(rel.x, rel.z).length()
	var angle0 := atan2(rel.x, rel.z)
	_camera_beaute.global_position = pos0
	_camera_beaute.look_at(vise, Vector3.UP)
	_camera_beaute.make_current()
	var t := _camera_beaute.create_tween().set_loops()
	var orbite := func(u: float) -> void:
		var a := angle0 + sin(u * TAU) * 0.55
		_camera_beaute.global_position = Vector3(pivot.x + sin(a) * rayon, pos0.y, pivot.z + cos(a) * rayon)
		_camera_beaute.look_at(vise, Vector3.UP)
	t.tween_method(orbite, 0.0, 1.0, 60.0)


## Arrête la caméra de beauté ; `rendre` = redonner la main à la caméra du joueur.
func arreter_camera_beaute(rendre: bool = true) -> void:
	if _camera_beaute and is_instance_valid(_camera_beaute):
		var courante := _camera_beaute.current
		_camera_beaute.queue_free()
		if rendre and courante:
			_rendre_camera()
	_camera_beaute = null


func _sur_etat_partie(e: int) -> void:
	match e:
		Partie.Etat.RESULTATS:
			# Résultats sans final joué (« forcer_resultats ») : la place s'éveille et la caméra tourne.
			if not _en_final and _camera_beaute == null:
				if _camera_joueur == null:
					var joueur := get_tree().get_first_node_in_group("joueur")
					_camera_joueur = joueur.get("camera") if joueur else get_viewport().get_camera_3d()
				palier(4)
				_ailes(0.12, 0.35, 1.0)
				lancer_camera_beaute()
		Partie.Etat.JEU, Partie.Etat.TITRE:
			arreter_camera_beaute()

# ---------------------------------------------------------------- repères pour les autres

## Où vont les lumières des papillons : le cœur du monument, entre les ailes.
func cible_monument() -> Vector3:
	if place == null:
		return Vector3(0, 40, -52)
	return place.to_global(place.centre_monument())


## L'espace de la place où les papillons peuvent voler sans traverser les murs (coordonnées globales) :
## le dallage entre les balustrades, de l'entrée au pied du grand escalier, sous les couronnes des glycines.
func zone_de_vol() -> AABB:
	var y := place.global_position.y if place else 0.0
	return AABB(Vector3(-29.0, y + 0.8, -20.0), Vector3(58.0, 6.0, 51.0))


## Points de passage de la caméra de l'écran titre : un survol majestueux de la place endormie.
func camera_titre() -> Array[Transform3D]:
	var o := place.global_position if place else Vector3.ZERO
	var c := cible_monument()
	var liste: Array[Transform3D] = []
	for p: Array in [
			[Vector3(0, 34, 78), c + Vector3(0, -6, 0)],
			[Vector3(-34, 20, 40), c + Vector3(6, -10, 10)],
			[Vector3(-26, 8, 4), c + Vector3(0, -4, 0)],
			[Vector3(8, 5, 18), c + Vector3(0, 2, 0)],
			[Vector3(28, 15, 26), c + Vector3(-4, -8, 6)],
			[Vector3(0, 9, 40), c + Vector3(0, -10, 0)]]:
		var pos: Vector3 = o + p[0]
		liste.append(Transform3D(Basis.looking_at(p[1] - pos, Vector3.UP), pos))
	return liste
