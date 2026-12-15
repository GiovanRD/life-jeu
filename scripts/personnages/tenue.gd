class_name Tenue
extends Node
## Fait briller la tenue d'un personnage : or métallique, satin et velours, gemmes, paillettes, léger liseré,
## et coutures néon aux couleurs de la Grande Roue et du Casino le long des galons et des broderies.
## Le matériau du modèle est remplacé par shaders/personnages/tenue.gdshader, qui relit les mêmes textures et
## un masque (modeles/personnages/tenues/<id>_masque.png, fait par outils/preparer_tenues.py). La peau, le
## visage et les cheveux sont hors du masque : ils sortent du shader tels qu'ils sont dans le modèle.
##
## Aucun passage de rendu ni lumière en plus. Tous les exemplaires d'un personnage partagent un matériau, libéré
## quand le dernier disparaît. Ce nœud ne fait que suivre la qualité graphique.

const SHADER := "res://shaders/personnages/tenue.gdshader"
const MASQUE := "res://modeles/personnages/tenues/%s_masque.png"
const COUTURES := "res://modeles/personnages/tenues/%s_coutures.png"
## Quantité de paillettes selon la qualité : bas, moyen, haut, ultra.
const PAILLETTES: Array[float] = [0.0, 0.7, 1.0, 1.0]
## La patte de chacun (voir les réglages du même nom dans le shader).
const REGLAGES := {
	# Officier : velours de laine vert, or ancien, cuir ciré. Le plus discret.
	"yuston": {
		"or_teinte": Color("f0c27a"), "or_plein": 0.13, "or_rugosite": 0.34,
		"reflet": Color("5f9c7c"), "reflet_force": 0.22, "tissu_gain": 1.2, "tissu_rugosite": 0.58, "clair_rugosite": 0.55,
		"paillette_teinte": Color("ffe6b0"), "paillettes": 0.55, "lisere_force": 0.05, "feu_gemme": 1.6,
		"neon_a": Color("ff8a2e"), "neon_b": Color("b45cff"), "neon": 2.8,
	},
	# Souveraine d'émeraude : satin sombre, soie crème nacrée, or rose.
	"niham": {
		"or_teinte": Color("ffc98a"), "or_plein": 0.17, "or_rugosite": 0.28, "tissu_lustre": 0.3,
		"reflet": Color("4fb38c"), "reflet_force": 0.24, "tissu_gain": 1.25, "tissu_rugosite": 0.42, "clair_rugosite": 0.4,
		"paillette_teinte": Color("fff0d8"), "paillettes": 1.0, "lisere_force": 0.06, "feu_gemme": 1.8,
		"neon_a": Color("ff5cc4"), "neon_b": Color("ffa04e"), "neon": 3.0,
	},
	# Souverain doré : velours profond et or franc.
	"seigneur": {
		"or_teinte": Color("ffc24d"), "or_plein": 0.085, "or_rugosite": 0.27,
		"reflet": Color("2fa566"), "reflet_force": 0.2, "tissu_gain": 1.5, "tissu_rugosite": 0.56, "clair_rugosite": 0.5, "tissu_lustre": 0.2,
		"paillette_teinte": Color("ffe9a8"), "paillettes": 0.85, "lisere_force": 0.06, "feu_gemme": 1.8,
		"neon_a": Color("ff9a2e"), "neon_b": Color("8a40ff"), "neon": 3.2,
	},
	# Dame aux chandelles : velours noir, or jaune éclatant, perles.
	"miss_tea": {
		"or_teinte": Color("ffb52e"), "or_plein": 0.2, "or_rugosite": 0.25, "tissu_lustre": 0.24,
		"reflet": Color("b5772e"), "reflet_force": 0.16, "tissu_gain": 1.2, "tissu_rugosite": 0.46, "clair_rugosite": 0.36,
		"paillette_teinte": Color("ffdf9a"), "paillettes": 1.0, "lisere_force": 0.06, "feu_gemme": 0.5,
		"neon_a": Color("ff8a1e"), "neon_b": Color("ff40b4"), "neon": 2.8,
	},
}

static var _partages := {}      # id -> WeakRef du matériau en service

var _materiau: ShaderMaterial
var _paillettes := 1.0
var _niveau := -1


## Habille le personnage `p`. Sans masque ou sans matériau connu, il garde celui de son modèle.
static func installer(p: Node3D, id: String) -> Tenue:
	if not REGLAGES.has(id) or not ResourceLoader.exists(MASQUE % id):
		return null
	var maillages := p.find_children("*", "MeshInstance3D", true, false)
	if maillages.is_empty():
		return null
	var m := _materiau_de(id, maillages[0] as MeshInstance3D)
	if m == null:
		return null
	for maillage: MeshInstance3D in maillages:
		for s in maillage.mesh.get_surface_count():
			maillage.set_surface_override_material(s, m)
	var t := Tenue.new()
	t.name = "Tenue"
	t.process_mode = Node.PROCESS_MODE_ALWAYS      # la qualité se change dans le menu pause
	t._materiau = m
	t._paillettes = REGLAGES[id]["paillettes"]
	t._suivre_qualite()
	p.add_child(t)
	return t


static func _materiau_de(id: String, maillage: MeshInstance3D) -> ShaderMaterial:
	var partage: ShaderMaterial = null
	if _partages.has(id):
		partage = (_partages[id] as WeakRef).get_ref() as ShaderMaterial
	if partage:
		return partage
	var origine := maillage.mesh.surface_get_material(0) as BaseMaterial3D
	if origine == null or origine.albedo_texture == null or origine.metallic_texture == null or origine.normal_texture == null:
		return null
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("couleur", origine.albedo_texture)
	m.set_shader_parameter("matiere", origine.metallic_texture)
	m.set_shader_parameter("relief", origine.normal_texture)
	m.set_shader_parameter("masque", load(MASQUE % id))
	if ResourceLoader.exists(COUTURES % id):
		m.set_shader_parameter("coutures", load(COUTURES % id))
	m.set_shader_parameter("metal", origine.metallic)
	m.set_shader_parameter("rugosite", origine.roughness)
	m.set_shader_parameter("force_relief", origine.normal_scale)
	for nom: String in REGLAGES[id]:
		m.set_shader_parameter(nom, REGLAGES[id][nom])
	_partages[id] = weakref(m)
	return m


func _process(_delta: float) -> void:
	if Portee.niveau != _niveau:
		_suivre_qualite()


func _suivre_qualite() -> void:
	_niveau = Portee.niveau
	_materiau.set_shader_parameter("paillettes", _paillettes * PAILLETTES[clampi(_niveau, 0, PAILLETTES.size() - 1)])
