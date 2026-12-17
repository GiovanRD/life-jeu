class_name GrandePlace
extends Batisseur
## La Grande Place de la Cité de la Chrysalide, d'après la fiche projet et le visuel « grande_place » :
## dallage de marbre poli incrusté d'or, fontaine à trois vasques, grand escalier vers la terrasse,
## monument gothique aux ailes de papillon en vitrail, viaducs à arcades, cascades, glycines en fleurs,
## lanternes dorées.
##
## Elle se construit par étapes (`etape`) :
##   1 = blocs gris (volumes et distances seulement) ;
##   2 = + matériaux et textures ;
##   3 = + lumières, ombres, reflets et effets (papillons, pétales, jets d'eau, brume).
##
## Ce qui peut « s'éveiller » (lanternes, fontaine, glycines, vitraux) est exposé dans les variables
## publiques ci-dessous : PlaceEveil (scripts/demo/place_eveil.gd) les anime.
##
## Les objets répétés (balustres, marches, feuillages…) sont regroupés en MultiMesh : un seul appel de
## dessin par forme et par matériau.

# Repères (mètres, origine au centre de la place, -Z = vers le monument).
const FONTAINE := Vector3(0, 0, -8)
const T := 6.0                       # hauteur de la terrasse du monument
const Z_ESCALIER := -21.5            # pied du grand escalier
const Z_TERRASSE := -34.0            # bord de la terrasse
const Z_MONUMENT := -52.0
const X_VIADUC := 39.0
const Z_SORTIE := 13.0               # sorties latérales de la place (Rue de la Porte, Rue des Lanternes)
const DEMI_SORTIE := 3.2

# Modèles 3D importés. S'ils manquent, on construit en formes simples.
## Le monument : pour essayer un nouveau modèle (Meshy…), il suffit de changer ce chemin, et au besoin
## les zones des vitraux dans ZONES_MONUMENT. Le modèle doit regarder vers +Z, avec une seule matière
## aux textures couleur / normale / ORM (export Meshy habituel).
const M_CATHEDRALE := "res://modeles/ville/cathedrale.glb"
const M_CATHEDRALE_LOIN := "res://modeles/ville/cathedrale_loin.res"
const M_FONTAINE := "res://modeles/ville/fontaine.glb"
const LARGEUR_CATHEDRALE := 68.0     # le monument papillon de Meshy est plus large que haut : on le veut immense
const Z_CATHEDRALE := -60.0
const DIAMETRE_FONTAINE := 13.4
## Zones des vitraux du monument, dans sa boîte (-1..1) : voir shaders/monument.gdshader.
const ZONES_MONUMENT := {
	"aile_x_debut": 0.20, "aile_x_plein": 0.38, "aile_y_bas": -0.40,
	"charniere_x": 0.14, "cristal_x": 0.09, "cristal_y": 0.62,
}

# Textures Poly Haven (CC0).
const TEX := "res://textures/place/"

var fragment: Node3D
var _hauteur_fragment := 6.4
var _hauteur_jet := 5.3
var _centre_monument := Vector3(0, T + 20, Z_MONUMENT + 6)
## Pointe de la flèche du monument (repère de la place) : le papillon de l'intro s'y pose.
var sommet_monument := Vector3(0, T + 44.2, Z_MONUMENT + 2)
## Bancs autour de la fontaine (repère de la place) : +Z de la base = devant le banc.
var bancs: Array[Transform3D] = []

# ---- Ce qui s'éveille (lu par PlaceEveil).
## Lanternes : {"position": Vector3 (repère de la place, tête de la lanterne), "lumiere": OmniLight3D ou null}.
var lanternes: Array[Dictionary] = []
## Verres des lanternes : la donnée perso (r) de chaque instance règle sa lumière (0 éteint … 1 allumé).
var verres_lanternes: MultiMesh
## Monument (modèle importé) : zones de vitraux, ouverture des ailes (voir shaders/monument.gdshader).
var materiau_monument: ShaderMaterial
## Vitraux du monument en formes simples (si le modèle manque).
var vitraux: Array[ShaderMaterial] = []
var lumieres_monument: Array[OmniLight3D] = []
## Glycines : paramètre `floraison` (0..1).
var materiaux_glycine: Array[ShaderMaterial] = []
var petales: GPUParticles3D
## Fontaine : eau du bassin (`agitation`), rideaux d'eau (`debit`), jets.
var eau_fontaine: ShaderMaterial
var rideaux_fontaine: ShaderMaterial
var jets_fontaine: Array[GPUParticles3D] = []
var lumiere_fontaine: OmniLight3D
var dallage: ShaderMaterial

var _feuillages: Array[Transform3D] = []
var _feuillages_c: Array[Color] = []
var _grappes: Array[Transform3D] = []
var _grappes_c: Array[Color] = []


func construire() -> void:
	_preparer(2026)
	if etape >= 2:
		_materiaux_place()
	_dallage()
	_portail_entree()
	_fontaine()
	_escalier_et_terrasse()
	if maillage_modele(M_CATHEDRALE) and etape >= 1:
		_cathedrale()
	else:
		_monument()
	_viaducs_et_cascades()
	_balustrades()
	_lanternes()
	_vegetation()
	_terminer()
	_glycines_terminer()
	_lanternes_terminer()
	Portee.automatique(self)
	if etape >= 3:
		_effets()


func _process(delta: float) -> void:
	if fragment:
		fragment.rotate_y(delta * 0.8)
		fragment.position.y = FONTAINE.y + _hauteur_fragment + sin(Time.get_ticks_msec() / 600.0) * 0.15


## Centre du monument (repère de la place) : là où convergent les lumières des papillons.
func centre_monument() -> Vector3:
	return _centre_monument


# ---------------------------------------------------------------- matériaux

## Marbre poli (Poly Haven), or, roche et eau propres à la place.
func _materiaux_place() -> void:
	var marbre := _marbre(Color(1.0, 0.97, 0.97), 0.34, 0.0)
	_m["marbre"] = marbre
	_m["pierre"] = _marbre(Color(0.93, 0.88, 0.88), 0.4, 0.2)
	_m["pierre_sombre"] = _pierre(Color("4a3d55"), 0.85, 0.5, 0.35)
	_m["or"] = _metal(Color("f0bd5a"), 1.0, 0.2)
	var roche := ShaderMaterial.new()
	roche.shader = load("res://shaders/roche.gdshader")
	roche.set_shader_parameter("tex_couleur", load("res://textures/sol/rock_face_03_couleur_hauteur.png"))
	_m["roche"] = roche
	dallage = ShaderMaterial.new()
	dallage.shader = load("res://shaders/dalles.gdshader")
	dallage.set_shader_parameter("tex_couleur", load(TEX + "marble_tiles_diffuse.jpg"))
	dallage.set_shader_parameter("tex_normale", load(TEX + "marble_tiles_nor_gl.jpg"))
	dallage.set_shader_parameter("tex_arm", load(TEX + "marble_tiles_arm.jpg"))
	_m["dalles"] = dallage
	# Matériaux de lumière éteints au départ (PlaceEveil les rallume).
	var verre := ShaderMaterial.new()
	verre.shader = load("res://shaders/lanterne.gdshader")
	_m["verre_lanterne"] = verre


## Marbre poli « marble_01 », projeté en coordonnées monde (triplanaire) : même échelle partout.
func _marbre(teinte: Color, rugosite: float, decalage: float) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(TEX + "marble_01_diffuse.jpg")
	m.albedo_color = teinte
	m.orm_texture = load(TEX + "marble_01_arm.jpg")
	m.normal_enabled = true
	m.normal_texture = load(TEX + "marble_01_nor_gl.jpg")
	m.normal_scale = 0.8
	m.roughness = rugosite
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * 0.36
	m.uv1_offset = Vector3.ONE * decalage
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Portail monumental de la Grande Place : arche dorée, papillon en vitrail et inscription LIFE.
## Décor de seuil uniquement ; il ne modifie ni les collisions de circulation ni les interactions.
func _portail_entree() -> void:
	var z := 34.0
	# Deux piles de marbre ivoire, avec socles, chapiteaux et lanternes.
	for side: float in [-1.0, 1.0]:
		var x := side * 10.0
		_bloc(Vector3(3.2, 0.8, 3.2), Vector3(x, 0.4, z), "pierre")
		_bloc(Vector3(2.45, 10.8, 2.45), Vector3(x, 5.8, z), "marbre", false)
		for y: float in [1.35, 10.2, 11.0]:
			_bloc(Vector3(3.0, 0.22, 3.0), Vector3(x, y, z), "or", false)
		_cone(Vector3(3.1, 2.8, 3.1), Vector3(x, 12.45, z), "toit")
		_boule(Vector3(0.65, 0.9, 0.65), Vector3(x, 14.25, z), "or_lumineux")
		_colonne(0.34, 8.8, Vector3(x, 5.8, z + 1.28), "or")
		_lumiere(Vector3(x, 9.0, z + 1.7), Color("ffc56f"), 1.6, 12.0)
	# Arche gothique à double nervure, construite en segments pour une silhouette régulière.
	for ring: int in 2:
		var radius_x := 10.0 - ring * 0.65
		var base_y := 10.9 - ring * 0.22
		var previous := Vector3(-radius_x, base_y, z)
		for i in range(1, 25):
			var a := PI - PI * float(i) / 24.0
			var current := Vector3(cos(a) * radius_x, base_y + sin(a) * 7.0, z)
			_segment(previous, current, 0.30 if ring == 0 else 0.13, "or" if ring == 0 else "marbre")
			previous = current
	# Emblème 3D sculpté du papillon LIFE : ailes en vitrail, nervures en or et auréole.
	# Le GLB est une vraie scène multi-maillages exportée pour Godot, pas une image plane.
	var scene_papillon := load("res://modeles/ville/embleme_papillon_portail.glb") as PackedScene
	if scene_papillon:
		var embleme := scene_papillon.instantiate()
		embleme.name = "EmblemePapillon3D"
		embleme.position = Vector3(0, 14.0, z + 0.18)
		embleme.scale = Vector3.ONE * 0.92
		add_child(embleme)
	else:
		push_warning("Emblème papillon LIFE absent : conservation du vitrail procédural.")
	# Vitrail central en forme de papillon, au-dessus du passage.
	var centre := Vector3(0, 14.0, z + 0.05)
	for side: float in [-1.0, 1.0]:
		var wing := _objet(_sphere_unite, "vitrail_aile", _t(centre + Vector3(side * 1.45, 0.15, 0),
			Vector3(2.35, 2.5, 0.28), Basis(Vector3.BACK, side * 0.34)))
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_segment(centre, centre + Vector3(side * 2.0, 1.4, 0.0), 0.11, "or")
	_colonne(0.25, 2.8, centre + Vector3(0, -0.5, 0.1), "or")
	_boule(Vector3(0.42, 0.65, 0.42), centre + Vector3(0, 1.35, 0.1), "or_lumineux")
	# Cartouche de façade et lettrage doré, lisible depuis l'axe d'arrivée.
	_bloc(Vector3(7.2, 1.35, 0.38), Vector3(0, 10.7, z + 0.1), "pierre_sombre", false)
	var titre := Label3D.new()
	titre.name = "InscriptionLIFE"
	titre.text = "L I F E"
	titre.font = load("res://polices/Cinzel.ttf")
	titre.font_size = 72
	titre.pixel_size = 0.012
	titre.modulate = Color("ffd98b")
	titre.position = Vector3(0, 10.72, z + 0.34)
	titre.rotation.y = PI
	titre.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(titre)
	# Jardinières symétriques et petits arbres d'ornement au pied du portail.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var x := side * (13.5 + float(i) * 2.8)
			_bloc(Vector3(2.3, 0.72, 2.3), Vector3(x, 0.36, z - 1.0), "pierre", false)
			_bloc(Vector3(2.0, 0.16, 2.0), Vector3(x, 0.78, z - 1.0), "or", false)
			_boule(Vector3(1.35, 1.6, 1.35), Vector3(x, 1.65, z - 1.0), "feuillage")
			for petale in 5:
				var a := TAU * float(petale) / 5.0
				_boule(Vector3(0.24, 0.18, 0.24), Vector3(x + cos(a) * 0.68, 0.98, z - 1.0 + sin(a) * 0.68), "fleurs_roses")


# ---------------------------------------------------------------- monument

## Le monument aux ailes de papillon (modèle importé) sur la terrasse, face à la place.
func _cathedrale() -> void:
	var m := maillage_modele(M_CATHEDRALE)
	var s := LARGEUR_CATHEDRALE / m.get_aabb().size.x
	var pied := Vector3(0, T, Z_CATHEDRALE)
	var mi := _modele(M_CATHEDRALE, Basis.from_scale(Vector3.ONE * s), pied, M_CATHEDRALE_LOIN, 260.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if etape >= 2:
		materiau_monument = _materiau_monument(m)
		if materiau_monument:
			mi.material_override = materiau_monument
			mi.extra_cull_margin = 8.0   # les ailes s'ouvrent au final
	var t := m.get_aabb().size * s
	_centre_monument = Vector3(0, T + t.y * 0.6, Z_CATHEDRALE + t.z * 0.5 + 2.0)
	# Pointe de la flèche : le point le plus haut du modèle.
	var boite := m.get_aabb()
	var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
	var haut := -INF
	for surface in m.get_surface_count():
		for p: Vector3 in m.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if p.y > haut:
				haut = p.y
				sommet_monument = pied + (p - decal) * s
	# On ne peut pas entrer : un volume solide sous le bâtiment.
	_boite_solide(Vector3(t.x * 0.62, t.y * 0.5, t.z * 0.85), Transform3D(Basis(), pied + Vector3(0, t.y * 0.25, 0)))
	_boite_solide(Vector3(t.x * 0.92, t.y * 0.2, t.z * 0.7), Transform3D(Basis(), pied + Vector3(0, t.y * 0.1, 0)))
	# Lumières : portail violet, ailes orangées, cristal au sommet (éteintes : PlaceEveil les allume).
	_lumiere_monument(Vector3(0, T + 6.0, Z_CATHEDRALE + t.z * 0.5 + 4.0), Color("d58cff"), 2.0, 16.0)
	for c: float in [-1.0, 1.0]:
		_lumiere_monument(Vector3(c * t.x * 0.3, T + t.y * 0.6, Z_CATHEDRALE + t.z * 0.5 + 6.0), Color("ff9a5a"), 4.0, 30.0)
	_lumiere_monument(Vector3(0, T + t.y * 0.95, Z_CATHEDRALE + 4.0), Color("ffc060"), 4.0, 34.0)
	# Parvis : cyprès de part et d'autre.
	for c: float in [-1.0, 1.0]:
		for x: float in [31.0, 37.0]:
			_cypres(Vector3(c * x, T, Z_CATHEDRALE + 10.0 - (x - 31.0)), 6.5)


## Matériau du monument : les textures du modèle, et des vitraux dont la lumière se règle par zones.
func _materiau_monument(m: Mesh) -> ShaderMaterial:
	var origine := m.surface_get_material(0) as BaseMaterial3D
	if origine == null or origine.albedo_texture == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/monument.gdshader")
	mat.set_shader_parameter("tex_couleur", origine.albedo_texture)
	mat.set_shader_parameter("tex_normale", origine.normal_texture)
	mat.set_shader_parameter("tex_orm", origine.roughness_texture if origine.roughness_texture else origine.metallic_texture)
	var b := m.get_aabb()
	mat.set_shader_parameter("boite_centre", b.get_center())
	mat.set_shader_parameter("boite_demi", b.size * 0.5)
	for cle: String in ZONES_MONUMENT:
		mat.set_shader_parameter(cle, ZONES_MONUMENT[cle])
	return mat


func _lumiere_monument(pos: Vector3, couleur: Color, energie: float, portee: float) -> void:
	if etape < 3:
		return
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = 0.0
	l.set_meta("energie", energie)
	l.omni_range = portee
	l.omni_attenuation = 1.2
	l.light_volumetric_fog_energy = 1.5
	l.position = pos
	add_child(l)
	lumieres_monument.append(l)


# ---------------------------------------------------------------- la place

## Dallage de marbre : un seul grand plateau (en Forward+, les lumières ne sont pas limitées par objet).
func _dallage() -> void:
	var taille := Vector3(73.0, 1.0, 68.0)
	var pos := Vector3(0, -0.45, 34.0 - taille.z * 0.5)
	var mi := _objet(_boite_unite, "dalles", _t(pos, taille))
	mi.name = "Dalles"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var forme := BoxShape3D.new()
	forme.size = taille
	_solide(forme, Transform3D(Basis(), pos))


func _fontaine() -> void:
	var f := FONTAINE
	if maillage_modele(M_FONTAINE):
		_fontaine_modele()
	else:
		_fontaine_formes()
	# Le fragment de souvenir qui flotte au-dessus de la fontaine.
	var prisme := PrismMesh.new()
	prisme.size = Vector3(0.6, 0.9, 0.6)
	fragment = _objet(prisme, "or_lumineux", Transform3D(Basis(), f + Vector3(0, _hauteur_fragment, 0)))
	if etape >= 3:
		var halo := OmniLight3D.new()
		halo.light_color = Color("ffb547")
		halo.light_energy = 1.5
		halo.omni_range = 9.0
		fragment.add_child(halo)
		lumiere_fontaine = OmniLight3D.new()
		lumiere_fontaine.light_color = Color("9fd8ff")
		lumiere_fontaine.light_energy = 0.0
		lumiere_fontaine.set_meta("energie", 1.2)
		lumiere_fontaine.omni_range = 9.0
		lumiere_fontaine.position = f + Vector3(0, 1.4, 0)
		add_child(lumiere_fontaine)
	# Quatre bancs autour de la fontaine, tournés vers elle.
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var p := f + Vector3(cos(a), 0, sin(a)) * 11.5
		var vers := (f - p).normalized()
		_banc(p, _ry(atan2(vers.x, vers.z)))
		bancs.append(Transform3D(_ry(atan2(vers.x, vers.z)), p))


## Fontaine importée : bassin à trois vasques ; on y ajoute l'eau animée, les rideaux d'eau,
## les collisions et les jets.
func _fontaine_modele() -> void:
	var f := FONTAINE
	var m := maillage_modele(M_FONTAINE)
	var boite := m.get_aabb()
	var s := DIAMETRE_FONTAINE / boite.size.x
	_modele(M_FONTAINE, Basis.from_scale(Vector3.ONE * s), f)
	var haut := boite.size.y * s
	# Niveaux mesurés sur le modèle (fractions de la hauteur et du diamètre).
	var eau := haut * 0.13
	_eau_fontaine(DIAMETRE_FONTAINE * 0.43, f + Vector3(0, eau, 0))
	var bassin := CylinderShape3D.new()
	bassin.radius = DIAMETRE_FONTAINE * 0.49
	bassin.height = haut * 0.17
	_solide(bassin, Transform3D(Basis(), f + Vector3(0, haut * 0.085, 0)))
	var pied := CylinderShape3D.new()
	pied.radius = DIAMETRE_FONTAINE * 0.2
	pied.height = haut
	_solide(pied, Transform3D(Basis(), f + Vector3(0, haut * 0.5, 0)))
	_hauteur_fragment = haut + 1.6
	_hauteur_jet = haut - 0.2
	# Rideaux d'eau qui débordent des deux vasques (rayons et hauteurs lus sur le modèle).
	var r1 := DIAMETRE_FONTAINE * 0.215
	var r2 := DIAMETRE_FONTAINE * 0.121
	_rideau(r1, haut * 0.585, eau + 0.05)
	_rideau(r2, haut * 0.80, haut * 0.585)
	_vasque_eau(r1 * 0.92, f + Vector3(0, haut * 0.58, 0))
	_vasque_eau(r2 * 0.88, f + Vector3(0, haut * 0.79, 0))


func _fontaine_formes() -> void:
	var f := FONTAINE
	_objet(_cylindre(7.4, 7.6, 0.22, 48), "pierre", Transform3D(Basis(), f + Vector3(0, 0.11, 0)))
	_objet(_cylindre(6.2, 6.4, 0.6, 48), "marbre", Transform3D(Basis(), f + Vector3(0, 0.5, 0)))
	var bassin := CylinderShape3D.new()
	bassin.radius = 6.4
	bassin.height = 1.6
	_solide(bassin, Transform3D(Basis(), f + Vector3(0, 0.8, 0)))
	_tore(5.7, 6.45, f + Vector3(0, 0.85, 0), "marbre")
	_eau_fontaine(5.75, f + Vector3(0, 0.82, 0))
	_objet(_cylindre(0.7, 1.0, 1.6, 24), "marbre", Transform3D(Basis(), f + Vector3(0, 1.6, 0)))
	_objet(_cylindre(2.8, 1.0, 0.7, 40), "marbre", Transform3D(Basis(), f + Vector3(0, 2.75, 0)))
	_tore(2.6, 2.95, f + Vector3(0, 3.1, 0), "or")
	_vasque_eau(2.62, f + Vector3(0, 3.12, 0))
	_rideau(2.85, 3.05, 0.85)
	_objet(_cylindre(0.35, 0.5, 1.0, 16), "marbre", Transform3D(Basis(), f + Vector3(0, 3.6, 0)))
	_objet(_cylindre(1.4, 0.5, 0.45, 32), "marbre", Transform3D(Basis(), f + Vector3(0, 4.33, 0)))
	_tore(1.25, 1.45, f + Vector3(0, 4.55, 0), "or")
	_vasque_eau(1.27, f + Vector3(0, 4.57, 0))
	_rideau(1.42, 4.5, 3.12)
	_objet(_cylindre(0.15, 0.25, 0.8, 12), "or", Transform3D(Basis(), f + Vector3(0, 4.95, 0)))
	# Quatre colonnettes et papillons décoratifs donnent à la fontaine une silhouette de pavillon.
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var radial := Vector3(cos(a), 0, sin(a))
		var pied := f + radial * 4.35
		_colonne(0.32, 2.15, pied + Vector3(0, 1.25, 0), "marbre")
		_colonne(0.48, 0.16, pied + Vector3(0, 0.22, 0), "or")
		_colonne(0.55, 0.18, pied + Vector3(0, 2.28, 0), "or")
		var pap_pos := f + radial * 1.72 + Vector3(0, 5.08, 0)
		for side: float in [-1.0, 1.0]:
			var aile := _objet(_sphere_unite, "vitrail_aile", _t(pap_pos + Vector3(side * 0.34, 0, 0),
				Vector3(0.52, 0.72, 0.12), Basis(Vector3.BACK, side * 0.42)))
			aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_colonne(0.09, 0.85, pap_pos + Vector3(0, 0, 0.08), "or")
		_lumiere_monument(pap_pos + Vector3(0, 0.2, 0.5), Color("ffb85b"), 0.7, 4.0)


## Eau du bassin : un matériau à part (PlaceEveil règle son agitation).
func _eau_fontaine(rayon: float, pos: Vector3) -> void:
	if etape >= 2 and eau_fontaine == null:
		eau_fontaine = (_mat("eau") as ShaderMaterial).duplicate()
		eau_fontaine.set_shader_parameter("agitation", 0.0)
		eau_fontaine.set_shader_parameter("centre", Vector2(FONTAINE.x + position.x, FONTAINE.z + position.z))
		_m["eau_fontaine"] = eau_fontaine
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon
	c.height = 0.04
	c.radial_segments = 48
	_objet(c, "eau_fontaine" if etape >= 2 else "eau", Transform3D(Basis(), pos)).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _vasque_eau(rayon: float, pos: Vector3) -> void:
	_eau_fontaine(rayon, pos)


## Rideau d'eau cylindrique (eau qui déborde d'une vasque).
func _rideau(rayon: float, haut: float, bas: float) -> void:
	if etape >= 2 and rideaux_fontaine == null:
		rideaux_fontaine = (_mat("cascade") as ShaderMaterial).duplicate()
		rideaux_fontaine.set_shader_parameter("debit", 0.0)
		rideaux_fontaine.set_shader_parameter("densite", 9.0)
		rideaux_fontaine.set_shader_parameter("vitesse", 0.9)
		rideaux_fontaine.set_shader_parameter("opacite", 0.6)
		_m["rideau"] = rideaux_fontaine
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon * 1.08
	c.height = haut - bas
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 48
	var mi := _objet(c, "rideau" if etape >= 2 else "cascade", Transform3D(Basis(), FONTAINE + Vector3(0, (haut + bas) * 0.5, 0)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _escalier_et_terrasse() -> void:
	# Douze marches de 0,5 m sur 1 m de profondeur, d'un nez de marche doré.
	for i in 12:
		var h := (i + 1) * 0.5
		var z := -22.0 - i - 0.5
		_bloc(Vector3(20, h, 1.0), Vector3(0, h * 0.5, z), "marbre", false)
		_bloc(Vector3(20, 0.05, 0.06), Vector3(0, h, z + 0.48), "or", false)
	# Collision : une rampe invisible sous les marches (on monte en marchant, sans sauter).
	var pente := atan2(6.0, 12.0)
	var longueur := sqrt(12.0 * 12.0 + 6.0 * 6.0)
	var rampe := BoxShape3D.new()
	rampe.size = Vector3(20, 0.5, longueur)
	var base_rampe := Basis(Vector3.RIGHT, pente)
	_solide(rampe, Transform3D(base_rampe, Vector3(0, 3.0, -27.5) - base_rampe.y * 0.25))
	var palier := BoxShape3D.new()   # raccord entre le haut de la rampe et la terrasse
	palier.size = Vector3(20, 0.5, 0.8)
	_solide(palier, Transform3D(Basis(), Vector3(0, T - 0.25, -33.8)))
	# Limons de part et d'autre, avec piédestaux et urnes dorées.
	for s in [-1.0, 1.0]:
		_bloc(Vector3(1.2, 1.6, longueur), Vector3(s * 10.6, 3.0, -27.5) + base_rampe.y * 0.35, "pierre", true, base_rampe)
		for p in [Vector3(s * 10.6, 0.0, -21.0), Vector3(s * 10.6, T, -34.6)]:
			_bloc(Vector3(1.6, 1.8, 1.6), p + Vector3(0, 0.9, 0), "pierre")
			_bloc(Vector3(1.9, 0.2, 1.9), p + Vector3(0, 1.9, 0), "marbre", false)
			_boule(Vector3(0.8, 0.9, 0.8), p + Vector3(0, 2.45, 0), "or")

	# Terrasse du monument : un grand socle de pierre, dallé sur le dessus.
	_bloc(Vector3(84, T, 44), Vector3(0, T * 0.5, Z_TERRASSE - 22.0), "pierre")
	_objet(_boite_unite, "dalles", _t(Vector3(0, T - 0.04, Z_TERRASSE - 22.0), Vector3(84, 0.1, 44)))
	# Mur de soutènement rythmé d'arcades aveugles, et corniche.
	var arcade := Formes.arcade(6.0, T, 3.6, 3.0, 0.8)
	for s in [-1.0, 1.0]:
		for k in 5:
			var x: float = s * (15.0 + 6.0 * k)
			_lot(arcade, "pierre", Transform3D(Basis(), Vector3(x, 0, Z_TERRASSE + 0.4)))
			_bloc(Vector3(3.6, 4.8, 0.1), Vector3(x, 2.4, Z_TERRASSE - 0.02), "pierre_sombre", false)
		_bloc(Vector3(30.8, 0.3, 1.0), Vector3(s * 26.6, T + 0.02, Z_TERRASSE + 0.3), "marbre", false)
		_bloc(Vector3(30.8, 0.08, 0.08), Vector3(s * 26.6, T + 0.2, Z_TERRASSE + 0.82), "or", false)


func _monument() -> void:
	var z := Z_MONUMENT
	var avant := z + 12.0   # façade (z = -40)
	_bloc(Vector3(20, 15, 24), Vector3(0, T + 7.5, z), "marbre")
	_prisme(Vector3(20.6, 6, 24.6), Vector3(0, T + 18, z), "toit")
	for s in [-1.0, 1.0]:
		_bloc(Vector3(6, 9, 20), Vector3(s * 13, T + 4.5, z - 2), "pierre")
		_bloc(Vector3(7, 0.4, 20.6), Vector3(s * 13, T + 9.9, z - 2), "toit", false, Basis(Vector3.BACK, -s * 0.31))
		for k in 3:
			var zf := z - 8.0 + k * 6.0
			_ogive(Vector2(1.4, 4.0), Vector3(s * 16.06, T + 4.2, zf), _ry(s * PI * 0.5))
	for s in [-1.0, 1.0]:
		var tz := avant - 1.5
		_bloc(Vector3(5.5, 20, 5.5), Vector3(s * 12.5, T + 10, tz), "marbre")
		_bloc(Vector3(6.0, 0.4, 6.0), Vector3(s * 12.5, T + 20.2, tz), "or", false)
		_cone(Vector3(6.4, 9, 6.4), Vector3(s * 12.5, T + 24.9, tz), "toit")
		_boule(Vector3(0.6, 0.6, 0.6), Vector3(s * 12.5, T + 29.6, tz), "or")
		_ogive(Vector2(1.4, 5.0), Vector3(s * 12.5, T + 12, tz + 2.77), Basis())
	_bloc(Vector3(5.2, 7.4, 0.3), Vector3(0, T + 3.7, avant + 0.05), "or", false)
	_bloc(Vector3(4.4, 7, 0.4), Vector3(0, T + 3.5, avant + 0.15), "bois", false)
	_quad(Vector2(6.4, 6.4), "rosace", Transform3D(Basis(), Vector3(0, T + 12.0, avant + 0.08)))
	_tore(3.15, 3.55, Vector3(0, T + 12.0, avant + 0.1), "or", Basis(Vector3.RIGHT, PI * 0.5))
	_bloc(Vector3(6, 10, 6), Vector3(0, T + 20, z + 2), "marbre", false)
	_cone(Vector3(5.6, 10, 5.6), Vector3(0, T + 35, z + 2), "toit")
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, T + 22, z + 2)
		pivot.rotation.y = s * deg_to_rad(20.0)
		add_child(pivot)
		var aile := _quad(Vector2(22, 28), "vitrail_aile", Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3(s * 14.0, 0, 0)), pivot)
		aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		_lumiere_monument(Vector3(s * 12, T + 20, z + 9), Color("ff9a5a"), 1.8, 24.0)
	# La version géométrique de secours reçoit les détails architecturaux qui manquent
	# lorsque les modèles GLB (stockés en Git LFS) ne sont pas présents localement.
	_details_cathedrale(z, avant)
	_lumiere_monument(Vector3(0, T + 11.5, avant + 3), Color("d58cff"), 1.0, 10.0)
	for nom in ["vitrail_aile", "rosace", "vitrail"]:
		if _mat(nom) is ShaderMaterial:
			vitraux.append(_mat(nom))


## Détails gothiques procéduraux : contreforts, pinacles, nervures et papillon de façade.
## Ils enrichissent le monument de secours sans toucher aux volumes de collision ni aux interactions.
func _details_cathedrale(z: float, avant: float) -> void:
	# Contreforts latéraux à ressauts et pinacles élancés.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := side * (10.5 + i * 4.1)
			var zz := z + 2.0 + (i % 2) * 5.2
			var h := 13.0 + (i % 2) * 3.0
			_bloc(Vector3(1.7, h, 2.0), Vector3(x, T + h * 0.5, zz), "marbre")
			_bloc(Vector3(2.2, 0.55, 2.5), Vector3(x, T + 1.0, zz), "pierre", false)
			_bloc(Vector3(2.15, 0.42, 2.4), Vector3(x, T + h - 1.1, zz), "or", false)
			_cone(Vector3(2.0, 5.4, 2.0), Vector3(x, T + h + 1.7, zz), "toit")
			_boule(Vector3(0.65, 0.9, 0.65), Vector3(x, T + h + 4.6, zz), "or")
			_segment(Vector3(x, T + 5.0, zz), Vector3(side * 7.0, T + 17.0, zz - 1.0), 0.48, "pierre")
	# Tours d'angle, corniches et aiguilles dorées.
	for side: float in [-1.0, 1.0]:
		var x := side * 12.5
		var zz := avant - 1.5
		for y: float in [T + 1.0, T + 8.0, T + 15.0, T + 20.0]:
			_colonne(5.65 if y < T + 19.0 else 4.9, 0.28, Vector3(x, y, zz), "or")
			_colonne(4.9, 0.16, Vector3(x, y + 0.22, zz), "marbre")
		_cone(Vector3(5.8, 10.0, 5.8), Vector3(x, T + 25.2, zz), "toit")
		_boule(Vector3(0.75, 0.9, 0.75), Vector3(x, T + 30.4, zz), "or")
		_segment(Vector3(x, T + 2.0, zz + 2.8), Vector3(x, T + 19.0, zz + 2.8), 0.22, "or")
	# Grande rosace frontale en relief, cerclée de laiton.
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	var centre_rosace := Vector3(0, T + 12.0, avant + 0.28)
	_tore(3.0, 3.28, centre_rosace, "or", face)
	_tore(2.48, 2.58, centre_rosace + Vector3(0, 0, 0.04), "marbre", face)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var depart := centre_rosace + Vector3(cos(a) * 0.28, sin(a) * 0.28, 0.11)
		var fin := centre_rosace + Vector3(cos(a) * 2.78, sin(a) * 2.78, 0.11)
		_segment(depart, fin, 0.105, "or")
		_boule(Vector3(0.22, 0.22, 0.22), fin, "or")
	# Papillon héraldique en volume au-dessus du portail : ailes en verre et corps en or.
	var pap := Vector3(0, T + 7.8, avant + 0.48)
	for side: float in [-1.0, 1.0]:
		var wing := _objet(_sphere_unite, "vitrail_aile", _t(pap + Vector3(side * 1.12, 0.0, 0.0),
			Vector3(1.65, 2.25, 0.22), Basis(Vector3.BACK, side * 0.36)))
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_segment(pap, pap + Vector3(side * 1.9, 1.25, 0.0), 0.075, "or")
	_colonne(0.22, 2.5, pap + Vector3(0, 0.0, 0.12), "or")
	_boule(Vector3(0.42, 0.42, 0.42), pap + Vector3(0, 1.2, 0.12), "or_lumineux")
	# Filets lumineux verticaux le long des baies.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var x := side * (4.0 + i * 3.4)
			_segment(Vector3(x, T + 2.0, avant + 0.16), Vector3(x, T + 17.0, avant + 0.16), 0.065, "or")
			_boule(Vector3(0.25, 0.42, 0.25), Vector3(x, T + 17.1, avant + 0.16), "or_lumineux")


## Fenêtre en ogive : vitrail rectangulaire + pointe, dans un encadrement de pierre.
func _ogive(taille: Vector2, pos: Vector3, base: Basis) -> void:
	_bloc(Vector3(taille.x + 0.5, taille.y + 0.4, 0.2), pos + base * Vector3(0, 0, -0.08), "pierre", false, base)
	_prisme(Vector3(taille.x + 0.5, taille.x * 0.9 + 0.25, 0.2), pos + base * Vector3(0, taille.y * 0.5 + taille.x * 0.45 + 0.1, -0.08), "pierre", base)
	_quad(taille, "vitrail", Transform3D(base, pos + base * Vector3(0, 0, 0.04)))


func _viaducs_et_cascades() -> void:
	var arcade := Formes.arcade(6.0, T, 4.0, 3.4, 3.5)
	for s in [-1.0, 1.0]:
		var x: float = s * X_VIADUC
		# Viaduc à arcades le long de la place, au niveau de la terrasse : on peut marcher dessus.
		for k in 10:
			var zc := 25.0 - 6.0 * k
			_lot(arcade, "pierre", Transform3D(_ry(PI * 0.5), Vector3(x, 0, zc)))
			for cz in [-2.5, 2.5]:
				var pile := BoxShape3D.new()
				pile.size = Vector3(3.5, 3.4, 1.0)
				_solide(pile, Transform3D(Basis(), Vector3(x, 1.7, zc + cz)))
		var tablier := BoxShape3D.new()
		tablier.size = Vector3(3.5, 0.4, 66)
		_solide(tablier, Transform3D(Basis(), Vector3(x, T - 0.2, -5)))
		_objet(_boite_unite, "dalles", _t(Vector3(x, T - 0.04, -5), Vector3(3.5, 0.1, 66)))
		_bloc(Vector3(3.9, 0.35, 66), Vector3(x, T - 0.25, -5), "marbre", false)   # corniche du viaduc
		# Belvédère au bout du viaduc.
		_objet(_cylindre(4.0, 4.4, T, 32), "pierre", Transform3D(Basis(), Vector3(x, T * 0.5, 31)))
		_objet(_cylindre(4.0, 4.0, 0.1, 32), "dalles", Transform3D(Basis(), Vector3(x, T - 0.04, 31)))
		var socle := CylinderShape3D.new()
		socle.radius = 4.0
		socle.height = T
		_solide(socle, Transform3D(Basis(), Vector3(x, T * 0.5, 31)))

		# Falaise rocheuse et cascades derrière le viaduc.
		for i in 7:
			var taille := Vector3(_hasard.randf_range(8, 16), _hasard.randf_range(10, 22), _hasard.randf_range(8, 14))
			var p := Vector3(s * _hasard.randf_range(57, 64), _hasard.randf_range(4, 14), _hasard.randf_range(-40, 4))
			var b := Basis.from_euler(Vector3(_hasard.randf_range(-0.35, 0.35), _hasard.randf_range(0, TAU), _hasard.randf_range(-0.35, 0.35)))
			_bloc(taille, p, "roche", false, b)
		# Gros rochers arrondis qui cassent les arêtes des blocs, au pied et au sommet de la falaise.
		for i in 34:
			var taille := Vector3(_hasard.randf_range(6, 13), _hasard.randf_range(5, 11), _hasard.randf_range(6, 13))
			var p := Vector3(s * _hasard.randf_range(47, 62), _hasard.randf_range(0, 19), _hasard.randf_range(-40, 4))
			_lot(_rocher(), "roche", _t(p, taille, Basis.from_euler(Vector3(_hasard.randf_range(-0.5, 0.5), _hasard.randf() * TAU, 0))))
		for c in [[-6.0, 6.0], [-24.0, 8.0], [-14.0, 3.5]]:
			_quad(Vector2(c[1], 18), "cascade", Transform3D(_ry(-s * PI * 0.5), Vector3(s * 45.6, 9.2, c[0])))
			_disque_eau(4.5, Vector3(s * 44.5, 0.12, c[0]))
			for r in 5:
				var a := _hasard.randf() * TAU
				_boule(Vector3.ONE * _hasard.randf_range(0.8, 1.6), Vector3(s * 44.5 + cos(a) * 4.6, 0.3, c[0] + sin(a) * 4.6), "roche")
		_glycine_fleurie(Vector3(s * 54, 18, -6), 1.3)
		_glycine_fleurie(Vector3(s * 61, 18, -28), 1.3)
		_cypres(Vector3(s * 50, 18, -34), 7.0)
		_cypres(Vector3(s * 66, 18, -10), 8.0)


var _rocher_cache: SphereMesh
func _rocher() -> SphereMesh:
	if _rocher_cache == null:
		_rocher_cache = SphereMesh.new()
		_rocher_cache.radius = 0.5
		_rocher_cache.height = 1.0
		_rocher_cache.radial_segments = 22
		_rocher_cache.rings = 11
	return _rocher_cache


func _balustrades() -> void:
	for s in [-1.0, 1.0]:
		# Côtés de la place (ouverts sur les rues latérales) et façade d'entrée (ouverte sur la Grande-Rue).
		_balustrade(Vector3(s * 34.5, 0, 33.5), Vector3(s * 34.5, 0, Z_SORTIE + DEMI_SORTIE))
		_balustrade(Vector3(s * 34.5, 0, Z_SORTIE - DEMI_SORTIE), Vector3(s * 34.5, 0, Z_TERRASSE + 0.6))
		_balustrade(Vector3(s * 34.5, 0, 33.5), Vector3(s * 5.0, 0, 33.5))
		# Le long du grand escalier, sur les limons (dessus du limon ≈ 1,29 m au-dessus de la pente).
		var ligne := func(z: float) -> float: return (Z_ESCALIER - z) * 0.5 + 1.29
		_balustrade(Vector3(s * 10.6, ligne.call(-22.2), -22.2), Vector3(s * 10.6, ligne.call(-33.2), -33.2))
		# Bord de la terrasse (ouvert sur l'escalier et sur les viaducs), côtés et fond.
		_balustrade(Vector3(s * 11.4, T, Z_TERRASSE - 0.4), Vector3(s * (X_VIADUC - 2.0), T, Z_TERRASSE - 0.4))
		_balustrade(Vector3(s * 41.8, T, Z_TERRASSE - 2.0), Vector3(s * 41.8, T, -77.6))
		_balustrade(Vector3(s * 41.8, T, -77.6), Vector3(0, T, -77.6))
		# Les deux bords du viaduc.
		for d in [-1.6, 1.6]:
			_balustrade(Vector3(s * X_VIADUC + d, T, 27.6), Vector3(s * X_VIADUC + d, T, Z_TERRASSE + 0.2))
		# Tour du belvédère, raccordé aux bords du viaduc.
		var c := Vector3(s * X_VIADUC, T, 31)
		for k in 7:
			var a0 := -PI * 0.5 + PI * k / 7.0
			var a1 := -PI * 0.5 + PI * (k + 1) / 7.0
			_balustrade(c + Vector3(sin(a0) * 3.7, 0, cos(a0) * 3.7), c + Vector3(sin(a1) * 3.7, 0, cos(a1) * 3.7))
		for d in [-1.0, 1.0]:
			_balustrade(c + Vector3(d * 3.7, 0, 0), Vector3(s * X_VIADUC + d * 1.6, T, 27.6))


# ---------------------------------------------------------------- lanternes

func _lanternes() -> void:
	var pieds: Array[Vector3] = []
	for s in [-1.0, 1.0]:
		for z in [26.0, 18.0, 8.0, -4.0, -16.0]:
			pieds.append(Vector3(s * 31.0, 0, z))
		pieds.append(Vector3(s * 6.0, 0, 31.0))
		pieds.append(Vector3(s * 13.4, 0, -20.0))
		pieds.append(Vector3(s * 4.0, T, -36.5))
		for z in [20.0, 0.0, -20.0]:
			pieds.append(Vector3(s * (X_VIADUC + 1.2), T, z))
		pieds.append(Vector3(s * X_VIADUC, T, 31.0))
	for p in pieds:
		_lanterne_doree(p)


## Lanterne de fer forgé et d'or, tête vitrée hexagonale. Sa lumière est éteinte au départ.
func _lanterne_doree(p: Vector3) -> void:
	_bloc(Vector3(0.55, 0.35, 0.55), p + Vector3(0, 0.175, 0), "fer", false)
	_bloc(Vector3(0.42, 0.25, 0.42), p + Vector3(0, 0.47, 0), "or", false)
	_colonne(0.2, 0.5, p + Vector3(0, 0.84, 0), "fer")
	_colonne(0.14, 2.6, p + Vector3(0, 2.3, 0), "fer")
	_boule(Vector3(0.24, 0.14, 0.24), p + Vector3(0, 1.1, 0), "or")
	_boule(Vector3(0.22, 0.12, 0.22), p + Vector3(0, 3.55, 0), "or")
	_bloc(Vector3(0.58, 0.06, 0.58), p + Vector3(0, 3.68, 0), "or", false, _ry(PI * 0.25))
	# Tête : montants dorés, toit en pointe, fleuron.
	for k in 6:
		var a := TAU * k / 6.0
		_colonne(0.035, 0.66, p + Vector3(cos(a) * 0.25, 4.02, sin(a) * 0.25), "or")
	_cone(Vector3(0.78, 0.42, 0.78), p + Vector3(0, 4.56, 0), "fer")
	_colonne(0.7, 0.05, p + Vector3(0, 4.36, 0), "or")
	_boule(Vector3(0.14, 0.22, 0.14), p + Vector3(0, 4.86, 0), "or")
	lanternes.append({"position": p + Vector3(0, 4.0, 0), "lumiere": null})
	var forme := CylinderShape3D.new()
	forme.radius = 0.25
	forme.height = 4.0
	_solide(forme, Transform3D(Basis(), p + Vector3(0, 2.0, 0)))


## Verres (un seul MultiMesh, lumière par instance) et lumières des lanternes.
func _lanternes_terminer() -> void:
	var verre := CylinderMesh.new()
	verre.top_radius = 0.27
	verre.bottom_radius = 0.2
	verre.height = 0.62
	verre.radial_segments = 6
	verre.rings = 1
	verres_lanternes = MultiMesh.new()
	verres_lanternes.transform_format = MultiMesh.TRANSFORM_3D
	verres_lanternes.use_custom_data = true
	verres_lanternes.mesh = verre
	verres_lanternes.instance_count = lanternes.size()
	for i in lanternes.size():
		var l: Dictionary = lanternes[i]
		verres_lanternes.set_instance_transform(i, Transform3D(Basis(), l["position"] + Vector3(0, 0.02, 0)))
		verres_lanternes.set_instance_custom_data(i, Color(0, 0, 0, randf()))
		if etape >= 3:
			var o := OmniLight3D.new()
			o.light_color = Color("ffb35c")
			o.light_energy = 0.0
			o.omni_range = 11.0
			o.omni_attenuation = 1.3
			o.light_size = 0.2
			o.light_volumetric_fog_energy = 2.5
			o.light_specular = 0.8
			o.position = l["position"]
			add_child(o)
			l["lumiere"] = o
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "VerresLanternes"
	mmi.multimesh = verres_lanternes
	mmi.material_override = _mat("verre_lanterne")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------------------------------------------------------------- végétation

func _vegetation() -> void:
	for s in [-1.0, 1.0]:
		for z in [29.0, 3.0, -15.0]:
			_glycine_fleurie(Vector3(s * 27.5, 0, z), 1.15 if z > 20.0 else 1.0)
		_glycine_fleurie(Vector3(s * 34.0, T, -42.0), 1.1)
		_glycine_fleurie(Vector3(s * 34.0, T, -70.0), 1.2)
		_glycine_fleurie(Vector3(s * 22.0, T, -74.0), 1.0)
		# Massifs fleuris le long des balustrades.
		var zm := 31.0
		while zm > -32.0:
			var pres_lanterne := absf(zm - Z_SORTIE) < DEMI_SORTIE + 1.0   # sortie latérale
			for zl in [26.0, 18.0, 8.0, -4.0, -16.0, 30.0]:
				if absf(zm - zl) < 2.0:
					pres_lanterne = true
			if not pres_lanterne:
				_massif(Vector3(s * 33.4, 0, zm))
			zm -= 2.6
	for x in [-30.0, -24.0, -18.0, -12.0, 12.0, 18.0, 24.0, 30.0]:
		_massif(Vector3(x, 0, 32.4))


## Glycine : tronc noueux, couronne de feuilles et de fleurs (cartes), longues grappes pendantes.
## `taille` agrandit tout l'arbre. Les cartes sont réunies dans deux MultiMesh à la fin.
func _glycine_fleurie(pied: Vector3, taille := 1.0) -> void:
	if etape < 2:
		_glycine(pied)
		return
	var points := [pied]
	var p := pied
	for etage in [Vector3(0.5, 1.8, 0.5), Vector3(0.9, 1.6, 0.9), Vector3(1.1, 1.2, 1.1)]:
		p = p + Vector3(_hasard.randf_range(-etage.x, etage.x), etage.y, _hasard.randf_range(-etage.z, etage.z)) * taille
		points.append(p)
	var rayons := [0.42, 0.32, 0.24]
	for i in 3:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_segment(a - (b - a).normalized() * 0.1, b + (b - a).normalized() * 0.1, rayons[i] * 2 * taille, "ecorce")
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.45
	tronc.height = 3.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 1.5, 0)))

	var centre: Vector3 = points[3] + Vector3(0, 0.6, 0) * taille
	var rx := 3.6 * taille
	var ry := 1.5 * taille
	# Branches maîtresses vers le bord de la couronne.
	for k in 4:
		var a := TAU * (k + _hasard.randf() * 0.5) / 4.0
		var bout := centre + Vector3(cos(a) * rx * 0.75, -0.2, sin(a) * rx * 0.75)
		_segment(points[3], bout, 0.22 * taille, "ecorce")
	# Couronne : touffes en cartes, plus nombreuses vers la surface.
	var n := int(62 * taille * taille)
	for i in n:
		var d := Vector3(_hasard.randf_range(-1, 1), _hasard.randf_range(-1, 1), _hasard.randf_range(-1, 1))
		if d.length() > 1.0 or d.length() < 0.01:
			d = d.normalized() * _hasard.randf()
		d = d.normalized() * pow(_hasard.randf(), 0.4)
		var pos := centre + Vector3(d.x * rx, d.y * ry, d.z * rx)
		var t := _hasard.randf_range(1.8, 2.8) * taille
		var b := Basis.from_euler(Vector3(_hasard.randf_range(-1.2, 1.2), _hasard.randf() * TAU, _hasard.randf_range(-0.6, 0.6)))
		_feuillages.append(Transform3D(b.scaled(Vector3.ONE * t), pos))
		var dehors := (Vector3(d.x, d.y * 1.6 + 0.35, d.z)).normalized()
		_feuillages_c.append(Color(dehors.x * 0.5 + 0.5, dehors.y * 0.5 + 0.5, dehors.z * 0.5 + 0.5, _hasard.randf()))
	# Grappes pendantes sous la couronne.
	var ng := int(75 * taille * taille)
	for i in ng:
		var a := _hasard.randf() * TAU
		var r := sqrt(_hasard.randf()) * rx * 0.95
		var bord := r / rx
		var haut := centre + Vector3(cos(a) * r, -ry * (0.55 - 0.35 * bord * bord) * 0.9 + _hasard.randf_range(-0.2, 0.2), sin(a) * r)
		var longueur := _hasard.randf_range(0.9, 2.1) * taille
		var largeur := _hasard.randf_range(0.34, 0.46) * taille
		var b := _ry(_hasard.randf() * TAU).scaled(Vector3(largeur, longueur, largeur))
		_grappes.append(Transform3D(b, haut - Vector3(0, longueur * 0.5, 0)))
		_grappes_c.append(Color(0, 0, 0, _hasard.randf()))


func _glycines_terminer() -> void:
	if _feuillages.is_empty():
		return
	var feuille := ShaderMaterial.new()
	feuille.shader = load("res://shaders/glycine.gdshader")
	feuille.set_shader_parameter("mode", 0)
	var grappe := ShaderMaterial.new()
	grappe.shader = feuille.shader
	grappe.set_shader_parameter("mode", 1)
	materiaux_glycine = [feuille, grappe]
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_multi("Feuillages", quad, feuille, _feuillages, _feuillages_c)
	_multi("Grappes", _croix(), grappe, _grappes, _grappes_c)
	_feuillages.clear()
	_grappes.clear()


func _multi(nom: String, maillage: Mesh, mat: Material, t: Array[Transform3D], c: Array[Color]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = maillage
	multi.instance_count = t.size()
	for i in t.size():
		multi.set_instance_transform(i, t[i])
		multi.set_instance_custom_data(i, c[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = multi
	mmi.material_override = mat
	add_child(mmi)
	return mmi


## Deux quads unités croisés (grappes vues sous tous les angles).
func _croix() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI * 0.5]:
		var u := Vector3(cos(a), 0, sin(a)) * 0.5
		var n := Vector3(-sin(a), 0, cos(a))
		var coins := [[-u + Vector3(0, 0.5, 0), Vector2(0, 0)], [u + Vector3(0, 0.5, 0), Vector2(1, 0)],
				[u - Vector3(0, 0.5, 0), Vector2(1, 1)], [-u - Vector3(0, 0.5, 0), Vector2(0, 1)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(coins[k][1])
			st.add_vertex(coins[k][0])
	return st.commit()


# ---------------------------------------------------------------- effets (étape 3)

func _effets() -> void:
	# Papillons dorés qui volent autour des ailes du monument.
	var papillon := ShaderMaterial.new()
	papillon.shader = load("res://shaders/papillon.gdshader")
	_particules(30, 14.0, _centre_monument, Vector3(24, 14, 4), _quad_maillage(0.5, papillon), Vector3.ZERO, 0.8)

	# Poussière d'or qui flotte dans la lumière.
	var etincelle := _mat_halo(Color(2.2, 1.6, 0.7))
	_particules(120, 9.0, Vector3(0, 3, -6), Vector3(36, 4, 36), _quad_maillage(0.07, etincelle), Vector3(0, 0.06, 0), 0.25)

	# Pétales de glycine qui tombent (PlaceEveil les lance au palier 3).
	petales = GPUParticles3D.new()
	petales.name = "Petales"
	petales.amount = 600
	petales.lifetime = 12.0
	petales.preprocess = 0.0
	petales.position = Vector3(0, 9, 4)
	petales.visibility_aabb = AABB(Vector3(-45, -12, -45), Vector3(90, 16, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(36, 2, 34)
	pm.gravity = Vector3(0.25, -0.45, 0.1)
	pm.direction = Vector3(1, 0, 0.3)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -120.0
	pm.angular_velocity_max = 120.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.hue_variation_min = -0.04
	pm.hue_variation_max = 0.04
	petales.process_material = pm
	var forme := GradientTexture2D.new()
	forme.fill = GradientTexture2D.FILL_RADIAL
	forme.fill_from = Vector2(0.5, 0.5)
	forme.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.7, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	forme.gradient = g
	var mp := StandardMaterial3D.new()
	mp.albedo_texture = forme
	mp.albedo_color = Color("dba8f0")
	mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mp.alpha_scissor_threshold = 0.5
	mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mp.cull_mode = BaseMaterial3D.CULL_DISABLED
	mp.vertex_color_use_as_albedo = true
	mp.backlight_enabled = true
	mp.backlight = Color(0.5, 0.3, 0.5)
	mp.roughness = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.15)
	q.material = mp
	petales.draw_pass_1 = q
	petales.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	petales.emitting = false
	add_child(petales)

	_jets()

	# Brume au pied des cascades.
	var brume := _mat_halo(Color(1, 0.92, 1, 0.2), false)
	for s in [-1.0, 1.0]:
		for z in [-6.0, -24.0, -14.0]:
			_particules(6, 3.5, Vector3(s * 44.5, 0.8, z), Vector3(2.5, 0.4, 2.5), _quad_maillage(4.0, brume), Vector3(0, 0.25, 0), 0.4)


## Jets de la fontaine : un jet central et huit jets en arc depuis la margelle (arrêtés au départ).
func _jets() -> void:
	var goutte := _mat_halo(Color(1.3, 1.4, 1.6, 0.75), false)
	goutte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var maillage := _quad_maillage(0.11, goutte)
	var central := _jet(maillage, 500, 1.35, FONTAINE + Vector3(0, _hauteur_jet, 0), Vector3.UP, 5.0, 5.8, 5.0)
	jets_fontaine.append(central)
	var r := DIAMETRE_FONTAINE * 0.44
	var hauteur := DIAMETRE_FONTAINE / 1.9 * 1.174 * 0.17
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := FONTAINE + Vector3(cos(a) * r, hauteur, sin(a) * r)
		var vers := (FONTAINE - p)
		vers.y = 0.0
		var dir := (vers.normalized() * 0.55 + Vector3.UP).normalized()
		jets_fontaine.append(_jet(maillage, 90, 1.0, p, dir, 4.6, 5.0, 3.0))


func _jet(maillage: Mesh, nombre: int, duree: float, pos: Vector3, dir: Vector3, v0: float, v1: float, ecart: float) -> GPUParticles3D:
	var j := GPUParticles3D.new()
	j.amount = nombre
	j.lifetime = duree
	j.position = pos
	j.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = ecart
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var courbe := Curve.new()
	courbe.add_point(Vector2(0, 0.6))
	courbe.add_point(Vector2(0.7, 1.0))
	courbe.add_point(Vector2(1, 0.4))
	var ct := CurveTexture.new()
	ct.curve = courbe
	pm.scale_curve = ct
	j.process_material = pm
	j.draw_pass_1 = maillage
	j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	j.emitting = false
	add_child(j)
	return j
