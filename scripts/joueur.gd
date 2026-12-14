class_name Joueur
extends CharacterBody3D
## Le personnage contrôlé par le joueur, avec ses deux caméras :
## - troisième personne : caméra derrière le personnage, sur un « bras » qui se raccourcit contre les obstacles ;
## - première personne : caméra à hauteur des yeux, le corps est masqué.
##
## Le corps est le modèle 3D du personnage (Yuston, squelette Mixamo), animé selon la vitesse :
## attente, marche, course et saut.

signal vue_changee(premiere_personne: bool)
signal personnage_change(id: String)

const VITESSE_MARCHE := 2.2
const VITESSE_COURSE := 7.5
const ACCELERATION := 18.0
const FORCE_SAUT := 5.0
const DISTANCE_CAMERA := 4.5
# Zoom (molette, ou deux doigts) : en dessous de ZOOM_ENTREE on passe en première personne, et il faut
# s'éloigner jusqu'à ZOOM_SORTIE pour en ressortir (l'écart évite de clignoter entre les deux).
const ZOOM_MIN := 1.3
const ZOOM_ENTREE := 1.45
const ZOOM_SORTIE := 1.7
const ZOOM_MAX := 11.0
const HAUTEUR_YEUX := 1.7

# Vitesse « naturelle » des cycles : on règle la cadence de l'animation sur la vitesse réelle.
# La course était trop nerveuse : la foulée du clip couvre plus de terrain que mesuré au départ,
# d'où une référence plus haute (à pleine course, le clip joue à ~1,1×).
const VITESSE_CLIP_MARCHE := 1.7
const VITESSE_CLIP_COURSE := 6.8
# Repères dans le clip de saut (secondes, mesurés avec outils/mesurer_animations.gd) :
# fin de l'accroupissement, pieds qui quittent le sol, sommet (jambes repliées), pieds qui retouchent
# le sol, fond de la réception (genoux fléchis), retour debout.
const SAUT_DECOLLAGE := 0.40
const SAUT_ENVOL := 0.49
const SAUT_SOMMET := 0.80
const SAUT_CONTACT := 1.08
const SAUT_RECEPTION := 1.31
const SAUT_DEBOUT := 1.62
const ATTENTES := ["Short_Breathe_and_Look_Around", "Long_Breathe_and_Look_Around"]
const DECALAGE_EPAULE := 0.4   # caméra légèrement sur le côté, comme sur l'image de référence
const CALQUE_CORPS := 2   # calque de rendu du corps, masqué en première personne

# Recentrage automatique de la caméra (3e personne) : quand on avance un moment dans une direction
# différente de celle de la caméra, elle revient doucement se placer derrière le personnage.
const DELAI_RECENTRAGE := 1.2         # secondes de marche avant que la caméra commence à suivre
const PAUSE_APRES_REGARD := 2.0       # la caméra ne bouge pas seule juste après qu'on l'a tournée
const VITESSE_RECENTRAGE := 1.6       # plus c'est grand, plus elle rattrape vite
const ANGLE_MAX_RECENTRAGE := deg_to_rad(140.0)   # pas de demi-tour automatique quand on revient vers la caméra
const TANGAGE_REPOS := -0.3

# À cheval : au pas, au galop (Maj, ou joystick poussé à fond), saut ; on monte et on descend avec E
# (ou le bouton « Monter » qui apparaît à côté d'un cheval).
const CHEVAL_PAS := 3.4
const CHEVAL_GALOP := 13.0
const CHEVAL_ACCELERATION := 7.0
const CHEVAL_SAUT := 6.0
const CHEVAL_VIRAGE := 3.5            # le cheval tourne moins vite qu'un piéton
const CHEVAL_CLIP_PAS := 2.6          # vitesse « naturelle » des cycles du modèle de cheval (à sa taille)
const CHEVAL_CLIP_GALOP := 10.0
const SELLE := 0.6                    # hauteur de la selle, en fraction de la hauteur du cheval
const SELLE_AVANT := 0.22            # le cavalier est un peu en avant du milieu du cheval (m)
const DISTANCE_MONTER := 3.6
const CHUTE_MAX := 25.0               # sécurité : plus bas que le dernier sol connu, on y revient

# Démo (papillons de lumière) : élan, double saut, planer, geste d'attraper, juice.
const ELAN_DUREE := 0.25
const ELAN_VITESSE := 11.0
const ELAN_RECHARGE := 0.9
const DOUBLE_SAUT := 4.9
const PLANER_CHUTE := 1.4             # vitesse de descente en planant (m/s)
const PLANER_VITESSE := 8.5
const RECHARGE_ATTRAPER := 0.24
const DUREE_GESTE := 0.32
const CHUTE_LOURDE := 9.0             # vitesse d'impact (m/s) au-delà de laquelle l'atterrissage secoue
const COYOTE := 0.1                   # on peut encore sauter un instant après avoir quitté le sol
const TAMPON_SAUT := 0.12             # un saut demandé juste avant de toucher le sol est gardé
const RAIDEUR_RESSORT := 320.0        # écrasement / étirement du corps
const AMORTI_RESSORT := 16.0

## Direction donnée par le joystick tactile (x = droite, y = vers l'arrière), longueur de 0 à 1.
var direction_joystick := Vector2.ZERO
var premiere_personne := false
## Recul de la caméra voulu par le joueur (m) ; la caméra le rejoint en douceur.
var zoom := DISTANCE_CAMERA
var _zoom_avant := DISTANCE_CAMERA
## Faux pendant la carte et le mode photo : le personnage ne répond plus aux commandes.
var controle_actif := true
## Nom de la pose en cours (mode photo), "" sinon.
var pose := ""

var _squelette: Skeleton3D
var _pose_depart := {}      # os -> rotation au début de la transition
var _pose_cible := {}       # os -> rotation visée
var _pose_t := 1.0
var _hanches_depart := Vector3.ZERO
var _hanches_cible := Vector3.ZERO

var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _modele: Node3D
var _pivot_lacet: Node3D      # rotation gauche/droite de la caméra
var _pivot_tangage: Node3D    # rotation haut/bas de la caméra
var _bras: SpringArm3D
var camera: Camera3D
var _anim: AnimationPlayer
var _temps_en_l_air := 0.0
var _saute := false
var _reception := 0.0           # temps restant de l'animation de réception, après un saut ou une chute

# Recentrage de la caméra. Les commandes restent « figées » dans le repère où on a commencé à marcher :
# sinon, en tournant, la caméra changerait elle-même la direction de marche et on tournerait en rond.
var _lacet_commandes := 0.0     # orientation de référence des commandes (rad)
var _sans_entree := 1.0         # depuis combien de temps aucune direction n'est demandée
var _temps_marche := 0.0        # depuis combien de temps on marche
var _depuis_regard := 10.0      # depuis combien de temps le joueur n'a pas tourné la caméra lui-même

## Le cheval monté : {modele, hauteur, teinte, anims} (vide quand on est à pied).
var cheval := {}
var _personnage: Node3D
## Identifiant du personnage joué (voir Personnages).
var personnage_id := Personnages.DEFAUT
var _forme: CapsuleShape3D
var _cheval: Node3D
var _anim_cheval: AnimationPlayer
var _noms_cheval := {}          # rôle (repos, marche, galop, saut) -> nom réel de l'animation
var _dernier_sol := Vector3.INF
var _attente_sol := 0.0

# Démo
var _elan_t := 0.0
var _elan_recharge := 0.0
## Recharge de l'élan pour l'interface : 0 = vient d'être utilisé, 1 = prêt.
var elan_pret: float:
	get:
		return clampf(1.0 - _elan_recharge / ELAN_RECHARGE, 0.0, 1.0)
var _elan_dir := Vector3.FORWARD
var _elan_en_l_air := false
var _sauts := 0                 # 0 au sol, 1 après le saut, 2 après le double saut
var _plane := false
var _coyote := 0.0
var _tampon_saut := 0.0
var _attraper_recharge := 0.0
var _ressort_y := 0.0           # écart d'échelle verticale du corps (+ étiré, - écrasé)
var _ressort_v := 0.0
var _fov_base := 70.0
var _temps_pas := 0.0
var _geste: GesteBras
var _geste_t := 1.0
var _ailes_planer: Node3D
var _ailes_maillages: Array[MeshInstance3D] = []
var _ailes_tween: Tween
var _trainee: ImmediateMesh
var _trainee_points: Array[Vector3] = []
var _trainee_vie := 0.0
var _etincelles_elan: CPUParticles3D
var _nuee_cache: Nuee


func _ready() -> void:
	add_to_group("joueur")   # les figurants (habitants, animaux) le retrouvent ainsi
	_construire_corps()
	_construire_camera()
	_construire_effets()


func _physics_process(delta: float) -> void:
	# Direction voulue : clavier ou joystick, selon le plus fort des deux.
	var entree := Input.get_vector("gauche", "droite", "avancer", "reculer")
	if direction_joystick.length() > entree.length():
		entree = direction_joystick
	if not controle_actif:
		entree = Vector2.ZERO
	_elan_recharge = maxf(0.0, _elan_recharge - delta)
	_attraper_recharge = maxf(0.0, _attraper_recharge - delta)
	_tampon_saut = maxf(0.0, _tampon_saut - delta)
	_coyote = COYOTE if is_on_floor() else maxf(0.0, _coyote - delta)
	var sol_avant := is_on_floor()
	var vy_avant := velocity.y

	# Déplacement relatif à la caméra : « avancer » = vers où l'on regarde au moment où l'on part.
	# Tant qu'on garde le doigt (ou la touche), le repère des commandes reste le même, même si la caméra
	# se recentre ; il se recale sur la caméra dès qu'on relâche, ou qu'on tourne la caméra soi-même.
	_depuis_regard += delta
	if entree.length() < 0.1:
		_sans_entree += delta
	else:
		_sans_entree = 0.0
	if _sans_entree > 0.15 or premiere_personne:
		_lacet_commandes = _pivot_lacet.rotation.y
	var direction := Basis(Vector3.UP, _lacet_commandes) * Vector3(entree.x, 0.0, entree.y)
	direction.y = 0.0
	direction = direction.normalized() * minf(entree.length(), 1.0)

	var a_cheval := not cheval.is_empty()
	var vite := Input.is_action_pressed("courir") or direction_joystick.length() > 0.85   # joystick à fond = course
	var vitesse_max := VITESSE_COURSE if vite else VITESSE_MARCHE
	if a_cheval:
		vitesse_max = CHEVAL_GALOP if vite else CHEVAL_PAS
	# Planer : en l'air, en descendant, saut maintenu : chute lente et un peu plus de vitesse.
	var saut_tenu := controle_actif and Input.is_action_pressed("sauter")
	var plane := not a_cheval and not is_on_floor() and velocity.y < 0.0 and saut_tenu \
			and _temps_en_l_air > 0.25 and _elan_t <= 0.0
	if plane != _plane:
		_plane = plane
		_montrer_ailes(plane)
	if plane:
		vitesse_max = maxf(vitesse_max, PLANER_VITESSE * minf(direction.length() / 0.85, 1.0))
	var cible := direction * vitesse_max
	var acceleration := CHEVAL_ACCELERATION if a_cheval else ACCELERATION
	if not is_on_floor() and not a_cheval:
		acceleration *= 0.7     # un peu moins de contrôle en l'air
	velocity.x = move_toward(velocity.x, cible.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, cible.z, acceleration * delta)

	# Élan : 0,25 s à 11 m/s dans la direction voulue (ou devant soi), une fois par saut en l'air.
	if controle_actif and not a_cheval and _action_pressee("elan") and _elan_recharge <= 0.0 \
			and (is_on_floor() or not _elan_en_l_air):
		_lancer_elan(direction)
	if _elan_t > 0.0:
		_elan_t -= delta
		velocity.x = _elan_dir.x * ELAN_VITESSE
		velocity.z = _elan_dir.z * ELAN_VITESSE
		velocity.y = maxf(velocity.y, 0.0) if not is_on_floor() else velocity.y
		var nuee := _nuee()
		if nuee:
			nuee.attraper(global_position + Vector3(0, 1.1, 0), _elan_dir, true)

	if controle_actif and Input.is_action_just_pressed("sauter"):
		_tampon_saut = TAMPON_SAUT
	if _tampon_saut > 0.0 and (is_on_floor() or _coyote > 0.0):
		_tampon_saut = 0.0
		_coyote = 0.0
		_saute = true
		_sauts = 1
		if a_cheval:
			velocity.y = CHEVAL_SAUT
			_jouer_cheval("saut", 0.1)
		else:
			velocity.y = FORCE_SAUT
			_anim.play("Regular_Jump", 0.1)
			_anim.seek(SAUT_DECOLLAGE, true)
			_anim.speed_scale = 1.0
			_ressort_v += 3.2      # étirement
			if Son.instance:
				Son.instance.jouer("saut", global_position)
	elif _tampon_saut > 0.0 and not is_on_floor() and not a_cheval and _sauts < 2 and _coyote <= 0.0:
		_double_saut()
	if not is_on_floor():
		var g := _gravite
		if _plane:
			g *= 0.35
			velocity.y = move_toward(velocity.y, -PLANER_CHUTE, 14.0 * delta) if velocity.y < -PLANER_CHUTE else velocity.y - g * delta
		elif _elan_t <= 0.0:
			velocity.y -= g * delta

	move_and_slide()
	_surveiller_chute(delta)
	if is_on_floor():
		_elan_en_l_air = false
		if not sol_avant:
			_atterrir(vy_avant)
		if _sauts > 0 and velocity.y <= 0.0:
			_sauts = 0
	_ressort(delta)
	_pas(delta)

	if controle_actif and _action_pressee("attraper") and _attraper_recharge <= 0.0 and pose == "":
		attraper()
	if a_cheval:
		_animer_cheval()
		_animer_pose(delta)
	elif pose == "":
		_animer(delta)
	else:
		_animer_pose(delta)

	# Le corps se tourne vers la direction de marche (ou suit le regard en première personne).
	if premiere_personne:
		_modele.rotation.y = _pivot_lacet.rotation.y
	elif direction.length() > 0.1:
		var angle := atan2(-direction.x, -direction.z)
		_modele.rotation.y = lerp_angle(_modele.rotation.y, angle, (CHEVAL_VIRAGE if a_cheval else 10.0) * delta)

	if controle_actif and Input.is_action_just_pressed("interagir"):
		basculer_monture()

	_recentrer_camera(delta, direction)
	_suivre_zoom(delta)

	# En pleine course, la caméra s'ouvre un peu : sensation de vitesse.
	var vitesse := Vector2(velocity.x, velocity.z).length()
	var fov_cible := 70.0 + clampf((vitesse - VITESSE_MARCHE) / (VITESSE_COURSE - VITESSE_MARCHE), 0.0, 1.0) * 8.0
	if not cheval.is_empty():
		fov_cible = 72.0 + clampf((vitesse - CHEVAL_PAS) / (CHEVAL_GALOP - CHEVAL_PAS), 0.0, 1.0) * 12.0
	if _plane:
		fov_cible += 5.0
	_fov_base = lerpf(_fov_base, fov_cible, 4.0 * delta)

	if controle_actif and Input.is_action_just_pressed("changer_vue"):
		basculer_vue()


## Direction vers laquelle regarde le personnage (horizontale).
func regard() -> Vector3:
	return Vector3(-sin(_modele.rotation.y), 0.0, -cos(_modele.rotation.y))


func orientation_corps() -> float:
	return _modele.rotation.y


## Animation en cours, pour l'envoyer aux autres joueurs : [nom, position dans le clip, cadence].
func etat_animation() -> Array:
	if _anim.current_animation == "":
		return [&"", 0.0, 1.0]
	return [StringName(_anim.current_animation), _anim.current_animation_position, _anim.speed_scale]


func tourner_corps(angle: float) -> void:
	_modele.rotation.y = angle


## Transformation (repère du monde) d'un os du squelette, par ex. « mixamorig_Head ».
func os_global(nom: String) -> Transform3D:
	var i := _squelette.find_bone(nom)
	if i < 0:
		return global_transform
	return _squelette.global_transform * _squelette.get_bone_global_pose(i)


func repere_squelette() -> Transform3D:
	return _squelette.global_transform


## Tourne la caméra (glisser du doigt ou de la souris, en pixels).
func tourner_camera(deplacement: Vector2, sensibilite := 0.005) -> void:
	_pivot_lacet.rotate_y(-deplacement.x * sensibilite)
	var limite_haut := 1.3 if premiere_personne else 0.9
	_pivot_tangage.rotation.x = clampf(_pivot_tangage.rotation.x - deplacement.y * sensibilite, -1.3, limite_haut)
	# Le joueur reprend la main : les commandes suivent sa caméra, et le recentrage attend un peu.
	_lacet_commandes = _pivot_lacet.rotation.y
	_depuis_regard = 0.0
	_temps_marche = 0.0


## Après un moment de marche dans une autre direction que la caméra, celle-ci revient doucement
## derrière le personnage (et retrouve sa hauteur de repos). Seulement en 3e personne.
func _recentrer_camera(delta: float, direction: Vector3) -> void:
	var vitesse := Vector2(velocity.x, velocity.z).length()
	if premiere_personne or not controle_actif or direction.length() < 0.3 or vitesse < 1.0:
		_temps_marche = 0.0
		return
	_temps_marche += delta
	if _temps_marche < DELAI_RECENTRAGE or _depuis_regard < PAUSE_APRES_REGARD:
		return
	var cible := atan2(-direction.x, -direction.z)
	var ecart := absf(angle_difference(_pivot_lacet.rotation.y, cible))
	if ecart > ANGLE_MAX_RECENTRAGE:
		return
	# Démarrage progressif (sur une seconde), puis rattrapage proportionnel à l'écart.
	var montee := clampf((_temps_marche - DELAI_RECENTRAGE) / 1.0, 0.0, 1.0)
	var k := 1.0 - exp(-VITESSE_RECENTRAGE * montee * delta)
	_pivot_lacet.rotation.y = lerp_angle(_pivot_lacet.rotation.y, cible, k)
	_pivot_tangage.rotation.x = lerpf(_pivot_tangage.rotation.x, TANGAGE_REPOS, k * 0.5)


# ---------------------------------------------------------------- démo : mouvements et juice

## Vrai si l'action existe (elle est créée par Entrees) et vient d'être pressée.
func _action_pressee(action: String) -> bool:
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _nuee() -> Nuee:
	if _nuee_cache == null or not is_instance_valid(_nuee_cache):
		_nuee_cache = get_tree().get_first_node_in_group("nuee") as Nuee
	return _nuee_cache


func _lancer_elan(direction: Vector3) -> void:
	_elan_dir = direction.normalized() if direction.length() > 0.1 else regard()
	_elan_t = ELAN_DUREE
	_elan_recharge = ELAN_RECHARGE
	if not is_on_floor():
		_elan_en_l_air = true
	_modele.rotation.y = atan2(-_elan_dir.x, -_elan_dir.z)
	_ressort_v -= 2.0
	_trainee_vie = ELAN_DUREE + 0.35
	_etincelles_elan.emitting = true
	get_tree().create_timer(ELAN_DUREE, false).timeout.connect(func() -> void: _etincelles_elan.emitting = false)
	if Juice.instance:
		Juice.instance.coup_fov(10.0, 0.45)
		Juice.instance.secousse(0.1)
		Juice.instance.vibrer(15)
	if Son.instance:
		Son.instance.jouer("elan", global_position)


func _double_saut() -> void:
	_tampon_saut = 0.0
	_sauts = 2
	velocity.y = DOUBLE_SAUT
	_ressort_v += 4.0
	_saute = true
	_anim.play("Regular_Jump", 0.05)
	_anim.seek(SAUT_ENVOL, true)
	_eclat_au_sol(global_position + Vector3(0, 0.1, 0), 16, 2.2, false)
	if Juice.instance:
		Juice.instance.coup_fov(3.0, 0.3)
		Juice.instance.vibrer(12)
	if Son.instance:
		Son.instance.jouer("double_saut", global_position)


func _atterrir(vy: float) -> void:
	var impact := -vy
	if impact < 2.0:
		return
	_ressort_v -= clampf(impact * 0.55, 1.0, 7.0)
	if _plane:
		_plane = false
		_montrer_ailes(false)
	var lourd := impact > CHUTE_LOURDE
	_eclat_au_sol(global_position + Vector3(0, 0.05, 0), 30 if lourd else 12, 3.2 if lourd else 1.6, true)
	if Son.instance:
		Son.instance.jouer("atterrir", global_position, 1.0, 0.0 if lourd else -6.0)
	if lourd and Juice.instance:
		Juice.instance.secousse(clampf(0.2 + (impact - CHUTE_LOURDE) * 0.05, 0.2, 0.5))
		Juice.instance.vibrer(40)
		Juice.instance.micro_arret(0.04)


## Écrasement et étirement : un ressort sur l'échelle verticale du corps (le volume est conservé).
func _ressort(delta: float) -> void:
	var a := -RAIDEUR_RESSORT * _ressort_y - AMORTI_RESSORT * _ressort_v
	_ressort_v += a * delta
	_ressort_y = clampf(_ressort_y + _ressort_v * delta, -0.4, 0.4)
	if _elan_t > 0.0:
		_ressort_y = lerpf(_ressort_y, -0.06, 0.3)    # étiré vers l'avant pendant l'élan
	var y := 1.0 + _ressort_y
	var xz := 1.0 / sqrt(maxf(y, 0.2))
	_modele.scale = Vector3(xz, y, xz)


func _pas(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or v < 1.5 or not cheval.is_empty():
		_temps_pas = 0.0
		return
	_temps_pas -= delta
	if _temps_pas <= 0.0:
		_temps_pas = clampf(1.5 / v, 0.26, 0.5)
		if Son.instance:
			Son.instance.jouer("pas", global_position, randf_range(0.9, 1.1), -10.0)


## Geste d'attraper : le corps se tourne vers le papillon le plus proche devant soi (aide à la visée),
## le bras balaie l'air, et Nuee décide de la capture.
func attraper() -> bool:
	_attraper_recharge = RECHARGE_ATTRAPER
	var depuis := global_position + Vector3(0, 1.2, 0)
	var dir := regard()
	var touche := false
	var nuee := _nuee()
	if nuee:
		var cible := nuee.meilleure_cible(depuis, dir, false, 1.2)
		if cible:
			var d := cible.global_position - global_position
			if Vector2(d.x, d.z).length() > 0.05:
				_modele.rotation.y = atan2(-d.x, -d.z)
				dir = Vector3(d.x, 0, d.z).normalized()
				# Petit pas vers le papillon.
				velocity += dir * 2.5
		touche = nuee.attraper(depuis, dir, false)
	_geste_t = 0.0
	_ressort_v -= 1.2
	if not touche and Son.instance:
		Son.instance.jouer("elan", global_position, 1.8, -14.0)
	return touche


func _montrer_ailes(oui: bool) -> void:
	if _ailes_planer == null:
		return
	if _ailes_tween:
		_ailes_tween.kill()
	_ailes_tween = create_tween().set_trans(Tween.TRANS_BACK if oui else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if oui:
		_ailes_planer.visible = true
		_ailes_tween.tween_property(_ailes_planer, "scale", Vector3.ONE, 0.3).from(Vector3.ONE * 0.05)
		if Son.instance:
			Son.instance.jouer("planer", global_position, 1.0, -4.0)
	else:
		_ailes_tween.tween_property(_ailes_planer, "scale", Vector3.ONE * 0.05, 0.18)
		_ailes_tween.tween_callback(func() -> void: _ailes_planer.visible = false)


func _process(delta: float) -> void:
	# Champ de vision : base (vitesse, planer) + coups de FOV du juice.
	if camera:
		camera.fov = _fov_base + (Juice.instance.fov_extra if Juice.instance else 0.0)
	# Geste du bras.
	if _geste:
		if _geste_t < 1.0:
			_geste_t = minf(1.0, _geste_t + delta / DUREE_GESTE)
		_geste.t = _geste_t
		_geste.influence = sin(PI * _geste_t) if _geste_t < 1.0 else 0.0
		_geste.active = _geste_t < 1.0
	# Ailes de lumière en planant : battement lent et ample.
	if _ailes_planer and _ailes_planer.visible:
		var a := 0.55 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * 5.5)
		for m in _ailes_maillages:
			m.set_instance_shader_parameter("battement", a)
	_dessiner_trainee(delta)


## Traînée de l'élan : un voile de lumière vertical qui suit le corps puis s'efface.
func _dessiner_trainee(delta: float) -> void:
	if _trainee == null:
		return
	_trainee_vie = maxf(0.0, _trainee_vie - delta)
	if _elan_t > 0.0:
		_trainee_points.push_front(global_position)
		if _trainee_points.size() > 14:
			_trainee_points.pop_back()
	elif not _trainee_points.is_empty() and _trainee_vie < 0.3:
		_trainee_points.pop_back()
	_trainee.clear_surfaces()
	if _trainee_points.size() < 2:
		return
	_trainee.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trainee_points.size()
	for i in n:
		var k := 1.0 - float(i) / (n - 1)
		var c := Color(1, 1, 1, k * 0.8 * clampf(_trainee_vie / 0.3, 0.0, 1.0))
		var p := _trainee_points[i]
		_trainee.surface_set_color(c)
		_trainee.surface_add_vertex(p + Vector3(0, 0.25 + 0.2 * (1.0 - k), 0))
		_trainee.surface_set_color(c)
		_trainee.surface_add_vertex(p + Vector3(0, 1.55 - 0.2 * (1.0 - k), 0))
	_trainee.surface_end()


func _eclat_au_sol(ou: Vector3, nombre: int, vitesse: float, poussiere: bool) -> void:
	var p := PapillonLumiere.creer_etincelles(nombre, Color(2.2, 1.5, 0.6) if poussiere else Color(1.8, 1.6, 1.0),
			0.8 if poussiere else 0.6, 0.09 if poussiere else 0.07)
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.35
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.05
	p.direction = Vector3(1, 0.25 if poussiere else 0.0, 0)
	p.spread = 180.0
	p.flatness = 0.85
	p.initial_velocity_min = vitesse * 0.5
	p.initial_velocity_max = vitesse
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.gravity = Vector3(0, 0.3 if poussiere else -0.5, 0)
	get_parent().add_child(p)
	p.global_position = ou
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _construire_effets() -> void:
	_installer_geste()

	# Ailes de lumière (planer), dans le dos.
	_ailes_planer = Node3D.new()
	_ailes_planer.position = Vector3(0, 1.32, 0.16)
	_ailes_planer.visible = false
	_modele.add_child(_ailes_planer)
	var m := MeshInstance3D.new()
	m.mesh = PapillonLumiere.maillage_ailes()
	m.material_override = PapillonLumiere.materiau_ailes("dore")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Le maillage a son corps le long de z : on le dresse (corps vertical, ailes vers les côtés).
	m.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.95), Vector3.ZERO)
	_ailes_planer.add_child(m)
	_ailes_maillages.append(m)

	# Traînée de l'élan.
	_trainee = ImmediateMesh.new()
	var mt := MeshInstance3D.new()
	mt.mesh = _trainee
	mt.material_override = PapillonLumiere.materiau_trainee("dore")
	mt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mt.top_level = true
	add_child(mt)
	mt.global_transform = Transform3D.IDENTITY
	_etincelles_elan = PapillonLumiere.creer_etincelles(40, Color(2.2, 1.6, 0.7), 0.6, 0.08)
	_etincelles_elan.position = Vector3(0, 0.9, 0)
	_etincelles_elan.emission_sphere_radius = 0.45
	_etincelles_elan.emitting = false
	add_child(_etincelles_elan)


## Le bras droit balaie l'air devant le personnage (appliqué par-dessus l'animation en cours).
## Directions dans le repère du squelette : x = gauche du personnage, y = haut, z = devant.
class GesteBras extends SkeletonModifier3D:
	var t := 1.0

	func _process_modification() -> void:
		_appliquer()

	func _process_modification_with_delta(_delta: float) -> void:
		_appliquer()

	func _appliquer() -> void:
		var sq := get_skeleton()
		if sq == null or t >= 1.0:
			return
		var k := ease(t, 0.5)
		Joueur.orienter_os(sq, "Spine1", Vector3(0.0, 1.0, 0.15).lerp(Vector3(0.12, 1.0, 0.25), k))
		Joueur.orienter_os(sq, "RightArm", Vector3(-0.85, 0.55, 0.2).lerp(Vector3(0.15, 0.25, 1.0), k))
		Joueur.orienter_os(sq, "RightForeArm", Vector3(-0.6, 0.7, 0.4).lerp(Vector3(0.3, 0.1, 1.0), k))
		Joueur.orienter_os(sq, "RightHand", Vector3(-0.3, 0.6, 0.7).lerp(Vector3(0.35, 0.0, 1.0), k))


# ---------------------------------------------------------------- à cheval

## Le cheval montable le plus proche (à portée), ou null.
func cheval_proche() -> Figurant:
	var meilleur: Figurant = null
	var d_min := DISTANCE_MONTER
	for f in get_tree().get_nodes_in_group("montures"):
		var fig := f as Figurant
		if fig == null or not fig.visible:
			continue
		var d := fig.global_position.distance_to(global_position)
		if d < d_min:
			d_min = d
			meilleur = fig
	return meilleur


## Monter sur le cheval le plus proche, ou en descendre.
func basculer_monture() -> void:
	if not cheval.is_empty():
		descendre()
	else:
		var f := cheval_proche()
		if f:
			monter(f)


func monter(f: Figurant) -> void:
	if not cheval.is_empty() or f == null:
		return
	cheval = {"modele": f.modele, "hauteur": f.hauteur, "teinte": f.teinte, "anims": f.anims}
	# On se met en selle là où était le cheval, dans le sens où il regardait.
	var corps_cheval := f.get("_corps") as Node3D
	var angle := (corps_cheval.global_rotation.y if corps_cheval else _modele.rotation.y) + PI
	global_position = Vector3(f.global_position.x, global_position.y + 0.2, f.global_position.z)
	_modele.rotation.y = angle
	velocity = Vector3.ZERO
	f.queue_free()

	# Le cheval devient une partie du joueur : même modèle, même taille, même robe.
	var hauteur_cavalier := os_global("mixamorig_Hips").origin.y - global_position.y
	_cheval = Joueur.creer_cheval(cheval)
	_modele.add_child(_cheval)
	_anim_cheval = _cheval.find_children("*", "AnimationPlayer", true, false)[0] if \
			not _cheval.find_children("*", "AnimationPlayer", true, false).is_empty() else null
	_noms_cheval = Joueur.noms_animations_cheval(_anim_cheval)
	_jouer_cheval("repos", 0.0)

	_personnage.position = Vector3(0, float(cheval["hauteur"]) * SELLE - hauteur_cavalier, -SELLE_AVANT)
	_selle = NAN
	prendre_pose("Cavalier")
	_forme.radius = 0.6
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_pivot_lacet, "position:y", HAUTEUR_YEUX + 1.0, 0.5)


func descendre() -> void:
	if cheval.is_empty():
		return
	# Le cheval reste là, à côté de nous (il redevient un figurant qu'on peut remonter).
	var droite := Vector3(cos(_modele.rotation.y), 0, -sin(_modele.rotation.y))
	var f := Figurant.new()
	f.name = "cheval_libre_%d" % Time.get_ticks_msec()
	f.modele = cheval["modele"]
	f.hauteur = cheval["hauteur"]
	f.teinte = cheval["teinte"]
	f.anims = cheval["anims"]
	f.genre = Figurant.Genre.CALME
	f.montable = true
	f.rayon = 3.0
	f.pauses = Vector2(8, 16)
	f.sol_fixe = global_position.y
	f.position = global_position
	get_parent().add_child(f)
	# Nous, on descend sur le côté gauche (s'il y a de la place), le cheval reste où il est.
	var pied := global_position - droite * 1.4
	var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), pied + Vector3(0, 1.0, 0))
	requete.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_ray(requete).is_empty():
		global_position = pied

	_cheval.queue_free()
	_cheval = null
	_anim_cheval = null
	cheval = {}
	_personnage.position = Vector3.ZERO
	prendre_pose("")
	_forme.radius = 0.35
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_pivot_lacet, "position:y", HAUTEUR_YEUX, 0.5)


## Fabrique le modèle du cheval (pour le joueur et pour les autres joueurs, voir JoueurDistant).
## Les chevaux du jeu regardent vers +Z ; le cavalier vers -Z : on le retourne.
static func creer_cheval(donnees: Dictionary) -> Node3D:
	var modele: String = donnees["modele"]
	var noeud: Node3D = (load(modele) as PackedScene).instantiate()
	var brute: float = Figurant.HAUTEUR_BRUTE.get(modele.get_file().get_basename(), 4.86)
	noeud.scale = Vector3.ONE * (float(donnees["hauteur"]) / brute)
	noeud.rotation.y = PI
	var teinte: Color = donnees.get("teinte", Color.WHITE)
	for mi: MeshInstance3D in noeud.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1   # le cheval reste visible en première personne
		if teinte == Color.WHITE:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D and not m.resource_name.to_lower().contains("eye"):
				var t: BaseMaterial3D = m.duplicate()
				t.albedo_color = t.albedo_color * teinte
				mi.set_surface_override_material(s, t)
	return noeud


## Noms réels des animations du cheval, par rôle (les noms du modèle sont du type « Armature|Gallop »).
static func noms_animations_cheval(anim: AnimationPlayer) -> Dictionary:
	var noms := {}
	if anim == null:
		return noms
	var voulus := {"repos": ["Idle", "Idle_2"], "marche": ["Walk"], "galop": ["Gallop"], "saut": ["Gallop_Jump"]}
	for a in anim.get_animation_list():
		var court := String(a).get_slice("|", String(a).get_slice_count("|") - 1)
		for role: String in voulus:
			if court in voulus[role] and not noms.has(role):
				noms[role] = a
				if role != "saut":
					anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return noms


func _jouer_cheval(role: String, fondu := 0.25) -> void:
	if _anim_cheval and _noms_cheval.has(role) and _anim_cheval.current_animation != _noms_cheval[role]:
		_anim_cheval.play(_noms_cheval[role], fondu)


## Au pas, au galop, au repos, en l'air ; la cadence suit la vitesse ; le cavalier est secoué au galop.
func _animer_cheval() -> void:
	if _anim_cheval == null:
		return
	var vitesse := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor():
		_jouer_cheval("saut", 0.15)
		_anim_cheval.speed_scale = 1.0
		return
	_saute = false
	var galop := vitesse > (CHEVAL_PAS + CHEVAL_GALOP) * 0.5
	if vitesse < 0.3:
		_jouer_cheval("repos", 0.4)
		_anim_cheval.speed_scale = 1.0
	elif galop:
		_jouer_cheval("galop", 0.3)
		_anim_cheval.speed_scale = clampf(vitesse / CHEVAL_CLIP_GALOP, 0.8, 1.4)
	else:
		_jouer_cheval("marche", 0.3)
		_anim_cheval.speed_scale = clampf(vitesse / CHEVAL_CLIP_PAS, 0.6, 1.5)
	# Le cavalier suit le mouvement du dos du cheval.
	var rebond := 0.0
	if galop and _anim_cheval.current_animation_length > 0.0:
		rebond = absf(sin(_anim_cheval.current_animation_position / _anim_cheval.current_animation_length * TAU)) * 0.08
	_personnage.position.y = lerpf(_personnage.position.y, _hauteur_selle() + rebond, 0.3)


var _selle := NAN
func _hauteur_selle() -> float:
	if is_nan(_selle):
		_selle = _personnage.position.y
	return _selle


## Sécurité : si l'on tombe quand même d'une île, on revient au dernier endroit sûr.
func _surveiller_chute(delta: float) -> void:
	_attente_sol -= delta
	if is_on_floor() and _attente_sol <= 0.0:
		_attente_sol = 0.5
		_dernier_sol = global_position
	if _dernier_sol.is_finite() and global_position.y < _dernier_sol.y - CHUTE_MAX:
		global_position = _dernier_sol + Vector3(0, 0.5, 0)
		velocity = Vector3.ZERO


## Pour le jeu à plusieurs : [modèle du cheval, robe, animation, cadence] ou [] à pied.
func etat_monture() -> Array:
	if cheval.is_empty() or _anim_cheval == null:
		return []
	return [cheval["modele"], float(cheval["hauteur"]), (cheval["teinte"] as Color).to_html(),
			StringName(_anim_cheval.current_animation), _anim_cheval.speed_scale, _personnage.position.y]


## Passe d'une vue à l'autre (touche V) ; on retrouve ensuite le recul qu'on avait.
func basculer_vue() -> void:
	if premiere_personne:
		zoom = maxf(_zoom_avant, ZOOM_SORTIE + 0.3)
	else:
		_zoom_avant = zoom
		zoom = ZOOM_MIN
	_changer_vue(not premiere_personne)
	_pivot_tangage.rotation.x = 0.0 if premiere_personne else -0.3


## Rapproche (facteur < 1) ou éloigne (> 1) la caméra. Tout près du personnage, on passe dans ses yeux.
func zoomer(facteur: float) -> void:
	if not controle_actif or not is_finite(facteur) or facteur <= 0.0:
		return
	zoom = clampf(zoom * facteur, ZOOM_MIN, ZOOM_MAX)
	if not premiere_personne and zoom < ZOOM_ENTREE:
		_zoom_avant = DISTANCE_CAMERA
		_changer_vue(true)
	elif premiere_personne and zoom > ZOOM_SORTIE:
		_changer_vue(false)
		_pivot_tangage.rotation.x = minf(_pivot_tangage.rotation.x, 0.9)


func _changer_vue(dans_les_yeux: bool) -> void:
	premiere_personne = dans_les_yeux
	if premiere_personne:
		camera.cull_mask &= ~(1 << (CALQUE_CORPS - 1))   # masque son propre corps
	else:
		camera.cull_mask |= 1 << (CALQUE_CORPS - 1)
	vue_changee.emit(premiere_personne)


## Le bras de la caméra rejoint le recul voulu. À cheval, on voit d'un peu plus loin.
func _suivre_zoom(delta: float) -> void:
	var recul := 0.0 if premiere_personne else zoom + (0.0 if cheval.is_empty() else 2.0)
	var epaule := 0.0 if premiere_personne else DECALAGE_EPAULE * clampf(zoom / DISTANCE_CAMERA, 0.5, 1.0)
	var k := 1.0 - exp(-12.0 * delta)
	_bras.spring_length = lerpf(_bras.spring_length, recul, k)
	_bras.position.x = lerpf(_bras.position.x, epaule, k)

func _construire_corps() -> void:
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	forme.shape = capsule
	_forme = capsule
	forme.position.y = 0.9
	add_child(forme)

	_modele = Node3D.new()
	_modele.name = "Modele"
	add_child(_modele)

	_habiller(Personnages.dernier_choix())


## Change de personnage (voir Personnages), à tout moment. L'animation repart de l'attente.
func changer_personnage(id: String) -> void:
	id = Personnages.valider(id)
	if id == personnage_id:
		return
	if not cheval.is_empty():
		descendre()
	pose = ""
	_pose_cible = {}
	_pose_depart = {}
	_pose_t = 1.0
	_geste_t = 1.0
	_modele.remove_child(_personnage)
	_personnage.queue_free()
	_habiller(id)
	_installer_geste()
	personnage_change.emit(id)


func _habiller(id: String) -> void:
	personnage_id = Personnages.valider(id)
	_personnage = Personnages.creer(personnage_id)
	_modele.add_child(_personnage)
	for maillage in _personnage.find_children("*", "MeshInstance3D", true, false):
		(maillage as MeshInstance3D).layers = 1 << (CALQUE_CORPS - 1)   # masqué en première personne
	_anim = Personnages.lecteur(_personnage)
	_squelette = Personnages.squelette(_personnage)
	for nom in ATTENTES:
		_anim.get_animation(nom).loop_mode = Animation.LOOP_NONE
	_anim.animation_finished.connect(_sur_animation_finie)
	_aplatir_saut(_anim.get_animation("Regular_Jump"))
	_anim.play(ATTENTES[0])


## Geste du bras (modificateur appliqué après les animations).
func _installer_geste() -> void:
	_geste = GesteBras.new()
	_geste.active = false
	_squelette.add_child(_geste)


## Le clip de saut fait lui-même monter les hanches ; c'est la physique qui doit soulever le personnage.
## On garde l'accroupissement (hanches plus basses) mais on supprime la montée.
func _aplatir_saut(saut: Animation) -> void:
	for piste in saut.get_track_count():
		if saut.track_get_type(piste) != Animation.TYPE_POSITION_3D:
			continue
		if not String(saut.track_get_path(piste)).ends_with("Hips"):
			continue
		var depart: Vector3 = saut.track_get_key_value(piste, 0)
		# Axe vertical = celui qui monte le plus pendant le clip.
		var ecart := Vector3.ZERO
		for k in saut.track_get_key_count(piste):
			var v: Vector3 = saut.track_get_key_value(piste, k) - depart
			ecart = Vector3(maxf(ecart.x, absf(v.x)), maxf(ecart.y, absf(v.y)), maxf(ecart.z, absf(v.z)))
		var axe := ecart.max_axis_index()
		for k in saut.track_get_key_count(piste):
			var v: Vector3 = saut.track_get_key_value(piste, k)
			v[axe] = minf(v[axe], depart[axe]) if depart[axe] >= 0.0 else maxf(v[axe], depart[axe])
			saut.track_set_key_value(piste, k, v)


func _animer(delta: float) -> void:
	var vitesse := Vector2(velocity.x, velocity.z).length()

	if not is_on_floor():
		_temps_en_l_air += delta
		_reception = 0.0
		# En l'air (saut, ou chute de plus d'un quart de seconde), le clip suit la vitesse verticale au lieu
		# de défiler à son rythme : il monte avec le corps, replie les jambes au sommet, les tend en
		# redescendant et touche le sol au moment où le personnage le touche.
		if _saute or _temps_en_l_air > 0.25:
			if _anim.current_animation != "Regular_Jump":
				_anim.play("Regular_Jump", 0.2 if not _saute else 0.1)
			_anim.speed_scale = 0.0
			var t := _temps_du_saut(velocity.y)
			if not _saute:
				t = maxf(t, SAUT_SOMMET)    # simple chute : pas d'impulsion vers le haut
			_anim.seek(lerpf(_anim.current_animation_position, t, minf(1.0, 18.0 * delta)), true)
		return

	# Réception : on joue la fin du clip (genoux qui fléchissent puis se redressent). En mouvement, elle est
	# plus courte et vite fondue dans la marche ou la course, pour ne pas freiner le joueur.
	if _temps_en_l_air > 0.25:
		_reception = 0.42 if vitesse < 1.0 else 0.16
		_anim.play("Regular_Jump", 0.08)
		_anim.seek(SAUT_CONTACT, true)
		_anim.speed_scale = (SAUT_DEBOUT - SAUT_CONTACT) / 0.55 if vitesse < 1.0 else 1.6
	_temps_en_l_air = 0.0
	_saute = false
	if _reception > 0.0:
		_reception -= delta
		if _reception > 0.0:
			return
	if vitesse < 0.2:
		if not _anim.current_animation in ATTENTES:
			_anim.play(ATTENTES[0], 0.3)
		_anim.speed_scale = 1.0
	else:
		# Marche ou course selon la vitesse, avec une cadence calée sur la vitesse réelle.
		var seuil := (VITESSE_MARCHE + VITESSE_COURSE) * 0.5
		var clip := "Running" if vitesse > seuil else "Walking"
		var reference := VITESSE_CLIP_COURSE if clip == "Running" else VITESSE_CLIP_MARCHE
		if _anim.current_animation != clip:
			_anim.play(clip, 0.25)
		_anim.speed_scale = clampf(vitesse / reference, 0.7, 1.25)


## Position dans le clip de saut pour une vitesse verticale donnée : de l'envol (vitesse du saut) au
## sommet (vitesse nulle), puis du sommet au contact (vitesse du saut vers le bas, ou plus en chute).
func _temps_du_saut(vy: float) -> float:
	if vy > 0.0:
		return lerpf(SAUT_SOMMET, SAUT_ENVOL, clampf(vy / FORCE_SAUT, 0.0, 1.0))
	# En redescendant, on garde la fin (jambes tendues vers le sol) pour les derniers instants.
	var k := clampf(-vy / FORCE_SAUT, 0.0, 1.0)
	return lerpf(SAUT_SOMMET, SAUT_CONTACT - 0.04, k * k * (3.0 - 2.0 * k))


# ---------------------------------------------------------------- poses (mode photo)

## Chaque pose donne, pour quelques os, la direction voulue de l'os vers son enfant, dans le repère
## du squelette (x = gauche du personnage, y = haut, z = devant). Ainsi les poses ne dépendent pas
## de l'orientation interne des os : elles marchent avec n'importe quel personnage au squelette Mixamo.
## "hanches" = de combien les hanches descendent (assis) ; "chat" = où se met le chat.
const POSES := {
	"Coucou": {"os": {"RightArm": Vector3(-0.5, 0.82, 0.25), "RightForeArm": Vector3(-0.1, 1, 0.2),
			"RightHand": Vector3(-0.05, 1, 0.25), "LeftArm": Vector3(0.22, -1, 0.05),
			"LeftForeArm": Vector3(0.12, -1, 0.25), "Neck": Vector3(0.1, 1, 0.12)}},
	"Victoire": {"os": {"Spine1": Vector3(0, 1, -0.1), "LeftArm": Vector3(0.55, 0.83, 0.1),
			"LeftForeArm": Vector3(0.35, 1, 0.05), "RightArm": Vector3(-0.55, 0.83, 0.1),
			"RightForeArm": Vector3(-0.35, 1, 0.05), "Neck": Vector3(0, 1, -0.15)}},
	"Cœur": {"os": {"LeftArm": Vector3(0.7, 0.62, 0.2), "LeftForeArm": Vector3(-0.55, 0.82, 0.2),
			"RightArm": Vector3(-0.7, 0.62, 0.2), "RightForeArm": Vector3(0.55, 0.82, 0.2),
			"Neck": Vector3(0.15, 1, 0.05)}},
	"Pensif": {"os": {"RightArm": Vector3(-0.15, -0.85, 0.5), "RightForeArm": Vector3(0.35, 0.9, 0.35),
			"LeftArm": Vector3(0.15, -0.9, 0.4), "LeftForeArm": Vector3(-0.85, 0.05, 0.5),
			"Neck": Vector3(-0.12, 1, 0.2)}},
	"Fier": {"os": {"Spine1": Vector3(0, 1, -0.06), "LeftArm": Vector3(0.8, -0.55, -0.15),
			"LeftForeArm": Vector3(-0.6, -0.5, 0.35), "RightArm": Vector3(-0.8, -0.55, -0.15),
			"RightForeArm": Vector3(0.6, -0.5, 0.35), "Neck": Vector3(0, 1, -0.12)}},
	"Révérence": {"os": {"Spine": Vector3(0, 1, 0.4), "Spine1": Vector3(0, 1, 0.55), "Spine2": Vector3(0, 1, 0.45),
			"Neck": Vector3(0, 1, 0.7), "RightArm": Vector3(0.05, -0.6, 0.8), "RightForeArm": Vector3(0.95, 0.1, 0.3),
			"LeftArm": Vector3(0.45, -0.6, -0.65), "LeftForeArm": Vector3(0.35, -0.45, -0.8)}},
	"Assis": {"hanches": 0.74, "os": {"Spine": Vector3(0, 1, 0.08),
			"LeftUpLeg": Vector3(0.42, -0.05, 0.9), "LeftLeg": Vector3(-0.9, -0.05, 0.4),
			"RightUpLeg": Vector3(-0.42, -0.05, 0.9), "RightLeg": Vector3(0.9, -0.05, 0.4),
			"LeftArm": Vector3(0.2, -0.95, 0.3), "LeftForeArm": Vector3(0.15, -0.55, 0.85),
			"RightArm": Vector3(-0.2, -0.95, 0.3), "RightForeArm": Vector3(-0.15, -0.55, 0.85)}},
	# Avec le chat.
	"Câlin": {"chat": "bras", "os": {"LeftArm": Vector3(0.3, -0.75, 0.6), "LeftForeArm": Vector3(-0.8, 0.3, 0.5),
			"RightArm": Vector3(-0.3, -0.75, 0.6), "RightForeArm": Vector3(0.8, 0.3, 0.5),
			"Neck": Vector3(0, 1, 0.25)}},
	"Sur l'épaule": {"chat": "epaule", "os": {"LeftArm": Vector3(0.45, -0.55, 0.7),
			"LeftForeArm": Vector3(-0.2, 0.95, 0.15), "RightArm": Vector3(-0.22, -1, 0.05),
			"RightForeArm": Vector3(-0.12, -1, 0.25), "Neck": Vector3(0.2, 1, 0.05)}},
	"Sur la tête": {"chat": "tete", "os": {"LeftArm": Vector3(0.55, 0.75, 0.25),
			"LeftForeArm": Vector3(-0.45, 0.8, 0.0), "RightArm": Vector3(-0.55, 0.75, 0.25),
			"RightForeArm": Vector3(0.45, 0.8, 0.0)}},
	"Sur les genoux": {"chat": "genoux", "hanches": 0.74, "os": {"Spine": Vector3(0, 1, 0.12),
			"LeftUpLeg": Vector3(0.42, -0.05, 0.9), "LeftLeg": Vector3(-0.9, -0.05, 0.4),
			"RightUpLeg": Vector3(-0.42, -0.05, 0.9), "RightLeg": Vector3(0.9, -0.05, 0.4),
			"LeftArm": Vector3(0.25, -0.85, 0.45), "LeftForeArm": Vector3(-0.55, -0.25, 0.8),
			"RightArm": Vector3(-0.25, -0.85, 0.45), "RightForeArm": Vector3(0.55, -0.25, 0.8),
			"Neck": Vector3(0, 1, 0.3)}},
	"Envol": {"chat": "vole", "os": {"LeftArm": Vector3(0.85, 0.3, 0.35), "LeftForeArm": Vector3(0.8, 0.5, 0.3),
			"RightArm": Vector3(-0.85, 0.3, 0.35), "RightForeArm": Vector3(-0.8, 0.5, 0.3),
			"Neck": Vector3(0, 1, -0.35)}},
	# Sur un banc (intro) : cuisses à l'horizontale sur l'assise (48 cm), tibias à la verticale, mains sur
	# les cuisses, le regard un peu levé vers le monument.
	"Banc": {"hanches": 0.33, "os": {"Spine": Vector3(0, 1, -0.04), "Spine1": Vector3(0, 1, 0.02),
			"LeftUpLeg": Vector3(0.12, -0.1, 1), "LeftLeg": Vector3(0.03, -1, 0.1),
			"RightUpLeg": Vector3(-0.12, -0.1, 1), "RightLeg": Vector3(-0.03, -1, 0.1),
			"LeftArm": Vector3(0.18, -0.95, 0.25), "LeftForeArm": Vector3(0.03, -0.5, 0.87),
			"RightArm": Vector3(-0.18, -0.95, 0.25), "RightForeArm": Vector3(-0.03, -0.5, 0.87),
			"Neck": Vector3(0, 1, -0.1)}},
	# En selle : jambes de part et d'autre du cheval, mains en avant sur les rênes.
	"Cavalier": {"os": {"Spine": Vector3(0, 1, 0.12), "Spine1": Vector3(0, 1, 0.06),
			"LeftUpLeg": Vector3(0.62, -0.5, 0.6), "LeftLeg": Vector3(0.1, -0.85, -0.45),
			"RightUpLeg": Vector3(-0.62, -0.5, 0.6), "RightLeg": Vector3(-0.1, -0.85, -0.45),
			"LeftArm": Vector3(0.2, -0.75, 0.6), "LeftForeArm": Vector3(-0.15, -0.25, 1),
			"RightArm": Vector3(-0.2, -0.75, 0.6), "RightForeArm": Vector3(0.15, -0.25, 1),
			"Neck": Vector3(0, 1, 0.1)}},
}
const POSES_SEUL := ["Coucou", "Victoire", "Cœur", "Pensif", "Fier", "Révérence", "Assis"]
const POSES_CHAT := ["Câlin", "Sur l'épaule", "Sur la tête", "Sur les genoux", "Envol"]

## Os -> os enfant qui donne sa direction.
const ENFANT := {"Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
		"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
		"RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightHand": "RightHandMiddle1",
		"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
const ORDRE := ["Spine", "Spine1", "Spine2", "Neck", "LeftArm", "LeftForeArm", "LeftHand",
		"RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const DUREE_POSE := 0.45


## Prend une pose (nom de POSES), ou revient à l'attente avec "". Le passage est progressif.
func prendre_pose(nom: String) -> void:
	if nom == pose:
		return
	var os_concernes: Array[int] = []
	for court: String in ORDRE:
		os_concernes.append(_squelette.find_bone("mixamorig_" + court))
	var hanches := _squelette.find_bone("mixamorig_Hips")
	# 1) Pose actuelle (point de départ de la transition).
	var depart := {}
	for i in os_concernes:
		depart[i] = _squelette.get_bone_pose_rotation(i)
	var hanches_depart := _squelette.get_bone_pose_position(hanches)
	# 2) Pose de base : début de l'attente, figée.
	_anim.active = true
	_anim.play(ATTENTES[0])
	_anim.speed_scale = 1.0
	_anim.seek(0.4, true)
	_anim.active = false
	var base_hanches := _squelette.get_bone_pose_position(hanches)
	# 3) Pose visée, os par os, des parents vers les enfants.
	var cible := {}
	var donnees: Dictionary = POSES.get(nom, {})
	var directions: Dictionary = donnees.get("os", {})
	for court: String in ORDRE:
		if directions.has(court):
			_orienter_os(court, directions[court])
	for i in os_concernes:
		cible[i] = _squelette.get_bone_pose_rotation(i)
	_hanches_cible = base_hanches - Vector3(0, donnees.get("hanches", 0.0), 0)
	# 4) On repart de la pose actuelle et on glisse vers la cible.
	for i in os_concernes:
		_squelette.set_bone_pose_rotation(i, depart[i])
	_hanches_depart = hanches_depart
	_pose_depart = depart
	_pose_cible = cible
	_pose_t = 0.0
	pose = nom if nom != "" else "__retour"


## Cinématique d'ouverture : le personnage est assis sur un banc, immobile (physique coupée).
## `pied` = au sol, sous le milieu de l'assise ; `face` = direction vers laquelle il regarde.
func asseoir(pied: Vector3, face: Vector3) -> void:
	set_physics_process(false)
	velocity = Vector3.ZERO
	global_position = pied
	_modele.rotation.y = atan2(-face.x, -face.z)
	Joueur.figer_pose(_squelette, _anim, "Banc")
	pose = "Banc"


## Se lève du banc : le corps glisse vers l'avant pendant que la pose revient à l'attente.
## (La capsule est placée tout de suite devant le banc, pour ne pas entrer dans sa collision.)
func se_lever() -> void:
	var avant := regard()
	global_position += avant * 0.8
	_modele.position = -avant * 0.8
	set_physics_process(true)
	prendre_pose("")
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
			.tween_property(_modele, "position", Vector3.ZERO, DUREE_POSE)


## Oriente la caméra (lacet, tangage en radians) ; les commandes suivent.
func regler_camera(lacet: float, tangage: float) -> void:
	_pivot_lacet.rotation.y = lacet
	_pivot_tangage.rotation.x = tangage
	_lacet_commandes = lacet
	_depuis_regard = 0.0


func quitter_pose() -> void:
	if not cheval.is_empty():
		prendre_pose("Cavalier")    # à cheval, on reste en selle
	elif pose != "":
		prendre_pose("")


func _orienter_os(court: String, direction: Vector3) -> void:
	Joueur.orienter_os(_squelette, court, direction)


static func orienter_os(squelette: Skeleton3D, court: String, direction: Vector3) -> void:
	var i := squelette.find_bone("mixamorig_" + court)
	var j := squelette.find_bone("mixamorig_" + String(ENFANT[court]))
	if i < 0 or j < 0:
		return
	var gi := pose_globale(squelette, i)
	var gj := pose_globale(squelette, j)
	var actuelle := (gj.origin - gi.origin).normalized()
	var rot := Quaternion(actuelle, direction.normalized())
	var nouvelle := Basis(rot) * gi.basis.orthonormalized()
	var parent := squelette.get_bone_parent(i)
	var base_parent := pose_globale(squelette, parent).basis.orthonormalized() if parent >= 0 else Basis()
	squelette.set_bone_pose_rotation(i, (base_parent.inverse() * nouvelle).get_rotation_quaternion())


## Pose d'un os dans le repère du squelette, recalculée à partir des poses locales (toujours à jour,
## même juste après un changement, contrairement au cache du squelette).
func _pose_globale(i: int) -> Transform3D:
	return Joueur.pose_globale(_squelette, i)


static func pose_globale(squelette: Skeleton3D, i: int) -> Transform3D:
	var t := squelette.get_bone_pose(i)
	var p := squelette.get_bone_parent(i)
	while p >= 0:
		t = squelette.get_bone_pose(p) * t
		p = squelette.get_bone_parent(p)
	return t


## Fige d'un coup un personnage (squelette Mixamo) dans une pose de POSES ; "" = reprend ses animations.
## Sert à montrer la pose des autres joueurs (voir JoueurDistant).
static func figer_pose(squelette: Skeleton3D, anim: AnimationPlayer, nom: String) -> void:
	if nom == "" or not POSES.has(nom):
		anim.active = true
		return
	anim.active = true
	anim.play(ATTENTES[0])
	anim.seek(0.4, true)
	anim.active = false
	var donnees: Dictionary = POSES[nom]
	var directions: Dictionary = donnees.get("os", {})
	for court: String in ORDRE:
		if directions.has(court):
			orienter_os(squelette, court, directions[court])
	var hanches := squelette.find_bone("mixamorig_Hips")
	squelette.set_bone_pose_position(hanches, squelette.get_bone_pose_position(hanches) - Vector3(0, donnees.get("hanches", 0.0), 0))


func _animer_pose(delta: float) -> void:
	_pose_t = minf(1.0, _pose_t + delta / DUREE_POSE)
	var k := ease(_pose_t, -2.0)   # départ et arrivée en douceur
	for i: int in _pose_cible:
		_squelette.set_bone_pose_rotation(i, (_pose_depart[i] as Quaternion).slerp(_pose_cible[i], k))
	var hanches := _squelette.find_bone("mixamorig_Hips")
	_squelette.set_bone_pose_position(hanches, _hanches_depart.lerp(_hanches_cible, k))
	if pose == "__retour" and _pose_t >= 1.0:
		pose = ""
		_anim.active = true
		_anim.play(ATTENTES[0], 0.2)


## Les deux attentes s'enchaînent l'une après l'autre.
func _sur_animation_finie(nom: StringName) -> void:
	var i := ATTENTES.find(String(nom))
	if i >= 0:
		var suivante: String = ATTENTES[(i + 1) % ATTENTES.size()]
		_anim.play(suivante, 0.4)


func _construire_camera() -> void:
	_pivot_lacet = Node3D.new()
	_pivot_lacet.position.y = HAUTEUR_YEUX
	add_child(_pivot_lacet)

	_pivot_tangage = Node3D.new()
	_pivot_tangage.rotation.x = -0.3
	_pivot_lacet.add_child(_pivot_tangage)

	# Le joueur bute sur la limite de la zone jouable (voir Paysage) ; la caméra, elle, la traverse
	# (le bras ne regarde que la couche 1).
	collision_mask = 1 | Paysage.COUCHE_LIMITE

	_bras = SpringArm3D.new()
	_bras.collision_mask = 1
	_bras.spring_length = DISTANCE_CAMERA
	_bras.margin = 0.2
	_bras.shape = SphereShape3D.new()
	(_bras.shape as SphereShape3D).radius = 0.25
	_bras.add_excluded_object(get_rid())
	_bras.position.x = DECALAGE_EPAULE
	_pivot_tangage.add_child(_bras)

	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 3200.0     # jusqu'aux montagnes lointaines (voir Paysage)
	_bras.add_child(camera)
	camera.make_current()
