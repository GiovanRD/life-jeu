class_name Formes
## Formes construites en code qui n'existent pas dans les primitives de Godot.


## Un pan de mur percé d'une arche en plein cintre (viaducs, arcades).
## Le pan est centré en x, posé sur y = 0, d'épaisseur `profondeur` le long de z.
## `ouverture` = largeur de l'arche, `naissance` = hauteur où commence l'arrondi.
static func arcade(largeur: float, hauteur: float, ouverture: float, naissance: float,
		profondeur: float, segments := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := ouverture * 0.5
	var l := largeur * 0.5
	var zf := profondeur * 0.5

	# Contour de l'arche (de gauche à droite) et contour extérieur correspondant
	# (côté gauche, puis dessus, puis côté droit), pour remplir les écoinçons par des quadrilatères.
	var cote := hauteur - naissance
	var n_cote := maxi(2, roundi(segments * cote / (2.0 * cote + largeur)))
	var n_haut := maxi(2, segments - 2 * n_cote)
	var total := 2 * n_cote + n_haut
	var arche: Array[Vector2] = []
	var exterieur: Array[Vector2] = []
	for k in total + 1:
		var theta := PI - PI * k / total
		arche.append(Vector2(r * cos(theta), naissance + r * sin(theta)))
		if k <= n_cote:
			exterieur.append(Vector2(-l, naissance + cote * k / n_cote))
		elif k <= n_cote + n_haut:
			exterieur.append(Vector2(-l + largeur * (k - n_cote) / n_haut, hauteur))
		else:
			exterieur.append(Vector2(l, hauteur - cote * (k - n_cote - n_haut) / n_cote))

	for face in [1.0, -1.0]:
		var z: float = zf * face
		var n := Vector3(0, 0, face)
		for k in total:
			_quad(st, Vector3(arche[k].x, arche[k].y, z), Vector3(arche[k + 1].x, arche[k + 1].y, z),
					Vector3(exterieur[k + 1].x, exterieur[k + 1].y, z), Vector3(exterieur[k].x, exterieur[k].y, z), n)
		# Piliers sous la naissance de l'arche.
		_quad(st, Vector3(-l, 0, z), Vector3(-r, 0, z), Vector3(-r, naissance, z), Vector3(-l, naissance, z), n)
		_quad(st, Vector3(r, 0, z), Vector3(l, 0, z), Vector3(l, naissance, z), Vector3(r, naissance, z), n)

	# Intrados (dessous de l'arche) et faces intérieures des piliers.
	for k in total:
		var a := arche[k]
		var b := arche[k + 1]
		var milieu := (a + b) * 0.5
		var n := Vector3(-milieu.x, naissance - milieu.y, 0).normalized()
		_quad(st, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(b.x, b.y, -zf), Vector3(a.x, a.y, -zf), n)
	_quad(st, Vector3(-r, 0, zf), Vector3(-r, naissance, zf), Vector3(-r, naissance, -zf), Vector3(-r, 0, -zf), Vector3.RIGHT)
	_quad(st, Vector3(r, 0, zf), Vector3(r, naissance, zf), Vector3(r, naissance, -zf), Vector3(r, 0, -zf), Vector3.LEFT)

	# Côtés et dessus du pan.
	_quad(st, Vector3(-l, 0, zf), Vector3(-l, hauteur, zf), Vector3(-l, hauteur, -zf), Vector3(-l, 0, -zf), Vector3.LEFT)
	_quad(st, Vector3(l, 0, zf), Vector3(l, hauteur, zf), Vector3(l, hauteur, -zf), Vector3(l, 0, -zf), Vector3.RIGHT)
	_quad(st, Vector3(-l, hauteur, zf), Vector3(l, hauteur, zf), Vector3(l, hauteur, -zf), Vector3(-l, hauteur, -zf), Vector3.UP)
	return st.commit()


## Ajoute un quadrilatère (deux triangles) dont la face visible est tournée vers `n`.
## Godot affiche les faces dont les sommets tournent dans le sens horaire vues de devant :
## on remet les sommets dans le bon ordre quel que soit l'ordre donné.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_triangle(st, a, b, c, n)
	_triangle(st, a, c, d, n)


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.z, v.y) * 0.25)
		st.add_vertex(v)
