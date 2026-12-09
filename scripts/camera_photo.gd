class_name CameraPhoto
extends Camera3D
## Caméra libre du mode photo : elle se détache du joueur et se pilote comme lui
## (joystick ou ZQSD pour avancer, glisser pour tourner, ▲ ▼ ou Espace / Maj pour monter et descendre).
## Elle reste à moins de 30 m du joueur, pour qu'il soit toujours le sujet de la photo.

const VITESSE := 4.0
const DISTANCE_MAX := 30.0

var joueur: Joueur
var direction_joystick := Vector2.ZERO
var vertical := 0.0

var _lacet := 0.0
var _tangage := 0.0


func commencer(depuis: Camera3D) -> void:
	global_transform = depuis.global_transform
	fov = 70.0
	far = depuis.far
	var e := global_basis.get_euler(EULER_ORDER_YXZ)
	_lacet = e.y
	_tangage = e.x
	_appliquer()
	make_current()


func tourner_camera(deplacement: Vector2, sensibilite := 0.005) -> void:
	_lacet -= deplacement.x * sensibilite
	_tangage = clampf(_tangage - deplacement.y * sensibilite, -1.45, 1.45)
	_appliquer()


func zoomer(pas: float) -> void:
	fov = clampf(fov + pas, 25.0, 95.0)


func _appliquer() -> void:
	global_basis = Basis.from_euler(Vector3(_tangage, _lacet, 0.0), EULER_ORDER_YXZ)


func _process(delta: float) -> void:
	if not current:
		return
	var entree := Input.get_vector("gauche", "droite", "avancer", "reculer")
	if direction_joystick.length() > entree.length():
		entree = direction_joystick
	var haut := vertical
	if Input.is_action_pressed("sauter"):
		haut = 1.0
	elif Input.is_action_pressed("courir"):
		haut = -1.0
	var b := Basis(Vector3.UP, _lacet)
	var deplacement := b * Vector3(entree.x, 0.0, entree.y) + Vector3(0, haut, 0)
	var p := global_position + deplacement * VITESSE * delta
	if joueur:
		var centre := joueur.global_position + Vector3(0, 1.0, 0)
		if p.distance_to(centre) > DISTANCE_MAX:
			p = centre + (p - centre).normalized() * DISTANCE_MAX
		p.y = maxf(p.y, Relief.hauteur(p.x, p.z) + 0.3)
	global_position = p
