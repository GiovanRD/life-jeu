class_name JoueurDistant
extends Node3D
## Le personnage d'un autre joueur, tel qu'on le voit chez soi : même modèle que le joueur,
## son nom au-dessus de la tête, un mouvement lissé entre deux messages reçus, sa pose (photo,
## à cheval) et son cheval s'il en monte un.

const LISSAGE := 12.0            # plus c'est grand, plus il colle aux positions reçues
const SAUT_DIRECT := 15.0        # au-delà de cet écart (téléportation), on le place d'un coup

var pseudo := "":
	set(valeur):
		pseudo = valeur
		if _etiquette:
			_etiquette.text = valeur

var _modele: Node3D
var _personnage: Node3D
var _anim: AnimationPlayer
var _squelette: Skeleton3D
var _etiquette: Label3D
var _cible := Vector3.ZERO
var _lacet := 0.0
var _recu := false
var _pose := ""
var _cheval: Node3D
var _anim_cheval: AnimationPlayer
var _cle_cheval := ""
var _armes: Array = []


func _ready() -> void:
	visible = false   # rien à montrer tant qu'on ne sait pas où il est
	_modele = Node3D.new()
	add_child(_modele)
	_personnage = load(Joueur.MODELE).instantiate()
	_personnage.rotation.y = PI
	_modele.add_child(_personnage)
	_anim = _personnage.find_children("*", "AnimationPlayer", true, false)[0]
	_squelette = _personnage.find_children("*", "Skeleton3D", true, false)[0]
	for nom in ["Walking", "Running"]:
		_anim.get_animation(nom).loop_mode = Animation.LOOP_LINEAR
	_anim.play(Joueur.ATTENTES[0])
	# Les gestes de combat et les armes (montrées seulement pendant les animations de combat).
	_armes = CombatJoueur.equiper(_anim, _squelette)
	for a: Node3D in _armes:
		a.visible = false
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			mi.layers = 1

	_etiquette = Label3D.new()
	_etiquette.text = pseudo
	_etiquette.position.y = 2.15
	_etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette.font_size = 40
	_etiquette.pixel_size = 0.006
	_etiquette.outline_size = 10
	_etiquette.modulate = Color("f4d27a")
	_etiquette.outline_modulate = Color("2a1240")
	_etiquette.visibility_range_end = 60.0
	add_child(_etiquette)


func recevoir(p: Vector3, lacet: float, anim: StringName, temps: float, cadence: float, pose: String,
		monture: Array) -> void:
	_cible = p
	_lacet = lacet
	if not _recu:
		_recu = true
		global_position = p
		_modele.rotation.y = lacet
		visible = true
	_recevoir_monture(monture)
	if pose != _pose:
		_pose = pose
		Joueur.figer_pose(_squelette, _anim, pose)
	if _pose != "":
		return      # figé dans sa pose : les animations ne comptent pas
	if anim == &"" or not _anim.has_animation(anim):
		return
	var en_combat := String(anim).begins_with("combat/")
	for a: Node3D in _armes:
		a.visible = en_combat
	if _anim.current_animation != anim:
		_anim.play(anim, 0.2)
		_anim.seek(temps, true)
	else:
		var longueur := _anim.current_animation_length
		var ecart := absf(_anim.current_animation_position - temps)
		if _anim.get_animation(anim).loop_mode != Animation.LOOP_NONE:
			ecart = minf(ecart, longueur - ecart)
		# Clip arrêté (en l'air, l'animation de saut suit la vitesse verticale) : on suit chaque message.
		if ecart > 0.3 or (cadence == 0.0 and ecart > 0.01):
			_anim.seek(temps, true)
	_anim.speed_scale = clampf(cadence, 0.0, 3.0)


## monture = [modèle, hauteur, robe, animation, cadence, hauteur du cavalier] ou [] à pied.
func _recevoir_monture(monture: Array) -> void:
	var valide := monture.size() == 6 and monture[0] is String and String(monture[0]).begins_with("res://modeles/animaux/") \
			and ResourceLoader.exists(monture[0]) and (monture[1] is float or monture[1] is int) and monture[2] is String
	if not valide:
		if _cheval:
			_cheval.queue_free()
			_cheval = null
			_anim_cheval = null
			_cle_cheval = ""
			_personnage.position = Vector3.ZERO
		return
	var cle := "%s|%s|%s" % [monture[0], monture[1], monture[2]]
	if cle != _cle_cheval:
		if _cheval:
			_cheval.queue_free()
		_cle_cheval = cle
		var robe := Color.from_string(monture[2], Color.WHITE)
		_cheval = Joueur.creer_cheval({"modele": monture[0], "hauteur": clampf(monture[1], 0.5, 4.0), "teinte": robe})
		_modele.add_child(_cheval)
		var lecteurs := _cheval.find_children("*", "AnimationPlayer", true, false)
		_anim_cheval = lecteurs[0] if not lecteurs.is_empty() else null
		Joueur.noms_animations_cheval(_anim_cheval)   # met les cycles en boucle
	if _anim_cheval and monture[3] is StringName and _anim_cheval.has_animation(monture[3]):
		if _anim_cheval.current_animation != monture[3]:
			_anim_cheval.play(monture[3], 0.25)
		if monture[4] is float:
			_anim_cheval.speed_scale = clampf(monture[4], 0.0, 3.0)
	if monture[5] is float:
		_personnage.position = Vector3(0, clampf(monture[5], -1.0, 3.0), -Joueur.SELLE_AVANT)
	_etiquette.position.y = 3.2


func _process(delta: float) -> void:
	if not _recu:
		return
	if global_position.distance_to(_cible) > SAUT_DIRECT:
		global_position = _cible
	else:
		global_position = global_position.lerp(_cible, 1.0 - exp(-LISSAGE * delta))
	_modele.rotation.y = lerp_angle(_modele.rotation.y, _lacet, 1.0 - exp(-LISSAGE * delta))
	if _cheval == null:
		_etiquette.position.y = 2.15
