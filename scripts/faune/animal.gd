class_name Animal
extends Node3D
## Un animal sauvage qu'on peut attraper.
##
## Il se promène autour de l'endroit où il est apparu. Quand un joueur s'approche (distance d'alerte
## de son espèce), il s'enfuit à l'opposé ; s'il court trop longtemps, il s'essouffle et ralentit.
## Pris entre plusieurs joueurs, il hésite et se laisse coincer.
## Capture : assez de joueurs (sa difficulté : 1 à 4) tout près de lui, répartis autour (encerclé),
## pendant un court instant.
##
## Seul l'hôte de la partie (ou le joueur seul) fait vivre les animaux ; chez les invités,
## ils suivent ce que l'hôte envoie (voir faune.gd).

enum Etat { PAUSE, MARCHE, FUITE, ESSOUFFLE }

const TEMPS_CAPTURE := 0.9          # secondes à tenir l'encerclement
const DISTANCE_ETIQUETTE := 32.0

var id := 0
var espece := ""
var variante := "commun"
var joueur: Node3D                   # le joueur de cette machine (pour l'étiquette et l'anneau)
var autorite := true

var etat := Etat.PAUSE
var progres := 0.0                   # 0 à 1 : avancement de la capture
var difficulte := 1
var rayon_capture := 3.0
var en_disparition := false

var _e: Dictionary
var _echelle := 1.0
var _vol := 0.0
var _corps: Node3D
var _anim: AnimationPlayer
var _roles := {}
var _etiquette: Label3D
var _anneau: MeshInstance3D
var _mat_anneau: StandardMaterial3D
var _hasard := RandomNumberGenerator.new()
var _centre := Vector3.ZERO
var _cible := Vector3.ZERO
var _attente := 0.0
var _souffle := 5.0
var _essoufflement := 0.0
var _calme := 0.0
var _lacet := 0.0
# Chez les invités : où l'hôte dit qu'il est.
var _pos_recue := Vector3.ZERO
var _lacet_recu := 0.0
var _temps := 0.0


func _ready() -> void:
	_e = Bestiaire.ESPECES[espece]
	var v: Dictionary = Bestiaire.VARIANTES[variante]
	_hasard.seed = id * 7919 + 13
	_echelle = float(v.get("echelle", 1.0))
	_vol = float(_e.get("vol", 0.0))
	difficulte = Bestiaire.difficulte(espece, variante)
	var hauteur := float(_e["h"]) * _echelle
	rayon_capture = 2.2 + hauteur * 0.9
	_souffle = float(_e["endurance"])
	_centre = position
	_pos_recue = position
	_lacet = _hasard.randf() * TAU
	_lacet_recu = _lacet

	_corps = (load(Bestiaire.A + String(_e["modele"])) as PackedScene).instantiate()
	_corps.scale = Vector3.ONE * (hauteur / float(_e["brute"]))
	add_child(_corps)
	_habiller()
	_preparer_animations()

	_etiquette = Label3D.new()
	_etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette.font_size = 44
	_etiquette.outline_size = 12
	_etiquette.pixel_size = 0.006
	_etiquette.modulate = Bestiaire.COULEUR_RARETE[Bestiaire.rarete(espece, variante)]
	_etiquette.position.y = hauteur + 0.45 + _vol
	var besoin := "on peut l'attraper seul" if difficulte == 1 else "%d joueurs pour l'encercler" % difficulte
	_etiquette.text = "%s\n%s" % [Bestiaire.nom(espece, variante), besoin]
	_etiquette.visible = false
	add_child(_etiquette)

	var tore := TorusMesh.new()
	tore.inner_radius = rayon_capture - 0.09
	tore.outer_radius = rayon_capture
	tore.rings = 48
	tore.ring_segments = 4
	_mat_anneau = StandardMaterial3D.new()
	_mat_anneau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_anneau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_anneau = MeshInstance3D.new()
	_anneau.mesh = tore
	_anneau.material_override = _mat_anneau
	_anneau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anneau.position.y = 0.12
	_anneau.visible = false
	add_child(_anneau)

	if Bestiaire.rarete(espece, variante) == "légendaire":
		_ajouter_etincelles(hauteur)
	_poser_au_sol()
	_corps.rotation.y = _lacet
	_pause()


# ---------------------------------------------------------------- vie (hôte ou joueur seul)

## Un pas de simulation. Renvoie les identifiants des joueurs qui l'ont attrapé (vide sinon).
func simuler(delta: float, joueurs: Dictionary) -> PackedInt32Array:
	if en_disparition:
		return PackedInt32Array()
	var alerte := float(_e["alerte"])
	var repousse := Vector3.ZERO
	var force := 0.0
	var autour: Array = []            # [id, angle] des joueurs assez près pour l'attraper
	for j: int in joueurs:
		var d: Vector3 = joueurs[j] - position
		d.y = 0.0
		var l := d.length()
		if l < alerte:
			var w := 1.0 / maxf(l, 0.5)
			repousse -= d.normalized() * w if l > 0.01 else Vector3.FORWARD * w
			force += w
		if l < rayon_capture and absf(float(joueurs[j].y) - position.y) < 4.0:
			autour.append([j, atan2(d.x, d.z)])

	if force > 0.0:
		_calme = 0.0
		_fuir(delta, repousse, force)
	else:
		_calme += delta
		_souffle = minf(_souffle + delta * 0.5, float(_e["endurance"]))
		if etat == Etat.FUITE or etat == Etat.ESSOUFFLE:
			if _calme > 1.5:
				_centre = position
				_pause()
			else:
				_avancer(delta, _cible, float(_e["vitesse"]) * 2.0)
		elif etat == Etat.MARCHE:
			if _avancer(delta, _cible, float(_e["vitesse"]) * _vitesse_variante()):
				_pause()
		else:
			_attente -= delta
			if _attente <= 0.0:
				_nouvelle_promenade()

	# Capture : assez de joueurs, répartis autour de lui.
	if autour.size() >= difficulte and _encercle(autour):
		progres += delta / TEMPS_CAPTURE
	else:
		progres = maxf(0.0, progres - delta * 1.5)
	if progres >= 1.0:
		var ids := PackedInt32Array()
		for a: Array in autour:
			ids.append(a[0])
		return ids
	return PackedInt32Array()


func _fuir(delta: float, repousse: Vector3, force: float) -> void:
	# Cohérence : 1 si tous les joueurs sont du même côté, proche de 0 s'il est encerclé.
	var coherence := clampf(repousse.length() / force, 0.0, 1.0)
	var vitesse := float(_e["fuite"]) * _vitesse_variante()
	if _essoufflement > 0.0:
		_essoufflement -= delta
		vitesse *= 0.42
		etat = Etat.ESSOUFFLE
		if _essoufflement <= 0.0:
			_souffle = float(_e["endurance"])
	else:
		etat = Etat.FUITE
		_souffle -= delta
		if _souffle <= 0.0:
			_essoufflement = 3.0
	vitesse *= lerpf(0.2, 1.0, coherence)
	var dir := repousse.normalized() if repousse.length() > 0.001 else Vector3.FORWARD.rotated(Vector3.UP, _lacet)
	# Cherche une issue (pas de sortie de la carte, pas de plongeon dans la rivière ou la mare).
	for ecart: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var d := dir.rotated(Vector3.UP, ecart)
		var p := position + d * 2.5
		if Faune.terrain_ok(p.x, p.z):
			_cible = position + d * 8.0
			_avancer(delta, _cible, vitesse)
			return
	# Acculé : il tourne sur place, et attend.
	_tourner(atan2(dir.x, dir.z), delta, 4.0)


func _nouvelle_promenade() -> void:
	for essai in 6:
		var a := _hasard.randf() * TAU
		var r := _hasard.randf_range(3.0, 11.0)
		var p := _centre + Vector3(cos(a) * r, 0, sin(a) * r)
		if Faune.terrain_ok(p.x, p.z) and _chemin_libre(position, p):
			_cible = p
			etat = Etat.MARCHE
			return
	_pause()


func _pause() -> void:
	etat = Etat.PAUSE
	_attente = _hasard.randf_range(2.0, 7.0)


## Avance vers `cible` ; vrai une fois arrivé.
func _avancer(delta: float, cible: Vector3, vitesse: float) -> bool:
	var vers := cible - position
	vers.y = 0.0
	if vers.length() < 0.3:
		return true
	position += vers.normalized() * minf(vitesse * delta, vers.length())
	_poser_au_sol()
	_tourner(atan2(vers.x, vers.z), delta, 7.0)
	return false


func _tourner(angle: float, delta: float, vitesse: float) -> void:
	_lacet = lerp_angle(_lacet, angle, clampf(delta * vitesse, 0.0, 1.0))
	_corps.rotation.y = _lacet


func _vitesse_variante() -> float:
	return float(Bestiaire.VARIANTES[variante].get("vitesse", 1.0))


## Les joueurs proches sont-ils répartis autour de lui ? (le plus grand trou entre eux, vu de
## l'animal, doit être assez petit : en face l'un de l'autre à deux, en triangle à trois…)
func _encercle(autour: Array) -> bool:
	if difficulte <= 1:
		return true
	var angles: Array[float] = []
	for a: Array in autour:
		angles.append(a[1])
	angles.sort()
	var trou := angles[0] + TAU - angles[angles.size() - 1]
	for i in range(1, angles.size()):
		trou = maxf(trou, angles[i] - angles[i - 1])
	return trou <= deg_to_rad(360.0 / difficulte + 70.0)


func _chemin_libre(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var requete := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.6, Vector3(b.x, a.y + 0.6, b.z))
	return get_world_3d().direct_space_state.intersect_ray(requete).is_empty()


func _poser_au_sol() -> void:
	position.y = Relief.hauteur(position.x, position.z)


# ---------------------------------------------------------------- chez les invités

func recevoir(x: float, z: float, lacet: float, e: int, p: float) -> void:
	_pos_recue = Vector3(x, 0.0, z)
	_lacet_recu = lacet
	etat = e as Etat
	progres = p


# ---------------------------------------------------------------- affichage (tout le monde)

func _process(delta: float) -> void:
	_temps += delta
	if not autorite and not en_disparition:
		var k := clampf(delta * 10.0, 0.0, 1.0)
		position.x = lerpf(position.x, _pos_recue.x, k)
		position.z = lerpf(position.z, _pos_recue.z, k)
		if Vector2(position.x - _pos_recue.x, position.z - _pos_recue.z).length() > 12.0:
			position = _pos_recue
		_poser_au_sol()
		_lacet = lerp_angle(_lacet, _lacet_recu, k)
		_corps.rotation.y = _lacet
	if _vol > 0.0:
		_corps.position.y = _vol + sin(_temps * 2.3 + id) * 0.25

	match etat:
		Etat.PAUSE:
			_jouer("repos", 1.0)
		Etat.MARCHE:
			_jouer("marche", 1.0)
		Etat.FUITE:
			_jouer("fuite", 1.15)
		Etat.ESSOUFFLE:
			_jouer("fuite", 0.6)

	if joueur == null or en_disparition:
		return
	var d := joueur.global_position.distance_to(global_position)
	_etiquette.visible = d < DISTANCE_ETIQUETTE
	var proche := d < float(_e["alerte"]) * 1.3
	_anneau.visible = proche or progres > 0.0
	if _anneau.visible:
		# Orange : il faut s'approcher (ou être plus nombreux) ; vert : capture en cours.
		var c := Color(1.0, 0.6, 0.2).lerp(Color(0.3, 1.0, 0.4), progres)
		c.a = 0.55 + 0.35 * progres
		_mat_anneau.albedo_color = c
		_anneau.scale = Vector3.ONE * (1.0 - 0.15 * progres)


## Fin : il disparaît dans un petit nuage d'étincelles (attrapé) ou s'efface (parti trop loin).
func disparaitre(attrape: bool) -> void:
	if en_disparition:
		return
	en_disparition = true
	_etiquette.visible = false
	_anneau.visible = false
	if attrape:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.amount = 48
		p.lifetime = 1.0
		p.explosiveness = 0.9
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, -3, 0)
		p.scale_amount_min = 0.06
		p.scale_amount_max = 0.14
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Bestiaire.COULEUR_RARETE[Bestiaire.rarete(espece, variante)]
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var q := QuadMesh.new()
		q.material = m
		p.mesh = q
		p.position.y = float(_e["h"]) * _echelle * 0.5 + _vol
		add_child(p)
		p.emitting = true
	var t := create_tween()
	t.tween_property(_corps, "scale", _corps.scale * (0.05 if attrape else 1.0), 0.45 if attrape else 0.01)
	t.tween_interval(1.0 if attrape else 0.0)
	t.tween_callback(queue_free)


func _jouer(role: String, vitesse: float) -> void:
	if _anim == null:
		return
	var a: StringName = _roles.get(role, &"")
	if a == &"":
		return
	if _anim.current_animation != a:
		_anim.play(a, 0.25)
	_anim.speed_scale = vitesse


## Trouve dans le modèle les animations de repos, de marche et de fuite (les noms varient d'un pack à l'autre).
func _preparer_animations() -> void:
	var lecteurs := _corps.find_children("*", "AnimationPlayer", true, false)
	if lecteurs.is_empty():
		return
	_anim = lecteurs[0]
	var liste := _anim.get_animation_list()
	var voulus := {
		"repos": ["Idle", "Idle_Peck", "Eating", "Idle_Eating", "Bat_Flying"],
		"marche": ["Walk", "WalkSlow", "Jump", "Run", "Bat_Flying"],
		"fuite": ["Gallop", "Run", "Jump", "Walk", "Bat_Flying"],
	}
	for role: String in voulus:
		_roles[role] = &""
		for nom: String in voulus[role]:
			for a in liste:
				if String(a).get_slice("|", String(a).get_slice_count("|") - 1) == nom:
					_roles[role] = a
					break
			if _roles[role] != &"":
				break
		if _roles[role] != &"":
			_anim.get_animation(_roles[role]).loop_mode = Animation.LOOP_LINEAR


## Couleurs de la variante (matériaux partagés entre animaux identiques : voir Faune.materiau).
func _habiller() -> void:
	if variante in ["commun", "nain", "geant"]:
		return
	for mi: MeshInstance3D in _corps.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m is BaseMaterial3D:
				mi.set_surface_override_material(s, Faune.materiau(m, variante))


func _ajouter_etincelles(hauteur: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(0.4, hauteur * 0.6)
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.4) if variante == "dore" else Color(0.6, 0.85, 1.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.material = m
	p.mesh = q
	p.position.y = hauteur * 0.5 + _vol
	add_child(p)
