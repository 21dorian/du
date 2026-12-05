## Petit constructeur de maillages procéduraux (tubes, boîtes, quads) fusionnés en un seul ArrayMesh.
class_name MeshKit
extends RefCounted

var st := SurfaceTool.new()
var uv_scale := 1.0
var count := 0

func _init(uvs := 1.0) -> void:
	uv_scale = uvs
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

## Ajoute un triangle en corrigeant l'ordre des sommets pour que la face pointe vers n.
func tri(p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, c := Color.WHITE) -> void:
	var fn := (p1 - p0).cross(p2 - p0)
	if fn.dot(n0 + n1 + n2) > 0.0:
		var tp := p1; p1 = p2; p2 = tp
		var tn := n1; n1 = n2; n2 = tn
		var tu := u1; u1 = u2; u2 = tu
	for v in [[p0, n0, u0], [p1, n1, u1], [p2, n2, u2]]:
		st.set_color(c)
		st.set_normal(v[1])
		st.set_uv(v[2])
		st.add_vertex(v[0])
	count += 1

func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, uv0 := Vector2(0, 0), uv1 := Vector2(1, 1), c := Color.WHITE) -> void:
	var a := Vector2(uv0.x, uv0.y); var b := Vector2(uv1.x, uv0.y)
	var d := Vector2(uv1.x, uv1.y); var e := Vector2(uv0.x, uv1.y)
	tri(p0, p1, p2, n, n, n, a, b, d, c)
	tri(p0, p2, p3, n, n, n, a, d, e, c)

## Tube (cylindre) entre a et b.
func tube(a: Vector3, b: Vector3, r: float, seg := 6, c := Color.WHITE) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.0001:
		return
	var z := d / l
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01:
		x = z.cross(Vector3.RIGHT)
	x = x.normalized()
	var y := z.cross(x).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var n0 := x * cos(a0) + y * sin(a0)
		var n1 := x * cos(a1) + y * sin(a1)
		var u0 := float(i) / seg; var u1 := float(i + 1) / seg
		tri(a + n0 * r, a + n1 * r, b + n1 * r, n0, n1, n1, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, l * uv_scale), c)
		tri(a + n0 * r, b + n1 * r, b + n0 * r, n0, n1, n0, Vector2(u0, 0), Vector2(u1, l * uv_scale), Vector2(u0, l * uv_scale), c)

## Boîte orientée : t = transform du centre, s = dimensions.
func box(t: Transform3D, s: Vector3, c := Color.WHITE, faces := 63) -> void:
	var h := s * 0.5
	var bs := t.basis
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for fi in 6:
		if (faces >> fi) & 1 == 0:
			continue
		var n: Vector3 = dirs[fi]
		var u: Vector3 = Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT
		var v: Vector3 = n.cross(u)
		var hn := absf(n.dot(h)); var hu := absf(u.dot(h)); var hv := absf(v.dot(h))
		var cen := n * hn
		var p := [cen - u * hu - v * hv, cen - u * hu + v * hv, cen + u * hu + v * hv, cen + u * hu - v * hv]
		var wp := []
		for q in p:
			wp.append(t * q)
		var wn := (bs * n).normalized()
		quad(wp[0], wp[1], wp[2], wp[3], wn, Vector2(0, 0), Vector2(2.0 * hv * uv_scale, 2.0 * hu * uv_scale), c)

func boxp(center: Vector3, s: Vector3, c := Color.WHITE, yaw := 0.0, faces := 63) -> void:
	box(Transform3D(Basis(Vector3.UP, yaw), center), s, c, faces)

## Treillis carré (type alu 30 cm) entre a et b.
func truss(a: Vector3, b: Vector3, w := 0.29, r := 0.024) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var z := d / l
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01:
		x = z.cross(Vector3.RIGHT)
	x = x.normalized()
	var y := z.cross(x).normalized()
	var hw := w * 0.5
	var cs := [x * hw + y * hw, -x * hw + y * hw, -x * hw - y * hw, x * hw - y * hw]
	for c in cs:
		tube(a + c, b + c, r, 5)
	var n := int(max(1.0, round(l / w)))
	for i in n:
		var t0 := float(i) / n; var t1 := float(i + 1) / n
		for k in 4:
			var c0: Vector3 = cs[k]; var c1: Vector3 = cs[(k + 1) % 4]
			if i % 2 == 0:
				tube(a + d * t0 + c0, a + d * t1 + c1, r * 0.45, 4)
			else:
				tube(a + d * t0 + c1, a + d * t1 + c0, r * 0.45, 4)

func mesh(mat: Material = null) -> ArrayMesh:
	st.generate_tangents()
	var m := st.commit()
	if mat and m.get_surface_count() > 0:
		m.surface_set_material(0, mat)
	return m

func node(mat: Material = null, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Sphère low-poly (déformable par bruit) — têtes, feuillage, ampoules.
func sphere(c: Vector3, r: Vector3, rings := 6, seg := 8, col := Color.WHITE, noise := 0.0, seed := 0) -> void:
	var pts := []
	for i in rings + 1:
		var row := []
		var th := PI * i / rings
		for j in seg + 1:
			var ph := TAU * j / seg
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var k := 1.0
			if noise > 0.0 and i > 0 and i < rings:
				k += (fmod(absf(sin(float(i * 37 + (j % seg) * 113 + seed * 7)) * 43758.5), 1.0) - 0.5) * noise
			row.append([c + n * r * k, n])
		pts.append(row)
	for i in rings:
		for j in seg:
			var a: Array = pts[i][j]; var b: Array = pts[i][j + 1]; var d: Array = pts[i + 1][j + 1]; var e: Array = pts[i + 1][j]
			var u0 := Vector2(float(j) / seg, float(i) / rings); var u1 := Vector2(float(j + 1) / seg, float(i + 1) / rings)
			tri(a[0], b[0], d[0], a[1], b[1], d[1], u0, Vector2(u1.x, u0.y), u1, col)
			tri(a[0], d[0], e[0], a[1], d[1], e[1], u0, u1, Vector2(u0.x, u1.y), col)

## Ajoute ce kit comme surface supplémentaire d'un maillage existant.
func append_to(m: ArrayMesh, mat: Material) -> void:
	st.generate_tangents()
	st.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, mat)
