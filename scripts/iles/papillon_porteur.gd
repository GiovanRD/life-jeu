class_name PapillonPorteur
extends Node3D
## Un immense papillon doré, sous la pointe d'une île flottante, qui la porte : ses pattes agrippent
## le rocher, ses ailes battent lentement. Il éclaire de doré le dessous de l'île.
## Le nœud est placé à la pointe de l'île ; le papillon pend juste en dessous.

## Envergure (m).
var envergure := 120.0
var phase := 0.0

var _aile_droite: Node3D
var _aile_gauche: Node3D
var _temps := 0.0


func _ready() -> void:
	var E := envergure
	var corps := Node3D.new()
	corps.position = Vector3(0, -0.075 * E, 0)
	add_child(corps)

	var or_sombre := StandardMaterial3D.new()
	or_sombre.albedo_color = Color("6b4a1c")
	or_sombre.metallic = 0.6
	or_sombre.roughness = 0.35
	or_sombre.emission_enabled = true
	or_sombre.emission = Color("ffb547")
	or_sombre.emission_energy_multiplier = 0.45

	# Corps : tête, thorax, abdomen (l'avant est vers -Z).
	_ovale(corps, Vector3(0.05, 0.05, 0.05) * E, Vector3(0, 0.005 * E, -0.16 * E), or_sombre)
	_ovale(corps, Vector3(0.075, 0.07, 0.15) * E, Vector3(0, 0, -0.07 * E), or_sombre)
	_ovale(corps, Vector3(0.055, 0.05, 0.26) * E, Vector3(0, -0.01 * E, 0.12 * E), or_sombre)
	# Antennes, recourbées vers l'avant, terminées par une petite boule lumineuse.
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.015, 0.02, -0.18) * E
		var b := Vector3(s * 0.07, 0.06, -0.33) * E
		_tige(corps, a, b, 0.006 * E, or_sombre)
		_ovale(corps, Vector3.ONE * 0.018 * E, b, _lumineux())
	# Six pattes qui montent s'agripper à la pointe de l'île.
	for i in 3:
		for s: float in [-1.0, 1.0]:
			var depart := Vector3(s * 0.03, 0.02, -0.11 + 0.055 * i) * E
			var genou := Vector3(s * 0.09, 0.05, -0.12 + 0.06 * i) * E
			var prise := Vector3(s * 0.035, 0.075, -0.05 + 0.03 * i) * E   # au contact du rocher
			_tige(corps, depart, genou, 0.007 * E, or_sombre)
			_tige(corps, genou, prise, 0.006 * E, or_sombre)

	# Ailes : un quadrilatère par côté, découpé par le nuanceur ; pivot le long du corps.
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/aile_papillon.gdshader")
	var plan := PlaneMesh.new()
	plan.size = Vector2(0.5 * E, 0.62 * E)
	for s: float in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * 0.035 * E, 0.01 * E, -0.04 * E)
		corps.add_child(pivot)
		var aile := MeshInstance3D.new()
		aile.mesh = plan
		aile.material_override = mat
		aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aile.transform = Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3(s * 0.25 * E, 0, 0.04 * E))
		pivot.add_child(aile)
		if s > 0.0:
			_aile_droite = pivot
		else:
			_aile_gauche = pivot

	# Sa lueur dorée éclaire le dessous de l'île.
	var lueur := OmniLight3D.new()
	lueur.light_color = Color("ffc266")
	lueur.light_energy = 3.0
	lueur.omni_range = 0.7 * E
	lueur.omni_attenuation = 0.8
	lueur.position = Vector3(0, 0.05 * E, 0)
	add_child(lueur)


func _process(delta: float) -> void:
	_temps += delta
	# Battement lent et ample, avec une petite reprise : un grand papillon qui plane en portant.
	var t := _temps * TAU / 7.0 + phase
	var angle := 0.2 + 0.3 * sin(t) + 0.05 * sin(2.0 * t)
	_aile_droite.rotation.z = angle
	_aile_gauche.rotation.z = -angle


func _ovale(parent: Node3D, taille: Vector3, pos: Vector3, mat: Material) -> void:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 16
	s.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = mat
	mi.transform = Transform3D(Basis.from_scale(taille), pos)
	parent.add_child(mi)


func _tige(parent: Node3D, a: Vector3, b: Vector3, diametre: float, mat: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 1.0
	c.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	var axe := (b - a)
	var base := Basis(Quaternion(Vector3.UP, axe.normalized()))
	mi.transform = Transform3D(base * Basis.from_scale(Vector3(diametre, axe.length(), diametre)), (a + b) * 0.5)
	parent.add_child(mi)


func _lumineux() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffe3a0")
	m.emission_enabled = true
	m.emission = Color("ffc25a")
	m.emission_energy_multiplier = 4.0
	return m
