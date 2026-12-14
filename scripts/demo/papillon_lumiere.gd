class_name PapillonLumiere
extends Node3D
## Un papillon de lumière de la démo (voir docs/DEMO.md) : ailes émissives qui battent (shader
## shaders/demo/aile_lumiere.gdshader), halo, traînée lumineuse en ruban et poussière d'étincelles.
##
## Trois types :
## - `dore` : commun, lent, vole bas en petites bandes et se pose parfois (balustrade, fontaine) ;
## - `irise` : rare, vif, couleurs nacrées qui défilent, s'esquive quand on s'approche ;
## - `legendaire` : grand, halo en étoile et vraie lumière ; plane haut puis redescend, fuit le joueur,
##   ralentit à chaque coup reçu (Nuee décide de la capture).
##
## L'hôte (ou le jeu hors ligne) appelle `simuler()` : bruit, règles de bande (séparation, alignement,
## cohésion), limites de la zone de vol, fuite, pauses sur les perchoirs. Les invités reçoivent la
## position (`recevoir`) et l'interpolent. L'animation (battements, inclinaison, traînée) tourne partout.

enum Etat { VOL, VERS_PERCHOIR, POSE, FINAL }

const PROFILS := {
	"dore": {"taille": 0.5, "vmax": 1.9, "frequence": 7.5, "bande": Vector2(0.35, 2.0), "fuite": 1.5,
			"halo": 0.95, "trainee": 12, "largeur": 0.04, "etincelles": 6},
	"irise": {"taille": 0.48, "vmax": 3.4, "frequence": 12.0, "bande": Vector2(0.6, 3.0), "fuite": 3.4,
			"halo": 1.0, "trainee": 16, "largeur": 0.05, "etincelles": 10},
	"legendaire": {"taille": 1.15, "vmax": 3.0, "frequence": 4.0, "bande": Vector2(1.0, 4.6), "fuite": 7.0,
			"halo": 2.8, "trainee": 26, "largeur": 0.12, "etincelles": 26},
}
const TYPES := ["dore", "irise", "legendaire"]

const COULEURS := {
	"dore": {"coeur": Color(1.0, 0.68, 0.08), "bord": Color(0.62, 0.2, 0.02), "lisere": Color(1.0, 0.86, 0.45),
			"ocelle": Color(0.5, 0.22, 0.78), "energie": 2.2, "irise": 0.0, "halo": Color(1.0, 0.62, 0.2),
			"trainee": Color(1.5, 0.8, 0.25)},
	"irise": {"coeur": Color(0.85, 0.95, 1.0), "bord": Color(0.6, 0.4, 1.0), "lisere": Color(1.0, 1.0, 1.0),
			"ocelle": Color(0.2, 0.6, 1.0), "energie": 2.4, "irise": 1.0, "halo": Color(0.6, 0.55, 1.0),
			"trainee": Color(0.8, 0.7, 1.7)},
	"legendaire": {"coeur": Color(1.0, 0.86, 0.45), "bord": Color(0.85, 0.38, 0.06), "lisere": Color(1.0, 1.0, 0.95),
			"ocelle": Color(0.55, 0.2, 0.85), "energie": 3.2, "irise": 0.25, "halo": Color(1.0, 0.8, 0.45),
			"trainee": Color(1.9, 1.3, 0.6)},
}

const AILES := preload("res://shaders/demo/aile_lumiere.gdshader")
const HALO := preload("res://shaders/demo/halo_lumiere.gdshader")

var id := 0
var type := "dore"
var nuee: Nuee
var autorite := true
## Vitesse (m/s) : simulée par l'hôte, estimée chez les invités.
var vitesse := Vector3.ZERO
var etat := Etat.VOL
## Pour le légendaire : nombre de coups reçus dans la fenêtre en cours, et ralentissement (1 = normal).
var coups := 0
var premier_coup := -100.0
var lent := 1.0
var derniers_coups := {}       # id du joueur -> instant de son dernier coup
var age := 0.0
const DUREE_APPARITION := 0.6
var perchoir := -1             # indice du perchoir visé ou occupé
var _fini := false
var _proche_pos := Vector3.ZERO

var _profil: Dictionary
var _graine := 0.0
var _phase := 0.0
var _plane := 0.0              # > 0 : le papillon plane, ailes tendues
var _attente_planer := 2.0
var _attente_pause := 8.0
var _fin_pause := 0.0
var _esquive := 0.0            # recharge de l'esquive (irisé)
var _cycle := 0.0              # légendaire : phase haut / descente
var _final_cible := Vector3.ZERO
var _final_delai := 0.0

# Affichage
var _corps: Node3D
var _ailes: MeshInstance3D
var _halo: MeshInstance3D
var _lumiere: OmniLight3D
var _ruban: MeshInstance3D
var _ruban_maillage: ImmediateMesh
var _points: Array[Vector3] = []
var _attente_point := 0.0
var _etincelles: CPUParticles3D
var _lacet := 0.0
var _roulis := 0.0
var _vitesse_avant := Vector3.ZERO
var _eclat := 0.0
var _echelle := 0.0
# Invités : les derniers états reçus de l'hôte (temps de l'hôte, position, drapeaux), du plus ancien au plus récent.
const TAMPON_RESEAU := 5
const EXTRAPOLATION_MAX := 0.2
var _instants := PackedFloat64Array()
var _positions := PackedVector3Array()
var _drapeaux := PackedInt32Array()

static var _maillage_ailes: ArrayMesh
static var _quad_halo: QuadMesh
static var _materiaux := {}     # clé -> Material
static var _bruit: FastNoiseLite


func _ready() -> void:
	if not PROFILS.has(type):
		type = "dore"
	_profil = PROFILS[type]
	_graine = randf() * 1000.0
	_phase = randf() * TAU
	_attente_pause = randf_range(4.0, 14.0)
	_attente_planer = randf_range(1.0, 4.0)
	_lacet = randf() * TAU
	if _bruit == null:
		_bruit = FastNoiseLite.new()
		_bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_bruit.frequency = 0.25
	_construire()
	apparaitre()


# ---------------------------------------------------------------- apparence

func _construire() -> void:
	var taille: float = _profil["taille"]
	_corps = Node3D.new()
	add_child(_corps)
	_ailes = MeshInstance3D.new()
	_ailes.mesh = PapillonLumiere.maillage_ailes()
	_ailes.material_override = PapillonLumiere.materiau_ailes(type)
	_ailes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ailes.scale = Vector3.ONE * taille
	_ailes.set_instance_shader_parameter("phase", randf())
	_corps.add_child(_ailes)

	_halo = MeshInstance3D.new()
	_halo.mesh = PapillonLumiere.quad_halo()
	_halo.material_override = PapillonLumiere.materiau_halo(type)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.scale = Vector3.ONE * float(_profil["halo"])
	_halo.set_instance_shader_parameter("pulsation", randf())
	add_child(_halo)

	if type == "legendaire":
		_lumiere = OmniLight3D.new()
		_lumiere.light_color = Color(1.0, 0.82, 0.5)
		_lumiere.light_energy = 2.2
		_lumiere.omni_range = 7.0
		_lumiere.shadow_enabled = false
		add_child(_lumiere)

	# Traînée : ruban en coordonnées du monde, reconstruit à chaque image.
	_ruban_maillage = ImmediateMesh.new()
	_ruban = MeshInstance3D.new()
	_ruban.mesh = _ruban_maillage
	_ruban.material_override = PapillonLumiere.materiau_trainee(type)
	_ruban.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ruban.top_level = true
	add_child(_ruban)
	_ruban.global_transform = Transform3D.IDENTITY

	_etincelles = PapillonLumiere.creer_etincelles(int(_profil["etincelles"]), COULEURS[type]["trainee"],
			0.9 if type != "legendaire" else 1.1, 0.05 if type != "legendaire" else 0.06)
	add_child(_etincelles)


## Apparition : le papillon grandit avec un rebond élastique, dans un flash.
func apparaitre() -> void:
	_echelle = 0.0
	_eclat = 1.0
	scale = Vector3.ONE * 0.01
	var t := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_method(_regler_echelle, 0.01, 1.0, 0.9 if type != "legendaire" else 1.4)


func _regler_echelle(e: float) -> void:
	_echelle = e
	scale = Vector3.ONE * maxf(e, 0.01)


## Disparition sans capture (départ du légendaire, fin de partie) : il s'efface en montant.
func s_envoler() -> void:
	_fini = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(self, "position", position + Vector3(0, 4.0, 0), 1.2)
	t.tween_method(_regler_echelle, _echelle, 0.0, 1.2)
	t.chain().tween_callback(queue_free)


## Capture : le papillon disparaît d'un coup (l'éclat est créé par Nuee).
func eclater() -> void:
	_fini = true
	visible = false
	set_process(false)
	queue_free()


## Coup reçu (légendaire) : flash, petit sursaut.
func flasher(force := 1.0) -> void:
	_eclat = maxf(_eclat, force)
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_corps, "scale", Vector3.ONE * 1.35, 0.06)
	t.tween_property(_corps, "scale", Vector3.ONE, 0.35)


func capturable() -> bool:
	return not _fini and age >= DUREE_APPARITION and etat != Etat.FINAL and is_inside_tree()


## Libère les maillages et matériaux partagés (fin de la démo).
static func vider_caches() -> void:
	_maillage_ailes = null
	_quad_halo = null
	_materiaux.clear()
	_bruit = null


static func maillage_ailes() -> ArrayMesh:
	if _maillage_ailes:
		return _maillage_ailes
	# Deux ailes de 1 × 1,1 m (avant le facteur de taille), subdivisées pour pouvoir se courber.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 4
	var nv := 4
	for cote: float in [-1.0, 1.0]:
		for i in nu:
			for j in nv:
				var coins := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
				for k: int in [0, 1, 2, 0, 2, 3]:
					var c: Vector2 = coins[k]
					var u := c.x / nu
					var v := c.y / nv
					st.set_uv(Vector2(u, v))
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(cote * u, 0.0, 0.55 - v * 1.1))
	_maillage_ailes = st.commit()
	_maillage_ailes.custom_aabb = AABB(Vector3(-1.2, -1.2, -0.8), Vector3(2.4, 2.4, 1.6))
	return _maillage_ailes


static func quad_halo() -> QuadMesh:
	if _quad_halo == null:
		_quad_halo = QuadMesh.new()
		_quad_halo.size = Vector2.ONE
	return _quad_halo


static func materiau_ailes(t: String) -> ShaderMaterial:
	var cle := "ailes_" + t
	if not _materiaux.has(cle):
		var c: Dictionary = COULEURS.get(t, COULEURS["dore"])
		var m := ShaderMaterial.new()
		m.shader = AILES
		m.set_shader_parameter("coeur", c["coeur"])
		m.set_shader_parameter("bord", c["bord"])
		m.set_shader_parameter("lisere", c["lisere"])
		m.set_shader_parameter("ocelle", c["ocelle"])
		m.set_shader_parameter("energie", c["energie"])
		m.set_shader_parameter("irise", c["irise"])
		_materiaux[cle] = m
	return _materiaux[cle]


static func materiau_halo(t: String, variante := "") -> ShaderMaterial:
	var cle := "halo_" + t + variante
	if not _materiaux.has(cle):
		var c: Dictionary = COULEURS.get(t, COULEURS["dore"])
		var m := ShaderMaterial.new()
		m.shader = HALO
		m.set_shader_parameter("couleur", c["halo"])
		m.set_shader_parameter("energie", 1.6 if t == "legendaire" else 1.0)
		m.set_shader_parameter("etoile", 1.0 if t == "legendaire" or variante == "etoile" else 0.0)
		m.set_shader_parameter("anneau", 1.0 if variante == "anneau" else 0.0)
		if variante == "anneau":
			m.set_shader_parameter("energie", 2.5)
		elif variante == "etoile":
			m.set_shader_parameter("energie", 2.2)
		_materiaux[cle] = m
	return _materiaux[cle]


static func materiau_trainee(t: String) -> StandardMaterial3D:
	var cle := "trainee_" + t
	if not _materiaux.has(cle):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = COULEURS.get(t, COULEURS["dore"])["trainee"]
		m.disable_fog = true
		_materiaux[cle] = m
	return _materiaux[cle]


## Petites étincelles qui restent derrière (coordonnées du monde), avec un halo doux.
static func creer_etincelles(nombre: int, couleur: Color, duree: float, taille: float) -> CPUParticles3D:
	var cle := "etincelle_%s" % couleur.to_html()
	if not _materiaux.has(cle):
		var halo := GradientTexture2D.new()
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5, 0.5)
		halo.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		halo.gradient = g
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = halo
		mat.albedo_color = couleur
		mat.disable_fog = true
		_materiaux[cle] = mat
	var q := QuadMesh.new()
	q.size = Vector2(taille, taille)
	q.material = _materiaux[cle]
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = maxi(nombre, 1)
	p.lifetime = duree
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gravity = Vector3(0, -0.25, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.25
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = taille * 1.5
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var fondu := Curve.new()
	fondu.add_point(Vector2(0, 0.2))
	fondu.add_point(Vector2(0.15, 1.0))
	fondu.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = fondu
	return p


# ---------------------------------------------------------------- simulation (hôte)

## Une étape de vol. `joueurs` : id -> position ; `voisins` : les autres papillons ;
## `zone` : la zone de vol ; `maintenant` : temps de jeu (s).
func simuler(delta: float, joueurs: Dictionary, voisins: Array, zone: AABB, maintenant: float) -> void:
	age += delta
	_esquive = maxf(0.0, _esquive - delta)
	var p := position
	var acc := Vector3.ZERO
	var vmax: float = _profil["vmax"]
	var sol := zone.position.y
	var bande: Vector2 = _profil["bande"]

	if etat == Etat.FINAL:
		_simuler_final(delta)
		return

	if etat == Etat.POSE:
		vitesse = Vector3.ZERO
		var proche := _joueur_le_plus_proche(joueurs, p)
		if maintenant > _fin_pause or proche.y < 1.1:
			_decoller(proche)
		return

	# Errance : un cap qui dérive lentement (bruit), et une altitude préférée qui varie.
	var t := age + _graine
	var cap := _bruit.get_noise_2d(t * 0.6, _graine) * TAU * 1.5
	var haut := lerpf(bande.x, bande.y, 0.5 + 0.5 * _bruit.get_noise_2d(_graine, t * 0.4))
	if type == "legendaire":
		# Plane haut, puis descend à portée, puis remonte (cycle de 13 s).
		_cycle += delta
		var c := fmod(_cycle, 13.0)
		haut = bande.y if c < 7.0 else bande.x + 0.6
		vmax *= lent
	var voulu := Vector3(cos(cap), 0.0, sin(cap)) * vmax * 0.8
	voulu.y = clampf((sol + haut - p.y) * 1.2, -1.5, 1.5)
	acc += (voulu - vitesse) * 1.6

	# Bande : séparation (tous), alignement et cohésion (dorés entre eux).
	var centre := Vector3.ZERO
	var alignement := Vector3.ZERO
	var n := 0
	for v: PapillonLumiere in voisins:
		if v == self or not is_instance_valid(v):
			continue
		var d := p - v.position
		var l := d.length()
		if l < 1.1 and l > 0.001:
			acc += d / l * (1.1 - l) * 6.0
		if type == "dore" and v.type == "dore" and l < 4.0:
			centre += v.position
			alignement += v.vitesse
			n += 1
	if n > 0:
		acc += (centre / n - p) * 0.25
		acc += (alignement / n - vitesse) * 0.35

	# Fuite devant les joueurs.
	var proche := _joueur_le_plus_proche(joueurs, p)
	var rayon_fuite: float = _profil["fuite"]
	if proche.y < rayon_fuite:
		var loin := p - _proche_pos
		loin.y = 0.0
		var dir := loin.normalized() if loin.length() > 0.01 else Vector3.RIGHT
		var k := 1.0 - proche.y / rayon_fuite
		match type:
			"dore":
				acc += dir * k * 4.0
			"irise":
				acc += dir * k * 7.0
				if _esquive <= 0.0 and proche.y < 2.6:
					# Esquive : un écart vif, de côté, puis une recharge qui laisse sa chance au joueur.
					var cote := dir.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
					vitesse = (dir * 0.6 + cote).normalized() * 8.5 + Vector3(0, randf_range(0.5, 2.0), 0)
					_esquive = 1.9
			"legendaire":
				acc += dir * k * 10.0 + Vector3(0, 2.0 * k, 0)
				vmax = 6.5 * lent

	# Limites douces de la zone de vol, sol et plafond.
	var marge := 2.5
	var bas := zone.position + Vector3(marge, 0.15, marge)
	var haut_z := zone.end - Vector3(marge, 0.2, marge)
	for i in 3:
		if p[i] < bas[i]:
			acc[i] += (bas[i] - p[i]) * 5.0
		elif p[i] > haut_z[i]:
			acc[i] -= (p[i] - haut_z[i]) * 5.0
	if nuee:
		for o: Vector4 in nuee.obstacles:
			var dx := Vector2(p.x - o.x, p.z - o.y)
			if dx.length() < o.z and p.y < o.w:
				acc += Vector3(dx.x, 0.0, dx.y).normalized() * (o.z - dx.length()) * 8.0

	# Pauses : un doré va parfois se poser sur un perchoir libre (balustrade, margelle de la fontaine).
	if type == "dore" and nuee and etat == Etat.VOL:
		_attente_pause -= delta
		if _attente_pause <= 0.0:
			_attente_pause = randf_range(7.0, 16.0)
			if randf() < 0.55:
				perchoir = nuee.reserver_perchoir(p, self)
				if perchoir >= 0:
					etat = Etat.VERS_PERCHOIR
	if etat == Etat.VERS_PERCHOIR:
		var cible := nuee.perchoirs[perchoir] if nuee and perchoir >= 0 and perchoir < nuee.perchoirs.size() else p
		var vers := cible - p
		var l := vers.length()
		if l < 0.12:
			etat = Etat.POSE
			position = cible
			vitesse = Vector3.ZERO
			_fin_pause = maintenant + randf_range(3.0, 7.0)
			return
		acc = (vers / maxf(l, 0.001) * minf(vmax, l * 1.8) - vitesse) * 4.0
		if proche.y < 1.5:
			nuee.liberer_perchoir(perchoir)
			perchoir = -1
			etat = Etat.VOL

	vitesse += acc * delta
	var vh := vitesse.length()
	var limite := vmax if _esquive < 1.5 else 9.0
	if vh > limite:
		vitesse = vitesse.lerp(vitesse / vh * limite, minf(1.0, 6.0 * delta))
	position = p + vitesse * delta


func _decoller(proche: Vector2) -> void:
	etat = Etat.VOL
	if nuee:
		nuee.liberer_perchoir(perchoir)
	perchoir = -1
	vitesse = Vector3(randf_range(-1, 1), 1.6, randf_range(-1, 1))
	if proche.y < 1.1:
		vitesse.y = 2.5


## (0, distance) du joueur le plus proche (distance = INF s'il n'y a personne) ; sa position est gardée
## dans _proche_pos (les identifiants réseau sont trop grands pour un flottant).
func _joueur_le_plus_proche(joueurs: Dictionary, p: Vector3) -> Vector2:
	var meilleur := Vector2(0, INF)
	for j: int in joueurs:
		var q: Vector3 = joueurs[j]
		var d := (q + Vector3(0, 1.0, 0)).distance_to(p)
		if d < meilleur.y:
			meilleur = Vector2(0, d)
			_proche_pos = q
	return meilleur


## Final : chaque papillon monte en spirale vers le monument, puis s'y fond.
func partir_au_final(cible: Vector3, delai: float) -> void:
	if etat == Etat.POSE or etat == Etat.VERS_PERCHOIR:
		if nuee:
			nuee.liberer_perchoir(perchoir)
		perchoir = -1
	etat = Etat.FINAL
	_final_cible = cible
	_final_delai = delai


func _simuler_final(delta: float) -> void:
	_final_delai -= delta
	if _final_delai > 0.0:
		vitesse = vitesse.lerp(Vector3(0, 1.0, 0), delta)
		position += vitesse * delta
		return
	var vers := _final_cible - position
	var l := vers.length()
	if l < 1.5:
		queue_free()
		return
	var tangente := vers.cross(Vector3.UP).normalized()
	var voulu := (vers / l * 9.0 + tangente * 4.0 * clampf(l / 30.0, 0.0, 1.0))
	vitesse = vitesse.lerp(voulu, minf(1.0, 2.0 * delta))
	position += vitesse * delta


# ---------------------------------------------------------------- invités

## Un état envoyé par l'hôte (`t` : son temps de jeu). Gardé dans un petit tampon ; l'affichage
## l'interpole un peu plus tard (voir `_suivre_reseau`).
func recevoir(t: float, p: Vector3, drapeaux: int) -> void:
	if not p.is_finite() or not is_finite(t) or (not _instants.is_empty() and t <= _instants[-1]):
		return
	_instants.append(t)
	_positions.append(p)
	_drapeaux.append(drapeaux)
	while _instants.size() > TAMPON_RESEAU:
		_instants.remove_at(0)
		_positions.remove_at(0)
		_drapeaux.remove_at(0)


## L'hôte est parti : ce papillon vole désormais ici, à partir de là où il est.
func prendre_la_main() -> void:
	autorite = true
	_instants.clear()
	_positions.clear()
	_drapeaux.clear()
	if etat != Etat.FINAL:
		etat = Etat.VOL
	perchoir = -1


## Position affichée chez un invité, à l'instant `t` de l'hôte : courbe cubique entre les deux états qui
## encadrent `t` (les voisins donnent les tangentes), ou courte extrapolation si le paquet suivant tarde.
func _suivre_reseau(delta: float, t: float) -> void:
	var n := _instants.size()
	var cible := _positions[n - 1]
	var d := _drapeaux[n - 1]
	if t <= _instants[0]:
		cible = _positions[0]
		d = _drapeaux[0]
	elif t >= _instants[n - 1]:
		if n >= 2:
			var v := (_positions[n - 1] - _positions[n - 2]) / maxf(_instants[n - 1] - _instants[n - 2], 0.001)
			cible += v * minf(t - _instants[n - 1], EXTRAPOLATION_MAX)
	else:
		for i in n - 1:
			if t < _instants[i + 1]:
				var t0 := _instants[i]
				var t1 := _instants[i + 1]
				var a := _positions[i]
				var b := _positions[i + 1]
				var pre := _positions[i - 1] if i > 0 else a - (b - a)
				var pre_t := _instants[i - 1] if i > 0 else t0 - (t1 - t0)
				var post := _positions[i + 2] if i + 2 < n else b + (b - a)
				var post_t := _instants[i + 2] if i + 2 < n else t1 + (t1 - t0)
				cible = a.cubic_interpolate_in_time(b, pre, post, (t - t0) / (t1 - t0), t1 - t0, pre_t - t0, post_t - t0)
				d = _drapeaux[i]
				break
	etat = clampi(d & 3, 0, 2) as Etat     # (le final n'est jamais dicté par le réseau)
	if type == "legendaire":
		lent = 0.5 if (d & 4) != 0 else 1.0
	var avant := position
	position = cible
	if delta > 0.0001:
		vitesse = vitesse.lerp((cible - avant) / delta, minf(1.0, 12.0 * delta))


# ---------------------------------------------------------------- animation (partout)

func _process(delta: float) -> void:
	if not autorite:
		age += delta
		if not _fini and etat != Etat.FINAL and not _instants.is_empty() and nuee:
			_suivre_reseau(delta, nuee.temps_affiche())

	var v := vitesse
	var vh := Vector2(v.x, v.z).length()
	var acc := (v - _vitesse_avant) / maxf(delta, 0.001)
	_vitesse_avant = v

	# Orientation : vers où il vole ; inclinaison dans les virages ; nez qui monte ou descend.
	if vh > 0.25 and etat != Etat.POSE:
		var voulu := atan2(v.x, v.z)
		_lacet = lerp_angle(_lacet, voulu, minf(1.0, 6.0 * delta))
	var droite := Vector3(cos(_lacet), 0, -sin(_lacet))
	var lateral := clampf(acc.dot(droite) * 0.06, -0.6, 0.6)
	_roulis = lerpf(_roulis, -lateral, minf(1.0, 5.0 * delta))
	var tangage := clampf(-v.y * 0.15, -0.5, 0.5)
	if etat == Etat.POSE:
		_roulis = lerpf(_roulis, 0.0, 0.2)
		tangage = -0.15
	_corps.rotation = Vector3(tangage, _lacet, _roulis)
	_corps.rotation_order = EULER_ORDER_YXZ

	# Battements : rapides en vol, planés de temps en temps, ailes dressées et lentes une fois posé.
	var frequence: float = _profil["frequence"]
	var angle := 0.0
	if etat == Etat.POSE:
		_phase += delta * 1.6
		angle = 1.25 + 0.2 * sin(_phase) - 0.9 * maxf(0.0, sin(_phase * 0.37)) ** 6
	else:
		_attente_planer -= delta
		if _attente_planer <= 0.0 and type != "irise":
			_plane = randf_range(0.35, 0.9) if type == "dore" else randf_range(0.8, 1.6)
			_attente_planer = randf_range(1.5, 4.5)
		_plane = maxf(0.0, _plane - delta)
		var vif := 1.0 + clampf(v.y, 0.0, 2.0) * 0.25 + clampf(vh / 4.0, 0.0, 1.0) * 0.3
		if _plane > 0.0 and v.y > -0.5:
			_phase += delta * frequence * 0.35
			angle = 0.18 + 0.08 * sin(_phase * TAU)
		else:
			_phase += delta * frequence * vif
			angle = 0.42 + 0.78 * sin(_phase * TAU)
	_ailes.set_instance_shader_parameter("battement", angle)
	# Le corps monte quand les ailes descendent.
	var bond := -cos(_phase * TAU) * 0.035 * float(_profil["taille"]) * (0.0 if etat == Etat.POSE else 1.0)
	_corps.position.y = bond

	_eclat = maxf(0.0, _eclat - delta * 2.5)
	_ailes.set_instance_shader_parameter("eclat", _eclat)
	# Fondu sous 2 m de la caméra : un papillon qui frôle l'objectif ne cache pas l'écran.
	var camera := get_viewport().get_camera_3d()
	var pres := 1.0
	if camera:
		var grand := maxf(1.0, float(_profil["taille"]) / 0.5)    # le légendaire s'efface un peu plus loin
		pres = smoothstep(0.7 * grand, 2.0 * grand, camera.global_position.distance_to(global_position))
	_ailes.set_instance_shader_parameter("opacite", pres)
	_halo.set_instance_shader_parameter("opacite", (0.75 + _eclat * 1.5 if etat != Etat.POSE else 0.5) * pres)
	if _lumiere:
		_lumiere.light_energy = 2.0 + 0.4 * sin(age * 3.0) + _eclat * 4.0

	_etincelles.emitting = visible and (vh > 0.3 or type == "legendaire")
	_mettre_a_jour_ruban(delta)


func _mettre_a_jour_ruban(delta: float) -> void:
	var n: int = _profil["trainee"]
	var ici := global_position
	_attente_point -= delta
	if _attente_point <= 0.0 or _points.is_empty():
		_attente_point = 0.025
		if _points.is_empty() or _points[0].distance_to(ici) > 0.02:
			_points.push_front(ici)
		elif etat == Etat.POSE and _points.size() > 0:
			_points.pop_back()
		while _points.size() > n:
			_points.pop_back()
	if not _points.is_empty():
		_points[0] = ici
	_ruban_maillage.clear_surfaces()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _points.size() < 3 or not visible:
		return
	var oeil := camera.global_position
	var largeur: float = _profil["largeur"] * _echelle
	# Longueur limitée (un écart vif ne fait pas une comète) et fondu tout près de la caméra.
	var longueur_max := 1.2 if type == "legendaire" else 0.6
	var nb := 1
	var cumul := 0.0
	while nb < _points.size() and cumul < longueur_max:
		cumul += _points[nb].distance_to(_points[nb - 1])
		nb += 1
	if nb < 3:
		return
	var proche := smoothstep(0.8, 3.5, oeil.distance_to(ici))
	_ruban_maillage.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in nb:
		var a := _points[maxi(i - 1, 0)]
		var b := _points[mini(i + 1, nb - 1)]
		var tangente := (a - b)
		var cote := tangente.cross(oeil - _points[i]).normalized()
		var k := 1.0 - float(i) / (nb - 1)
		var w := largeur * (0.25 + 0.75 * k) * (1.0 + 0.25 * sin(age * 9.0 - i * 0.7))
		var c := Color(1, 1, 1, k * k * 0.9 * proche)
		_ruban_maillage.surface_set_color(c)
		_ruban_maillage.surface_set_uv(Vector2(k, 0))
		_ruban_maillage.surface_add_vertex(_points[i] + cote * w)
		_ruban_maillage.surface_set_color(c)
		_ruban_maillage.surface_set_uv(Vector2(k, 1))
		_ruban_maillage.surface_add_vertex(_points[i] - cote * w)
	_ruban_maillage.surface_end()


func _exit_tree() -> void:
	if nuee and perchoir >= 0:
		nuee.liberer_perchoir(perchoir)
		perchoir = -1
