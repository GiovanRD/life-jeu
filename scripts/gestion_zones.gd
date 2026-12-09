class_name GestionZones
extends Node3D
## Charge et décharge les régions autour du joueur, pour que l'iPhone n'ait jamais tout le monde en mémoire.
##
## Principe de la fiche projet : « On ne charge jamais une nouvelle carte : chaque région s'atteint par un
## passage qui est un petit moment à vivre. » Donc pas d'écran de chargement : la région se construit en
## arrière-plan (sur un autre cœur du processeur) pendant qu'on traverse le passage, et elle est retirée
## quand on s'en éloigne.
##
##   charge   : distance au centre de la région à partir de laquelle on commence à la construire
##              (avant d'entrer sur le pont / dans l'escalier) ;
##   requis   : distance à laquelle elle doit être prête (au bout du passage). Si le téléphone est lent et
##              qu'elle ne l'est pas encore, un voile de brume dorée couvre l'écran quelques instants :
##              c'est la seule « transition de chargement », et elle ne doit apparaître que rarement ;
##   decharge : distance à partir de laquelle on la retire (plus grande que « charge », pour ne pas
##              charger et décharger en boucle quand on fait des allers-retours).
##
## La Cité (grande place) reste en mémoire, mais n'est plus dessinée quand on est loin.

signal region_changee(nom: String)

enum Etat { VIDE, EN_COURS, PRETE }

const CITE := "Cité de la Chrysalide"

var joueur: Node3D
var etape := 3
var environnement: Environment
var cite: Node3D

var _zones: Array[Dictionary] = []
var _region := ""
var _attente := false
var _voile: ColorRect
var _texte_voile: Label
var _titre: Label
var _brume_cite: Color
var _densite_cite := 0.0


func _ready() -> void:
	_zones = [
		{"nom": "Forêt des Murmures", "classe": ZoneForet, "centre": Relief.FORET,
			"rayon": Relief.FORET_RAYON + 20.0, "charge": 440.0, "requis": 305.0, "decharge": 520.0,
			"brume": Color("e9c47e"), "densite": 0.0055},
		{"nom": "Jardins du Crépuscule", "classe": ZoneJardins, "centre": Relief.JARDINS,
			"rayon": Relief.JARDINS_RAYON + 20.0, "charge": 400.0, "requis": 172.0, "decharge": 470.0,
			"brume": Color("f2a3b6"), "densite": 0.0035},
	]
	for z in _zones:
		z["etat"] = Etat.VIDE
		z["noeud"] = null
		z["tache"] = -1
	if environnement:
		_brume_cite = environnement.fog_light_color
		_densite_cite = environnement.fog_density
	_creer_interface()


func _process(delta: float) -> void:
	if joueur == null:
		return
	var p := Vector2(joueur.global_position.x, joueur.global_position.z)
	var attendre := false
	var region := CITE if p.length() < 170.0 else ""
	var brume := _brume_cite
	var densite := _densite_cite

	for z in _zones:
		var d := p.distance_to(z["centre"])
		match z["etat"]:
			Etat.VIDE:
				if d < z["charge"]:
					_lancer(z)
			Etat.PRETE:
				if d > z["decharge"]:
					(z["noeud"] as Node).queue_free()
					print("Région déchargée : ", z["nom"])
					z["noeud"] = null
					z["etat"] = Etat.VIDE
		if z["etat"] == Etat.EN_COURS and d < z["requis"]:
			attendre = true
		if d < z["rayon"]:
			region = z["nom"]
			var k := 1.0 - smoothstep(z["rayon"] - 60.0, z["rayon"], d)
			brume = brume.lerp(z["brume"], k)
			densite = lerpf(densite, z["densite"], k)

	_mettre_en_attente(attendre)

	# La Cité n'est plus dessinée quand on est loin (elle reste en mémoire : elle est petite).
	if cite:
		if cite.visible and p.length() > 430.0:
			cite.visible = false
		elif not cite.visible and p.length() < 400.0:
			cite.visible = true

	if region != "" and region != _region:
		_region = region
		_afficher_titre(region)
		region_changee.emit(region)

	# Ambiance propre à chaque région : brume dorée dans la forêt, rose dans les jardins.
	if environnement and environnement.fog_enabled:
		var v := clampf(delta * 0.6, 0.0, 1.0)
		environnement.fog_light_color = environnement.fog_light_color.lerp(brume, v)
		environnement.fog_density = lerpf(environnement.fog_density, densite, v)


## Vrai quand toutes les régions proches sont prêtes (utile pour les captures et les tests).
func pret() -> bool:
	for z in _zones:
		if z["etat"] == Etat.EN_COURS:
			return false
	return true


# ---------------------------------------------------------------- chargement en arrière-plan

func _lancer(z: Dictionary) -> void:
	z["etat"] = Etat.EN_COURS
	z["debut"] = Time.get_ticks_msec()
	z["tache"] = WorkerThreadPool.add_task(_construire.bind(z), false, "Zone " + str(z["nom"]))


## Exécuté sur un autre fil : la région est entièrement construite hors de l'arbre de scène.
func _construire(z: Dictionary) -> void:
	var zone: Batisseur = (z["classe"] as GDScript).new()
	zone.name = str(z["nom"]).validate_node_name()
	zone.etape = etape
	zone.construire()
	_zone_prete.call_deferred(z, zone)


func _zone_prete(z: Dictionary, zone: Node3D) -> void:
	WorkerThreadPool.wait_for_task_completion(z["tache"])
	z["tache"] = -1
	add_child(zone)
	z["noeud"] = zone
	z["etat"] = Etat.PRETE
	print("Région chargée en arrière-plan : %s (%d ms)" % [z["nom"], Time.get_ticks_msec() - z["debut"]])


func _exit_tree() -> void:
	for z in _zones:
		if z["tache"] != -1:
			WorkerThreadPool.wait_for_task_completion(z["tache"])


# ---------------------------------------------------------------- voile et titre

func _creer_interface() -> void:
	var calque := CanvasLayer.new()
	calque.layer = 5
	add_child(calque)

	_voile = ColorRect.new()
	_voile.color = Color(0.98, 0.84, 0.55, 0.0)
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(_voile)
	_texte_voile = Label.new()
	_texte_voile.text = "La brume se lève…"
	_texte_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_texte_voile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte_voile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texte_voile.add_theme_font_size_override("font_size", 28)
	_texte_voile.add_theme_color_override("font_color", Color("4a2c5e"))
	_texte_voile.modulate.a = 0.0
	calque.add_child(_texte_voile)

	_titre = Label.new()
	_titre.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_titre.offset_top = 70
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.add_theme_font_size_override("font_size", 40)
	_titre.add_theme_color_override("font_color", Color("fff3d6"))
	_titre.add_theme_color_override("font_outline_color", Color("2a1844"))
	_titre.add_theme_constant_override("outline_size", 8)
	_titre.modulate.a = 0.0
	calque.add_child(_titre)


func _mettre_en_attente(oui: bool) -> void:
	if oui == _attente:
		return
	_attente = oui
	# Le joueur s'arrête dans la brume le temps que la région finisse de se construire.
	joueur.set_physics_process(not oui)
	var t := create_tween().set_parallel()
	t.tween_property(_voile, "color:a", 0.92 if oui else 0.0, 0.5 if oui else 1.2)
	t.tween_property(_texte_voile, "modulate:a", 1.0 if oui else 0.0, 0.5)


func _afficher_titre(nom: String) -> void:
	_titre.text = nom
	var t := create_tween()
	t.tween_property(_titre, "modulate:a", 1.0, 1.0)
	t.tween_interval(2.5)
	t.tween_property(_titre, "modulate:a", 0.0, 1.5)
