class_name Monstre
extends CharacterBody3D
## Un Dreadmaw. Trois variantes, chacune avec sa façon de se battre :
## - Rôdeur (2,2 m) : griffe, double griffe, bond ;
## - Brute (3,1 m, rougeâtre) : fracas au sol (à esquiver), griffe, charge ;
## - Traqueur (1,6 m, bleuté, rapide) : bond, triple griffe, griffe.
##
## Avant chaque coup, le monstre se ramasse et son corps s'illumine : jaune = on peut parer
## (parade parfaite au dernier moment : il est étourdi), rouge = il faut rouler.
## Il garde son territoire (son camp) : trop loin, il y retourne et reprend des forces.

signal mort(monstre: Monstre)

const MODELE := "res://modeles/monstres/dreadmaw.scn"
const HAUTEUR_BRUTE := 1.9
const ESPECES := {
	"rodeur": {"nom": "Rôdeur", "taille": 2.2, "pv": 70.0, "degats": 11.0, "marche": 2.2, "course": 6.2, "xp": 30,
			"teinte": Color(1, 1, 1), "attaques": ["griffe", "double", "bond"], "pause": 1.2, "lourd": false},
	"brute": {"nom": "Brute", "taille": 3.1, "pv": 200.0, "degats": 19.0, "marche": 1.9, "course": 5.0, "xp": 80,
			"teinte": Color(1.0, 0.58, 0.5), "attaques": ["fracas", "griffe", "charge"], "pause": 1.7, "lourd": true},
	"traqueur": {"nom": "Traqueur", "taille": 1.6, "pv": 45.0, "degats": 8.0, "marche": 2.8, "course": 8.0, "xp": 25,
			"teinte": Color(0.6, 0.66, 1.0), "attaques": ["bond", "triple", "griffe"], "pause": 0.8, "lourd": false},
}
## Attaques (temps en secondes du clip) : coups = [[début, fin, × dégâts], ...], portée et distances en
## mètres pour un Rôdeur (mis à l'échelle de la variante).
const ATTAQUES := {
	"griffe": {"clip": "Griffe", "cadence": 1.0, "coups": [[0.47, 0.62, 1.0]], "portee": 2.4, "angle": 75.0,
			"parable": true, "bloquable": true, "elan": [0.42, 0.62, 5.0], "distance": [0.0, 2.8]},
	"double": {"clip": "Double_griffe", "cadence": 1.0, "coups": [[0.43, 0.56, 0.8], [0.9, 1.04, 0.9]], "portee": 2.4,
			"angle": 80.0, "parable": true, "bloquable": true, "elan": [0.38, 1.05, 3.2], "distance": [0.0, 2.8]},
	"triple": {"clip": "Double_griffe", "cadence": 1.35, "coups": [[0.43, 0.56, 0.7], [0.9, 1.04, 0.7]], "portee": 2.4,
			"angle": 80.0, "parable": true, "bloquable": true, "elan": [0.38, 1.05, 4.0], "distance": [0.0, 3.0], "enchaine": "griffe"},
	"fracas": {"clip": "Fracas", "cadence": 1.0, "coups": [[0.98, 1.12, 1.6]], "portee": 3.0, "angle": 360.0, "zone": 1.4,
			"parable": false, "bloquable": false, "distance": [0.0, 3.4]},
	"bond": {"clip": "Bond", "cadence": 1.0, "coups": [[0.66, 0.9, 1.2]], "portee": 2.0, "angle": 120.0,
			"parable": true, "bloquable": true, "saut": [0.45, 0.78], "distance": [3.5, 10.0]},
	"charge": {"clip": "Course", "cadence": 1.7, "duree": 1.7, "coups": [[0.35, 1.6, 1.3]], "portee": 1.6, "angle": 90.0,
			"parable": false, "bloquable": true, "charge": 0.35, "distance": [5.0, 15.0]},
}
const AGGRO := 16.0
const LAISSE := 34.0
const PAS_PLUS_DE := 2              # monstres qui attaquent en même temps

var espece := "rodeur"
var camp := Vector3.ZERO
var vivant := true
var rayon := 0.75
var hauteur := 2.2
var pv := 70.0
var pv_max := 70.0

var _def: Dictionary
var _echelle := 1.0
var _modele: Node3D
var _anim: AnimationPlayer
var _materiaux: Array[StandardMaterial3D] = []
var _etat := "repos"
var _t := 0.0
var _attaque := {}
var _nom_attaque := ""
var _coups_portes := {}
var _cap_saut := Vector3.ZERO
var _cap := 0.0
var _pause := 0.0
var _sens_tour := 1.0
var _but_errance := Vector3.ZERO
var _flash := 0.0
var _lent := 0.0
var _choc := 0.0                 # dégâts encaissés récemment (le fait chanceler)
var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _joueur: Joueur
var _horloge := 0.0
var _recharges := {}


func _ready() -> void:
	add_to_group("monstre")
	_def = ESPECES[espece]
	_echelle = float(_def["taille"]) / 2.2
	hauteur = _def["taille"]
	pv_max = _def["pv"]
	pv = pv_max
	rayon = 0.75 * _echelle
	collision_layer = 1 << 3
	collision_mask = 1 | Paysage.COUCHE_LIMITE
	floor_snap_length = 0.4
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55 * _echelle
	capsule.height = maxf(hauteur * 0.75, capsule.radius * 2.0)
	forme.shape = capsule
	forme.position.y = capsule.height * 0.5
	add_child(forme)
	_modele = Node3D.new()
	add_child(_modele)
	var scene: Node3D = (load(MODELE) as PackedScene).instantiate()
	scene.scale = Vector3.ONE * float(_def["taille"]) / HAUTEUR_BRUTE
	scene.rotation.y = PI     # le modèle regarde vers +Z, on avance vers -Z
	_modele.add_child(scene)
	_anim = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var base := mi.mesh.surface_get_material(0) as StandardMaterial3D
		var mat: StandardMaterial3D = base.duplicate() if base else StandardMaterial3D.new()
		mat.albedo_color = _def["teinte"]
		mat.emission_enabled = true
		mat.emission = Color.BLACK
		mi.material_override = mat
		_materiaux.append(mat)
	_anim.play("Repos")
	_anim.seek(randf() * 2.0, true)
	_cap = randf() * TAU
	_modele.rotation.y = _cap
	_but_errance = camp
	_sens_tour = 1.0 if randf() < 0.5 else -1.0
	var joueurs := get_tree().get_nodes_in_group("joueur")
	if not joueurs.is_empty():
		_joueur = joueurs[0] as Joueur


func _physics_process(delta: float) -> void:
	_horloge += delta
	_t += delta
	_lent = maxf(0.0, _lent - delta)
	_choc = maxf(0.0, _choc - pv_max * 0.12 * delta)
	for k in _recharges.keys():
		_recharges[k] = maxf(0.0, _recharges[k] - delta)
	var vitesse_anim := 0.55 if _lent > 0.0 else 1.0
	var voulu := Vector3.ZERO      # vitesse horizontale voulue
	var regarde := Vector3.ZERO    # direction où se tourner
	var combat := _joueur.combat if _joueur else null
	var vers_joueur := Vector3.ZERO
	var d := INF
	if _joueur:
		vers_joueur = _joueur.global_position - global_position
		vers_joueur.y = 0.0
		d = vers_joueur.length()
	var joueur_dispo := combat != null and combat.actif() and combat.etat() != "mort"

	match _etat:
		"repos":
			# Erre tranquillement autour de son camp.
			if global_position.distance_to(_but_errance) < 1.5 or _t > 9.0:
				_but_errance = camp + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				_t = 0.0
				_pause = randf_range(1.5, 4.0)
			_pause -= delta
			if _pause <= 0.0:
				var v := _but_errance - global_position
				v.y = 0.0
				if v.length() > 1.0:
					voulu = v.normalized() * float(_def["marche"]) * 0.7
					regarde = v
			if joueur_dispo and d < AGGRO * (1.0 if not combat.en_garde else 1.25):
				_changer("alerte")
				_jouer("Rugissement", 0.2)
				Sons.jouer("rugissement", global_position, 1.25 / _echelle)
		"alerte":
			regarde = vers_joueur
			if _t > 1.5:
				_changer("chasse")
		"chasse", "garde":
			if not joueur_dispo or global_position.distance_to(camp) > LAISSE or d > AGGRO * 2.2:
				_changer("retour")
			else:
				combat.signaler_menace()
				regarde = vers_joueur
				var choix := _choisir_attaque(d)
				if _etat == "garde":
					_pause -= delta
					# Tourne autour du joueur, à distance, en le fixant.
					var cote := vers_joueur.normalized().cross(Vector3.UP) * _sens_tour
					var ideal := 3.6 * _echelle
					var rapprocher := vers_joueur.normalized() * clampf((d - ideal) * 0.8, -1.0, 1.0)
					voulu = (cote * 0.8 + rapprocher).normalized() * float(_def["marche"])
					if is_on_wall():
						_sens_tour = -_sens_tour
					if _pause <= 0.0 and choix != "" and _attaquants() < PAS_PLUS_DE:
						_lancer(choix)
					elif _pause <= 0.0 and choix == "":
						_changer("chasse")
				else:
					if choix != "" and _attaquants() < PAS_PLUS_DE:
						_lancer(choix)
					elif d > 2.6 * _echelle:
						voulu = vers_joueur.normalized() * float(_def["course"])
					else:
						_changer("garde")
						_pause = randf_range(0.4, 1.0) * float(_def["pause"])
		"attaque":
			var r := _avancer_attaque(delta, vers_joueur, d)
			voulu = r[0]
			regarde = r[1]
		"touche":
			voulu = velocity.move_toward(Vector3.ZERO, 20.0 * delta) * Vector3(1, 0, 1)
			if _t > 0.42:
				_changer("chasse")
		"etourdi":
			if _t > 2.2:
				_changer("garde")
				_pause = 0.3
		"retour":
			var v := camp - global_position
			v.y = 0.0
			voulu = v.normalized() * float(_def["course"]) * 0.8
			regarde = v
			pv = minf(pv_max, pv + pv_max * 0.2 * delta)
			if v.length() < 3.0:
				_changer("repos")
				pv = pv_max
		"mort":
			voulu = Vector3.ZERO
			if _t > 3.0:
				position.y -= delta * 0.6
				if _t > 6.0:
					queue_free()
				return

	if _lent > 0.0:
		voulu *= 0.55
	if _etat != "attaque" or not _attaque.has("saut"):
		velocity.x = move_toward(velocity.x, voulu.x, 30.0 * delta)
		velocity.z = move_toward(velocity.z, voulu.z, 30.0 * delta)
	if not is_on_floor():
		velocity.y -= _gravite * delta
	move_and_slide()
	# Sécurité : jamais sous le sol.
	if Engine.get_physics_frames() % 30 == 0:
		var sol := Relief.hauteur(global_position.x, global_position.z)
		if global_position.y < sol - 4.0:
			global_position.y = sol + 1.0
			velocity = Vector3.ZERO

	if regarde.length() > 0.1:
		_cap = lerp_angle(_cap, atan2(-regarde.x, -regarde.z), (9.0 if _etat != "attaque" else 5.0) * delta)
	_modele.rotation.y = _cap
	_animer_deplacement(voulu, vitesse_anim)
	_eclairer(delta)


func _changer(e: String) -> void:
	_etat = e
	_t = 0.0


func _attaquants() -> int:
	var n := 0
	for m: Monstre in get_tree().get_nodes_in_group("monstre"):
		if m != self and m._etat == "attaque":
			n += 1
	return n


func _choisir_attaque(d: float) -> String:
	var possibles := []
	for nom: String in _def["attaques"]:
		var a: Dictionary = ATTAQUES[nom]
		var dist: Array = a["distance"]
		if d >= float(dist[0]) * _echelle and d <= float(dist[1]) * _echelle + rayon and _recharges.get(nom, 0.0) <= 0.0:
			possibles.append(nom)
	if possibles.is_empty():
		return ""
	return possibles[randi() % possibles.size()]


func _lancer(nom: String) -> void:
	_attaque = ATTAQUES[nom]
	_nom_attaque = nom
	_coups_portes.clear()
	_changer("attaque")
	_recharges[nom] = 2.5 + randf() * 2.0
	var cadence: float = _attaque["cadence"] * (0.55 if _lent > 0.0 else 1.0)
	_jouer(_attaque["clip"], 0.12, cadence)
	if _attaque.has("charge"):
		Sons.jouer("rugissement", global_position, 1.5 / _echelle, -4.0)
	else:
		Sons.jouer("grogne", global_position, (1.1 + randf() * 0.2) / _echelle)
	if _joueur:
		_cap_saut = _joueur.global_position


## Renvoie [vitesse voulue, direction où regarder].
func _avancer_attaque(_delta: float, vers_joueur: Vector3, d: float) -> Array:
	var cadence: float = _attaque["cadence"] * (0.55 if _lent > 0.0 else 1.0)
	var temps := _t * cadence    # temps dans le clip
	var devant := Vector3(-sin(_cap), 0, -cos(_cap))
	var voulu := Vector3.ZERO
	var regarde := Vector3.ZERO
	var clip := _anim.get_animation(_attaque["clip"])
	var duree: float = _attaque.get("duree", clip.length)
	var premier: float = _attaque["coups"][0][0]
	# Avant le coup : il suit encore le joueur du regard (moins vite à l'approche du coup).
	if temps < premier - 0.15:
		regarde = vers_joueur
	if _attaque.has("elan"):
		var e: Array = _attaque["elan"]
		if temps >= e[0] and temps <= e[1] and d > rayon + 0.8:
			voulu = devant * float(e[2]) * _echelle
	if _attaque.has("saut"):
		var s: Array = _attaque["saut"]
		if temps >= s[0] and temps <= s[1]:
			if not _coups_portes.has("_envol"):
				_coups_portes["_envol"] = true
				var cible := _cap_saut - global_position
				cible.y = 0.0
				var longueur := clampf(cible.length() - rayon - 0.6, 0.0, 11.0 * _echelle)
				var t_vol: float = (s[1] - s[0]) / cadence
				var v := cible.normalized() * longueur / t_vol
				velocity.x = v.x
				velocity.z = v.z
				velocity.y = 5.5
		elif temps > s[1] and is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, 30.0 * get_physics_process_delta_time())
			velocity.z = move_toward(velocity.z, 0.0, 30.0 * get_physics_process_delta_time())
	if _attaque.has("charge"):
		if temps < float(_attaque["charge"]):
			regarde = vers_joueur
		else:
			voulu = devant * float(_def["course"]) * 2.0
			if is_on_wall() and temps > float(_attaque["charge"]) + 0.2:
				_etourdir(1.2)
				_secouer_joueur(0.2)
				return [Vector3.ZERO, Vector3.ZERO]
	# Coups.
	for i in _attaque["coups"].size():
		var c: Array = _attaque["coups"][i]
		if _coups_portes.has(i) or temps < c[0] or temps > c[1]:
			continue
		if _toucher_joueur(c[2], devant):
			_coups_portes[i] = true
			if _etat != "attaque":
				return [Vector3.ZERO, Vector3.ZERO]
		elif temps >= c[1] - 0.02 or _attaque.has("zone"):
			_coups_portes[i] = true
			if _attaque.has("zone"):
				var centre := global_position + devant * float(_attaque["zone"]) * _echelle
				Effets.onde(get_tree().current_scene, centre, float(_attaque["portee"]) * _echelle * 1.1, Color(1.0, 0.45, 0.3))
				Sons.jouer("fracas", centre, 1.0 / sqrt(_echelle))
				_secouer_joueur(0.25)
	if temps >= duree:
		if _attaque.has("enchaine"):
			_lancer(_attaque["enchaine"])
			_recharges["triple"] = 5.0
		else:
			_changer("garde")
			_pause = randf_range(0.7, 1.3) * float(_def["pause"])
			_sens_tour = 1.0 if randf() < 0.5 else -1.0
	return [voulu, regarde]


## Le coup atteint-il le joueur ? Si oui, il le frappe (le joueur décide : esquive, parade…).
func _toucher_joueur(multiple: float, devant: Vector3) -> bool:
	if _joueur == null:
		return false
	var centre := global_position
	if _attaque.has("zone"):
		centre += devant * float(_attaque["zone"]) * _echelle
	var v := _joueur.global_position - centre
	if absf(v.y) > hauteur:
		return false
	v.y = 0.0
	var portee := float(_attaque["portee"]) * _echelle + 0.35
	if not _attaque.has("zone"):
		portee += rayon
	if v.length() > portee:
		return false
	if float(_attaque["angle"]) < 360.0 and v.length() > 0.5 and rad_to_deg(devant.angle_to(v.normalized())) > float(_attaque["angle"]) * 0.5:
		return false
	var resultat := _joueur.combat.recevoir_coup(float(_def["degats"]) * multiple, self, _attaque["parable"], _attaque["bloquable"])
	match resultat:
		"parfaite":
			_etourdir(2.2)
		"bloque":
			if _attaque.has("charge"):
				_etourdir(1.0)
		"touche":
			Sons.jouer("impact", _joueur.global_position, 0.7)
	return resultat != "esquive"


func _etourdir(duree: float) -> void:
	_changer("etourdi")
	_jouer("Etourdi", 0.1, 1.4 / duree)
	velocity = Vector3(0, velocity.y, 0)


func etourdi() -> bool:
	return _etat == "etourdi"


func ralentir(duree: float) -> void:
	_lent = maxf(_lent, duree)


## Coup reçu du joueur.
func subir(degats: float, depuis: Vector3, choc: bool, _critique: bool) -> void:
	if not vivant:
		return
	pv -= degats
	_flash = 1.0
	_choc += degats
	if _etat == "repos" or _etat == "retour" or _etat == "alerte":
		_changer("chasse")
	var dir := global_position - depuis
	dir.y = 0.0
	dir = dir.normalized()
	if pv <= 0.0:
		_mourir()
		return
	var lourd: bool = _def["lourd"]
	var en_attaque := _etat == "attaque"
	var chancelle := choc and not (lourd and en_attaque and randf() < 0.5)
	if not lourd and not en_attaque:
		chancelle = true
	if _choc > pv_max * 0.3:
		chancelle = true
		_choc = 0.0
	if chancelle and _etat != "etourdi":
		_changer("touche")
		_jouer("Touche", 0.05, 1.0)
		velocity = dir * (5.0 if choc else 2.5) / _echelle
	Sons.jouer("grogne", global_position, (1.3 + randf() * 0.3) / _echelle, -6.0)


func _mourir() -> void:
	vivant = false
	_changer("mort")
	remove_from_group("monstre")
	collision_layer = 0
	_jouer("Mort", 0.1)
	Sons.jouer("mort_monstre", global_position, 1.0 / _echelle)
	Effets.etincelles(get_tree().current_scene, global_position + Vector3.UP * hauteur * 0.5, Color(0.75, 0.55, 1.0), 50)
	if _joueur:
		_joueur.combat.gagner_xp(int(_def["xp"]), global_position)
	mort.emit(self)


func _secouer_joueur(force: float) -> void:
	if _joueur and _joueur.global_position.distance_to(global_position) < 12.0:
		_joueur.combat.secouer(force)


func _jouer(clip: String, fondu := 0.2, cadence := 1.0) -> void:
	if _anim.current_animation != clip or _etat in ["attaque", "touche", "etourdi", "mort", "alerte"]:
		_anim.play(clip, fondu)
		_anim.seek(0.0, true)
	_anim.speed_scale = cadence


func _animer_deplacement(voulu: Vector3, vitesse_anim: float) -> void:
	if _etat in ["attaque", "touche", "etourdi", "mort", "alerte"]:
		return
	var v := Vector2(velocity.x, velocity.z).length()
	var clip := "Repos"
	var cadence := 1.0
	if v > float(_def["marche"]) * 1.3:
		clip = "Course"
		cadence = v / (5.5 * _echelle)
	elif v > 0.3 or voulu.length() > 0.3:
		clip = "Marche"
		cadence = maxf(v, 0.8) / (2.0 * _echelle)
	if _anim.current_animation != clip:
		_anim.play(clip, 0.25)
	_anim.speed_scale = clampf(cadence, 0.5, 1.8) * vitesse_anim


## Lueur du corps : blanche quand il est touché, jaune / rouge pendant qu'il prépare un coup.
func _eclairer(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 6.0)
	var couleur := Color.BLACK
	var energie := 0.0
	if _etat == "attaque":
		var cadence: float = _attaque["cadence"] * (0.55 if _lent > 0.0 else 1.0)
		var temps := _t * cadence
		for c: Array in _attaque["coups"]:
			var avant: float = float(c[0]) - temps
			if avant > 0.0 and avant < 0.55:
				var k := 1.0 - avant / 0.55
				couleur = Color(1.0, 0.8, 0.25) if _attaque["parable"] else Color(1.0, 0.2, 0.1)
				energie = maxf(energie, k * k * 1.6)
	if _lent > 0.0:
		couleur = couleur.lerp(Color(0.4, 0.7, 1.0), 0.6) if energie > 0.0 else Color(0.4, 0.7, 1.0)
		energie = maxf(energie, 0.35)
	if _flash > 0.0:
		couleur = Color.WHITE
		energie = maxf(energie, _flash * 1.2)
	for m in _materiaux:
		m.emission = couleur
		m.emission_energy_multiplier = energie


func nom() -> String:
	return ESPECES[espece]["nom"]
