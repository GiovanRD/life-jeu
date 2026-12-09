class_name JoueurDistant
extends Node3D
## Le personnage d'un autre joueur, tel qu'on le voit chez soi : même modèle que le joueur,
## son nom au-dessus de la tête, et un mouvement lissé entre deux messages reçus.

const LISSAGE := 12.0            # plus c'est grand, plus il colle aux positions reçues
const SAUT_DIRECT := 15.0        # au-delà de cet écart (téléportation), on le place d'un coup

var pseudo := "":
	set(valeur):
		pseudo = valeur
		if _etiquette:
			_etiquette.text = valeur

var _modele: Node3D
var _anim: AnimationPlayer
var _etiquette: Label3D
var _cible := Vector3.ZERO
var _lacet := 0.0
var _recu := false


func _ready() -> void:
	visible = false   # rien à montrer tant qu'on ne sait pas où il est
	_modele = Node3D.new()
	add_child(_modele)
	var personnage: Node3D = load(Joueur.MODELE).instantiate()
	personnage.rotation.y = PI
	_modele.add_child(personnage)
	_anim = personnage.find_children("*", "AnimationPlayer", true, false)[0]
	for nom in ["Walking", "Running"]:
		_anim.get_animation(nom).loop_mode = Animation.LOOP_LINEAR
	_anim.play(Joueur.ATTENTES[0])

	_etiquette = Label3D.new()
	_etiquette.text = pseudo
	_etiquette.position.y = 2.15
	_etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette.font_size = 40
	_etiquette.pixel_size = 0.006
	_etiquette.outline_size = 10
	_etiquette.modulate = Color("f4d27a")
	_etiquette.outline_modulate = Color("2a1240")
	_etiquette.fixed_size = false
	_etiquette.visibility_range_end = 60.0
	add_child(_etiquette)


func recevoir(p: Vector3, lacet: float, anim: StringName, temps: float, cadence: float) -> void:
	_cible = p
	_lacet = lacet
	if not _recu:
		_recu = true
		global_position = p
		_modele.rotation.y = lacet
		visible = true
	if anim == &"" or not _anim.has_animation(anim):
		return
	if _anim.current_animation != anim:
		_anim.play(anim, 0.2)
		_anim.seek(temps, true)
	else:
		var longueur := _anim.current_animation_length
		var ecart := absf(_anim.current_animation_position - temps)
		if _anim.get_animation(anim).loop_mode != Animation.LOOP_NONE:
			ecart = minf(ecart, longueur - ecart)
		if ecart > 0.3:
			_anim.seek(temps, true)
	_anim.speed_scale = cadence


func _process(delta: float) -> void:
	if not _recu:
		return
	if global_position.distance_to(_cible) > SAUT_DIRECT:
		global_position = _cible
	else:
		global_position = global_position.lerp(_cible, 1.0 - exp(-LISSAGE * delta))
	_modele.rotation.y = lerp_angle(_modele.rotation.y, _lacet, 1.0 - exp(-LISSAGE * delta))
