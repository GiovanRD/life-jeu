class_name Ambiance
extends Node
## Lumière et atmosphère de la démo (rendu Forward+) : ciel HDR étalonné violet et or, soleil bas et doré,
## ombres douces, occlusion ambiante (SSAO), lumière indirecte (SSIL), reflets (SSR), brouillard
## volumétrique avec rayons de lumière, halo lumineux (glow), tonemapping AgX et étalonnage.
##
## `eveil(t)` fait passer la place du crépuscule bleu-gris endormi (0) au coucher de soleil doré
## éclatant (1), en douceur (Tween ~2 s). `choisir_qualite(n)` règle le coût du rendu : 0 bas, 1 moyen,
## 2 haut, 3 ultra, AUTO.

const CIEL_HDR := "res://textures/ciel/belfast_sunset_puresky_4k.hdr"
## Position horizontale (u) du soleil dans le panorama HDR, mesurée sur l'image.
const U_SOLEIL_HDR := 0.6045
## Direction (horizontale) vers le soleil : derrière le spectateur, à droite, pour dorer la façade du monument
## sans que les falaises et les viaducs ne plongent la place dans l'ombre.
const AZIMUT_SOLEIL := Vector2(0.55, 0.83)
const DUREE_TRANSITION := 2.0
const AUTO := -1

## Réglages qui changent avec l'éveil : [endormi, éveillé].
const REGLAGES := {
	"hauteur_soleil": [5.0, 14.0],          # degrés au-dessus de l'horizon
	"energie_soleil": [1.0, 3.25],
	"energie_ciel": [0.34, 0.52],
	"ambiante": [0.25, 0.44],
	"exposition": [0.86, 0.96],
	"saturation": [0.90, 1.28],
	"contraste": [1.08, 1.18],
	"luminosite": [1.0, 1.02],
	"glow": [0.50, 1.28],
	"bloom": [0.035, 0.19],
	"brouillard": [0.0014, 0.0023],         # densité du brouillard volumétrique
	"brume": [0.0005, 0.0004],             # brouillard de profondeur (perspective aérienne)
}
const SOLEIL_DORT := Color(0.55, 0.64, 0.95)
const SOLEIL_EVEIL := Color(1.0, 0.58, 0.25)
const BRUME_DORT := Color(0.22, 0.25, 0.38)
const BRUME_EVEIL := Color(0.82, 0.48, 0.48)
const VOLUME_DORT := Color(0.35, 0.4, 0.55)
const VOLUME_EVEIL := Color(0.92, 0.67, 0.55)
const LUEUR_VOLUME_DORT := Color(0.004, 0.006, 0.012)
const LUEUR_VOLUME_EVEIL := Color(0.02, 0.012, 0.02)

var environnement: Environment
var soleil: DirectionalLight3D
var ciel: ShaderMaterial
## Niveau de qualité courant (0..3).
var niveau := 2
## Vrai quand le jeu règle lui-même la qualité d'après la fluidité mesurée.
var automatique := false
var _mesure_active := false
## Éveil courant (animé).
var t_eveil := 0.0

var _tween: Tween
var _finesse := 1.0        # part de la résolution du niveau, baissée par le mode Auto
var _horloge := 0.0
var _lent := 0
var _fluide := 0
var _remontees := 0


func _ready() -> void:
	ciel = ShaderMaterial.new()
	ciel.shader = load("res://shaders/ciel.gdshader")
	var panorama: Texture2D = load(CIEL_HDR)
	# Les archives GitHub peuvent ne contenir que les pointeurs Git LFS des HDR.
	# Ce panorama 2D intégré garantit un ciel LIFE cohérent même sans le fichier lourd.
	if panorama == null:
		panorama = load("res://textures/ciel/life_sunset_fallback.png")
	ciel.set_shader_parameter("panorama", panorama)

	environnement = Environment.new()
	environnement.background_mode = Environment.BG_SKY
	environnement.sky = Sky.new()
	environnement.sky.sky_material = ciel
	environnement.sky.radiance_size = Sky.RADIANCE_SIZE_256
	environnement.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environnement.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	environnement.tonemap_mode = Environment.TONE_MAPPER_ACES
	environnement.tonemap_white = 8.0

	# Occlusion ambiante, lumière indirecte, reflets.
	environnement.ssao_radius = 1.6
	environnement.ssao_intensity = 2.2
	environnement.ssao_power = 1.6
	environnement.ssao_detail = 0.6
	environnement.ssao_light_affect = 0.15
	environnement.ssil_radius = 6.0
	environnement.ssil_intensity = 1.2
	environnement.ssil_sharpness = 0.98
	environnement.ssr_max_steps = 56
	environnement.ssr_fade_in = 0.12
	environnement.ssr_fade_out = 2.5
	environnement.ssr_depth_tolerance = 0.4

	# Halo lumineux : seuls les vitraux, l'or et les lanternes « débordent ».
	environnement.glow_enabled = true
	environnement.glow_normalized = true
	for i in 7:
		environnement.set_glow_level(i, [0.0, 0.6, 1.0, 1.0, 0.8, 0.6, 0.0][i])
	environnement.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environnement.glow_hdr_threshold = 1.7
	environnement.glow_hdr_scale = 1.8
	environnement.glow_strength = 1.0

	# Brouillard de profondeur (perspective aérienne, teintée vers le soleil).
	environnement.fog_enabled = true
	environnement.fog_light_energy = 1.0
	environnement.fog_sun_scatter = 0.15
	environnement.fog_aerial_perspective = 0.35
	environnement.fog_sky_affect = 0.0
	environnement.fog_height = 30.0
	environnement.fog_height_density = 0.02

	# Brouillard volumétrique : rayons de lumière à travers les arches et autour du monument.
	environnement.volumetric_fog_anisotropy = 0.72
	environnement.volumetric_fog_length = 110.0
	environnement.volumetric_fog_detail_spread = 1.6
	environnement.volumetric_fog_ambient_inject = 0.0
	environnement.volumetric_fog_sky_affect = 0.0
	environnement.volumetric_fog_gi_inject = 0.6
	environnement.volumetric_fog_temporal_reprojection_enabled = true
	environnement.volumetric_fog_temporal_reprojection_amount = 0.92

	environnement.adjustment_enabled = true

	var monde := WorldEnvironment.new()
	monde.name = "Environnement"
	monde.environment = environnement
	add_child(monde)

	soleil = DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.shadow_enabled = true
	soleil.light_angular_distance = 0.7          # ombres douces, nettes au pied des objets
	soleil.shadow_bias = 0.03
	soleil.shadow_normal_bias = 1.2
	soleil.shadow_blur = 1.0
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_max_distance = 170.0
	soleil.directional_shadow_split_1 = 0.06
	soleil.directional_shadow_split_2 = 0.18
	soleil.directional_shadow_split_3 = 0.45
	soleil.directional_shadow_blend_splits = true
	soleil.light_volumetric_fog_energy = 2.4
	soleil.light_specular = 1.0
	add_child(soleil)

	# Le panorama tourne pour que son soleil couchant soit du même côté que la lumière.
	var vers := Vector3(AZIMUT_SOLEIL.x, 0.0, AZIMUT_SOLEIL.y).normalized()
	ciel.set_shader_parameter("rotation", U_SOLEIL_HDR - (atan2(vers.x, -vers.z) / TAU + 0.5))

	qualite(niveau)
	get_window().size_changed.connect(_regler_finesse)
	_appliquer(0.0)


## 0 = crépuscule bleu-gris endormi … 1 = coucher de soleil doré éclatant (transition animée ~2 s).
func eveil(t: float) -> void:
	t = clampf(t, 0.0, 1.0)
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		_appliquer(t)
		return
	_tween = create_tween()
	_tween.tween_method(_appliquer, t_eveil, t, DUREE_TRANSITION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Niveau choisi par le joueur : 0 bas, 1 moyen, 2 haut, 3 ultra, ou AUTO (le jeu s'adapte à l'appareil).
func choisir_qualite(n: int) -> void:
	automatique = n == AUTO
	_finesse = 1.0
	_lent = 0
	_fluide = 0
	_remontees = 0
	qualite(Demo.qualite_par_defaut() if automatique else n)


## 0 bas, 1 moyen, 2 haut, 3 ultra.
## Bas et moyen sont faits pour les téléphones et les cartes graphiques intégrées : pas de reflets d'écran,
## de brouillard volumétrique ni de MSAA, ombres en deux tranches, image calculée plus petite puis agrandie.
func qualite(n: int) -> void:
	niveau = clampi(n, 0, 3)
	var e := environnement
	var vp := get_viewport() if is_inside_tree() else null
	# Pas de TAA : les papillons (transparents, sans vecteurs de mouvement) laisseraient des traînées.
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if niveau == 1 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.fsr_sharpness = 0.35
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if niveau == 0 else Viewport.SCREEN_SPACE_AA_SMAA
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][niveau]
		vp.mesh_lod_threshold = [5.0, 3.0, 1.0, 0.5][niveau]
		_regler_finesse()
	Portee.changer_niveau(get_tree() if is_inside_tree() else null, niveau)
	e.ssao_enabled = niveau >= 1
	e.ssil_enabled = niveau >= 2
	e.ssr_enabled = niveau >= 2
	e.volumetric_fog_enabled = niveau >= 2
	e.sdfgi_enabled = niveau >= 3
	if niveau >= 3:
		e.sdfgi_use_occlusion = true
		e.sdfgi_cascades = 4
		e.sdfgi_min_cell_size = 0.4
		e.sdfgi_energy = 0.8
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
			RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
			RenderingServer.ENV_SSAO_QUALITY_HIGH][niveau], niveau < 3, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality([RenderingServer.ENV_SSIL_QUALITY_VERY_LOW,
			RenderingServer.ENV_SSIL_QUALITY_LOW, RenderingServer.ENV_SSIL_QUALITY_LOW,
			RenderingServer.ENV_SSIL_QUALITY_MEDIUM][niveau], true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 96, 160][niveau], [48, 48, 64, 128][niveau])
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192][niveau], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
			RenderingServer.SHADOW_QUALITY_SOFT_HIGH][niveau])
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if niveau <= 1 \
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# La première tranche d'ombre couvre les environs immédiats (une douzaine de mètres) à tous les niveaux.
	soleil.directional_shadow_split_1 = 0.22 if niveau <= 1 else 0.06
	soleil.directional_shadow_blend_splits = niveau >= 2
	soleil.directional_shadow_max_distance = [50.0, 80.0, 170.0, 220.0][niveau]
	environnement.sky.radiance_size = Sky.RADIANCE_SIZE_128 if niveau <= 1 else Sky.RADIANCE_SIZE_256


## Taille de l'image 3D : une part de l'écran, sans dépasser un nombre de lignes (un téléphone récent a un
## écran bien plus fin que ce que sa puce peut dessiner). L'interface reste toujours en pleine résolution.
func _regler_finesse() -> void:
	var vp := get_viewport()
	var hauteur := maxf(1.0, get_window().size.y)
	var echelle: float = minf([0.67, 0.75, 1.0, 1.0][niveau], float([640, 760, 1440, 4320][niveau]) / hauteur)
	vp.scaling_3d_scale = clampf(echelle * _finesse, 0.3, 1.0)


## Mode Auto : chaque seconde, on regarde le nombre d'images par seconde. Trop lent trois secondes de suite :
## image un peu moins fine, puis niveau inférieur. Fluide longtemps : on rend un peu de finesse.
func _process(delta: float) -> void:
	if not automatique or not _mesure_active or get_tree().paused:
		return
	_horloge += delta
	if _horloge < 1.0:
		return
	_horloge = 0.0
	observer(Engine.get_frames_per_second())


## Allumé par Demo pendant la partie seulement ; les premières secondes ne comptent pas.
func mesurer(oui: bool) -> void:
	_mesure_active = oui
	_horloge = 0.0
	_lent = -5
	_fluide = 0


func observer(images: float) -> void:
	var ecran := DisplayServer.screen_get_refresh_rate()
	var voulu := minf(45.0, ecran * 0.75) if ecran > 0.0 else 45.0
	_lent = _lent + 1 if images < voulu else 0
	_fluide = _fluide + 1 if images > voulu * 1.25 else 0
	if _lent >= 3:
		_lent = 0
		_fluide = 0
		if _finesse > 0.75:
			_finesse -= 0.13
			_regler_finesse()
		elif niveau > 0:
			_finesse = 1.0
			qualite(niveau - 1)
		elif _finesse > 0.65:
			_finesse = 0.62
			_regler_finesse()
	elif _fluide >= 20 and _finesse < 1.0 and _remontees < 2:
		_fluide = 0
		_remontees += 1
		_finesse = minf(1.0, _finesse + 0.13)
		_regler_finesse()

func _appliquer(t: float) -> void:
	t_eveil = t
	var r := func(nom: String) -> float: return lerpf(REGLAGES[nom][0], REGLAGES[nom][1], t)
	# Soleil : il monte un peu et se réchauffe en s'éveillant.
	var hauteur := deg_to_rad(r.call("hauteur_soleil"))
	var horiz := Vector3(AZIMUT_SOLEIL.x, 0.0, AZIMUT_SOLEIL.y).normalized()
	var vers_soleil := (horiz * cos(hauteur) + Vector3.UP * sin(hauteur)).normalized()
	soleil.basis = Basis.looking_at(-vers_soleil, Vector3.UP)
	soleil.light_color = SOLEIL_DORT.lerp(SOLEIL_EVEIL, t)
	soleil.light_energy = r.call("energie_soleil")

	ciel.set_shader_parameter("eveil", t)
	ciel.set_shader_parameter("exposition", r.call("energie_ciel"))
	ciel.set_shader_parameter("etoiles", lerpf(1.0, 0.55, t))
	environnement.background_energy_multiplier = 1.0
	environnement.ambient_light_energy = r.call("ambiante")
	environnement.tonemap_exposure = r.call("exposition")
	environnement.adjustment_saturation = r.call("saturation")
	environnement.adjustment_contrast = r.call("contraste")
	environnement.adjustment_brightness = r.call("luminosite")
	environnement.glow_intensity = r.call("glow")
	environnement.glow_bloom = r.call("bloom")

	environnement.fog_density = r.call("brume")
	environnement.fog_light_color = BRUME_DORT.lerp(BRUME_EVEIL, t)
	environnement.volumetric_fog_density = r.call("brouillard")
	environnement.volumetric_fog_albedo = VOLUME_DORT.lerp(VOLUME_EVEIL, t)
	environnement.volumetric_fog_emission = LUEUR_VOLUME_DORT.lerp(LUEUR_VOLUME_EVEIL, t)
	environnement.volumetric_fog_emission_energy = 1.0
