class_name Portee
## Jusqu'où chaque objet du décor est dessiné : on n'affiche que les environs du joueur.
##
## Plus un objet est petit, plus il disparaît tôt (une tasse à 30 m, une tour jamais) ; les versions
## légères prennent le relais plus ou moins près. Toutes ces distances suivent la qualité graphique :
## `changer_niveau` les recalcule d'un coup. Les collisions, elles, ne changent jamais.

const GROUPE := "portee"
## Facteur appliqué aux distances : bas, moyen, haut, ultra.
const FACTEURS: Array[float] = [0.45, 0.65, 1.0, 1.6]
## Un objet de 1 m est dessiné jusqu'à cette distance (en qualité haute).
const METRES_PAR_METRE := 110.0
## Au-delà de cette distance, inutile de couper : on laisse l'objet toujours visible.
const INFINI := 1500.0
## Taille (m) sous laquelle un objet ne projette pas d'ombre : bas, moyen, haut, ultra.
const OMBRE_MIN: Array[float] = [2.5, 1.2, 0.6, 0.3]

enum Mode { JUSQUA, A_PARTIR }

static var niveau := 2


## Dessine `n` jusqu'à `distance` mètres (ou à partir de `distance` pour une version lointaine).
## `rayon` : étendue du paquet, pour que rien ne disparaisse sous les pieds du joueur.
## `au_bord` : la distance se compte depuis le bord du paquet, et non depuis son centre.
static func regler(n: GeometryInstance3D, distance: float, rayon := 0.0, mode := Mode.JUSQUA, marge := 0.0,
		au_bord := false) -> void:
	n.set_meta("portee", [distance, rayon, mode, marge, au_bord])
	n.add_to_group(GROUPE)
	_appliquer(n)


## Règle automatique : la distance vient de la taille de l'objet (dans un paquet, de la plus grande pièce).
static func selon_taille(n: GeometryInstance3D, taille: float, rayon: float) -> void:
	n.set_meta("taille", taille)
	n.set_meta("ombre", n.cast_shadow)
	regler(n, taille * METRES_PAR_METRE, rayon, Mode.JUSQUA, 0.0, true)


## Applique la règle automatique à tout ce qui est sous `racine` et n'a pas déjà sa propre distance.
## Les personnages animés et les effets sont laissés tranquilles.
static func automatique(racine: Node3D) -> void:
	for n: GeometryInstance3D in racine.find_children("*", "GeometryInstance3D", true, false):
		if n.has_meta("portee") or n.visibility_range_end > 0.0 or n.visibility_range_begin > 0.0:
			continue
		if n.has_meta("boite"):
			selon_taille(n, n.get_meta("taille_lot"),(n.get_meta("boite") as AABB).size.length() * 0.5)
		elif n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null or mi.mesh is ImmediateMesh or mi.skin != null:
				continue
			var t := mi.transform
			var p := mi.get_parent()
			while p is Node3D and p != racine:
				t = (p as Node3D).transform * t
				p = p.get_parent()
			var boite := t * mi.mesh.get_aabb()
			selon_taille(n, boite.get_longest_axis_size(), boite.size.length() * 0.5)


static func changer_niveau(arbre: SceneTree, n: int) -> void:
	niveau = clampi(n, 0, FACTEURS.size() - 1)
	if arbre:
		for noeud in arbre.get_nodes_in_group(GROUPE):
			_appliquer(noeud as GeometryInstance3D)


## Boîte et taille de la plus grande pièce d'un paquet d'objets identiques : [AABB, taille].
static func mesurer(maillage: Mesh, liste: Array) -> Array:
	var boite := maillage.get_aabb()
	var tout := AABB()
	var taille := 0.0
	for i in liste.size():
		var b: AABB = (liste[i] as Transform3D) * boite
		taille = maxf(taille, b.get_longest_axis_size())
		tout = b if i == 0 else tout.merge(b)
	return [tout, taille]


static func _appliquer(n: GeometryInstance3D) -> void:
	var r: Array = n.get_meta("portee")
	var d := maxf(float(r[0]) * FACTEURS[niveau] + (float(r[1]) if r[4] else 0.0), float(r[1]) + 12.0)
	if r[2] == Mode.A_PARTIR:
		n.visibility_range_begin = d
		n.visibility_range_begin_margin = r[3]
	else:
		n.visibility_range_end = d if d < INFINI else 0.0
		n.visibility_range_end_margin = minf(float(r[3]), d * 0.15)
	if n.has_meta("taille") and n.get_meta("ombre") != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if float(n.get_meta("taille")) < OMBRE_MIN[niveau] \
				else n.get_meta("ombre")
