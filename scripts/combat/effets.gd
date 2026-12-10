class_name Effets
## Petits effets de combat, créés à la volée et qui disparaissent seuls :
## étincelles, chiffres de dégâts, textes flottants, ondes au sol.


static func etincelles(parent: Node, ou: Vector3, couleur: Color, nombre := 22) -> void:
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = nombre
	p.lifetime = 0.4
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 8.5
	p.gravity = Vector3(0, -12, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var forme := BoxMesh.new()
	forme.size = Vector3(0.03, 0.03, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = couleur
	mat.emission_enabled = true
	mat.emission = couleur
	mat.emission_energy_multiplier = 4.0
	forme.material = mat
	p.mesh = forme
	p.particle_flag_align_y = true
	parent.add_child(p)
	p.global_position = ou
	p.emitting = true
	var lumiere := OmniLight3D.new()
	lumiere.light_color = couleur
	lumiere.light_energy = 2.5
	lumiere.omni_range = 4.0
	p.add_child(lumiere)
	var t := p.create_tween()
	t.tween_property(lumiere, "light_energy", 0.0, 0.2)
	p.get_tree().create_timer(1.0).timeout.connect(p.queue_free)


static func nombre(parent: Node, ou: Vector3, valeur: int, critique: bool, couleur := Color(1, 1, 1)) -> void:
	texte(parent, ou, str(valeur) + ("!" if critique else ""), Color(1.0, 0.82, 0.35) if critique else couleur, 1.35 if critique else 1.0)


static func texte(parent: Node, ou: Vector3, contenu: String, couleur: Color, taille := 1.0) -> void:
	if parent == null:
		return
	var l := Label3D.new()
	l.text = contenu
	l.font_size = int(64 * taille)
	l.outline_size = int(14 * taille)
	l.outline_modulate = Color(0.12, 0.05, 0.18, 0.9)
	l.modulate = couleur
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	parent.add_child(l)
	l.global_position = ou + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
	l.scale = Vector3.ONE * 0.6
	var t := l.create_tween().set_parallel(true)
	t.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "global_position", l.global_position + Vector3.UP * 1.1, 0.9).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.6)
	t.chain().tween_callback(l.queue_free)


## Anneau qui s'élargit au sol (onde de choc, montée de niveau…).
static func onde(parent: Node, ou: Vector3, rayon: float, couleur: Color) -> void:
	if parent == null:
		return
	var m := MeshInstance3D.new()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.85
	tore.outer_radius = 1.0
	tore.rings = 48
	m.mesh = tore
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(couleur, 0.8)
	mat.emission_enabled = true
	mat.emission = couleur
	mat.emission_energy_multiplier = 2.5
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = ou + Vector3.UP * 0.15
	m.scale = Vector3(0.3, 0.3, 0.3)
	var t := m.create_tween().set_parallel(true)
	t.tween_property(m, "scale", Vector3(rayon, 0.6, rayon), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.4)
	t.chain().tween_callback(m.queue_free)
