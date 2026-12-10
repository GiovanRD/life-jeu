class_name Dirigeables
extends Node3D
## Trois dirigeables tournent sans fin autour de la carte, au-dessus du bord de la zone jouable.
## Chacun a son quai (un dans la Cité, un dans la Forêt, un dans les Jardins) : il y descend, s'y arrête
## ESCALE secondes pour qu'on monte ou qu'on descende, puis remonte et refait le tour complet.
## On peut marcher sur le pont pendant le voyage.
##
## Leur position ne dépend que de l'heure (horloge commune) : à plusieurs, tout le monde voit les mêmes
## dirigeables au même endroit, sans rien échanger sur le réseau. Les trois partent et arrivent en même
## temps, chacun à son quai : ils restent ainsi toujours espacés de la même façon.

const MODELE := "res://modeles/dirigeable/dirigeable.res"
const NOMS := ["L'Aube Dorée", "Le Zéphyr", "La Vagabonde"]
const REGIONS_QUAIS := ["cite", "foret", "jardins"]
const CENTRE := Vector2(-330, -90)    # centre approximatif de la carte, pour tracer la route
const RETRAIT := 38.0                 # la route passe à cette distance à l'intérieur du bord de la zone jouable
const NB_POINTS := 144
const VITESSE_MOYENNE := 12.0         # m/s
const ESCALE := 35.0                  # s à quai
const ACCELERATION := 0.12            # part du trajet passée à accélérer (et autant à freiner)
const HAUTEUR_CROISIERE := 55.0       # pont au-dessus du sol en voyage
const HAUTEUR_QUAI := 7.5             # pont au-dessus du sol le plus haut sous le dirigeable, à quai
const APPROCHE := 280.0               # distance sur laquelle il descend vers son quai (ou en remonte)
# Pont praticable, dans le repère du dirigeable (avant vers -Z, pont à y = 0).
const PONT_AVANT := -14.2
const PONT_ARRIERE := 4.7
const DEMI_LARGEUR := 3.2
const PASSERELLE := 4.0               # ouverture dans le garde-corps, au milieu de chaque côté

static var _route := PackedVector3Array()    # (x, hauteur de croisière du pont, z)
static var _cumul := PackedFloat32Array()    # distance depuis le premier point
static var _longueur := 0.0
static var _quais_s := PackedFloat32Array()  # position de chaque quai sur la route (m)
static var _quais_y := PackedFloat32Array()  # hauteur du pont à quai

var _navires: Array[AnimatableBody3D] = []
var _panneaux: Array[Label3D] = []
var _periode := 0.0


## Route et quais (calculés une fois ; les monstres s'en servent pour se tenir loin des quais).
static func preparer() -> void:
	if not _route.is_empty():
		return
	Relief.preparer()
	# 1) Pour chaque direction depuis le centre, le point le plus lointain encore dans la zone jouable.
	var rayons := PackedFloat32Array()
	for i in NB_POINTS:
		var a := TAU * i / NB_POINTS
		var dir := Vector2(cos(a), sin(a))
		var r := 0.0
		var essai := 760.0
		while essai > 0.0:
			var p := CENTRE + dir * essai
			if Relief.distance_hors_jeu(p.x, p.y) <= -RETRAIT:
				r = essai
				break
			essai -= 3.0
		rayons.append(r)
	# 2) Lissage (la route ne suit pas chaque creux du bord).
	for passe in 3:
		var lisse := PackedFloat32Array()
		for i in NB_POINTS:
			var somme := 0.0
			for k in range(-3, 4):
				somme += rayons[posmod(i + k, NB_POINTS)]
			lisse.append(somme / 7.0)
		rayons = lisse
	var points := PackedVector2Array()
	var sols := PackedFloat32Array()
	for i in NB_POINTS:
		var a := TAU * i / NB_POINTS
		var p := CENTRE + Vector2(cos(a), sin(a)) * rayons[i]
		points.append(p)
		sols.append(maxf(Relief.hauteur(p.x, p.y), Relief.RIVIERE_EAU))
	# 3) Altitude de croisière : au-dessus du sol le plus haut des alentours, lissée.
	var hauts := PackedFloat32Array()
	for i in NB_POINTS:
		var h := -INF
		for k in range(-4, 5):
			h = maxf(h, sols[posmod(i + k, NB_POINTS)])
		hauts.append(h + HAUTEUR_CROISIERE)
	for passe in 2:
		var lisse := PackedFloat32Array()
		for i in NB_POINTS:
			lisse.append((hauts[posmod(i - 1, NB_POINTS)] + hauts[i] * 2.0 + hauts[posmod(i + 1, NB_POINTS)]) / 4.0)
		hauts = lisse
	_route.clear()
	_cumul.clear()
	_longueur = 0.0
	for i in NB_POINTS:
		_route.append(Vector3(points[i].x, hauts[i], points[i].y))
		_cumul.append(_longueur)
		_longueur += points[i].distance_to(points[(i + 1) % NB_POINTS])
	# 4) Un quai par région : le point de la route le plus plat de cette région.
	_quais_s.clear()
	_quais_y.clear()
	for nom: String in REGIONS_QUAIS:
		var meilleur := -1
		var meilleur_ecart := INF
		var meilleur_haut := 0.0
		for i in NB_POINTS:
			var p := points[i]
			if Relief.region(p.x, p.y, 20.0) != nom:
				continue
			# Pas au bout d'un pont ni sur une route.
			if Relief.distance_ponts(p.x, p.y) < 70.0 or Relief.distance_routes(p.x, p.y) < 25.0:
				continue
			# Sol sous l'emprise du dirigeable et de son quai.
			var bas := INF
			var haut := -INF
			for dx in [-14.0, 0.0, 14.0]:
				for dz in [-20.0, -8.0, 4.0, 14.0]:
					var h := Relief.hauteur(p.x + dx, p.y + dz)
					bas = minf(bas, h)
					haut = maxf(haut, h)
			if haut - bas < meilleur_ecart:
				meilleur_ecart = haut - bas
				meilleur = i
				meilleur_haut = haut
		if meilleur == -1:
			meilleur = int(NB_POINTS * _quais_s.size() / 3.0)
			meilleur_haut = sols[meilleur]
		_quais_s.append(_cumul[meilleur])
		_quais_y.append(meilleur_haut + HAUTEUR_QUAI)


## Position (x, z) des quais, pour tenir les monstres à l'écart.
static func positions_quais() -> PackedVector2Array:
	preparer()
	var r := PackedVector2Array()
	for s in _quais_s:
		var p := _point(s)
		r.append(Vector2(p.x, p.z))
	return r


static func _point(s: float) -> Vector3:
	s = fposmod(s, _longueur)
	var i := _cumul.bsearch(s, true) - 1
	i = clampi(i, 0, NB_POINTS - 1)
	var j := (i + 1) % NB_POINTS
	var long := (_longueur if j == 0 else _cumul[j]) - _cumul[i]
	var t := (s - _cumul[i]) / maxf(long, 0.001)
	# Catmull-Rom pour une trajectoire sans angles.
	var p0 := _route[posmod(i - 1, NB_POINTS)]
	var p1 := _route[i]
	var p2 := _route[j]
	var p3 := _route[(j + 1) % NB_POINTS]
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Part du trajet parcourue (0..1) à la fraction de temps tau : accélère, vitesse constante, freine.
static func _parcours(tau: float) -> float:
	var a := ACCELERATION
	var norme := 1.0 - a
	if tau < a:
		return tau * tau / (2.0 * a) / norme
	if tau > 1.0 - a:
		return 1.0 - (1.0 - tau) * (1.0 - tau) / (2.0 * a) / norme
	return (tau - a * 0.5) / norme


func _ready() -> void:
	preparer()
	_periode = _longueur / VITESSE_MOYENNE + ESCALE
	var maillage: Mesh = load(MODELE)
	for i in 3:
		_navires.append(_creer_navire(i, maillage))
		_creer_quai(i)
	_placer()


## Position actuelle des dirigeables (pour la carte).
func positions() -> Array[Vector3]:
	var r: Array[Vector3] = []
	for n in _navires:
		r.append(n.global_position)
	return r


## Heure commune à tous les joueurs (horloge du système).
func _heure() -> float:
	return Time.get_unix_time_from_system()


## Pour le dirigeable i à l'heure t : [transformation, secondes avant le départ (0 en voyage)].
func etat(i: int, t: float) -> Array:
	var cycle := fposmod(t, _periode)
	var d := 0.0
	var attente := 0.0
	if cycle < ESCALE:
		attente = ESCALE - cycle
	else:
		d = _longueur * _parcours((cycle - ESCALE) / (_periode - ESCALE))
	var s := _quais_s[i] + d
	var p := _point(s)
	var devant := _point(s + 8.0) - _point(s - 8.0)
	devant.y = 0.0
	# Descente vers le quai (et remontée) sur les derniers / premiers APPROCHE mètres.
	var loin := minf(d, _longueur - d)
	var k := smoothstep(0.0, APPROCHE, loin)
	p.y = lerpf(_quais_y[i], p.y, k) + sin(t * 0.5 + i * 2.1) * 0.35 * k
	var b := Basis.looking_at(devant.normalized(), Vector3.UP)
	# Légère inclinaison dans les virages (courbure de la route).
	var plus_loin := _point(s + 30.0) - p
	plus_loin.y = 0.0
	var virage := devant.normalized().cross(plus_loin.normalized()).y
	b = b * Basis(Vector3.BACK, clampf(virage, -0.4, 0.4) * 0.25 * k)
	return [Transform3D(b, p), attente]


func _physics_process(_delta: float) -> void:
	_placer()


func _process(_delta: float) -> void:
	# Panneaux des quais : prochain départ / prochaine arrivée.
	if Engine.get_process_frames() % 15 != 0:
		return
	var t := _heure()
	var cycle := fposmod(t, _periode)
	for i in _panneaux.size():
		var texte := "Quai — %s\n" % NOMS[i]
		if cycle < ESCALE:
			texte += "À quai : départ dans %d s" % ceili(ESCALE - cycle)
		else:
			var reste := _periode - cycle
			texte += "Prochaine arrivée dans %d min %02d s" % [int(reste) / 60, int(reste) % 60]
		_panneaux[i].text = texte


func _placer() -> void:
	var t := _heure()
	for i in _navires.size():
		_navires[i].global_transform = etat(i, t)[0]


func _creer_navire(i: int, maillage: Mesh) -> AnimatableBody3D:
	var corps := AnimatableBody3D.new()
	corps.name = "Dirigeable%d" % (i + 1)
	corps.sync_to_physics = true
	add_child(corps)
	var mi := MeshInstance3D.new()
	mi.mesh = maillage
	mi.visibility_range_end = 1600.0
	corps.add_child(mi)
	var milieu := (PONT_AVANT + PONT_ARRIERE) * 0.5
	var long := PONT_ARRIERE - PONT_AVANT
	# Pont.
	_boite_collision(corps, Vector3(DEMI_LARGEUR * 2.0, 0.4, long), Vector3(0, -0.2, milieu))
	# Garde-corps, avec une ouverture au milieu de chaque côté pour la passerelle.
	var bout := (long - PASSERELLE) * 0.5
	for cote in [-1.0, 1.0]:
		for sens in [-1.0, 1.0]:
			_boite_collision(corps, Vector3(0.2, 1.3, bout),
					Vector3(cote * (DEMI_LARGEUR + 0.1), 0.65, milieu + sens * (PASSERELLE * 0.5 + bout * 0.5)))
	_boite_collision(corps, Vector3(DEMI_LARGEUR * 2.0, 1.3, 0.2), Vector3(0, 0.65, PONT_AVANT - 0.1))
	_boite_collision(corps, Vector3(DEMI_LARGEUR * 2.0, 1.3, 0.2), Vector3(0, 0.65, PONT_ARRIERE + 0.1))
	# Nom du dirigeable, à la poupe.
	var nom := Label3D.new()
	nom.text = NOMS[i]
	nom.font_size = 96
	nom.pixel_size = 0.01
	nom.modulate = Color("e8b44c")
	nom.outline_size = 18
	nom.position = Vector3(0, 2.2, PONT_ARRIERE + 0.3)
	nom.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	corps.add_child(nom)
	return corps


func _boite_collision(parent: Node3D, taille: Vector3, position_boite: Vector3) -> void:
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = taille
	forme.shape = boite
	forme.position = position_boite
	parent.add_child(forme)


## Quai du dirigeable i : un ponton sur pilotis le long du flanc droit, un escalier qui descend au sol,
## deux lanternes et un panneau des horaires.
func _creer_quai(i: int) -> void:
	var t: Transform3D = Transform3D(Basis.looking_at(
			(_point(_quais_s[i] + 8.0) - _point(_quais_s[i] - 8.0)) * Vector3(1, 0, 1), Vector3.UP), _point(_quais_s[i]))
	t.origin.y = _quais_y[i]
	var quai := StaticBody3D.new()
	quai.name = "Quai%d" % (i + 1)
	quai.transform = t
	add_child(quai)
	var bois := StandardMaterial3D.new()
	bois.albedo_color = Color(0.42, 0.28, 0.18)
	bois.roughness = 0.85
	var dore := StandardMaterial3D.new()
	dore.albedo_color = Color("e8b44c")
	dore.metallic = 0.7
	dore.roughness = 0.35
	var milieu := (PONT_AVANT + PONT_ARRIERE) * 0.5
	var x_ponton := DEMI_LARGEUR + 0.25 + 2.0   # flanc droit (+X), 4 m de large
	var long_ponton := 12.0
	_piece(quai, Vector3(4.0, 0.4, long_ponton), Vector3(x_ponton, -0.2, milieu), bois, true)
	# Pilotis jusqu'au sol.
	for dz in [-long_ponton * 0.5 + 0.4, long_ponton * 0.5 - 0.4]:
		for dx in [-1.7, 1.7]:
			var local := Vector3(x_ponton + dx, 0, milieu + dz)
			var monde := t * local
			var sol := Relief.hauteur(monde.x, monde.z)
			var h := maxf(1.0, t.origin.y - sol + 1.0)
			_piece(quai, Vector3(0.35, h, 0.35), Vector3(local.x, -h * 0.5, local.z), bois, false)
	# Escalier (rampe) qui part vers l'extérieur et descend jusqu'au sol.
	var depart := Vector3(x_ponton + 2.0, 0, milieu)
	var bout_monde := t * (depart + Vector3(1, 0, 0) * 14.0)
	var descente := maxf(0.5, t.origin.y - Relief.hauteur(bout_monde.x, bout_monde.z))
	var longueur := clampf(descente / tan(deg_to_rad(30.0)), 4.0, 40.0)
	var pente := atan2(descente, longueur)
	var rampe := Vector3(longueur / cos(pente), 0.35, 2.6)
	var centre := depart + Vector3(longueur * 0.5, -descente * 0.5 - 0.17, 0)
	_piece(quai, rampe, centre, bois, true, -pente)

	# Marches dessinées sur la rampe (décor).
	var nb_marches := int(longueur / 0.6)
	for k in nb_marches:
		var f := (k + 0.5) / nb_marches
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.05, 2.6)
		m.mesh = bm
		m.material_override = dore
		m.position = depart + Vector3(longueur * f, -descente * f + 0.02, 0)
		quai.add_child(m)
	# Garde-fou côté extérieur du ponton (pas du côté du dirigeable).
	for sens in [-1.0, 1.0]:
		_piece(quai, Vector3(4.0, 1.1, 0.12), Vector3(x_ponton, 0.55, milieu + sens * long_ponton * 0.5), bois, true)
	# Lanternes.
	for sens in [-1.0, 1.0]:
		var poteau := _piece(quai, Vector3(0.18, 2.6, 0.18), Vector3(x_ponton + 1.8, 1.3, milieu + sens * 4.0), bois, false)
		var lanterne := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.22
		sphere.height = 0.44
		lanterne.mesh = sphere
		var lumiere_mat := StandardMaterial3D.new()
		lumiere_mat.albedo_color = Color(1.0, 0.8, 0.45)
		lumiere_mat.emission_enabled = true
		lumiere_mat.emission = Color(1.0, 0.7, 0.35)
		lumiere_mat.emission_energy_multiplier = 3.0
		lanterne.material_override = lumiere_mat
		lanterne.position = Vector3(0, 1.4, 0)
		poteau.add_child(lanterne)
	var lumiere := OmniLight3D.new()
	lumiere.light_color = Color(1.0, 0.75, 0.45)
	lumiere.light_energy = 1.6
	lumiere.omni_range = 12.0
	lumiere.position = Vector3(x_ponton + 1.0, 2.6, milieu)
	quai.add_child(lumiere)
	# Panneau des horaires.
	var panneau := Label3D.new()
	panneau.font_size = 56
	panneau.pixel_size = 0.008
	panneau.outline_size = 12
	panneau.modulate = Color(1, 0.95, 0.85)
	panneau.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	panneau.position = Vector3(x_ponton + 1.8, 3.4, milieu)
	quai.add_child(panneau)
	_panneaux.append(panneau)


func _piece(parent: Node3D, taille: Vector3, position_piece: Vector3, materiau: Material, solide: bool, rotation_z := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = taille
	m.mesh = bm
	m.material_override = materiau
	m.position = position_piece
	m.rotation.z = rotation_z
	parent.add_child(m)
	if solide:
		var forme := CollisionShape3D.new()
		var boite := BoxShape3D.new()
		boite.size = taille
		forme.shape = boite
		forme.position = position_piece
		forme.rotation.z = rotation_z
		parent.add_child(forme)
	return m
