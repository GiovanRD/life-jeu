class_name Monstres
extends Node3D
## Les camps de monstres, en bordure de chaque région, là où il n'y a pas grand monde : loin des routes,
## des ponts, des quais des dirigeables et des remparts de la Cité.
##
## Un camp ne fait apparaître ses monstres que lorsque le joueur approche (le sol n'a de collision qu'autour
## du joueur), et les range quand il s'éloigne. Un camp vidé se repeuple au bout de REPOP secondes.

const ACTIVATION := 62.0
const RANGEMENT := 100.0
const REPOP := 90.0
const ECART_CAMPS := 75.0
## Composition des camps, par région (tirée à tour de rôle).
const GROUPES := {
	"cite": [["rodeur"], ["rodeur", "traqueur"], ["rodeur", "rodeur"]],
	"foret": [["rodeur", "traqueur"], ["brute"], ["traqueur", "traqueur", "rodeur"], ["rodeur", "rodeur"]],
	"jardins": [["brute", "traqueur"], ["rodeur", "traqueur"], ["brute"]],
}

var joueur: Joueur
var camps: Array = []     # {centre: Vector3, region, groupe: Array, monstres: Array, repop: float}
var _minuterie := 0.0


func _ready() -> void:
	Relief.preparer()
	var quais := Dirigeables.positions_quais()
	for nom: String in Relief.REGIONS:
		var groupes: Array = GROUPES[nom]
		var choisis := 0
		for p in Relief.contour_region(nom, 64, 24.0):
			if not _place_libre(nom, p, quais):
				continue
			var trop_pres := false
			for c: Dictionary in camps:
				if Vector2(c["centre"].x, c["centre"].z).distance_to(p) < ECART_CAMPS:
					trop_pres = true
					break
			if trop_pres:
				continue
			camps.append({"centre": Vector3(p.x, Relief.hauteur(p.x, p.y), p.y), "region": nom,
					"groupe": groupes[choisis % groupes.size()], "monstres": [], "repop": 0.0})
			choisis += 1


func _place_libre(nom: String, p: Vector2, quais: PackedVector2Array) -> bool:
	if Relief.distance_hors_jeu(p.x, p.y) > -8.0:
		return false
	if Relief.distance_ponts(p.x, p.y) < 50.0 or Relief.distance_routes(p.x, p.y) < 28.0:
		return false
	if nom == "cite" and (p.length() < 150.0 or (absf(p.x) < 125.0 and absf(p.y) < 125.0)):
		return false
	for autre: String in Relief.REGIONS:
		if autre != nom and Relief.exces(autre, p) < 25.0:
			return false
	for q in quais:
		if q.distance_to(p) < 65.0:
			return false
	if p.distance_to(Relief.MARE) < Relief.MARE_RAYON + 20.0:
		return false
	return true


func _physics_process(delta: float) -> void:
	_minuterie -= delta
	for c: Dictionary in camps:
		if c["repop"] > 0.0:
			c["repop"] -= delta
	if _minuterie > 0.0 or joueur == null:
		return
	_minuterie = 0.5
	var pj := joueur.global_position
	for c: Dictionary in camps:
		var d := Vector2(pj.x - c["centre"].x, pj.z - c["centre"].z).length()
		var presents: Array = c["monstres"]
		presents = presents.filter(func(m) -> bool: return is_instance_valid(m))
		c["monstres"] = presents
		if d < ACTIVATION and presents.is_empty() and c["repop"] <= 0.0:
			_peupler(c)
		elif d > RANGEMENT and not presents.is_empty():
			for m: Monstre in presents:
				if m.vivant:
					m.queue_free()
			c["monstres"] = []


func _peupler(c: Dictionary) -> void:
	var espace := get_world_3d().direct_space_state
	var i := 0
	var nes := []
	for espece: String in c["groupe"]:
		var a := TAU * i / maxf(1.0, c["groupe"].size()) + randf() * 0.6
		var p: Vector3 = c["centre"] + Vector3(cos(a), 0, sin(a)) * (3.0 + randf() * 3.0)
		var h := Relief.hauteur(p.x, p.z)
		# Le vrai sol (terrain, îles, rochers) : il n'a de collision qu'autour du joueur.
		var rayon := PhysicsRayQueryParameters3D.create(Vector3(p.x, h + 40.0, p.z), Vector3(p.x, h - 30.0, p.z), 1)
		var r := espace.intersect_ray(rayon)
		if r.is_empty():
			continue
		var m := Monstre.new()
		m.espece = espece
		m.camp = r["position"]
		m.position = r["position"] + Vector3.UP * 0.3
		m.mort.connect(_sur_mort.bind(c))
		add_child(m)
		nes.append(m)
		i += 1
	c["monstres"] = nes


func _sur_mort(_m: Monstre, c: Dictionary) -> void:
	var restants := 0
	for m in c["monstres"]:
		if is_instance_valid(m) and m.vivant:
			restants += 1
	if restants == 0:
		c["repop"] = REPOP
