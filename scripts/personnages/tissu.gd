class_name Tissu
extends SkeletonModifier3D
## Fait bouger une cape ou une robe comme du tissu : les os « tissu_<colonne>_<rang> » (créés par
## outils/preparer_personnages.py) deviennent une petite nappe de points qui tombe, traîne derrière
## le mouvement, contourne les jambes et ne traverse pas le sol. S'applique après l'animation.
##
## Calcul à pas fixe (indépendant du nombre d'images par seconde), une cinquantaine de points au plus.

const PAS := 1.0 / 60.0
const PAS_MAX := 3                 # au-delà (gros à-coup), on ne rattrape pas
const GRAVITE := Vector3(0, -9.0, 0)
const TELEPORTATION := 2.0         # déplacement d'une image à l'autre qui remet le tissu en place

## Retour vers la forme du modèle (0 = chiffon, 1 = rigide), par pas de calcul.
@export var tenue := 0.04
## Part du mouvement gardée d'un pas à l'autre.
@export var elan := 0.955
## La nappe fait le tour du corps (robe) au lieu d'être ouverte (cape).
@export var fermee := false
## Vent léger, pour que le tissu vive même à l'arrêt (m/s²).
@export var vent := 0.5

var _nb_colonnes := 0
var _nb_rangs := 0
var _os := PackedInt32Array()                 # [colonne * rangs + rang] -> os
var _repos: Array[Transform3D] = []           # pose de repos, repère du squelette
var _pos := PackedVector3Array()              # repère du monde
var _avant := PackedVector3Array()
var _long_v := PackedFloat32Array()           # longueur vers le rang suivant
var _long_h := PackedFloat32Array()           # longueur vers la colonne suivante
var _capsules: Array[Dictionary] = []
var _tronc := -1
var _tronc_repos := Transform3D()
var _reste := 0.0
var _pret := false
var _temps := 0.0
var _origine := Vector3.ZERO


## Ajoute le tissu à un personnage s'il a des os prévus pour ; renvoie null sinon.
static func installer(squelette: Skeleton3D) -> Tissu:
	if squelette.find_bone("tissu_0_0") < 0:
		return null
	var t := Tissu.new()
	t.name = "Tissu"
	# La robe est accrochée au bassin, la cape au dos et aux bras.
	var racine := squelette.get_bone_parent(squelette.find_bone("tissu_1_0"))
	t.fermee = squelette.get_bone_name(racine) == "mixamorig_Hips"
	if t.fermee:
		t.tenue = 0.10
		t.elan = 0.93
		t.vent = 0.2
	squelette.add_child(t)
	return t


## Remet le tissu en place d'un coup (téléportation, changement de scène).
func replacer() -> void:
	_pret = false


func _preparer(sq: Skeleton3D) -> void:
	while sq.find_bone("tissu_%d_0" % _nb_colonnes) >= 0:
		_nb_colonnes += 1
	while sq.find_bone("tissu_0_%d" % _nb_rangs) >= 0:
		_nb_rangs += 1
	for c in _nb_colonnes:
		for k in _nb_rangs:
			var i := sq.find_bone("tissu_%d_%d" % [c, k])
			_os.append(i)
			_repos.append(sq.get_bone_global_rest(i))
	_pos.resize(_os.size())
	_avant.resize(_os.size())
	_long_v.resize(_os.size())
	_long_h.resize(_os.size())
	for c in _nb_colonnes:
		for k in _nb_rangs:
			var i := c * _nb_rangs + k
			if k + 1 < _nb_rangs:
				_long_v[i] = _repos[i].origin.distance_to(_repos[i + 1].origin)
			_long_h[i] = _repos[i].origin.distance_to(_repos[((c + 1) % _nb_colonnes) * _nb_rangs + k].origin)
	_tronc = sq.find_bone("mixamorig_Hips" if fermee else "mixamorig_Spine2")
	_tronc_repos = sq.get_bone_global_rest(_tronc)
	if fermee:
		# Dans une robe, seules les cuisses et les genoux poussent le tissu.
		for cote in ["Left", "Right"]:
			_capsule(sq, cote + "UpLeg", cote + "Leg", 0.11)
			_capsule(sq, cote + "Leg", cote + "Foot", 0.09)
	else:
		_capsule(sq, "Hips", "Spine2", 0.17)
		for cote in ["Left", "Right"]:
			_capsule(sq, cote + "UpLeg", cote + "Leg", 0.14)
			_capsule(sq, cote + "Leg", cote + "Foot", 0.13)
			_capsule(sq, cote + "Foot", cote + "ToeBase", 0.10)


func _capsule(sq: Skeleton3D, a: String, b: String, rayon: float) -> void:
	var i := sq.find_bone("mixamorig_" + a)
	var j := sq.find_bone("mixamorig_" + b)
	if i >= 0 and j >= 0:
		_capsules.append({"a": i, "b": j, "r": rayon})


func _process_modification_with_delta(delta: float) -> void:
	var sq := get_skeleton()
	if sq == null:
		return
	if _os.is_empty():
		_preparer(sq)
	if _nb_rangs < 2:
		return
	var monde := sq.global_transform.orthonormalized()
	var tronc := sq.get_bone_global_pose(_tronc)
	var suivi := monde * tronc * _tronc_repos.affine_inverse()     # où le corps emmène la forme de repos
	var n := _pos.size()

	# Points d'accroche et forme idéale de cette image.
	var ideal := PackedVector3Array()
	ideal.resize(n)
	for c in _nb_colonnes:
		var i0 := c * _nb_rangs
		var attache := monde * sq.get_bone_global_pose(_os[i0]).origin
		ideal[i0] = attache
		# La forme de repos suit le tronc, mais reste verticale à moitié : une cape pend, même penché.
		for k in range(1, _nb_rangs):
			var d := _repos[i0 + k].origin - _repos[i0 + k - 1].origin
			if not fermee:
				d.x *= 0.45       # la cape retombe au lieu de rester large comme bras écartés
			var dm := (suivi.basis * d).lerp(monde.basis * d, 0.5)
			ideal[i0 + k] = ideal[i0 + k - 1] + dm.normalized() * _long_v[i0 + k - 1]

	if not _pret or _origine.distance_to(monde.origin) > TELEPORTATION:
		_pret = true
		_reste = 0.0
		for i in n:
			_pos[i] = ideal[i]
			_avant[i] = ideal[i]
	_origine = monde.origin

	var capsules: Array[PackedVector3Array] = []
	var rayons := PackedFloat32Array()
	for cap in _capsules:
		capsules.append(PackedVector3Array([monde * sq.get_bone_global_pose(cap["a"]).origin,
				monde * sq.get_bone_global_pose(cap["b"]).origin]))
		rayons.append(cap["r"])
	var dos := -monde.basis.z         # le modèle regarde vers +Z : son dos est vers -Z

	_reste = minf(_reste + delta, PAS * PAS_MAX)
	while _reste >= PAS:
		_reste -= PAS
		_temps += PAS
		_avancer(ideal, capsules, rayons, dos, monde.origin.y)

	_appliquer(sq, monde, suivi)


func _avancer(ideal: PackedVector3Array, capsules: Array[PackedVector3Array], rayons: PackedFloat32Array,
		dos: Vector3, sol: float) -> void:
	var souffle := dos * vent * (0.6 + 0.4 * sin(_temps * 1.7)) + dos.cross(Vector3.UP) * vent * 0.5 * sin(_temps * 1.1)
	for i in _pos.size():
		if i % _nb_rangs == 0:
			_pos[i] = ideal[i]
			_avant[i] = ideal[i]
			continue
		var p := _pos[i]
		var v := ((p - _avant[i]) * elan).limit_length(0.35)
		_avant[i] = p
		p += v + (GRAVITE + souffle) * (PAS * PAS)
		_pos[i] = p.lerp(ideal[i], tenue)

	for tour in 3:
		# Largeur entre colonnes voisines : le tissu peut se resserrer (plis), pas s'étirer.
		for c in (_nb_colonnes if fermee else _nb_colonnes - 1):
			var c2 := (c + 1) % _nb_colonnes
			for k in range(1, _nb_rangs):
				var i := c * _nb_rangs + k
				var j := c2 * _nb_rangs + k
				var d := _pos[j] - _pos[i]
				var l := d.length()
				var mini := _long_h[i] * (0.8 if fermee else 0.55)
				var voulu := clampf(l, mini, _long_h[i] * 1.03)
				if l > 0.0001 and l != voulu:
					d *= (l - voulu) / l * 0.5
					_pos[i] += d
					_pos[j] -= d
		for i in _pos.size():
			if i % _nb_rangs == 0:
				continue
			var p := _pos[i]
			for q in capsules.size():
				p = _repousser(p, capsules[q][0], capsules[q][1], rayons[q], dos)
			p.y = maxf(p.y, sol + 0.04)
			# Longueur exacte vers le point du dessus.
			var haut := _pos[i - 1]
			var d := p - haut
			var l := d.length()
			_pos[i] = haut + d * (_long_v[i - 1] / l) if l > 0.0001 else haut + Vector3.DOWN * _long_v[i - 1]


## Sort un point d'une capsule (jambe, buste). Une cape sort toujours par l'arrière, sinon elle passerait
## devant la jambe ; une robe, vers l'extérieur.
func _repousser(p: Vector3, a: Vector3, b: Vector3, r: float, dos: Vector3) -> Vector3:
	var proche := Geometry3D.get_closest_point_to_segment(p, a, b)
	var e := p - proche
	if fermee:
		var l := e.length()
		return proche + e * (r / l) if l < r and l > 0.0001 else p
	var recul := e.dot(dos)
	var cote := e - dos * recul
	var large := cote.length()
	if large >= r:
		return p
	var mini := sqrt(r * r - large * large)
	return p + dos * (mini - recul) if recul < mini and recul > -0.45 else p


## Reporte les points sur les os : chaque os vise le point suivant, sans vrille.
func _appliquer(sq: Skeleton3D, monde: Transform3D, suivi: Transform3D) -> void:
	var inverse := monde.affine_inverse()
	var base_corps := (inverse * suivi).basis.orthonormalized()
	for c in _nb_colonnes:
		var i0 := c * _nb_rangs
		var rotation := Basis()
		for k in _nb_rangs:
			var i := i0 + k
			if k + 1 < _nb_rangs:
				var repos := (base_corps * (_repos[i + 1].origin - _repos[i].origin)).normalized()
				var voulu := (inverse.basis * (_pos[i + 1] - _pos[i])).normalized()
				if voulu.is_finite() and voulu.length_squared() > 0.5 and repos.dot(voulu) > -0.999:
					rotation = Basis(Quaternion(repos, voulu))
			sq.set_bone_global_pose(_os[i], Transform3D(rotation * base_corps * _repos[i].basis, inverse * _pos[i]))
