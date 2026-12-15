class_name TraceCasino
extends RefCounted
## Un dessin fait de triangles colorés (aucune image à charger) : il sert à la fois aux écrans (maillage 2D,
## un seul appel de dessin) et aux meubles en relief (voir AtelierCasino.dessin).
## Unités libres, y vers le bas.

var points := PackedVector2Array()
var couleurs := PackedColorArray()
var indices := PackedInt32Array()
## Couche de chaque point : en relief, chaque forme est posée un cheveu au-dessus des précédentes.
var couches := PackedInt32Array()
var _couche := 0
## Largeur du fondu transparent autour des formes, pour des bords lisses à l'écran (0 = aucun).
var plume := 0.0


func _init(plume_bord := 0.0) -> void:
	plume = plume_bord


## Courbe fermée et douce qui passe par les points (Catmull-Rom).
static func lisse(p: Array, divisions := 4, fermee := true) -> PackedVector2Array:
	var r := PackedVector2Array()
	var n := p.size()
	for i in (n if fermee else n - 1):
		var a: Vector2 = p[posmod(i - 1, n)] if fermee else p[maxi(i - 1, 0)]
		var b: Vector2 = p[i]
		var c: Vector2 = p[(i + 1) % n]
		var d: Vector2 = p[(i + 2) % n] if fermee else p[mini(i + 2, n - 1)]
		for k in divisions:
			r.append(b.cubic_interpolate(c, a, d, float(k) / divisions))
	if not fermee:
		r.append(p[n - 1])
	return r


static func miroir(p: PackedVector2Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for q in p:
		r.append(Vector2(-q.x, q.y))
	return r


static func cercle(c: Vector2, r: Vector2, n := 20, angle := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(angle))
	return p


## Rectangle aux coins arrondis.
static func pave(rect: Rect2, rayon: float, n := 4) -> PackedVector2Array:
	var p := PackedVector2Array()
	var r := minf(rayon, minf(rect.size.x, rect.size.y) * 0.5)
	var coins := [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for k in 4:
		for i in n + 1:
			p.append(coins[k] + Vector2.from_angle(PI + PI * 0.5 * (k + float(i) / n)) * r)
	return p


## Forme pleine d'une seule couleur (polygone quelconque).
func aplat(p: PackedVector2Array, couleur: Color) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	if t.is_empty():
		return
	var base := points.size()
	for q in p:
		points.append(q)
		couleurs.append(couleur)
	for i in t:
		indices.append(base + i)
	_plumer(p, couleur)
	_fin_de_forme()


## Forme en étoile autour de `coeur`, avec un dégradé du cœur vers le bord.
func degrade(p: PackedVector2Array, bord: Color, centre: Color, coeur := Vector2.INF) -> void:
	if coeur == Vector2.INF:
		coeur = Vector2.ZERO
		for q in p:
			coeur += q / p.size()
	var base := points.size()
	points.append(coeur)
	couleurs.append(centre)
	for i in p.size():
		points.append(p[i])
		couleurs.append(bord)
		indices.append_array([base, base + 1 + i, base + 1 + (i + 1) % p.size()])
	_plumer(p, bord)
	_fin_de_forme()


func _fin_de_forme() -> void:
	while couches.size() < points.size():
		couches.append(_couche)
	_couche += 1


func nombre_couches() -> int:
	return _couche


func disque(c: Vector2, r: float, couleur: Color, n := 20) -> void:
	degrade(cercle(c, Vector2(r, r), n), couleur, couleur, c)


func ovale(c: Vector2, r: Vector2, couleur: Color, angle := 0.0, n := 18) -> void:
	degrade(cercle(c, r, n, angle), couleur, couleur, c)


func rectangle(r: Rect2, couleur: Color) -> void:
	aplat(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), couleur)


## Trait de largeur `a` au début et `b` à la fin.
func ligne(p: PackedVector2Array, a: float, couleur: Color, b := -1.0, couleur_fin := Color.TRANSPARENT) -> void:
	if p.size() < 2:
		return
	var fin := a if b < 0.0 else b
	var teinte_fin := couleur if couleur_fin == Color.TRANSPARENT else couleur_fin
	var base := points.size()
	var n := p.size()
	for i in n:
		var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal()
		var u := float(i) / (n - 1)
		var l := lerpf(a, fin, u) * 0.5
		var c := couleur.lerp(teinte_fin, u)
		for k: Array in [[-l - plume, 0.0], [-l, 1.0], [l, 1.0], [l + plume, 0.0]]:
			points.append(p[i] + d * float(k[0]))
			couleurs.append(Color(c, c.a * float(k[1])))
	for i in n - 1:
		var o := base + i * 4
		for k in ([0, 1, 2] if plume > 0.0 else [1]):
			indices.append_array([o + k, o + k + 1, o + k + 4, o + k + 1, o + k + 5, o + k + 4])
	_fin_de_forme()


## Contour fermé.
func contour(p: PackedVector2Array, largeur: float, couleur: Color) -> void:
	var q := p.duplicate()
	q.append(p[0])
	q.append(p[1])
	ligne(q, largeur, couleur)


## Ajoute un autre dessin, déplacé, agrandi et teinté.
func ajouter(t: TraceCasino, t2d := Transform2D(), teinte := Color.WHITE) -> void:
	var base := points.size()
	for i in t.points.size():
		points.append(t2d * t.points[i])
		couleurs.append(t.couleurs[i] * teinte)
		couches.append(_couche + t.couches[i])
	_couche += t._couche
	for i in t.indices:
		indices.append(base + i)


func _plumer(p: PackedVector2Array, couleur: Color) -> void:
	if plume <= 0.0 or couleur.a <= 0.0:
		return
	var aire := 0.0
	var n := p.size()
	for i in n:
		aire += p[i].cross(p[(i + 1) % n])
	var sens := 1.0 if aire > 0.0 else -1.0
	var base := points.size()
	for i in n:
		var d := (p[(i + 1) % n] - p[posmod(i - 1, n)]).normalized()
		points.append(p[i])
		couleurs.append(couleur)
		points.append(p[i] + Vector2(d.y, -d.x) * sens * plume)
		couleurs.append(Color(couleur, 0.0))
	for i in n:
		var a := base + i * 2
		var b := base + ((i + 1) % n) * 2
		indices.append_array([a, a + 1, b, a + 1, b + 1, b])


func maillage() -> ArrayMesh:
	var m := ArrayMesh.new()
	if indices.is_empty():
		return m
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = points
	t[Mesh.ARRAY_COLOR] = couleurs
	t[Mesh.ARRAY_INDEX] = indices
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m
