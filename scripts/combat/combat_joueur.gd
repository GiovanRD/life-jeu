class_name CombatJoueur
extends Node
## Le combat du héros, branché sur le Joueur (qui lui demande à chaque image comment se déplacer,
## s'orienter et s'animer).
##
## Commandes (PC) : F = attaque (appui court : enchaînement revers → taille → estoc ; appui long : fendoir),
## G = parade (maintenir ; juste au moment du coup = parade parfaite, le monstre est étourdi),
## G + F = coup de bouclier, Ctrl = roulade (invulnérable pendant la roulade), Tab = verrouiller une cible,
## R = attaque spéciale choisie, T = changer d'attaque spéciale, 1 à 4 = attaques spéciales directement.
## Sur iPhone : boutons Attaque, Parade, Roulade, Spécial et Cible (voir controles_tactiles.gd).
##
## L'expérience gagnée en battant des monstres fait monter de niveau (plus de vie, plus de force) et
## débloque les attaques spéciales. Elle est enregistrée dans user://progression.cfg.
## À terre, on se relève à l'abri, au cœur de la région, sans rien perdre.

signal etat_change   # vie, expérience, niveau, attaques spéciales : l'affichage se met à jour

const LIB := "res://animations/combat_heros.res"
const EPEE := "res://modeles/armes/epee.res"
const BOUCLIER := "res://modeles/armes/bouclier.res"
const PROGRESSION := "user://progression.cfg"
## Expérience totale pour atteindre chaque niveau (niveau 1 = 0).
const SEUILS := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000]
const SPECIALES := [
	{"id": "tourbillon", "nom": "Tourbillon", "niveau": 2, "recharge": 6.0},
	{"id": "bond", "nom": "Bond fracassant", "niveau": 3, "recharge": 10.0},
	{"id": "givre", "nom": "Lame de givre", "niveau": 4, "recharge": 8.0},
	{"id": "egide", "nom": "Égide", "niveau": 5, "recharge": 22.0},
]
## Attaques : clip, cadence, fenêtre du coup (fraction du clip), dégâts (× force), portée (m), angle (°),
## élan vers l'avant (m/s), « choc » = fait chanceler, « suite » = à partir d'où on peut enchaîner.
const ATTAQUES := {
	"revers": {"clip": "Revers", "cadence": 1.2, "coup": [0.2, 0.45], "degats": 1.0, "portee": 2.7, "angle": 160.0, "elan": 4.0, "suite": 0.5},
	"taille": {"clip": "Taille", "cadence": 1.45, "coup": [0.28, 0.52], "degats": 1.15, "portee": 2.7, "angle": 150.0, "elan": 3.5, "suite": 0.55},
	"estoc": {"clip": "Estoc", "cadence": 1.1, "coup": [0.3, 0.5], "degats": 1.5, "portee": 3.2, "angle": 70.0, "elan": 7.0, "suite": 0.62},
	"fendoir": {"clip": "Fendoir", "cadence": 1.05, "coup": [0.47, 0.6], "degats": 2.5, "portee": 3.1, "angle": 100.0, "elan": 5.0, "choc": true, "suite": 0.75},
	"bouclier": {"clip": "Coup_bouclier", "cadence": 1.4, "coup": [0.3, 0.5], "degats": 0.5, "portee": 2.3, "angle": 100.0, "elan": 5.0, "choc": true, "suite": 0.6},
	"tourbillon": {"clip": "Tourbillon", "cadence": 1.0, "coup": [0.12, 0.8], "degats": 0.8, "portee": 3.4, "angle": 360.0, "elan": 2.0, "repete": 0.17, "tours": 2.0},
	"bond": {"clip": "Bond", "cadence": 1.0, "coup": [0.54, 0.64], "degats": 2.2, "portee": 3.8, "angle": 360.0, "elan": 0.0, "saut": true, "choc": true},
	"givre": {"clip": "Lame_givre", "cadence": 1.15, "projectile": 0.55, "degats": 1.9, "elan": 1.0},
}
const COMBO := ["revers", "taille", "estoc"]
const APPUI_LONG := 0.24          # s : au-delà, l'attaque devient un fendoir
const PARADE_PARFAITE := 0.22     # s après avoir levé le bouclier
const ROULADE_DUREE := 0.62
const ROULADE_VITESSE := 9.0
const INVULNERABLE := Vector2(0.04, 0.46)
const DISTANCE_CIBLE := 24.0
const FORCE_BASE := 12.0

var joueur: Joueur
var pv := 100.0
var pv_max := 100.0
var xp := 0
var niveau := 1
var en_garde := false
var special_choisie := 0
var recharges := {}               # id -> secondes restantes

var _lib: AnimationLibrary
var _epee: Node3D
var _bouclier: Node3D
var _etat := "libre"              # libre, attaque, roulade, parade, touche, mort
var _t := 0.0
var _attaque := {}
var _nom_attaque := ""
var _touches := {}                # monstre -> heure du dernier coup porté (pendant cette attaque)
var _combo := 0
var _fin_attaque := -10.0
var _tampon := ""
var _tampon_t := 0.0
var _appui := -1.0                # durée de l'appui sur « attaquer » en cours (-1 : pas d'appui)
var _cap := 0.0
var _direction_roulade := Vector3.ZERO
var _recul := Vector3.ZERO
var _parade_depuis := 10.0
var _derniere_parade_parfaite := -10.0
var _riposte := 0.0               # temps restant du bonus après une parade parfaite
var _egide := 0.0
var _bulle: MeshInstance3D
var _menace := 0.0                # temps depuis qu'un monstre s'en est pris à nous
var _depuis_action := 100.0
var _cible: Monstre = null
var _marque: MeshInstance3D
var _secousse := 0.0
var _arret_fin := 0
var _projectiles: Array = []
var _hud: HudCombat
var _horloge := 0.0
var _saut_fait := false


func _ready() -> void:
	_configurer_touches()
	_charger()
	_lib = load(LIB)
	var armes := CombatJoueur.equiper(joueur.lecteur(), joueur.squelette())
	_epee = armes[0]
	_bouclier = armes[1]
	_montrer_armes(false)
	joueur.lecteur().animation_finished.connect(_clip_fini)
	_marque = MeshInstance3D.new()
	var prisme := PrismMesh.new()
	prisme.size = Vector3(0.35, 0.4, 0.08)
	_marque.mesh = prisme
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e8b44c")
	mat.emission_enabled = true
	mat.emission = Color("e8b44c")
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	_marque.material_override = mat
	_marque.rotation.z = PI
	_marque.visible = false
	_marque.top_level = true
	add_child(_marque)
	_bulle = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.25
	sphere.height = 2.5
	_bulle.mesh = sphere
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.55, 0.8, 1.0, 0.16)
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bulle.material_override = mb
	_bulle.position.y = 1.0
	_bulle.visible = false
	joueur.add_child.call_deferred(_bulle)
	_hud = HudCombat.new()
	_hud.combat = self
	add_child(_hud)


## Ajoute les animations de combat et les armes à un personnage au squelette Mixamo (le joueur, ou un
## autre joueur vu à travers le réseau). Renvoie [épée, bouclier].
static func equiper(lecteur: AnimationPlayer, squelette: Skeleton3D) -> Array:
	var lib: AnimationLibrary = load(LIB)
	if not lecteur.has_animation_library("combat"):
		lecteur.add_animation_library("combat", lib)
	var r := []
	for arme: Array in [[EPEE, "mixamorig_RightHand", "epee"], [BOUCLIER, "mixamorig_LeftForeArm", "bouclier"]]:
		var attache := BoneAttachment3D.new()
		attache.bone_name = arme[1]
		squelette.add_child(attache)
		var mi := MeshInstance3D.new()
		mi.mesh = load(arme[0])
		mi.transform = lib.get_meta(arme[2], Transform3D())
		mi.layers = 1 << (Joueur.CALQUE_CORPS - 1)
		attache.add_child(mi)
		r.append(attache)
	return r


func _configurer_touches() -> void:
	var touches := {"attaquer": [KEY_F], "parer": [KEY_G], "rouler": [KEY_CTRL], "cibler": [KEY_TAB],
			"special": [KEY_R], "changer_special": [KEY_T], "special_1": [KEY_1], "special_2": [KEY_2],
			"special_3": [KEY_3], "special_4": [KEY_4]}
	for action: String in touches:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for touche: Key in touches[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = touche
			InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- ce que le joueur nous demande

## Le combat est possible : à pied, hors du mode photo, commandes actives.
func actif() -> bool:
	return joueur.cheval.is_empty() and joueur.pose == "" and joueur.controle_actif


func verrouille() -> bool:
	return is_instance_valid(_cible) and _etat != "mort"


## Vitesse horizontale imposée (roulade, élan d'une attaque, recul) ; null = le joueur se déplace librement.
func vitesse_imposee(direction: Vector3) -> Variant:
	match _etat:
		"attaque":
			var f := _fraction()
			if _attaque.get("saut", false):
				return _devant() * (8.0 if f > 0.22 and f < 0.56 else 0.0)
			var elan: float = _attaque.get("elan", 0.0)
			if _attaque.has("tours"):
				return direction * 3.0
			var k := 1.0 - smoothstep(0.1, 0.45, f)
			return _devant() * elan * k
		"roulade":
			var f := _t / ROULADE_DUREE
			return _direction_roulade * ROULADE_VITESSE * (1.0 - smoothstep(0.6, 1.0, f))
		"touche":
			return _recul
		"mort":
			return Vector3.ZERO
	return null


## Vitesse maximale en combat (en garde), ou -1 pour garder celle du joueur.
func vitesse_max(vite: bool) -> float:
	if _etat == "parade":
		return 1.9
	if verrouille():
		return 6.2 if vite else 4.3
	if en_garde:
		return 7.8 if vite else 4.0
	return -1.0


func peut_sauter() -> bool:
	return _etat == "libre" or _etat == "parade"


## Oriente le corps ; vrai si le combat s'en est chargé.
func orienter(delta: float) -> bool:
	match _etat:
		"attaque":
			if _attaque.has("tours"):
				joueur.tourner_corps(_cap + _fraction() * TAU * float(_attaque["tours"]))
			else:
				if verrouille() and _fraction() < 0.3:
					_cap = lerp_angle(_cap, _angle_vers(_cible.global_position), 10.0 * delta)
				joueur.tourner_corps(lerp_angle(joueur.orientation_corps(), _cap, 20.0 * delta))
			return true
		"roulade":
			joueur.tourner_corps(lerp_angle(joueur.orientation_corps(), _cap, 25.0 * delta))
			return true
		"touche", "mort":
			return true
	if verrouille():
		joueur.tourner_corps(lerp_angle(joueur.orientation_corps(), _angle_vers(_cible.global_position), 12.0 * delta))
		return true
	return false


## Animation ; vrai si le combat s'en est chargé.
func animer(_delta: float) -> bool:
	if _etat != "libre":
		return true
	if not en_garde or not joueur.is_on_floor():
		return false
	var v := Vector3(joueur.velocity.x, 0, joueur.velocity.z)
	var vitesse := v.length()
	if vitesse < 0.3:
		_jouer("Garde", 0.25)
		return true
	if verrouille():
		var local := v.rotated(Vector3.UP, -joueur.orientation_corps())   # -Z = devant
		var clip := "Course_garde"
		if absf(local.x) > absf(local.z):
			clip = "Pas_droite" if local.x > 0.0 else "Pas_gauche"
		elif local.z > 0.0:
			clip = "Recul"
		_jouer(clip, 0.2, clampf(vitesse / 4.5, 0.7, 1.4))
		return true
	return false


# ---------------------------------------------------------------- boucle

func _physics_process(delta: float) -> void:
	_horloge += delta
	_t += delta
	_depuis_action += delta
	_menace += delta
	_parade_depuis += delta
	_riposte = maxf(0.0, _riposte - delta)
	for id in recharges.keys():
		recharges[id] = maxf(0.0, recharges[id] - delta)
	if _egide > 0.0:
		_egide -= delta
		_bulle.visible = _egide > 0.0
	var garde := (_menace < 5.0 or _depuis_action < 6.0 or _etat != "libre") and actif()
	if garde != en_garde:
		en_garde = garde
		_montrer_armes(en_garde)
		etat_change.emit()
	if _menace > 7.0 and _etat != "mort" and pv < pv_max:
		pv = minf(pv_max, pv + 10.0 * delta)
		if Engine.get_physics_frames() % 10 == 0:
			etat_change.emit()
	_lire_commandes(delta)
	_avancer_etat(delta)
	_avancer_projectiles(delta)
	_suivre_cible()
	_secouer(delta)


func _lire_commandes(delta: float) -> void:
	if not actif() or _etat == "mort":
		_appui = -1.0
		return
	if Input.is_action_just_pressed("cibler"):
		basculer_cible()
	if Input.is_action_just_pressed("changer_special"):
		changer_special()
	if Input.is_action_just_pressed("special"):
		lancer_special(special_choisie)
	for k in 4:
		if Input.is_action_just_pressed("special_%d" % (k + 1)):
			lancer_special(k)
	if Input.is_action_just_pressed("rouler"):
		_demander("roulade")
	# Attaque : appui court = enchaînement, appui long = fendoir ; avec la parade levée = coup de bouclier.
	if Input.is_action_just_pressed("attaquer"):
		if _etat == "parade":
			_demander("bouclier")
		else:
			_appui = 0.0
	if _appui >= 0.0:
		_appui += delta
		if not Input.is_action_pressed("attaquer"):
			_appui = -1.0
			_demander("leger")
		elif _appui >= APPUI_LONG:
			_appui = -1.0
			_demander("fendoir")
	if Input.is_action_pressed("parer"):
		if _etat == "libre" and joueur.is_on_floor():
			_commencer_parade()
	elif _etat == "parade":
		_changer_etat("libre")
		_jouer("Garde", 0.15)


## Une action demandée : faite tout de suite si possible, sinon gardée un instant (enchaînements).
func _demander(action: String) -> void:
	_depuis_action = 0.0
	if _peut_agir(action):
		_executer(action)
	else:
		_tampon = action
		_tampon_t = 0.35


func _peut_agir(action: String) -> bool:
	match _etat:
		"libre", "parade":
			return true
		"attaque":
			# On peut enchaîner (ou rouler) une fois le coup porté.
			var suite: float = _attaque.get("suite", 0.85)
			if action == "roulade":
				return _fraction() > float(_attaque.get("coup", [0.0, 0.3])[1]) if _attaque.has("coup") else _fraction() > 0.6
			return _fraction() >= suite
		"roulade":
			return _t > ROULADE_DUREE * 0.8
	return false


func _executer(action: String) -> void:
	_tampon = ""
	match action:
		"roulade":
			_commencer_roulade()
		"leger":
			if _horloge - _fin_attaque > 0.7 and _etat != "attaque":
				_combo = 0
			var nom: String = COMBO[_combo % COMBO.size()]
			_combo += 1
			_commencer_attaque(nom)
		"fendoir":
			_combo = 0
			_commencer_attaque("fendoir")
		"bouclier":
			_commencer_attaque("bouclier")
		_:
			_commencer_attaque(action)


func _avancer_etat(delta: float) -> void:
	if _tampon != "":
		_tampon_t -= delta
		if _tampon_t <= 0.0:
			_tampon = ""
		elif _peut_agir(_tampon):
			_executer(_tampon)
	match _etat:
		"attaque":
			_avancer_attaque()
		"roulade":
			if _t >= ROULADE_DUREE:
				_changer_etat("libre")
		"touche":
			_recul = _recul.move_toward(Vector3.ZERO, 14.0 * delta)
			if _t >= 0.42:
				_changer_etat("libre")
		"mort":
			if _t >= 3.0:
				_relever()


func _changer_etat(e: String) -> void:
	if _etat == "attaque" and e != "attaque":
		_fin_attaque = _horloge
	_etat = e
	_t = 0.0


func _fraction() -> float:
	var clip := _lib.get_animation(_attaque.get("clip", "Garde"))
	return clampf(_t * float(_attaque.get("cadence", 1.0)) / clip.length, 0.0, 1.0)


func _commencer_attaque(nom: String) -> void:
	_attaque = ATTAQUES[nom]
	_nom_attaque = nom
	_touches.clear()
	_saut_fait = false
	_changer_etat("attaque")
	# Visée : la cible verrouillée, sinon le monstre le plus proche devant soi, sinon la direction voulue.
	_cap = joueur.orientation_corps()
	var dir := _direction_voulue()
	if dir != Vector3.ZERO:
		_cap = atan2(-dir.x, -dir.z)
	if verrouille():
		_cap = _angle_vers(_cible.global_position)
	else:
		var proche := _monstre_proche(5.0, deg_to_rad(80.0), _cap)
		if proche:
			_cap = _angle_vers(proche.global_position)
	_jouer(_attaque["clip"], 0.08, _attaque["cadence"], true)
	Sons.jouer("fendre", joueur.global_position, 0.9 + randf() * 0.2)


func _avancer_attaque() -> void:
	var f := _fraction()
	if _attaque.get("saut", false) and not _saut_fait and f > 0.22:
		_saut_fait = true
		joueur.velocity.y = 6.5
	if _attaque.has("coup"):
		var fenetre: Array = _attaque["coup"]
		if f >= fenetre[0] and f <= fenetre[1]:
			_porter_coups()
	if _attaque.has("projectile") and not _touches.has("_lance") and f >= _attaque["projectile"]:
		_touches["_lance"] = true
		_lancer_givre()
	if f >= 1.0:
		_changer_etat("libre")


func _force() -> float:
	return FORCE_BASE * (1.0 + 0.12 * (niveau - 1))


func _porter_coups() -> void:
	var repete: float = _attaque.get("repete", 0.0)
	var devant := _devant()
	for m: Monstre in get_tree().get_nodes_in_group("monstre"):
		if not m.vivant:
			continue
		if _touches.has(m) and (repete == 0.0 or _horloge - float(_touches[m]) < repete):
			continue
		var vers: Vector3 = m.global_position - joueur.global_position
		vers.y = 0.0
		var d := vers.length()
		if d > float(_attaque["portee"]) + float(m.rayon):
			continue
		if absf(vers.y) > 3.0:
			continue
		if float(_attaque["angle"]) < 360.0 and d > 0.6:
			if rad_to_deg(devant.angle_to(vers / d)) > float(_attaque["angle"]) * 0.5:
				continue
		_touches[m] = _horloge
		var critique := _riposte > 0.0 or m.etourdi()
		var degats := _force() * float(_attaque["degats"]) * (2.0 if critique else 1.0) * randf_range(0.9, 1.1)
		if critique:
			_riposte = 0.0
		m.subir(degats, joueur.global_position, _attaque.get("choc", false), critique)
		var point: Vector3 = m.global_position + Vector3.UP * m.hauteur * 0.55 - vers.normalized() * m.rayon * 0.6
		Effets.etincelles(get_tree().current_scene, point, Color(0.6, 0.85, 1.0) if not critique else Color(1.0, 0.85, 0.4))
		Effets.nombre(get_tree().current_scene, point + Vector3.UP * 0.4, int(round(degats)), critique)
		_arret(0.075 if not critique else 0.12)
		_secousse = maxf(_secousse, 0.18 if critique else 0.1)
		Sons.jouer("impact", point, 0.85 + randf() * 0.3)
		if _attaque.get("saut", false):
			Effets.onde(get_tree().current_scene, joueur.global_position, 3.8, Color(0.6, 0.85, 1.0))


func _commencer_roulade() -> void:
	var dir := _direction_voulue()
	if dir == Vector3.ZERO:
		dir = -_devant() if verrouille() else _devant()
	_direction_roulade = dir.normalized()
	_cap = atan2(-_direction_roulade.x, -_direction_roulade.z)
	_changer_etat("roulade")
	var clip := _lib.get_animation("Roulade")
	_jouer("Roulade", 0.06, clip.length / ROULADE_DUREE, true)
	Sons.jouer("roulade", joueur.global_position)


func _commencer_parade() -> void:
	_changer_etat("parade")
	_parade_depuis = 0.0
	_jouer("Parade", 0.08, 1.0, true)


func _direction_voulue() -> Vector3:
	var entree := Input.get_vector("gauche", "droite", "avancer", "reculer")
	if joueur.direction_joystick.length() > entree.length():
		entree = joueur.direction_joystick
	if entree.length() < 0.2:
		return Vector3.ZERO
	var d := Basis(Vector3.UP, joueur.lacet_camera()) * Vector3(entree.x, 0.0, entree.y)
	d.y = 0.0
	return d.normalized()


func _devant() -> Vector3:
	return Vector3(-sin(joueur.orientation_corps()), 0.0, -cos(joueur.orientation_corps()))


func _angle_vers(p: Vector3) -> float:
	var v := p - joueur.global_position
	return atan2(-v.x, -v.z)


func _monstre_proche(portee: float, angle_max: float, cap: float) -> Monstre:
	var devant := Vector3(-sin(cap), 0, -cos(cap))
	var meilleur: Monstre = null
	var score := INF
	for m: Monstre in get_tree().get_nodes_in_group("monstre"):
		if not m.vivant:
			continue
		var v: Vector3 = m.global_position - joueur.global_position
		v.y = 0.0
		var d := v.length() - float(m.rayon)
		if d > portee:
			continue
		var a := devant.angle_to(v.normalized()) if v.length() > 0.1 else 0.0
		if a > angle_max:
			continue
		var s := d + a * 3.0
		if s < score:
			score = s
			meilleur = m
	return meilleur


# ---------------------------------------------------------------- coups reçus

## Un monstre nous frappe. Renvoie "esquive", "parfaite", "bloque" ou "touche".
func recevoir_coup(degats: float, source: Node3D, parable: bool, bloquable: bool) -> String:
	if _etat == "mort" or not actif():
		return "esquive"
	_menace = 0.0
	if _etat == "roulade" and _t >= INVULNERABLE.x and _t <= INVULNERABLE.y:
		Effets.texte(get_tree().current_scene, joueur.global_position + Vector3.UP * 2.0, "Esquivé", Color(0.8, 0.9, 1.0))
		return "esquive"
	var vers := source.global_position - joueur.global_position
	vers.y = 0.0
	var face := _devant().angle_to(vers.normalized()) < deg_to_rad(100.0)
	var point := joueur.global_position + Vector3.UP * 1.3 + vers.normalized() * 0.6
	if _egide > 0.0:
		Effets.etincelles(get_tree().current_scene, point, Color(0.6, 0.85, 1.0))
		if parable:
			return "parfaite"
		degats *= 0.1
	elif _etat == "parade" and face:
		if parable and _parade_depuis <= PARADE_PARFAITE and _horloge - _derniere_parade_parfaite > 0.4:
			_derniere_parade_parfaite = _horloge
			_riposte = 2.0
			Effets.etincelles(get_tree().current_scene, point, Color(1.0, 0.85, 0.4), 40)
			Effets.texte(get_tree().current_scene, point + Vector3.UP * 0.6, "Parade parfaite !", Color(1.0, 0.85, 0.4))
			_arret(0.16)
			_secousse = 0.15
			Sons.jouer("parade_parfaite", point)
			return "parfaite"
		degats *= 0.25 if bloquable else 0.75
		Effets.etincelles(get_tree().current_scene, point, Color(0.6, 0.85, 1.0))
		Sons.jouer("bouclier", point)
		_secousse = maxf(_secousse, 0.08)
		_blesser(degats)
		if pv > 0.0:
			_recul = -vers.normalized() * 3.0
			return "bloque"
		return "touche"
	_blesser(degats)
	if pv > 0.0:
		_changer_etat("touche")
		_recul = -vers.normalized() * 6.0
		_jouer("Touche" if randf() < 0.5 else "Touche2", 0.05, 1.3, true)
		_secousse = maxf(_secousse, 0.22)
		Sons.jouer("aie", joueur.global_position)
	return "touche"


func _blesser(degats: float) -> void:
	pv = maxf(0.0, pv - degats)
	Effets.nombre(get_tree().current_scene, joueur.global_position + Vector3.UP * 2.1, int(round(degats)), false, Color(1.0, 0.45, 0.4))
	etat_change.emit()
	if pv <= 0.0:
		_tomber()


## Un monstre nous a dans le collimateur (fait sortir les armes, coupe la régénération).
func signaler_menace() -> void:
	_menace = 0.0


func _tomber() -> void:
	_changer_etat("mort")
	_cible = null
	_jouer("Mort", 0.1, 1.0, true)
	_hud.annoncer("Tu es à terre…")


## On se relève à l'abri, au cœur de la région (ou dans la Cité), sans rien perdre.
func _relever() -> void:
	var p := joueur.global_position
	var abri := Vector3(0, 0, 26)
	match Relief.region(p.x, p.z):
		"foret":
			abri = Vector3(Relief.FORET.x + 22.0, 0, Relief.FORET.y + 8.0)
		"jardins":
			abri = Vector3(Relief.JARDINS.x, 0, Relief.JARDINS.y + 20.0)
	abri.y = Relief.hauteur(abri.x, abri.z) + 1.5
	joueur.global_position = abri
	joueur.velocity = Vector3.ZERO
	pv = pv_max
	_menace = 100.0
	_changer_etat("libre")
	joueur.lecteur().play(Joueur.ATTENTES[0], 0.2)
	_hud.annoncer("Tu te relèves, à l'abri.")
	etat_change.emit()


# ---------------------------------------------------------------- spéciales

func specials_debloquees() -> Array:
	var r := []
	for s: Dictionary in SPECIALES:
		if niveau >= int(s["niveau"]):
			r.append(s)
	return r


func changer_special() -> void:
	if specials_debloquees().is_empty():
		_hud.annoncer("Première attaque spéciale au niveau 2")
		return
	for k in range(1, SPECIALES.size() + 1):
		var j := (special_choisie + k) % SPECIALES.size()
		if niveau >= int(SPECIALES[j]["niveau"]):
			special_choisie = j
			break
	_hud.annoncer(SPECIALES[special_choisie]["nom"])
	etat_change.emit()


func lancer_special(k: int) -> void:
	if not actif() or _etat == "mort":
		return
	if k >= SPECIALES.size():
		return
	var s: Dictionary = SPECIALES[k]
	if niveau < int(s["niveau"]):
		_hud.annoncer("%s : niveau %d" % [s["nom"], s["niveau"]])
		return
	if recharges.get(s["id"], 0.0) > 0.0:
		return
	if not (_etat == "libre" or _etat == "parade" or (_etat == "attaque" and _fraction() > float(_attaque.get("suite", 0.8)))):
		return
	_depuis_action = 0.0
	recharges[s["id"]] = float(s["recharge"])
	special_choisie = k
	if s["id"] == "egide":
		_egide = 4.0
		_bulle.visible = true
		Effets.onde(get_tree().current_scene, joueur.global_position, 2.5, Color(0.6, 0.85, 1.0))
		_hud.annoncer("Égide !")
		Sons.jouer("parade_parfaite", joueur.global_position)
	else:
		_commencer_attaque(s["id"])
	etat_change.emit()


func _lancer_givre() -> void:
	var noeud := MeshInstance3D.new()
	var forme := PrismMesh.new()
	forme.size = Vector3(2.4, 0.5, 0.35)
	noeud.mesh = forme
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.9, 1.0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.8, 1.0)
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	noeud.material_override = mat
	get_tree().current_scene.add_child(noeud)
	var dir := _devant()
	noeud.global_position = joueur.global_position + Vector3.UP * 1.0 + dir * 1.2
	noeud.look_at(noeud.global_position + dir, Vector3.UP)
	noeud.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	_projectiles.append({"noeud": noeud, "dir": dir, "vie": 0.9, "touches": {}})
	Sons.jouer("givre", joueur.global_position)


func _avancer_projectiles(delta: float) -> void:
	for p: Dictionary in _projectiles.duplicate():
		var n: Node3D = p["noeud"]
		p["vie"] -= delta
		n.global_position += p["dir"] * 20.0 * delta
		for m: Monstre in get_tree().get_nodes_in_group("monstre"):
			if not m.vivant or p["touches"].has(m):
				continue
			var v: Vector3 = m.global_position + Vector3.UP * m.hauteur * 0.4 - n.global_position
			if Vector2(v.x, v.z).length() < 1.4 + float(m.rayon) and absf(v.y) < m.hauteur:
				p["touches"][m] = true
				var degats := _force() * float(ATTAQUES["givre"]["degats"])
				m.subir(degats, joueur.global_position, false, false)
				m.ralentir(4.0)
				Effets.etincelles(get_tree().current_scene, n.global_position, Color(0.7, 0.9, 1.0), 30)
				Effets.nombre(get_tree().current_scene, n.global_position + Vector3.UP * 0.5, int(round(degats)), false)
		if p["vie"] <= 0.0:
			n.queue_free()
			_projectiles.erase(p)


# ---------------------------------------------------------------- expérience

func gagner_xp(quantite: int, ou: Vector3) -> void:
	xp += quantite
	Effets.texte(get_tree().current_scene, ou + Vector3.UP * 2.6, "+%d XP" % quantite, Color(0.85, 0.7, 1.0))
	var avant := niveau
	while niveau < SEUILS.size() and xp >= int(SEUILS[niveau]):
		niveau += 1
	if niveau != avant:
		pv_max = 100.0 + 15.0 * (niveau - 1)
		pv = pv_max
		var texte := "Niveau %d !" % niveau
		for s: Dictionary in SPECIALES:
			if int(s["niveau"]) > avant and int(s["niveau"]) <= niveau:
				texte += "\nNouvelle attaque : %s (touche %d)" % [s["nom"], SPECIALES.find(s) + 1]
		_hud.annoncer(texte, 4.0)
		Effets.onde(get_tree().current_scene, joueur.global_position, 4.0, Color(1.0, 0.85, 0.4))
		Sons.jouer("niveau", joueur.global_position)
	_sauver()
	etat_change.emit()


## [xp depuis le début du niveau, xp à gagner pour le suivant] (le second vaut 0 au niveau maximum).
func progression_niveau() -> Vector2:
	var bas: int = SEUILS[niveau - 1]
	if niveau >= SEUILS.size():
		return Vector2(xp - bas, 0)
	return Vector2(xp - bas, int(SEUILS[niveau]) - bas)


func _charger() -> void:
	var c := ConfigFile.new()
	if c.load(PROGRESSION) == OK:
		xp = int(c.get_value("heros", "xp", 0))
	niveau = 1
	while niveau < SEUILS.size() and xp >= int(SEUILS[niveau]):
		niveau += 1
	pv_max = 100.0 + 15.0 * (niveau - 1)
	pv = pv_max


func _sauver() -> void:
	var c := ConfigFile.new()
	c.load(PROGRESSION)
	c.set_value("heros", "xp", xp)
	c.save(PROGRESSION)


# ---------------------------------------------------------------- cible verrouillée

func basculer_cible() -> void:
	_depuis_action = 0.0
	if verrouille():
		_cible = null
		_marque.visible = false
		return
	var regard := joueur.lacet_camera()
	_cible = _monstre_proche(DISTANCE_CIBLE, deg_to_rad(75.0), regard)
	if _cible == null:
		_cible = _monstre_proche(DISTANCE_CIBLE * 0.5, PI, regard)


func _suivre_cible() -> void:
	if _cible != null and (not is_instance_valid(_cible) or not _cible.vivant
			or _cible.global_position.distance_to(joueur.global_position) > DISTANCE_CIBLE + 8.0):
		# La cible tombe : on passe à la suivante proche, s'il y en a une.
		_cible = _monstre_proche(12.0, PI, joueur.orientation_corps()) if is_instance_valid(_cible) and not _cible.vivant else null
	_marque.visible = verrouille()
	if verrouille():
		_marque.global_position = _cible.global_position + Vector3.UP * (float(_cible.hauteur) + 0.5 + sin(_horloge * 4.0) * 0.08)
		_marque.rotation.y += 0.05
		# La caméra garde la cible en vue.
		joueur.viser_camera(_angle_vers(_cible.global_position), get_physics_process_delta_time())


# ---------------------------------------------------------------- présentation

func _jouer(clip: String, fondu := 0.2, cadence := 1.0, depuis_debut := false) -> void:
	var lecteur := joueur.lecteur()
	var nom := "combat/" + clip
	if lecteur.current_animation != nom or depuis_debut:
		lecteur.play(nom, fondu)
		if depuis_debut:
			lecteur.seek(0.0, true)
	lecteur.speed_scale = cadence


func _clip_fini(nom: StringName) -> void:
	if nom == &"combat/Parade" and _etat == "parade":
		_jouer("Parade", 0.0)
		joueur.lecteur().seek(0.5, true)


func _montrer_armes(oui: bool) -> void:
	_epee.visible = oui
	_bouclier.visible = oui


## Petit arrêt sur image à l'impact : les coups ont du poids.
func _arret(duree: float) -> void:
	Engine.time_scale = 0.06
	_arret_fin = Time.get_ticks_msec() + int(duree * 1000.0)


## La fin de l'arrêt sur image se mesure en temps réel (le temps du jeu est presque figé).
func _process(_delta: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _arret_fin:
		Engine.time_scale = 1.0


func secouer(force: float) -> void:
	_secousse = maxf(_secousse, force)


func _secouer(delta: float) -> void:
	var cam := joueur.camera
	if _secousse > 0.0:
		_secousse = maxf(0.0, _secousse - delta * 0.9)
		cam.h_offset = randf_range(-1.0, 1.0) * _secousse * 0.6
		cam.v_offset = randf_range(-1.0, 1.0) * _secousse * 0.6
	elif cam.h_offset != 0.0 or cam.v_offset != 0.0:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


func etat() -> String:
	return _etat


func nom_special_choisie() -> String:
	if niveau < int(SPECIALES[special_choisie]["niveau"]):
		return ""
	return SPECIALES[special_choisie]["nom"]


func _exit_tree() -> void:
	Engine.time_scale = 1.0
