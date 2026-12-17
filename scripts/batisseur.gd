class_name Batisseur
extends Node3D
## Boîte à outils commune à tous les lieux construits par le code (Grande Place, passages, régions).
##
## - Matériaux par nom, selon l'étape : 1 = gris uni, 2 = textures, 3 = textures + lumières et effets.
## - Objets répétés regroupés en MultiMesh (« lots ») : un seul appel de dessin par forme et par matériau.
## - Collisions simples (boîtes, cylindres) dans un seul corps statique.
##
## Un lieu peut être construit hors de l'arbre de scène, dans un fil d'exécution séparé
## (chargement en arrière-plan) : rien ici ne dépend de l'arbre. Les positions sont en coordonnées
## monde, le nœud restant à l'origine (sauf la Grande Place, posée sur le terrain).

var etape := 3

## Essais sans fenêtre : Godot n'y garde pas les positions des MultiMesh, on les note à part (outils/voir_lieu.gd).
static var garder_lots := false
## Côté (m) des carrés dans lesquels les lots sont découpés, 0 = un seul lot pour tout. À régler pour ce qui
## s'étend loin (la ville, la promenade) : ce qui est derrière nous ou trop loin n'est alors pas dessiné.
var decoupe := 0.0

var _m := {}
var _gris: Material
var _lots := {}
var _corps: StaticBody3D
var _hasard := RandomNumberGenerator.new()

var _boite_unite := BoxMesh.new()
var _prisme_unite := PrismMesh.new()
var _sphere_unite := SphereMesh.new()
var _bille_unite := SphereMesh.new()      # très légère, pour les petites pièces posées par milliers
var _cyl_unite := CylinderMesh.new()
var _cone_unite := CylinderMesh.new()
var _cone4_unite := CylinderMesh.new()
var _grappe_unite := CylinderMesh.new()
var _quad_sol_unite := PlaneMesh.new()
var _bruit_couleur: NoiseTexture2D
var _bruit_relief: NoiseTexture2D
var _halo: GradientTexture2D

## Matériaux qui ne projettent pas d'ombre (eau, lumière, voiles).
const SANS_OMBRE := ["eau", "cascade", "rayon", "lumiere", "portail", "or_lumineux", "champignon",
		"verre_lanterne", "fenetre", "coeur_fleur"]


func _preparer(graine: int) -> void:
	_hasard.seed = graine
	_bille_unite.radius = 0.5
	_bille_unite.height = 1.0
	_bille_unite.radial_segments = 8
	_bille_unite.rings = 3
	_sphere_unite.radius = 0.5
	_sphere_unite.height = 1.0
	_sphere_unite.radial_segments = 12
	_sphere_unite.rings = 6
	_cyl_unite.top_radius = 0.5
	_cyl_unite.bottom_radius = 0.5
	_cyl_unite.height = 1.0
	_cyl_unite.radial_segments = 10
	_cone_unite.top_radius = 0.0
	_cone_unite.bottom_radius = 0.5
	_cone_unite.height = 1.0
	_cone_unite.radial_segments = 8
	_cone4_unite.top_radius = 0.0
	_cone4_unite.bottom_radius = 0.5
	_cone4_unite.height = 1.0
	_cone4_unite.radial_segments = 4
	_grappe_unite.top_radius = 0.5    # grappe de glycine : cône pointe en bas
	_grappe_unite.bottom_radius = 0.05
	_grappe_unite.height = 1.0
	_grappe_unite.radial_segments = 6
	# Pas de découpe dans la hauteur : même forme, trois fois moins de triangles.
	for c: CylinderMesh in [_cyl_unite, _cone_unite, _cone4_unite, _grappe_unite]:
		c.rings = 0
	_quad_sol_unite.size = Vector2.ONE

	_corps = StaticBody3D.new()
	_corps.name = "Collisions"
	add_child(_corps)

	_halo = GradientTexture2D.new()
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	var dg := Gradient.new()
	dg.set_color(0, Color(1, 1, 1, 1))
	dg.set_color(1, Color(1, 1, 1, 0))
	_halo.gradient = dg

	_creer_materiaux()


func _terminer() -> void:
	_construire_lots()
	# Les figurants (habitants, animaux) entrent en scène une fois entièrement réglés.
	# Hors de l'arbre (région construite en arrière-plan), leur modèle est préparé tout de suite, sur ce fil.
	for f: Figurant in _figurants:
		add_child(f)
		if not is_inside_tree():
			f.preparer()
	_figurants.clear()


## Coupe les ombres projetées de tout ce qui est sous `noeud` (décor lointain : les ombres coûtent cher
## et ne se voient pas de la place).
static func sans_ombres(noeud: Node) -> void:
	for n in noeud.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


var _figurants: Array[Figurant] = []
var _numero_figurant := 0


## Crée un habitant ou un animal (voir Figurant). Il est ajouté à la scène par _terminer().
## `relief` : il suit le relief du monde ; sinon il marche à la hauteur fixe `sol`.
func _figurant(modele: String, hauteur: float, genre: Figurant.Genre, pos: Vector3, relief := true, sol := 0.0) -> Figurant:
	var f := Figurant.new()
	_numero_figurant += 1
	f.name = "%s_%d" % [modele.get_file().get_basename(), _numero_figurant]
	f.modele = modele
	f.hauteur = hauteur
	f.genre = genre
	f.position = pos
	f.sol_relief = relief
	f.sol_fixe = sol
	_figurants.append(f)
	return f


## Hauteur du terrain sous (x, z), dans le repère du nœud.
func _sol(x: float, z: float) -> float:
	return Relief.hauteur(x + position.x, z + position.z) - position.y


# ---------------------------------------------------------------- matériaux

func _mat(nom: String) -> Material:
	return _m.get(nom, _gris)


func _creer_materiaux() -> void:
	if etape == 1:
		var clair := _uni(Color(0.80, 0.79, 0.82))
		var moyen := _uni(Color(0.62, 0.61, 0.65))
		var fonce := _uni(Color(0.40, 0.39, 0.43))
		_gris = moyen
		for nom in ["dalles", "paves", "marbre", "pierre", "crepi", "parchemin", "eau", "ruine", "lumiere"]:
			_m[nom] = clair
		for nom in ["fer", "or", "or_lumineux", "verre_lanterne", "fenetre", "portail", "verre_eteint",
				"champignon", "coeur_fleur", "oubli"]:
			_m[nom] = fonce
		var voile := _uni(Color(0.85, 0.85, 0.88, 0.35))
		voile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		voile.cull_mode = BaseMaterial3D.CULL_DISABLED
		_m["cascade"] = voile
		_m["rayon"] = voile
		_m["vitrail_aile"] = _vitrail(0, true)
		_m["rosace"] = _vitrail(1, true)
		_m["vitrail"] = _vitrail(2, true)
		return

	_bruit_couleur = NoiseTexture2D.new()
	_bruit_couleur.seamless = true
	_bruit_couleur.width = 512
	_bruit_couleur.height = 512
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.012
	bruit.fractal_octaves = 5
	_bruit_couleur.noise = bruit
	var degrade := Gradient.new()
	degrade.set_color(0, Color(0.80, 0.80, 0.80))
	degrade.set_color(1, Color(1, 1, 1))
	_bruit_couleur.color_ramp = degrade

	_bruit_relief = NoiseTexture2D.new()
	_bruit_relief.seamless = true
	_bruit_relief.width = 512
	_bruit_relief.height = 512
	_bruit_relief.as_normal_map = true
	_bruit_relief.bump_strength = 8.0
	var bruit_relief := FastNoiseLite.new()
	bruit_relief.frequency = 0.03
	bruit_relief.fractal_octaves = 4
	_bruit_relief.noise = bruit_relief

	var dalles := ShaderMaterial.new()
	dalles.shader = load("res://shaders/dalles.gdshader")
	dalles.set_shader_parameter("textures", false)   # la Grande Place y met ses textures de marbre
	_m["dalles"] = dalles
	var paves := ShaderMaterial.new()   # mêmes dalles, sans les incrustations d'or : routes et ponts
	paves.shader = dalles.shader
	paves.set_shader_parameter("textures", false)
	paves.set_shader_parameter("incrustations", false)
	paves.set_shader_parameter("taille_dalle", 1.0)
	paves.set_shader_parameter("couleur_a", Color("e4d8d0"))
	paves.set_shader_parameter("couleur_b", Color("c9b9b8"))
	_m["paves"] = paves

	# Cité
	_m["marbre"] = _pierre(Color("fff0dc"), 0.24, 0.32, 0.3)
	_m["pierre"] = _pierre(Color("e9d8c6"), 0.58, 0.62, 0.35)
	_m["pierre_sombre"] = _pierre(Color("493448"), 0.82, 0.58, 0.35)
	_m["roche"] = _pierre(Color("75645b"), 0.94, 1.15, 0.12)
	_m["toit"] = _pierre(Color("39243f"), 0.4, 0.48, 0.6)
	_m["tuiles"] = _pierre(Color("b2603d"), 0.75, 0.6, 0.6)
	_m["crepi"] = _pierre(Color("eedcc6"), 0.9, 0.4, 0.4)
	_m["bois"] = _pierre(Color("59301f"), 0.62, 0.72, 0.8)
	_m["ecorce"] = _pierre(Color("493426"), 0.96, 1.1, 0.6)
	_m["glycine"] = _pierre(Color("c28be8"), 0.84, 0.9, 0.9)
	_m["glycine_fonce"] = _pierre(Color("713cae"), 0.86, 0.95, 0.9)
	_m["fleurs"] = _pierre(Color("b27bda"), 0.9, 0.8, 1.2)
	_m["fleurs_roses"] = _pierre(Color("f39cc5"), 0.9, 0.8, 1.2)
	_m["feuillage"] = _pierre(Color("315b38"), 0.92, 0.95, 1.0)
	_m["cypres"] = _pierre(Color("203f2b"), 0.94, 1.0, 1.0)
	_m["parchemin"] = _pierre(Color("eadab2"), 0.9, 0.3, 0.5)
	_m["fer"] = _metal(Color("2c2430"), 0.7, 0.4)
	_m["or"] = _metal(Color("e9ad43"), 1.0, 0.19)
	_m["or_lumineux"] = _lumineux(Color("ffe0a0"), Color("ffad3d"), 4.6)
	_m["verre_lanterne"] = _lumineux(Color("fff0c8"), Color("ffc05a"), 4.0)
	_m["fenetre"] = _lumineux(Color("ffe2a8"), Color("ffae4a"), 2.0)

	# Forêt des Murmures
	_m["ecorce_claire"] = _pierre(Color("8b7563"), 0.95, 1.0, 0.5)
	_m["mousse"] = _pierre(Color("5f7f3c"), 0.95, 0.9, 0.8)
	_m["terre"] = _pierre(Color("8c6f52"), 0.95, 0.9, 0.7)
	_m["feuillage_or"] = _pierre(Color("b0a64c"), 0.85, 0.8, 0.9)
	_m["feuillage_clair"] = _pierre(Color("6f9a4c"), 0.85, 0.8, 0.9)
	_m["fougere"] = _pierre(Color("4f8038"), 0.9, 0.6, 1.5)
	_m["jonc"] = _pierre(Color("7b8f43"), 0.9, 0.4, 1.0)
	_m["nenuphar"] = _pierre(Color("4f8f4a"), 0.55, 0.4, 2.0)
	_m["champignon"] = _lumineux(Color("c9ecff"), Color("6fd6ff"), 2.2)
	_m["verre_eteint"] = _lumineux(Color("9c97b0"), Color("5d4f80"), 0.4)

	# Jardins du Crépuscule et escalier de lumière
	_m["ruine"] = _pierre(Color("e4d2b6"), 0.8, 0.8, 0.35)
	_m["ruine_sombre"] = _pierre(Color("9d8b7e"), 0.9, 0.9, 0.35)
	_m["tige"] = _pierre(Color("4f8a44"), 0.8, 0.5, 1.0)
	_m["haie"] = _pierre(Color("3f6b3e"), 0.95, 0.8, 1.2)
	_m["petale_rose"] = _pierre(Color("ff8fc8"), 0.6, 0.3, 1.0)
	_m["petale_orange"] = _pierre(Color("ffb36b"), 0.6, 0.3, 1.0)
	_m["petale_violet"] = _pierre(Color("c48bff"), 0.6, 0.3, 1.0)
	_m["petale_fane"] = _pierre(Color("8f8790"), 0.95, 0.6, 1.0)
	_m["coeur_fleur"] = _lumineux(Color("ffd66b"), Color("ffb13b"), 1.4)
	_m["oubli"] = _lumineux(Color("2f2a3a"), Color("4b3a6e"), 0.8)
	_m["lumiere"] = _lumineux(Color("fff1cc"), Color("ffc96b"), 2.6)

	var eau := ShaderMaterial.new()
	eau.shader = load("res://shaders/eau.gdshader")
	_m["eau"] = eau
	var cascade := ShaderMaterial.new()
	cascade.shader = load("res://shaders/cascade.gdshader")
	_m["cascade"] = cascade
	var portail := ShaderMaterial.new()
	portail.shader = load("res://shaders/portail.gdshader")
	_m["portail"] = portail
	_m["vitrail_aile"] = _vitrail(0, false)
	_m["rosace"] = _vitrail(1, false)
	_m["vitrail"] = _vitrail(2, false)

	# Rayon de soleil à travers les arbres : voile additif qui s'efface vers le bas.
	var fondu := GradientTexture2D.new()
	fondu.fill_from = Vector2(0.5, 0.0)
	fondu.fill_to = Vector2(0.5, 1.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.25, Color(1, 1, 1, 1.0))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
	fondu.gradient = g
	var rayon := StandardMaterial3D.new()
	rayon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rayon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rayon.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rayon.cull_mode = BaseMaterial3D.CULL_DISABLED
	rayon.albedo_texture = fondu
	rayon.albedo_color = Color(1.0, 0.82, 0.5, 0.16)
	_m["rayon"] = rayon

	_gris = _pierre(Color("9a8f98"), 0.9, 0.5, 0.5)


func _uni(couleur: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = 0.9
	return m


## Pierre, bois, feuillage… : couleur + bruit de teinte + relief, projetés en coordonnées monde (triplanaire)
## pour que la texture garde la même échelle quelle que soit la taille de l'objet.
func _pierre(couleur: Color, rugosite: float, relief: float, echelle: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.albedo_texture = _bruit_couleur
	m.roughness = rugosite
	m.normal_enabled = true
	m.normal_texture = _bruit_relief
	m.normal_scale = relief
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * echelle
	return m


func _metal(couleur: Color, metal: float, rugosite: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.metallic = metal
	m.roughness = rugosite
	return m


func _lumineux(couleur: Color, lueur: Color, energie: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.emission_enabled = true
	m.emission = lueur
	m.emission_energy_multiplier = energie
	return m


func _vitrail(mode: int, gris: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vitrail.gdshader")
	m.set_shader_parameter("mode", mode)
	if mode == 1:
		m.set_shader_parameter("cellules", 14.0)
	if mode == 2:
		m.set_shader_parameter("cellules", 6.0)
	if gris:
		for nom in ["c_centre", "c_milieu", "c_bord", "c_rose"]:
			m.set_shader_parameter(nom, Color(0.7, 0.7, 0.72))
		m.set_shader_parameter("plomb", Color(0.45, 0.45, 0.48))
		m.set_shader_parameter("energie", 0.0)
	return m


## Matériau de particule : petit halo lumineux (additif) ou voile doux.
func _mat_halo(couleur: Color, additif := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additif:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _halo
	m.albedo_color = couleur
	return m


func _mat_papillon(couleur: Color, energie: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/papillon.gdshader")
	m.set_shader_parameter("couleur", couleur)
	m.set_shader_parameter("energie", energie)
	return m


# ---------------------------------------------------------------- outils de construction

## Transformation : position, taille, rotation (base).
func _t(pos: Vector3, taille: Vector3, base := Basis()) -> Transform3D:
	return Transform3D(base * Basis.from_scale(taille), pos)


func _ry(angle: float) -> Basis:
	return Basis(Vector3.UP, angle)


## Base qui oriente l'axe Y local selon `axe` (pour les troncs, tiges, branches).
func _selon(axe: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, axe.normalized()))


## Ajoute un objet à un lot (MultiMesh construit à la fin).
func _lot(maillage: Mesh, materiau: String, t: Transform3D) -> void:
	var cle := "%d:%s" % [maillage.get_instance_id(), materiau]
	if decoupe > 0.0:
		cle += ":%d:%d" % [floori(t.origin.x / decoupe), floori(t.origin.z / decoupe)]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": materiau, "t": []}
	_lots[cle]["t"].append(t)


func _construire_lots() -> void:
	for cle in _lots:
		var lot: Dictionary = _lots[cle]
		var liste: Array = lot["t"]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var couleurs: Array = lot.get("c", [])
		multi.use_colors = not couleurs.is_empty()
		multi.mesh = lot["maillage"]
		multi.instance_count = liste.size()
		for i in liste.size():
			multi.set_instance_transform(i, liste[i])
			if multi.use_colors:
				multi.set_instance_color(i, couleurs[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		if garder_lots:
			instance.set_meta("lots", [liste, couleurs])
		if lot["materiau"] != "":    # "" = modèle du kit, qui garde ses propres matériaux
			instance.material_override = _mat(lot["materiau"])
		if lot["materiau"] in SANS_OMBRE or lot.get("sans_ombre", false):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Étendue du lot et taille de sa plus grande pièce : elles règlent sa distance d'affichage (voir Portee).
		var mesure := Portee.mesurer(lot["maillage"], liste)
		instance.set_meta("boite", mesure[0])
		instance.set_meta("taille_lot", mesure[1])
		if lot.get("fin", 0.0) > 0.0:
			instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			Portee.regler(instance, lot["fin"], (mesure[0] as AABB).size.length() * 0.5, Portee.Mode.JUSQUA, lot["fin"] * 0.15)
		add_child(instance)
	_lots.clear()


# ---------------------------------------------------------------- kit nature (modèles libres)

## Modèles du « Stylized Nature MegaKit » (Quaternius, CC0), préparés par outils/importer_modeles_libres.gd.
const KIT := "res://modeles/nature_kit/"
const KIT_ARBRES := ["arbre_1", "arbre_2", "arbre_3", "arbre_4", "arbre_5"]
const KIT_TORDUS := ["arbre_tordu_1", "arbre_tordu_2", "arbre_tordu_3", "arbre_tordu_4", "arbre_tordu_5"]
const KIT_PINS := ["pin_1", "pin_2", "pin_3", "pin_4", "pin_5"]
const KIT_MORTS := ["arbre_mort_1", "arbre_mort_2", "arbre_mort_3", "arbre_mort_4", "arbre_mort_5"]
const KIT_HERBES := ["herbe", "herbe_fine_1", "herbe_fine_2", "herbe_haute", "trefle_1", "trefle_2"]
const KIT_ROCHERS := ["rocher_1", "rocher_2", "rocher_3"]
const PAQUET := 64.0      # taille des paquets (m) : chaque paquet est coupé hors champ séparément
## Clarté moyenne (linéaire) des textures de feuillage passées en gris : 0,8 en sRVB.
const GRIS_FEUILLAGE := 0.6038


static func kit_present() -> bool:
	return ResourceLoader.exists(KIT + "arbre_1.res")


## Pose un modèle du kit : `hauteur` = hauteur voulue en mètres (0 = taille d'origine × `echelle`).
## `fin` = distance au-delà de laquelle il n'est plus dessiné (herbes, petites plantes), 0 = toujours.
## `teinte` colore le feuillage (feuilles dorées, cerisiers roses…) sans toucher au tronc.
## Renvoie l'échelle appliquée (0 si le modèle manque).
func _nature(nom: String, pied: Vector3, hauteur := 0.0, angle := 0.0, fin := 0.0, teinte := Color.WHITE,
		echelle := 1.0, ombre := true) -> float:
	var m := maillage_modele(KIT + nom + ".res")
	if m == null:
		return 0.0
	var s := echelle if hauteur <= 0.0 else hauteur / maxf(m.get_aabb().size.y, 0.01)
	var cellule := Vector2i(floori((pied.x + position.x) / PAQUET), floori((pied.z + position.z) / PAQUET))
	var cle := "kit:%d:%s:%d" % [m.get_instance_id(), cellule, int(fin)]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": m, "materiau": "", "t": [], "c": [], "fin": fin, "sans_ombre": not ombre}
	_lots[cle]["t"].append(Transform3D(_ry(angle).scaled(Vector3.ONE * s), pied))
	# Couleur de l'instance : seul le feuillage l'utilise (texture en gris, voir outils/importer_modeles_libres.gd).
	# `teinte` = couleur moyenne voulue pour les feuilles (sRVB) ; blanc = couleur naturelle du modèle.
	var c: Color = m.get_meta("feuillage", Color.WHITE) if teinte == Color.WHITE else teinte
	_lots[cle]["c"].append(c.srgb_to_linear() / GRIS_FEUILLAGE if c != Color.WHITE else Color.WHITE)
	return s


## Arbre du kit avec son tronc solide. `famille` = KIT_ARBRES, KIT_TORDUS, KIT_PINS ou KIT_MORTS.
func _arbre_kit(famille: Array, pied: Vector3, hauteur: float, teinte := Color.WHITE) -> void:
	var nom: String = famille[_hasard.randi() % famille.size()]
	var s := _nature(nom, pied - Vector3(0, 0.15, 0), hauteur, _hasard.randf() * TAU, 0.0, teinte)
	if s <= 0.0:
		return
	var tronc := CylinderShape3D.new()
	tronc.radius = clampf(hauteur * (0.045 if famille == KIT_TORDUS else 0.03), 0.3, 1.6)
	tronc.height = 5.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 2.5, 0)))


func _solide(forme: Shape3D, t: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = forme
	c.transform = t
	_corps.add_child(c)


func _boite_solide(taille: Vector3, t: Transform3D) -> void:
	var forme := BoxShape3D.new()
	forme.size = taille
	_solide(forme, t)


func _bloc(taille: Vector3, pos: Vector3, mat: String, solide := true, base := Basis()) -> void:
	_lot(_boite_unite, mat, _t(pos, taille, base))
	if solide:
		_boite_solide(taille, Transform3D(base, pos))


func _prisme(taille: Vector3, pos: Vector3, mat: String, base := Basis()) -> void:
	_lot(_prisme_unite, mat, _t(pos, taille, base))


func _boule(taille: Vector3, pos: Vector3, mat: String, base := Basis()) -> void:
	_lot(_sphere_unite, mat, _t(pos, taille, base))


func _cone(taille: Vector3, pos: Vector3, mat: String, quatre_faces := false, base := Basis()) -> void:
	_lot(_cone4_unite if quatre_faces else _cone_unite, mat, _t(pos, taille, base))


func _colonne(diametre: float, hauteur: float, pos: Vector3, mat: String, solide := false) -> void:
	_lot(_cyl_unite, mat, _t(pos, Vector3(diametre, hauteur, diametre)))
	if solide:
		var forme := CylinderShape3D.new()
		forme.radius = diametre * 0.5
		forme.height = hauteur
		_solide(forme, Transform3D(Basis(), pos))


## Cylindre de a à b (tronc, branche, tige).
func _segment(a: Vector3, b: Vector3, diametre: float, mat: String) -> void:
	_lot(_cyl_unite, mat, _t((a + b) * 0.5, Vector3(diametre, a.distance_to(b), diametre), _selon(b - a)))


## Objet unique (maillage particulier) : MeshInstance3D classique.
func _objet(maillage: Mesh, mat: String, t: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = maillage
	mi.material_override = _mat(mat)
	mi.transform = t
	if mat in SANS_OMBRE:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cylindre(haut: float, bas: float, hauteur: float, segments: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = haut
	c.bottom_radius = bas
	c.height = hauteur
	c.radial_segments = segments
	return c


func _tore(interieur: float, exterieur: float, pos: Vector3, mat: String, base := Basis()) -> void:
	var tore := TorusMesh.new()
	tore.inner_radius = interieur
	tore.outer_radius = exterieur
	tore.rings = 48
	tore.ring_segments = 10
	_objet(tore, mat, Transform3D(base, pos))


func _disque_eau(rayon: float, pos: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon
	c.height = 0.04
	c.radial_segments = 40
	_objet(c, "eau", Transform3D(Basis(), pos))


## Bande d'eau horizontale de a à b (rivière, ruisseau, canal).
func _bande_eau(a: Vector3, b: Vector3, largeur: float) -> void:
	var d := b - a
	var base := Basis.looking_at(Vector3(d.x, 0, d.z).normalized(), Vector3.UP)
	_lot(_quad_sol_unite, "eau", _t((a + b) * 0.5, Vector3(largeur, 1, d.length() + 1.0), base))


func _quad(taille: Vector2, mat: String, t: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = taille
	return _objet(q, mat, t, parent)


func _lumiere(pos: Vector3, couleur: Color, energie: float, portee: float) -> void:
	if etape < 3:
		return
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = energie
	l.omni_range = portee
	l.omni_attenuation = 1.4
	l.position = pos
	# Une lanterne lointaine n'éclaire plus rien de visible.
	l.distance_fade_enabled = true
	l.distance_fade_begin = portee * 2.0 + 30.0
	l.distance_fade_length = 15.0
	add_child(l)


# ---------------------------------------------------------------- modèles 3D importés

static var _cache_modeles := {}
static var _verrou := Mutex.new()


## Maillage d'un modèle (.glb importé ou .res), chargé une seule fois. null si le fichier manque.
static func maillage_modele(chemin: String, index := 0) -> Mesh:
	var cle := "%s#%d" % [chemin, index]
	_verrou.lock()
	var m: Mesh = _cache_modeles.get(cle)
	_verrou.unlock()
	if m:
		return m
	if not ResourceLoader.exists(chemin):
		return null
	var res := load(chemin)
	if res is Mesh:
		m = res
	elif res is PackedScene:
		var scene := (res as PackedScene).instantiate()
		var liste := scene.find_children("*", "MeshInstance3D", true, false)
		if index < liste.size():
			m = (liste[index] as MeshInstance3D).mesh
		scene.free()
	_verrou.lock()
	_cache_modeles[cle] = m
	_verrou.unlock()
	return m


static func modele_existe(chemin: String) -> bool:
	return ResourceLoader.exists(chemin)


## Pose un modèle importé : `base` = rotation et échelle, `pied` = point du sol sous le centre du modèle.
## Si `loin` est donné, une version légère prend le relais au-delà de `distance` mètres.
## `teinte` colore le modèle (pour varier les maisons). Renvoie la version proche, ou null.
func _modele(chemin: String, base: Basis, pied: Vector3, loin := "", distance := 0.0,
		teinte := Color.WHITE, index := 0) -> MeshInstance3D:
	var m := maillage_modele(chemin, index)
	if m == null:
		return null
	var boite := m.get_aabb()
	var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
	var t := Transform3D(base, pied - base * decal)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = t
	if etape == 1:
		mi.material_override = _gris
	elif teinte != Color.WHITE:
		mi.material_override = _teinter(m, teinte)
	add_child(mi)
	if loin != "" and distance > 0.0:
		var ml := maillage_modele(loin)
		if ml:
			Portee.regler(mi, distance, 0.0, Portee.Mode.JUSQUA, 4.0)
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			var lo := MeshInstance3D.new()
			lo.mesh = ml
			# La version « grappe » est centrée comme l'original : même transformation.
			lo.transform = t
			Portee.regler(lo, distance, 0.0, Portee.Mode.A_PARTIR, 4.0)
			if etape == 1:
				lo.material_override = _gris
			elif teinte != Color.WHITE and not loin.ends_with(".res"):
				lo.material_override = _teinter(ml, teinte)   # version légère texturée
			elif teinte != Color.WHITE:
				var mat := StandardMaterial3D.new()
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = true
				mat.albedo_color = teinte
				mat.roughness = 0.9
				lo.material_override = mat
			add_child(lo)
	return mi


static var _teintes := {}
func _teinter(m: Mesh, teinte: Color) -> Material:
	var cle := "%d:%s" % [m.get_instance_id(), teinte.to_html()]
	_verrou.lock()
	var mat: Material = _teintes.get(cle)
	_verrou.unlock()
	if mat:
		return mat
	var origine := m.surface_get_material(0)
	if origine is BaseMaterial3D:
		mat = origine.duplicate()
		(mat as BaseMaterial3D).albedo_color = (origine as BaseMaterial3D).albedo_color * teinte
	else:
		mat = origine
	_verrou.lock()
	_teintes[cle] = mat
	_verrou.unlock()
	return mat


func _etiquette(texte: String, pos: Vector3, taille := 64) -> void:
	var l := Label3D.new()
	l.text = texte
	l.font_size = taille
	l.outline_size = 12
	l.modulate = Color("fff3d6")
	l.outline_modulate = Color("2a1844")
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	add_child(l)


# ---------------------------------------------------------------- éléments communs

## Balustrade de a à b (a et b au niveau du sol de la balustrade) : socle, balustres, main courante,
## piédestaux réguliers, et une collision pour ne pas tomber.
func _balustrade(a: Vector3, b: Vector3, mat := "marbre") -> void:
	var dir := b - a
	var longueur := dir.length()
	var base := Basis.looking_at(dir.normalized(), Vector3.UP)
	var milieu := (a + b) * 0.5
	_bloc(Vector3(0.38, 0.2, longueur), milieu + Vector3(0, 0.1, 0), mat, false, base)
	_bloc(Vector3(0.32, 0.12, longueur), milieu + Vector3(0, 1.0, 0), mat, false, base)
	var n := int(longueur / 0.34)
	for i in n:
		var p := a + dir * ((i + 0.5) / n)
		_colonne(0.16, 0.74, p + Vector3(0, 0.57, 0), mat)
		_lot(_bille_unite, mat, _t(p + Vector3(0, 0.5, 0), Vector3(0.22, 0.2, 0.22)))
	var piliers := maxi(1, int(longueur / 6.0))
	for i in piliers + 1:
		var p := a + dir * (float(i) / piliers)
		_bloc(Vector3(0.55, 1.2, 0.55), p + Vector3(0, 0.6, 0), mat, false)
		_bloc(Vector3(0.7, 0.12, 0.7), p + Vector3(0, 1.26, 0), "pierre", false)
	_boite_solide(Vector3(0.45, 1.3, longueur), Transform3D(base, milieu + Vector3(0, 0.65, 0)))


func _lanterne(p: Vector3, verre := "verre_lanterne") -> void:
	_bloc(Vector3(0.45, 0.5, 0.45), p + Vector3(0, 0.25, 0), "fer", false)
	_colonne(0.16, 3.4, p + Vector3(0, 2.0, 0), "fer")
	_bloc(Vector3(0.5, 0.06, 0.5), p + Vector3(0, 3.66, 0), "or", false)
	_bloc(Vector3(0.4, 0.55, 0.4), p + Vector3(0, 3.95, 0), verre, false)
	_cone(Vector3(0.7, 0.45, 0.7), p + Vector3(0, 4.45, 0), "fer", true, _ry(PI * 0.25))
	_boule(Vector3(0.16, 0.16, 0.16), p + Vector3(0, 4.74, 0), "or")
	var forme := CylinderShape3D.new()
	forme.radius = 0.25
	forme.height = 4.0
	_solide(forme, Transform3D(Basis(), p + Vector3(0, 2.0, 0)))


## Glycine : tronc noueux, couronne de fleurs mauves et longues grappes pendantes.
func _glycine(pied: Vector3) -> void:
	var points := [pied]
	var p := pied
	for etage in [Vector3(0.5, 1.7, 0.5), Vector3(1.0, 1.5, 1.0), Vector3(1.2, 1.1, 1.2)]:
		p = p + Vector3(_hasard.randf_range(-etage.x, etage.x), etage.y, _hasard.randf_range(-etage.z, etage.z))
		points.append(p)
	var rayons := [0.42, 0.32, 0.24]
	for i in 3:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_segment(a - (b - a).normalized() * 0.1, b + (b - a).normalized() * 0.1, rayons[i] * 2, "ecorce")
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.45
	tronc.height = 3.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 1.5, 0)))

	var centre: Vector3 = points[3] + Vector3(0, 0.5, 0)
	for i in 8:
		var d := Vector3(_hasard.randf_range(-2.4, 2.4), _hasard.randf_range(-0.5, 0.8), _hasard.randf_range(-2.4, 2.4))
		var t := _hasard.randf_range(1.8, 2.8)
		_boule(Vector3(t, t * 0.65, t), centre + d, "glycine" if i % 3 else "glycine_fonce")
		_boule(Vector3(t * 0.7, t * 0.45, t * 0.7), centre + d + Vector3(0, 0.5, 0), "feuillage")
	for i in 30:
		var a := _hasard.randf() * TAU
		var r := sqrt(_hasard.randf()) * 3.0
		var longueur := _hasard.randf_range(0.9, 2.0)
		var haut := centre + Vector3(cos(a) * r, -0.5 - _hasard.randf() * 0.4, sin(a) * r)
		var mat := "glycine" if i % 3 == 0 else ("glycine_fonce" if i % 3 == 1 else "fleurs")
		_lot(_grappe_unite, mat, _t(haut - Vector3(0, longueur * 0.5, 0), Vector3(0.42, longueur, 0.42)))


func _cypres(pied: Vector3, hauteur: float) -> void:
	_colonne(0.3, 0.8, pied + Vector3(0, 0.4, 0), "ecorce")
	_cone(Vector3(1.6, hauteur, 1.6), pied + Vector3(0, 0.5 + hauteur * 0.5, 0), "cypres")


func _massif(p: Vector3) -> void:
	_boule(Vector3(1.5, 0.9, 1.1), p + Vector3(0, 0.38, 0), "feuillage")
	for i in 4:
		var d := Vector3(_hasard.randf_range(-0.6, 0.6), 0, _hasard.randf_range(-0.4, 0.4))
		_boule(Vector3.ONE * _hasard.randf_range(0.28, 0.42), p + d + Vector3(0, 0.82, 0), "fleurs_roses" if i % 2 else "fleurs")


const CERISIER := "res://modeles/nature/cerisier.res"
const CERISIER_LOIN := "res://modeles/nature/cerisier_loin.res"
const BANC := "res://modeles/ville/banc.glb"


## Cerisier en fleurs (modèle importé, version légère au loin), ou glycine si le modèle manque.
func _cerisier(pied: Vector3, taille: float) -> void:
	var m := maillage_modele(CERISIER)
	if m:
		var s := 7.5 * taille / m.get_aabb().size.y
		_modele(CERISIER, _ry(_hasard.randf() * TAU).scaled(Vector3.ONE * s), pied, CERISIER_LOIN, 90.0)
	else:
		_glycine(pied)
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.4
	tronc.height = 3.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 1.5, 0)))


const CHENE := "res://modeles/nature/chene.res"
const CHENE_LOIN := "res://modeles/nature/chene_loin.res"


func _chene(pied: Vector3, taille: float) -> void:
	var m := maillage_modele(CHENE)
	if m:
		var s := 9.0 * taille / m.get_aabb().size.y
		_modele(CHENE, _ry(_hasard.randf() * TAU).scaled(Vector3.ONE * s), pied, CHENE_LOIN, 90.0)
	else:
		_cypres(pied, 7.0)
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.5
	tronc.height = 3.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 1.5, 0)))


## Banc : `base` tourne le banc, qui regarde vers +Z de `base`.
func _banc(pied: Vector3, base: Basis) -> void:
	var m := maillage_modele(BANC)
	if m:
		var s := 2.2 / m.get_aabb().size.x
		_modele(BANC, base * Basis.from_scale(Vector3.ONE * s), pied)
	else:
		_bloc(Vector3(2.4, 0.12, 0.6), pied + Vector3(0, 0.46, 0), "bois", false, base)
		_bloc(Vector3(2.4, 0.5, 0.1), pied + base * Vector3(0, 0.78, -0.28), "bois", false, base)
	_boite_solide(Vector3(2.2, 0.9, 0.7), Transform3D(base, pied + Vector3(0, 0.45, 0)))


# ---------------------------------------------------------------- particules

func _quad_maillage(taille: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(taille, taille)
	q.material = mat
	return q


func _particules(nombre: int, duree: float, centre: Vector3, etendue: Vector3, maillage: Mesh,
		gravite: Vector3, vitesse: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = nombre
	p.lifetime = duree
	p.preprocess = duree
	p.position = centre
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = etendue
	p.mesh = maillage
	p.gravity = gravite
	p.direction = Vector3(1, 0.2, 0)
	p.spread = 180.0
	p.initial_velocity_min = vitesse * 0.4
	p.initial_velocity_max = vitesse
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
