## Construit le site du festival : sol, scènes, foule, bars, food trucks, clôtures, arbres, décor.
extends Node3D

const TEX := "res://assets/textures/"
const MOD := "res://assets/models/"
var rng := RandomNumberGenerator.new()
var spots: Array = []          # projecteurs asservis : [pivot, phase, origine scène (Transform3D), lumière]
var night_mats: Array = []     # [matériau, énergie d'émission nuit]
var night_lights: Array = []   # [lumière, énergie nuit]
var crowd_mats: Array = []
var mat_cache := {}
var root: Node3D = self   # parent courant des constructions
var night := 0.0
var t := 0.0
const ROAD_Z := 123.0
const FENCE_Z := 76.0
const PALETTE := [Color(1, 0.15, 0.55), Color(0.2, 0.45, 1), Color(1, 0.75, 0.2), Color(0.3, 1, 0.8), Color(0.75, 0.25, 1), Color(1, 1, 1)]

# ---------------------------------------------------------------- matériaux
func pbr(name: String, tint := Color.WHITE, uvs := 1.0) -> ORMMaterial3D:
	var key := "%s%s%f" % [name, tint, uvs]
	if mat_cache.has(key):
		return mat_cache[key]
	var d := TEX + name + "/"
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(d + "diff.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(d + "nor.jpg")
	m.orm_texture = load(d + "arm.jpg")
	m.uv1_scale = Vector3(uvs, uvs, uvs)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat_cache[key] = m
	return m

func col(c: Color, rough := 0.7, metal := 0.0, two := false) -> StandardMaterial3D:
	var key := "c%s%f%f%s" % [c, rough, metal, two]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if two:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_cache[key] = m
	return m

func glow(c: Color, e := 3.0, day := 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.5
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	night_mats.append([m, e, day])
	return m

func shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m

func add_light(l: Light3D, pos: Vector3, e: float, parent: Node3D = null) -> Light3D:
	if parent == null:
		parent = root
	l.position = pos
	l.light_energy = e
	parent.add_child(l)
	night_lights.append([l, e])
	return l

func omni(pos: Vector3, c: Color, e: float, r: float, parent: Node3D = null) -> OmniLight3D:
	if parent == null:
		parent = root
	var o := OmniLight3D.new()
	o.light_color = c
	o.omni_range = r
	o.omni_attenuation = 1.4
	o.shadow_enabled = false
	add_light(o, pos, e, parent)
	return o

func label(txt: String, pos: Vector3, size: float, c := Color.WHITE, parent: Node3D = null, yaw := 0.0) -> Label3D:
	if parent == null:
		parent = root
	var l := Label3D.new()
	l.text = txt
	l.pixel_size = size / 100.0
	l.font_size = 100
	l.modulate = c
	l.outline_size = 0
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	parent.add_child(l)
	return l

func prop(name: String, pos: Vector3, yaw := 0.0, s := 1.0, parent: Node3D = null) -> Node3D:
	if parent == null:
		parent = root
	var path := MOD + name + "/" + name + ".gltf"
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n

func model_mesh(name: String) -> Mesh:
	var n: Node = load(MOD + name + "/" + name + ".gltf").instantiate()
	var found: Mesh = null
	for c in n.find_children("*", "MeshInstance3D", true, false):
		found = (c as MeshInstance3D).mesh
		break
	n.free()
	return found

# ---------------------------------------------------------------- construction
func build() -> void:
	rng.seed = 20260705
	_ground()
	_build_showcase_items()

func _build_showcase_items() -> void:
	_stage(Vector3(0, 0, -52), 0.0, 22.0, 14.0, 1.8, 13.0, "SCÈNE PRINCIPALE", true)
	_stage(Vector3(78, 0, -8), -PI / 2, 14.0, 10.0, 1.4, 9.5, "SCÈNE CHAPITEAU", false)
	_foh(Vector3(0, 0, -20))
	_crowd()
	_bars()
	_food_court(Vector3(-32, 0, 36))
	_toilets(Vector3(48, 0, 40))
	_entrance(Vector3(0, 0, 76))
	_fences()
	_trees()
	_hills()
	_grass_tufts()
	_scatter_props()

## Site vierge pour une partie : terrain, clôture, entrée, route, végétation. Les installations sont posées par le joueur.
func build_base() -> void:
	rng.seed = 20260705
	_ground(true)
	_trees()
	_hills()
	_grass_tufts()

var wear_tex: ImageTexture
var ground_mat: ShaderMaterial
func _ground(blank := false) -> void:
	# masque d'usure : herbe piétinée devant les scènes, aux bars et sur les cheminements
	var res := 512
	var img := Image.create(res, res, false, Image.FORMAT_RF)
	var orig := Vector2(-200, -200); var size := 400.0
	var px := size / res
	var blobs := [
		[Vector2(0, -30), Vector2(30, 26), 0.95], [Vector2(55, -8), Vector2(18, 16), 0.85],
		[Vector2(-32, 36), Vector2(18, 12), 0.8], [Vector2(-46, -18), Vector2(6, 18), 0.7],
		[Vector2(42, -38), Vector2(6, 8), 0.7], [Vector2(48, 40), Vector2(10, 5), 0.6],
		[Vector2(0, 70), Vector2(20, 8), 0.8]]
	var lines := [[Vector2(0, 75), Vector2(0, 15), 4.5], [Vector2(-50, 15), Vector2(60, 15), 4.0],
		[Vector2(60, 15), Vector2(55, -8), 4.0], [Vector2(-32, 30), Vector2(-32, 15), 3.5],
		[Vector2(48, 36), Vector2(30, 15), 3.0], [Vector2(-46, 0), Vector2(-46, 15), 3.0]]
	if blank:
		res = 8
		blobs = [[Vector2(0, 70), Vector2(20, 8), 0.8]]
		lines = []
		img = Image.create(res, res, false, Image.FORMAT_RF)
		px = size / res
	for y in res:
		for x in res:
			var p := orig + Vector2(x + 0.5, y + 0.5) * px
			var w := 0.0
			for b in blobs:
				var q: Vector2 = (p - b[0]) / b[1]
				w = maxf(w, b[2] * clampf(1.15 - q.length(), 0.0, 1.0) * 1.6)
			for l in lines:
				var a: Vector2 = l[0]; var bb: Vector2 = l[1]
				var ab := bb - a
				var h := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var dd := (p - (a + ab * h)).length()
				w = maxf(w, clampf(1.0 - dd / l[2], 0.0, 1.0) * 0.9)
			img.set_pixel(x, y, Color(clampf(w, 0.0, 1.0), 0, 0))
	var m := shader_mat("res://shaders/ground.gdshader")
	m.set_shader_parameter("grass_alb", load(TEX + "grass_path_2/diff.jpg"))
	m.set_shader_parameter("grass_nor", load(TEX + "grass_path_2/nor.jpg"))
	m.set_shader_parameter("grass_arm", load(TEX + "grass_path_2/arm.jpg"))
	m.set_shader_parameter("grass2_alb", load(TEX + "sparse_grass/diff.jpg"))
	m.set_shader_parameter("mud_alb", load(TEX + "brown_mud_02/diff.jpg"))
	m.set_shader_parameter("mud_nor", load(TEX + "brown_mud_02/nor.jpg"))
	m.set_shader_parameter("mud_arm", load(TEX + "brown_mud_02/arm.jpg"))
	wear_tex = ImageTexture.create_from_image(img)
	m.set_shader_parameter("wear_mask", wear_tex)
	ground_mat = m
	m.set_shader_parameter("mask_origin", orig)
	m.set_shader_parameter("mask_size", Vector2(size, size))
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800, 1800)
	pm.subdivide_width = 4; pm.subdivide_depth = 4
	var g := MeshInstance3D.new()
	g.mesh = pm
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	# route et esplanade
	var road := MeshInstance3D.new()
	var rm := PlaneMesh.new(); rm.size = Vector2(700, 11)
	road.mesh = rm
	road.position = Vector3(0, 0.03, ROAD_Z)
	road.material_override = pbr("asphalt_02", Color.WHITE, 1.0)
	(road.material_override as ORMMaterial3D).uv1_triplanar = true
	(road.material_override as ORMMaterial3D).uv1_scale = Vector3(0.2, 0.2, 0.2)
	root.add_child(road)
	var lines_k := MeshKit.new()
	for i in 70:
		var x := -350.0 + i * 10.0
		lines_k.boxp(Vector3(x, 0.045, ROAD_Z), Vector3(4.0, 0.01, 0.15))
	for s in [-1, 1]:
		lines_k.boxp(Vector3(0, 0.045, ROAD_Z + s * 5.1), Vector3(700, 0.01, 0.15))
	root.add_child(lines_k.node(col(Color(0.85, 0.85, 0.8), 0.8), false))
	var esp := MeshInstance3D.new()
	var em := PlaneMesh.new(); em.size = Vector2(232, 40)
	esp.mesh = em
	esp.position = Vector3(5, 0.025, 97.5)
	var pmat := pbr("rectangular_paving", Color(0.9, 0.9, 0.9), 1.0)
	pmat.uv1_triplanar = true
	pmat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	esp.material_override = pmat
	root.add_child(esp)

## Repeint l'usure du sol (zones piétinées) : blobs = [centre, rayons, force], lines = [a, b, largeur].
func paint_wear(blobs: Array, lines: Array) -> void:
	var res := 200
	var orig := Vector2(-200, -200); var size := 400.0
	var px := size / res
	var img := Image.create(res, res, false, Image.FORMAT_RF)
	var data := PackedFloat32Array()
	data.resize(res * res)
	for b in blobs:
		var c: Vector2 = b[0]; var r: Vector2 = b[1]
		var x0 := int(clampf((c.x - r.x * 1.2 - orig.x) / px, 0, res - 1)); var x1 := int(clampf((c.x + r.x * 1.2 - orig.x) / px, 0, res - 1))
		var y0 := int(clampf((c.y - r.y * 1.2 - orig.y) / px, 0, res - 1)); var y1 := int(clampf((c.y + r.y * 1.2 - orig.y) / px, 0, res - 1))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := (orig + Vector2(x + 0.5, y + 0.5) * px - c) / r
				var w: float = b[2] * clampf(1.15 - q.length(), 0.0, 1.0) * 1.6
				data[y * res + x] = maxf(data[y * res + x], w)
	for l in lines:
		var a: Vector2 = l[0]; var bb: Vector2 = l[1]; var wd: float = l[2]
		var ab := bb - a
		var mn := Vector2(minf(a.x, bb.x), minf(a.y, bb.y)) - Vector2(wd, wd)
		var mx := Vector2(maxf(a.x, bb.x), maxf(a.y, bb.y)) + Vector2(wd, wd)
		for y in range(int(clampf((mn.y - orig.y) / px, 0, res - 1)), int(clampf((mx.y - orig.y) / px, 0, res - 1)) + 1):
			for x in range(int(clampf((mn.x - orig.x) / px, 0, res - 1)), int(clampf((mx.x - orig.x) / px, 0, res - 1)) + 1):
				var p := orig + Vector2(x + 0.5, y + 0.5) * px
				var h := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
				var dd := (p - (a + ab * h)).length()
				data[y * res + x] = maxf(data[y * res + x], clampf(1.0 - dd / wd, 0.0, 1.0) * 0.9)
	for i in data.size():
		data[i] = clampf(data[i], 0.0, 1.0)
	img.set_data(res, res, false, Image.FORMAT_RF, data.to_byte_array())
	wear_tex = ImageTexture.create_from_image(img)
	ground_mat.set_shader_parameter("wear_mask", wear_tex)

# ---------------------------------------------------------------- scènes
func _stage(pos: Vector3, yaw: float, w: float, d: float, dh: float, rh: float, title: String, big: bool) -> Node3D:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = yaw
	root.add_child(s)
	var black := col(Color(0.025, 0.025, 0.03), 0.95, 0.0, true)
	var alu := col(Color(0.78, 0.8, 0.82), 0.35, 0.9)
	# plateau
	var kd := MeshKit.new(0.5)
	kd.boxp(Vector3(0, dh - 0.075, -d / 2), Vector3(w, 0.15, d))
	s.add_child(kd.node(pbr("brown_planks_05", Color(0.3, 0.29, 0.28))))
	var ks := MeshKit.new()
	ks.boxp(Vector3(0, (dh - 0.15) / 2, -d / 2), Vector3(w - 0.04, dh - 0.15, d - 0.04), Color.WHITE, 0.0, 51)
	s.add_child(ks.node(black))
	# escaliers arrière
	var kst := MeshKit.new()
	for sx in [-1, 1]:
		for i in int(dh / 0.2):
			kst.boxp(Vector3(sx * (w / 2 + 0.6), 0.1 + i * 0.2, -d + 1.2 + i * 0.28), Vector3(1.2, 0.2, 0.3))
	s.add_child(kst.node(col(Color(0.15, 0.15, 0.16), 0.8, 0.3)))
	# structure : 4 tours + grill de toit
	var kt := MeshKit.new()
	var xw := w / 2 + 0.7
	var zf := 0.6
	var zb := -d - 0.5
	var yr := rh - 0.8
	for c in [Vector3(-xw, 0, zf), Vector3(xw, 0, zf), Vector3(-xw, 0, zb), Vector3(xw, 0, zb)]:
		kt.truss(c + Vector3(0, 0.25, 0), c + Vector3(0, rh, 0), 0.39, 0.03)
		kt.boxp(c + Vector3(0, 0.12, 0), Vector3(1.4, 0.24, 1.4))
	var grid := [[Vector3(-xw, yr, zf), Vector3(xw, yr, zf)], [Vector3(-xw, yr, zb), Vector3(xw, yr, zb)],
		[Vector3(-xw, yr, zf), Vector3(-xw, yr, zb)], [Vector3(xw, yr, zf), Vector3(xw, yr, zb)],
		[Vector3(-xw, yr, -d * 0.35), Vector3(xw, yr, -d * 0.35)], [Vector3(-xw, yr, -d * 0.7), Vector3(xw, yr, -d * 0.7)],
		[Vector3(0, yr, zf), Vector3(0, yr, zb)]]
	for g in grid:
		kt.truss(g[0], g[1], 0.39, 0.03)
	s.add_child(kt.node(alu))
	# toit (membrane à deux pans)
	var kr := MeshKit.new(0.25)
	var ov := 1.4
	var y0 := rh + 0.2
	var zm := (zf + zb) / 2
	var ridge := rh + (2.2 if big else 1.6)
	var A := Vector3(-xw - ov, y0, zf + ov); var B := Vector3(xw + ov, y0, zf + ov)
	var C := Vector3(xw + ov, ridge, zm); var D := Vector3(-xw - ov, ridge, zm)
	var E := Vector3(-xw - ov, y0, zb - ov); var F := Vector3(xw + ov, y0, zb - ov)
	kr.quad(A, B, C, D, (B - A).cross(D - A).normalized() * -1.0 if (B - A).cross(D - A).y < 0 else (B - A).cross(D - A).normalized(), Vector2.ZERO, Vector2(4, 2))
	kr.quad(D, C, F, E, (C - D).cross(E - D).normalized() * (-1.0 if (C - D).cross(E - D).y < 0 else 1.0), Vector2.ZERO, Vector2(4, 2))
	s.add_child(kr.node(col(Color(0.12, 0.12, 0.13), 0.8, 0.0, true)))
	# fronton avec le nom de la scène
	var kh := MeshKit.new()
	kh.boxp(Vector3(0, rh - 0.1, zf + 0.35), Vector3(2 * xw + 1.0, 1.7, 0.1))
	s.add_child(kh.node(black))
	label(title, Vector3(0, rh - 0.1, zf + 0.42), 1.15 if big else 0.8, Color(1, 0.92, 0.75), s)
	# pendrillons (fond et côtés)
	var kc := MeshKit.new()
	kc.quad(Vector3(-xw, dh, zb + 0.25), Vector3(xw, dh, zb + 0.25), Vector3(xw, yr, zb + 0.25), Vector3(-xw, yr, zb + 0.25), Vector3.BACK)
	for sx in [-1, 1]:
		kc.quad(Vector3(sx * (xw - 0.25), dh, zb), Vector3(sx * (xw - 0.25), dh, -d * 0.3), Vector3(sx * (xw - 0.25), yr, -d * 0.3), Vector3(sx * (xw - 0.25), yr, zb), Vector3(-sx, 0, 0))
	s.add_child(kc.node(black))
	# mur LED
	var lw := w * 0.68
	var lh := (yr - dh) * 0.62
	var led := shader_mat("res://shaders/led.gdshader")
	led.set_shader_parameter("aspect", lw / lh)
	led.set_shader_parameter("pixels", 72.0 if big else 48.0)
	led.set_shader_parameter("mode", 0 if big else 1)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(lw, lh)
	q.mesh = qm; q.material_override = led
	q.position = Vector3(0, dh + 1.4 + lh / 2, -d + 0.9)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(q)
	omni(Vector3(0, dh + 1.4 + lh / 2, -d + 3.0), Color(0.9, 0.4, 0.9), 1.5, 14.0, s)
	# écrans latéraux (IMAG) sur portiques
	if big:
		var kg := MeshKit.new()
		for sx in [-1, 1]:
			var gx: float = sx * (xw + 7.0)
			kg.truss(Vector3(gx - 3.6, 0.2, 0.0), Vector3(gx - 3.6, 11.5, 0.0), 0.29)
			kg.truss(Vector3(gx + 3.6, 0.2, 0.0), Vector3(gx + 3.6, 11.5, 0.0), 0.29)
			kg.truss(Vector3(gx - 3.6, 11.5, 0.0), Vector3(gx + 3.6, 11.5, 0.0), 0.29)
			var sm := shader_mat("res://shaders/led.gdshader")
			sm.set_shader_parameter("aspect", 16.0 / 9.0)
			sm.set_shader_parameter("pixels", 54.0)
			sm.set_shader_parameter("mode", 2)
			var sq := MeshInstance3D.new()
			var sqm := QuadMesh.new(); sqm.size = Vector2(6.8, 3.83)
			sq.mesh = sqm; sq.material_override = sm
			sq.position = Vector3(gx, 8.6, 0.25)
			s.add_child(sq)
			kg.boxp(Vector3(gx, 8.6, 0.12), Vector3(7.0, 4.0, 0.2))
		s.add_child(kg.node(alu))
	# système son : line arrays accrochés + subs
	var kp := MeshKit.new()
	var n := 12 if big else 8
	for sx in [-1, 1]:
		var px: float = sx * (xw + 1.6)
		var y := yr - 0.6
		var ang := 0.0
		var zc := zf + 0.8
		kp.boxp(Vector3(px, y + 0.15, zc), Vector3(1.3, 0.12, 0.8))
		kp.tube(Vector3(px, y + 0.2, zc), Vector3(px, rh + 0.3, zc - 0.3), 0.02)
		for i in n:
			var bt := Transform3D(Basis(Vector3.RIGHT, -ang), Vector3(px, y - 0.18, zc))
			kp.box(bt, Vector3(1.15, 0.34, 0.6))
			y -= 0.345 * cos(ang)
			zc += 0.345 * sin(ang)
			ang += deg_to_rad(1.0 + i * 0.6)
	for i in int(w / 1.4):
		kp.boxp(Vector3(-w / 2 + 0.7 + i * 1.4, 0.4, 0.3), Vector3(1.3, 0.8, 0.9))
	s.add_child(kp.node(col(Color(0.06, 0.06, 0.065), 0.55, 0.2)))
	# instruments : estrade batterie, amplis, retours
	var ki := MeshKit.new()
	ki.boxp(Vector3(0, dh + 0.3, -d * 0.62), Vector3(4.0, 0.6, 3.0))
	for i in 3:
		ki.boxp(Vector3(-w * 0.3 + i * w * 0.3, dh + 0.25, -1.2), Vector3(0.8, 0.5, 0.5), Color.WHITE, 0.0)
	ki.boxp(Vector3(-w * 0.3, dh + 0.55, -d * 0.45), Vector3(0.8, 1.1, 0.4))
	ki.boxp(Vector3(w * 0.3, dh + 0.55, -d * 0.45), Vector3(0.8, 1.1, 0.4))
	s.add_child(ki.node(col(Color(0.08, 0.08, 0.09), 0.6)))
	var kdr := MeshKit.new()
	for p in [Vector3(-0.6, 0, 0), Vector3(0.6, 0, 0), Vector3(0, 0, 0.4)]:
		var c: Vector3 = Vector3(0, dh + 0.6, -d * 0.62) + p
		kdr.tube(c + Vector3(0, 0.25, 0), c + Vector3(0, 0.75, 0), 0.28, 12)
	s.add_child(kdr.node(col(Color(0.7, 0.05, 0.08), 0.3, 0.2)))
	# barrière anti-écrasement (crash barrier) à 2 m du nez de scène, sorties latérales
	var kb := MeshKit.new()
	var bz := 2.2
	var half := w / 2 + 3.0
	var x := -half
	while x < half - 0.01:
		var cx := x + 0.5
		kb.boxp(Vector3(cx, 0.65, bz), Vector3(0.98, 1.0, 0.04))
		kb.tube(Vector3(x + 0.02, 1.2, bz), Vector3(x + 0.98, 1.2, bz), 0.035)
		kb.boxp(Vector3(cx, 0.015, bz + 0.5), Vector3(0.98, 0.03, 1.0))
		kb.tube(Vector3(cx - 0.4, 1.15, bz), Vector3(cx - 0.4, 0.05, bz - 0.9), 0.03)
		kb.tube(Vector3(cx + 0.4, 1.15, bz), Vector3(cx + 0.4, 0.05, bz - 0.9), 0.03)
		x += 1.0
	for sx in [-1, 1]:
		for i in 3:
			var a0 := Vector3(sx * (half + i * 0.95), 0.65, bz + i * 0.3)
			kb.boxp(a0 + Vector3(sx * 0.45, 0, 0), Vector3(0.95, 1.0, 0.04), Color.WHITE, sx * 0.3)
	s.add_child(kb.node(col(Color(0.55, 0.57, 0.6), 0.4, 0.85)))
	# projecteurs asservis (lyres) sur la poutre avant et au sol
	var lyres := []
	var nl := 8 if big else 5
	for i in nl:
		lyres.append(Vector3(-xw + 1.5 + (2 * xw - 3.0) * i / (nl - 1), yr - 0.45, zf))
	for i in (6 if big else 3):
		lyres.append(Vector3(-w * 0.4 + w * 0.8 * i / ((6 if big else 3) - 1), dh + 0.2, -d + 1.6))
	var head_m := col(Color(0.05, 0.05, 0.055), 0.4, 0.4)
	for i in lyres.size():
		var pivot := Node3D.new()
		pivot.position = lyres[i]
		s.add_child(pivot)
		var hm := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.32, 0.32, 0.45)
		hm.mesh = bm; hm.material_override = head_m
		pivot.add_child(hm)
		var lens := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 0.02
		lens.mesh = cm
		lens.rotation.x = PI / 2
		lens.position = Vector3(0, 0, -0.235)
		var lm := StandardMaterial3D.new(); lm.emission_enabled = true; lm.albedo_color = Color.BLACK
		lens.material_override = lm
		pivot.add_child(lens)
		var sp := SpotLight3D.new()
		sp.spot_range = 70.0 if big else 45.0
		sp.spot_angle = 4.5
		sp.spot_attenuation = 0.6
		sp.light_volumetric_fog_energy = 6.0
		sp.shadow_enabled = false
		sp.position = Vector3(0, 0, -0.25)
		pivot.add_child(sp)
		var beam := MeshInstance3D.new()
		beam.mesh = _beam_mesh(sp.spot_range * 0.75, sp.spot_angle)
		var bmat := shader_mat("res://shaders/beam.gdshader")
		beam.material_override = bmat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(beam)
		spots.append([pivot, rng.randf() * TAU + i * 0.7, s, sp, lm, i >= nl, big, bmat])
	# lumières de face (wash)
	for sx in [-1.0, -0.3, 0.3, 1.0]:
		var o := SpotLight3D.new()
		o.spot_range = 40.0; o.spot_angle = 35.0
		o.light_color = Color(1.0, 0.85, 0.7)
		o.position = Vector3(sx * w * 0.4, yr - 0.6, zf + 0.3)
		o.light_volumetric_fog_energy = 0.4
		s.add_child(o)
		o.look_at(s.to_global(Vector3(sx * w * 0.3, dh + 1.0, -d * 0.4)))
		night_lights.append([o, 3.0])
	# musiciens sur scène
	_people(s, [[Vector3(-w * 0.25, dh, -2.5), 0.0], [Vector3(0, dh, -2.0), 0.0], [Vector3(w * 0.25, dh, -2.6), 0.0], [Vector3(0, dh + 0.6, -d * 0.62 + 0.9), 0.0]], 1.6, Color(0.1, 0.1, 0.1))
	# agents de sécurité dans le pit, face au public
	var agents := []
	for i in (7 if big else 4):
		agents.append([Vector3(-w / 2 + w * i / ((7 if big else 4) - 1), 0, bz - 0.8), PI])
	_people(s, agents, 0.0, Color(1.0, 0.55, 0.05))
	# régie lumière arrière-scène : groupe électrogène
	prop("portable_generator", Vector3(xw + 3, 0, zb - 2), 0.3, 1.6, s)
	prop("utility_box_01", Vector3(-xw - 2, 0, zb - 1), 0.0, 1.0, s)
	prop("flood_lights", Vector3(xw + 4, 1.0, zb - 4), PI, 1.2, s)
	return s

var beam_meshes := {}
func _beam_mesh(l: float, ang: float) -> ArrayMesh:
	var key := "%f" % l
	if beam_meshes.has(key):
		return beam_meshes[key]
	var k := MeshKit.new()
	k.cone(Vector3(0, 0, -0.25), Vector3(0, 0, -l), 0.11, l * tan(deg_to_rad(ang * 0.5)), 16)
	beam_meshes[key] = k.mesh()
	return beam_meshes[key]

func _foh(p: Vector3) -> void:
	var k := MeshKit.new(0.5)
	k.boxp(p + Vector3(0, 0.25, 0), Vector3(7, 0.5, 5))
	root.add_child(k.node(pbr("brown_planks_05", Color(0.5, 0.48, 0.45))))
	var kt := MeshKit.new()
	for c in [Vector3(-3.4, 0, -2.4), Vector3(3.4, 0, -2.4), Vector3(-3.4, 0, 2.4), Vector3(3.4, 0, 2.4)]:
		kt.tube(p + c + Vector3(0, 0.5, 0), p + c + Vector3(0, 3.2, 0), 0.04)
	root.add_child(kt.node(col(Color(0.8, 0.8, 0.8), 0.3, 0.9)))
	var kr := MeshKit.new()
	kr.quad(p + Vector3(-3.6, 3.2, -2.6), p + Vector3(3.6, 3.2, -2.6), p + Vector3(3.6, 4.0, 0), p + Vector3(-3.6, 4.0, 0), Vector3(0, 1, -0.3).normalized())
	kr.quad(p + Vector3(-3.6, 4.0, 0), p + Vector3(3.6, 4.0, 0), p + Vector3(3.6, 3.2, 2.6), p + Vector3(-3.6, 3.2, 2.6), Vector3(0, 1, 0.3).normalized())
	root.add_child(kr.node(col(Color(0.92, 0.92, 0.9), 0.8, 0.0, true)))
	var kd := MeshKit.new()
	kd.boxp(p + Vector3(-1.2, 0.95, -1.0), Vector3(2.0, 0.9, 1.0))
	kd.boxp(p + Vector3(1.4, 0.95, -1.0), Vector3(1.6, 0.9, 1.0))
	root.add_child(kd.node(col(Color(0.1, 0.1, 0.11), 0.5)))
	omni(p + Vector3(0, 2.6, 0), Color(0.5, 0.6, 1.0), 0.8, 6.0)
	_heras_line([p + Vector3(-5, 0, -4), p + Vector3(5, 0, -4), p + Vector3(5, 0, 4), p + Vector3(-5, 0, 4), p + Vector3(-5, 0, -4)], 1.1)
	_people(root, [[p + Vector3(-1.2, 0.5, -0.3), 0.0], [p + Vector3(1.3, 0.5, -0.2), 0.0], [p + Vector3(0, 0.5, 1.0), 0.0]], 0.0, Color(0.1, 0.1, 0.12))

# ---------------------------------------------------------------- humains
var human_mesh: ArrayMesh

func _human() -> ArrayMesh:
	if human_mesh:
		return human_mesh
	# silhouette pieds en 0, face vers -Z ; les zones (pantalon, t-shirt, peau, cheveux) sont déduites dans le shader
	var k := MeshKit.new()
	for sx in [-1, 1]:
		k.rbox(Vector3(sx * 0.095, 0.05, -0.03), Vector3(0.11, 0.1, 0.27), 0.04, Color.WHITE, 0.0, 1)
		k.cone(Vector3(sx * 0.095, 0.08, 0), Vector3(sx * 0.1, 0.92, 0), 0.058, 0.085, 7)
		k.cone(Vector3(sx * 0.235, 1.41, 0), Vector3(sx * 0.27, 0.9, 0.01), 0.058, 0.043, 7)
		k.sphere(Vector3(sx * 0.272, 0.86, 0.01), Vector3(0.042, 0.06, 0.035), 4, 6)
	k.rbox(Vector3(0, 0.93, 0), Vector3(0.34, 0.18, 0.2), 0.07, Color.WHITE, 0.0, 1)
	k.rbox(Vector3(0, 1.2, 0), Vector3(0.38, 0.5, 0.22), 0.09, Color.WHITE, 0.0, 2)
	k.cone(Vector3(0, 1.43, 0), Vector3(0, 1.56, 0), 0.05, 0.045, 7)
	k.sphere(Vector3(0, 1.645, 0), Vector3(0.098, 0.118, 0.11), 7, 10)
	k.sphere(Vector3(0, 1.62, -0.105), Vector3(0.018, 0.025, 0.02), 3, 4)
	human_mesh = k.mesh()
	return human_mesh

func _crowd_mm(parent: Node3D, items: Array, energy: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _human()
	mm.instance_count = items.size()
	for i in items.size():
		var it: Array = items[i]
		mm.set_instance_transform(i, it[0])
		mm.set_instance_color(i, it[1])
		mm.set_instance_custom_data(i, it[2])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := shader_mat("res://shaders/crowd.gdshader")
	m.set_shader_parameter("energy", energy)
	crowd_mats.append([m, energy])
	mi.material_override = m
	parent.add_child(mi)

func _shirt() -> Color:
	var c := [Color(0.9, 0.9, 0.88), Color(0.08, 0.08, 0.1), Color(0.75, 0.1, 0.12), Color(0.15, 0.3, 0.7), Color(0.95, 0.75, 0.15),
		Color(0.2, 0.55, 0.3), Color(0.9, 0.45, 0.6), Color(0.45, 0.45, 0.5), Color(0.95, 0.5, 0.1), Color(0.3, 0.7, 0.85)]
	return c[rng.randi() % c.size()] * rng.randf_range(0.7, 1.05)

## personnes isolées : liste de [position locale, yaw]
func _people(parent: Node3D, list: Array, energy: float, shirt: Color) -> void:
	var items := []
	for p in list:
		var tr := Transform3D(Basis(Vector3.UP, p[1] + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.08)), p[0])
		items.append([tr, shirt if shirt.a > 0.5 else _shirt(), Color(rng.randf(), 0.0 if energy == 0.0 else 2.0, rng.randf(), rng.randf())])
	_crowd_mm(parent, items, energy)

func _crowd() -> void:
	# foule devant la scène principale : dense à l'avant, éventail vers l'arrière, trou autour de la régie
	for st in [[Vector3(0, 0, -52), 0.0, 22.0, 46.0, 0.58, Vector3(0, 0, -20)], [Vector3(78, 0, -8), -PI / 2, 14.0, 26.0, 0.62, Vector3(1000, 0, 0)]]:
		var o: Vector3 = st[0]
		var b := Basis(Vector3.UP, st[1])
		var w: float = st[2]; var depth: float = st[3]; var sp: float = st[4]
		var foh: Vector3 = st[5]
		var items := []
		var z := 3.4
		while z < depth:
			var hw := w / 2 + 2.0 + z * 0.42
			var x := -hw
			while x < hw:
				var lp := Vector3(x + rng.randf_range(-0.22, 0.22), 0, z + rng.randf_range(-0.22, 0.22))
				var dens := clampf(1.1 - pow(z / depth, 1.3), 0.06, 1.0) * clampf((hw - absf(x)) / 4.0, 0.0, 1.0)
				var wp := o + b * lp
				if rng.randf() < dens and (wp - foh).length() > 6.5 and not (st[1] == 0.0 and absf(wp.x) < 2.0 and wp.z > -21 and wp.z < -14):
					var to := (o + b * Vector3(0, 0, -6)) - wp
					var yaw := atan2(-to.x, -to.z) + rng.randf_range(-0.35, 0.35)
					if rng.randf() < 0.05:
						yaw += PI
					var tr := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)), wp)
					var front := z < depth * 0.35
					var typ := 1.0 if (front and rng.randf() < 0.45) else (2.0 if rng.randf() < (0.18 if front else 0.06) else 0.0)
					items.append([tr, _shirt(), Color(rng.randf(), typ, rng.randf(), rng.randf())])
				x += sp
			z += sp
		_crowd_mm(root, items, 1.0)
	# promeneurs : bars, food court, allées
	var calm := []
	var zones := [[Vector3(-32, 0, 36), 16.0, 120], [Vector3(-46, 0, -18), 8.0, 50], [Vector3(42, 0, -38), 7.0, 30], [Vector3(0, 0, 45), 5.0, 40],
		[Vector3(10, 0, 15), 30.0, 70], [Vector3(48, 0, 33), 6.0, 20], [Vector3(0, 0, 72), 10.0, 40]]
	for zn in zones:
		for i in zn[2]:
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * zn[1]
			var p: Vector3 = zn[0] + Vector3(cos(a) * r, 0, sin(a) * r * 0.7)
			var blocked := false
			for ix in 4:
				for iz in 2:
					var tp := Vector3(-44 + ix * 6.0, 0, 33.5 + iz * 5.0)
					if absf(p.x - tp.x) < 1.9 and absf(p.z - tp.z) < 1.6:
						blocked = true
			if blocked:
				continue
			var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)), p)
			calm.append([tr, _shirt(), Color(rng.randf(), 0.0, rng.randf(), rng.randf())])
	_crowd_mm(root, calm, 0.25)

# ---------------------------------------------------------------- bars, restauration
func _container(p: Vector3, yaw: float, tint: Color, title: String) -> Node3D:
	var n := Node3D.new()
	n.position = p; n.rotation.y = yaw
	root.add_child(n)
	var k := MeshKit.new(0.5)
	k.boxp(Vector3(0, 1.3, -0.6), Vector3(6.06, 2.59, 1.2))   # demi-container arrière (ouvert côté public)
	k.boxp(Vector3(0, 2.52, 0.6), Vector3(6.06, 0.15, 1.2))
	for sx in [-1, 1]:
		k.boxp(Vector3(sx * 2.98, 1.3, 0.6), Vector3(0.1, 2.59, 1.2))
	var mat := pbr("box_profile_metal_sheet", tint, 1.0)
	n.add_child(k.node(mat))
	var kc := MeshKit.new(0.5)
	kc.boxp(Vector3(0, 0.55, 1.1), Vector3(5.8, 1.1, 0.5))
	kc.boxp(Vector3(0, 1.12, 1.2), Vector3(6.0, 0.06, 0.75))
	n.add_child(kc.node(pbr("brown_planks_05", Color(0.8, 0.7, 0.6))))
	# auvent
	var ka := MeshKit.new()
	ka.box(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 2.75, 2.0)), Vector3(6.4, 0.05, 2.2))
	n.add_child(ka.node(col(Color(0.92, 0.9, 0.85), 0.9, 0.0, true)))
	# étagères + bouteilles lumineuses
	var kb := MeshKit.new()
	for i in 24:
		kb.boxp(Vector3(-2.6 + (i % 12) * 0.47, 1.35 + (i / 12) * 0.45, -1.05), Vector3(0.09, 0.3, 0.09))
	n.add_child(kb.node(glow(Color(1.0, 0.6, 0.2), 2.0, 0.6)))
	var ks := MeshKit.new()
	ks.boxp(Vector3(0, 3.1, 0.2), Vector3(2.4, 0.6, 0.12))
	n.add_child(ks.node(glow(Color(1.0, 0.85, 0.5), 2.5, 1.0)))
	label(title, Vector3(0, 3.1, 0.3), 0.5, Color(0.1, 0.05, 0.02), n)
	omni(Vector3(0, 2.3, 1.2), Color(1.0, 0.75, 0.45), 1.6, 7.0, n)
	_people(n, [[Vector3(-1.8, 0, -0.1), PI], [Vector3(0.3, 0, -0.2), PI], [Vector3(2.0, 0, -0.1), PI]], 0.0, Color(0.1, 0.1, 0.12))
	return n

func _bars() -> void:
	_container(Vector3(-50, 0, -30), PI / 2, Color(0.75, 0.15, 0.12), "BAR")
	_container(Vector3(-50, 0, -8), PI / 2, Color(0.15, 0.35, 0.6), "BAR")
	_container(Vector3(44, 0, -44), -PI / 2 + 0.3, Color(0.2, 0.5, 0.3), "BAR")
	_container(Vector3(-50, 0, 8), PI / 2, Color(0.9, 0.7, 0.2), "TOKENS")
	for p in [Vector3(-46, 0, -36), Vector3(-46.5, 0, -24), Vector3(-46, 0, -14), Vector3(-46.5, 0, -2), Vector3(40, 0, -38)]:
		prop("wooden_barrels_01", p, rng.randf() * TAU, 1.1)
	for i in 6:
		prop("wooden_crate_01", Vector3(-54.5, 0.34 * (i % 2), -32 + i * 0.9), 0.0, 1.0)
	prop("CoffeeCart_01", Vector3(-44, 0, 10), -PI / 2, 1.2)

func _wheels(n: Node3D, xs: Array, half: float, r: float, w := 0.28) -> void:
	var kw := MeshKit.new()
	var kh := MeshKit.new()
	for wx in xs:
		for sz in [-1, 1]:
			kw.tube(Vector3(wx, r, sz * (half - w)), Vector3(wx, r, sz * half), r, 16)
			kw.cone(Vector3(wx, r, sz * half), Vector3(wx, r, sz * (half + 0.001)), r, 0.0, 16)
			kh.cone(Vector3(wx, r, sz * (half + 0.004)), Vector3(wx, r, sz * (half + 0.03)), r * 0.62, r * 0.45, 12)
	n.add_child(kw.node(col(Color(0.035, 0.035, 0.035), 0.85)))
	n.add_child(kh.node(col(Color(0.7, 0.72, 0.75), 0.3, 0.9)))

func _truck(p: Vector3, yaw: float, body: Color, title: String, accent: Color) -> void:
	var n := Node3D.new()
	n.position = p; n.rotation.y = yaw
	root.add_child(n)
	# carrosserie arrondie : caisse + cabine (côté service = +z)
	var k := MeshKit.new()
	k.rbox(Vector3(-0.7, 1.98, 0), Vector3(4.9, 2.55, 2.3), 0.18)
	k.rbox(Vector3(2.65, 1.5, 0), Vector3(1.9, 1.75, 2.2), 0.32)
	k.rbox(Vector3(3.5, 0.75, 0), Vector3(0.35, 0.45, 2.25), 0.08)
	n.add_child(k.node(col(body, 0.3, 0.35)))
	var kband := MeshKit.new()
	kband.rbox(Vector3(-0.7, 0.95, 0), Vector3(4.92, 0.28, 2.32), 0.05)
	kband.rbox(Vector3(-0.7, 3.12, 0), Vector3(4.92, 0.12, 2.32), 0.04)
	n.add_child(kband.node(col(accent, 0.4, 0.2)))
	var kc := MeshKit.new()
	kc.boxp(Vector3(0.2, 0.62, 0), Vector3(6.4, 0.25, 2.0))
	kc.rbox(Vector3(3.72, 0.55, 0), Vector3(0.2, 0.3, 2.3), 0.06)
	for sz in [-1, 1]:
		kc.boxp(Vector3(3.1, 2.0, sz * 1.25), Vector3(0.05, 0.25, 0.15))
	kc.rbox(Vector3(-0.2, 3.35, 0), Vector3(0.8, 0.22, 0.8), 0.05)
	n.add_child(kc.node(col(Color(0.06, 0.06, 0.07), 0.6, 0.3)))
	var kg := MeshKit.new()
	kg.box(Transform3D(Basis(Vector3.FORWARD, 0.25), Vector3(3.58, 1.95, 0)), Vector3(0.04, 0.85, 1.95))
	for sz in [-1, 1]:
		kg.boxp(Vector3(2.55, 1.95, sz * 1.105), Vector3(1.1, 0.6, 0.02))
	n.add_child(kg.node(col(Color(0.04, 0.06, 0.08), 0.05, 0.7)))
	var kl := MeshKit.new()
	for sz in [-1, 1]:
		kl.rbox(Vector3(3.62, 0.95, sz * 0.82), Vector3(0.05, 0.16, 0.32), 0.03)
	n.add_child(kl.node(glow(Color(1, 0.95, 0.85), 2.0, 0.0)))
	# trappe de service ouverte : intérieur éclairé, inox, volet relevé, comptoir
	var ki := MeshKit.new()
	ki.boxp(Vector3(-0.7, 1.98, 1.13), Vector3(3.4, 1.2, 0.03))
	n.add_child(ki.node(glow(Color(1.0, 0.82, 0.6), 1.4, 0.7)))
	var kx := MeshKit.new()
	kx.boxp(Vector3(-0.7, 2.62, 1.16), Vector3(3.6, 0.08, 0.05))
	kx.boxp(Vector3(-0.7, 1.34, 1.16), Vector3(3.6, 0.08, 0.05))
	for sx in [-1, 1]:
		kx.boxp(Vector3(-0.7 + sx * 1.78, 1.98, 1.16), Vector3(0.06, 1.3, 0.05))
	kx.boxp(Vector3(-0.7, 1.33, 1.4), Vector3(3.6, 0.05, 0.5))
	for i in 3:
		kx.boxp(Vector3(-1.9 + i * 1.2, 1.6, 0.9), Vector3(0.6, 0.4, 0.4))
	n.add_child(kx.node(col(Color(0.8, 0.82, 0.84), 0.25, 0.95)))
	var kf := MeshKit.new()
	kf.box(Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(-0.7, 2.75, 1.6)), Vector3(3.6, 0.05, 1.0))
	n.add_child(kf.node(col(accent, 0.45, 0.2)))
	_wheels(n, [-2.3, -1.3, 2.55], 1.1, 0.45)
	label(title, Vector3(-0.7, 2.95, 1.16), 0.5, Color.WHITE, n)
	label(title, Vector3(-0.7, 2.25, -1.16), 0.7, accent, n, PI)
	var menu := MeshKit.new()
	menu.rbox(Vector3(-0.7, 0.95, 2.4), Vector3(0.9, 1.2, 0.06), 0.03)
	n.add_child(menu.node(glow(Color(0.95, 0.95, 0.9), 0.9, 0.6)))
	var kst := MeshKit.new()
	kst.tube(Vector3(-0.7, 0.0, 2.4), Vector3(-0.7, 0.4, 2.4), 0.03)
	n.add_child(kst.node(col(Color(0.1, 0.1, 0.1), 0.5, 0.5)))
	omni(Vector3(-0.7, 2.4, 1.7), Color(1.0, 0.8, 0.55), 1.4, 6.0, n)
	_people(n, [[Vector3(-1.4, 0.6, 0.4), PI], [Vector3(0.1, 0.6, 0.3), PI]], 0.0, Color(0.95, 0.95, 0.95))
	prop("propane_tank", Vector3(-3.4, 0, -0.8), 0.0, 1.0, n)

func _food_court(c: Vector3) -> void:
	var trucks := [["BURGERS", Color(0.8, 0.12, 0.1), Color(1, 0.85, 0.2)], ["TACOS", Color(0.1, 0.45, 0.35), Color(1, 0.6, 0.2)],
		["CRÊPES", Color(0.95, 0.85, 0.7), Color(0.7, 0.2, 0.3)], ["PIZZA", Color(0.15, 0.15, 0.17), Color(0.95, 0.3, 0.15)],
		["FRITES", Color(1.0, 0.75, 0.1), Color(0.8, 0.1, 0.1)], ["VEGGIE", Color(0.4, 0.6, 0.25), Color(1, 1, 1)]]
	for i in 3:
		var t: Array = trucks[i]
		_truck(c + Vector3(-13 + i * 9.0, 0, -11), 0.0, t[1], t[0], t[2])
	for i in 3:
		var t: Array = trucks[i + 3]
		_truck(c + Vector3(-13 + i * 9.0, 0, 12), PI, t[1], t[0], t[2])
	for ix in 4:
		for iz in 2:
			prop("wooden_picnic_table", c + Vector3(-12 + ix * 6.0 + rng.randf_range(-0.6, 0.6), 0, -2.5 + iz * 5.0 + rng.randf_range(-0.5, 0.5)), PI / 2 + rng.randf_range(-0.15, 0.15), 1.0)
	prop("outdoor_table_chair_set_01", c + Vector3(13, 0, -2), 0.4)
	prop("outdoor_table_chair_set_01", c + Vector3(14, 0, 2.5), 1.4)
	for i in 4:
		prop("metal_trash_can", c + Vector3(-16 + i * 10.0, 0, 0.5 if i % 2 == 0 else -0.5), rng.randf() * TAU)
	# guirlandes guinguette
	var poles := [c + Vector3(-17, 0, -6), c + Vector3(17, 0, -6), c + Vector3(17, 0, 6), c + Vector3(-17, 0, 6), c + Vector3(0, 0, -6), c + Vector3(0, 0, 6)]
	var kp := MeshKit.new()
	for p in poles:
		kp.tube(p, p + Vector3(0, 5, 0), 0.07, 6)
	root.add_child(kp.node(pbr("brown_planks_05", Color(0.6, 0.5, 0.4))))
	var spans := [[0, 4], [4, 1], [3, 5], [5, 2], [0, 5], [4, 3], [4, 2], [1, 5], [0, 3], [1, 2]]
	var kc := MeshKit.new()
	var bulbs := []
	for sp in spans:
		var a: Vector3 = poles[sp[0]] + Vector3(0, 4.8, 0)
		var b: Vector3 = poles[sp[1]] + Vector3(0, 4.8, 0)
		var prev := a
		var nseg := 24
		for i in range(1, nseg + 1):
			var f := float(i) / nseg
			var q := a.lerp(b, f) - Vector3(0, sin(f * PI) * 1.1, 0)
			kc.tube(prev, q, 0.012, 3)
			prev = q
			if i % 2 == 0 and i < nseg:
				bulbs.append(q - Vector3(0, 0.08, 0))
	root.add_child(kc.node(col(Color(0.02, 0.02, 0.02), 0.8), false))
	var kb := MeshKit.new()
	for q in bulbs:
		kb.sphere(q, Vector3(0.06, 0.07, 0.06), 3, 5)
	var bm := kb.node(glow(Color(1.0, 0.72, 0.35), 6.0, 0.4), false)
	root.add_child(bm)
	for p in [c + Vector3(-9, 3.6, 0), c + Vector3(9, 3.6, 0)]:
		omni(p, Color(1.0, 0.7, 0.4), 1.8, 14.0)

func _toilets(p: Vector3) -> void:
	var k := MeshKit.new()
	var kr := MeshKit.new()
	var kd := MeshKit.new()
	for i in 10:
		var c := p + Vector3(-6.3 + i * 1.4, 0, 0)
		k.boxp(c + Vector3(0, 1.15, 0), Vector3(1.15, 2.3, 1.2))
		kr.boxp(c + Vector3(0, 2.35, 0), Vector3(1.2, 0.1, 1.25))
		kd.boxp(c + Vector3(0, 1.05, 0.61), Vector3(0.85, 1.9, 0.03))
	root.add_child(k.node(col(Color(0.1, 0.35, 0.75), 0.4, 0.0)))
	root.add_child(kr.node(col(Color(0.92, 0.92, 0.92), 0.5)))
	root.add_child(kd.node(col(Color(0.08, 0.28, 0.6), 0.5)))
	label("TOILETTES", p + Vector3(0, 3.2, 0.7), 0.6, Color.WHITE)
	var kp := MeshKit.new()
	kp.tube(p + Vector3(-7.2, 0, 0.7), p + Vector3(-7.2, 3.6, 0.7), 0.05)
	kp.tube(p + Vector3(7.2, 0, 0.7), p + Vector3(7.2, 3.6, 0.7), 0.05)
	kp.boxp(p + Vector3(0, 3.2, 0.65), Vector3(4, 0.7, 0.05))
	root.add_child(kp.node(col(Color(0.1, 0.1, 0.12), 0.6)))
	omni(p + Vector3(0, 3.0, 2.0), Color(0.85, 0.9, 1.0), 1.2, 10.0)

# ---------------------------------------------------------------- accès, clôtures
func _heras_line(pts: Array, h := 2.0, banner := false) -> void:
	heras_line(pts, h, banner)

func heras_line(pts: Array, h := 2.0, banner := false) -> void:
	var kf := MeshKit.new()
	var km := MeshKit.new()
	var kfeet := MeshKit.new()
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		var n := int(ceil(l / 3.5))
		for j in n:
			var p0 := a.lerp(b, float(j) / n); var p1 := a.lerp(b, float(j + 1) / n)
			var base := 0.12
			kf.tube(p0 + Vector3(0, base, 0), p0 + Vector3(0, base + h, 0), 0.02, 5)
			kf.tube(p1 + Vector3(0, base, 0), p1 + Vector3(0, base + h, 0), 0.02, 5)
			kf.tube(p0 + Vector3(0, base + h, 0), p1 + Vector3(0, base + h, 0), 0.02, 5)
			kf.tube(p0 + Vector3(0, base + 0.05, 0), p1 + Vector3(0, base + 0.05, 0), 0.02, 5)
			var nrm := (p1 - p0).cross(Vector3.UP).normalized()
			km.quad(p0 + Vector3(0, base + h, 0), p1 + Vector3(0, base + h, 0), p1 + Vector3(0, base, 0), p0 + Vector3(0, base, 0), nrm, Vector2.ZERO, Vector2(p0.distance_to(p1) / 3.5, 1.0))
			var dir := (p1 - p0).normalized()
			kfeet.box(Transform3D(Basis.looking_at(nrm, Vector3.UP), p0 + Vector3(0, 0.07, 0)), Vector3(0.2, 0.14, 0.65))
	root.add_child(kf.node(col(Color(0.7, 0.72, 0.74), 0.35, 0.85)))
	var fm := shader_mat("res://shaders/fence.gdshader")
	fm.set_shader_parameter("cells", Vector2(35.0, 20.0 * h / 2.0))
	fm.set_shader_parameter("banner", 1.0 if banner else 0.0)
	root.add_child(km.node(fm))
	root.add_child(kfeet.node(col(Color(0.5, 0.5, 0.48), 0.9)))

func _fences(backstage := true, south := true) -> void:
	var x0 := -98.0; var x1 := 108.0; var z0 := -92.0; var z1 := 76.0
	if south:
		_heras_line([Vector3(-16, 0, z1), Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(16, 0, z1)], 2.0, true)
	else:
		_heras_line([Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1)], 2.0, true)
	if not backstage:
		return
	# arrière-scène (backstage) séparé
	_heras_line([Vector3(-30, 0, -70), Vector3(30, 0, -70)])
	_heras_line([Vector3(92, 0, -30), Vector3(92, 0, 14)])

func _entrance(p: Vector3, with_queue := true) -> void:
	var alu := col(Color(0.8, 0.82, 0.84), 0.35, 0.9)
	var k := MeshKit.new()
	k.truss(p + Vector3(-15, 0, 0), p + Vector3(-15, 6.5, 0), 0.39)
	k.truss(p + Vector3(15, 0, 0), p + Vector3(15, 6.5, 0), 0.39)
	k.truss(p + Vector3(-15.2, 6.5, 0), p + Vector3(15.2, 6.5, 0), 0.39)
	root.add_child(k.node(alu))
	var kb := MeshKit.new()
	kb.boxp(p + Vector3(0, 7.6, 0), Vector3(16, 1.8, 0.1))
	root.add_child(kb.node(col(Color(0.08, 0.05, 0.15), 0.8)))
	label("RÉGIE FESTIVAL", p + Vector3(0, 7.75, 0.07), 1.4, Color(1, 0.8, 0.3), self, 0.0)
	label("RÉGIE FESTIVAL", p + Vector3(0, 7.75, -0.07), 1.4, Color(1, 0.8, 0.3), self, PI)
	label("ENTRÉE", p + Vector3(0, 7.05, 0.07), 0.5, Color.WHITE)
	# files d'attente : couloirs droits parallèles en Heras, couloir de sortie séparé à l'est
	for i in 7:
		var x := -12.0 + i * 4.0
		_heras_line([p + Vector3(x, 0, 2), p + Vector3(x, 0, 18)], 1.2)
	label("SORTIE", p + Vector3(14, 2.3, 18.3), 0.5, Color(0.3, 1.0, 0.4))
	# fouille / contrôle billets : petites tentes
	var kt := MeshKit.new()
	for i in 6:
		var c := p + Vector3(-10.0 + i * 4.0, 0, 3.5)
		kt.quad(c + Vector3(-1.5, 2.4, -1.2), c + Vector3(1.5, 2.4, -1.2), c + Vector3(1.5, 3.1, 0), c + Vector3(-1.5, 3.1, 0), Vector3(0, 1, -0.5).normalized())
		kt.quad(c + Vector3(-1.5, 3.1, 0), c + Vector3(1.5, 3.1, 0), c + Vector3(1.5, 2.4, 1.2), c + Vector3(-1.5, 2.4, 1.2), Vector3(0, 1, 0.5).normalized())
	root.add_child(kt.node(col(Color(0.95, 0.95, 0.95), 0.8, 0.0, true)))
	var agents := []
	for i in 6:
		agents.append([p + Vector3(-10.0 + i * 4.0 + 0.8, 0, 3.6), 0.0])
	_people(root, agents, 0.0, Color(1.0, 0.55, 0.05))
	var queue := []
	for i in (6 if with_queue else 0):
		for j in rng.randi_range(4, 12):
			queue.append([p + Vector3(-10.0 + i * 4.0 + rng.randf_range(-0.4, 0.4), 0, 5.5 + j * 0.75), 0.0])
	if queue.size() > 0:
		_people(root, queue, 0.0, Color(0, 0, 0, 0))
	for x in [-24.0, -18.0, 18.0, 24.0]:
		prop("planter_box_01", p + Vector3(x, 0, 8), 0.0, 1.5)
	for x in range(-27, 28, 3):
		prop("concrete_road_barrier", p + Vector3(x, 0, 30), 0.0, 1.0)
	for x in [-30.0, -15.0, 15.0, 30.0]:
		var l := prop("street_lamp_01", p + Vector3(x, 0, 26), PI, 1.3)
		omni(p + Vector3(x, 4.8, 26), Color(1.0, 0.8, 0.55), 2.0, 16.0)
	# cars sur la route
	for i in 3:
		_coach(Vector3(-60 + i * 16.0, 0, ROAD_Z - 3.5), PI / 2, [Color(0.95, 0.95, 0.95), Color(0.1, 0.3, 0.7), Color(0.85, 0.1, 0.1)][i])
	for i in 9:
		_car(Vector3(40 + i * 9.0 + rng.randf() * 2, 0, ROAD_Z + 2.5), -PI / 2 if i % 3 else PI / 2)

func _coach(p: Vector3, yaw: float, c: Color) -> void:
	var n := Node3D.new(); n.position = p; n.rotation.y = yaw; root.add_child(n)
	var k := MeshKit.new()
	k.rbox(Vector3(0, 1.85, 0), Vector3(2.55, 3.1, 12.0), 0.35)
	n.add_child(k.node(col(c, 0.25, 0.35)))
	var ks := MeshKit.new()
	ks.rbox(Vector3(0, 1.0, 0), Vector3(2.57, 0.25, 11.6), 0.06)
	n.add_child(ks.node(col(c.darkened(0.5), 0.4, 0.3)))
	var g := MeshKit.new()
	g.rbox(Vector3(0, 2.35, -0.4), Vector3(2.59, 1.05, 10.4), 0.2)
	g.rbox(Vector3(0, 2.0, 5.82), Vector3(2.3, 1.9, 0.4), 0.15)
	g.boxp(Vector3(1.28, 1.6, 4.6), Vector3(0.03, 2.2, 0.9))
	n.add_child(g.node(col(Color(0.03, 0.045, 0.06), 0.04, 0.7)))
	var kl := MeshKit.new()
	for sx in [-1, 1]:
		kl.rbox(Vector3(sx * 0.95, 0.75, 6.0), Vector3(0.4, 0.15, 0.04), 0.03)
	n.add_child(kl.node(glow(Color(1, 0.97, 0.9), 2.0, 0.0)))
	var kr := MeshKit.new()
	for sx in [-1, 1]:
		kr.rbox(Vector3(sx * 0.95, 0.75, -6.0), Vector3(0.35, 0.3, 0.04), 0.03)
	n.add_child(kr.node(glow(Color(1, 0.1, 0.05), 1.5, 0.1)))
	var n2 := Node3D.new(); n2.rotation.y = PI / 2; n.add_child(n2)
	_wheels(n2, [-3.6, -2.4, 4.0], 1.28, 0.5, 0.3)

func _car(p: Vector3, yaw: float) -> void:
	var n := Node3D.new(); n.position = p; n.rotation.y = yaw; root.add_child(n)
	var cc: Color = [Color(0.8, 0.8, 0.82), Color(0.05, 0.05, 0.06), Color(0.6, 0.05, 0.05), Color(0.1, 0.2, 0.45), Color(0.9, 0.9, 0.9), Color(0.35, 0.36, 0.38)][rng.randi() % 6]
	var k := MeshKit.new()
	k.rbox(Vector3(0, 0.68, 0), Vector3(1.8, 0.66, 4.3), 0.22)
	k.rbox(Vector3(0, 1.18, 0.25), Vector3(1.6, 0.6, 2.3), 0.28)
	n.add_child(k.node(col(cc, 0.2, 0.6)))
	var g := MeshKit.new()
	g.rbox(Vector3(0, 1.2, 0.25), Vector3(1.62, 0.46, 2.1), 0.2)
	n.add_child(g.node(col(Color(0.03, 0.04, 0.05), 0.04, 0.7)))
	var hl := MeshKit.new()
	for sx in [-1, 1]:
		hl.rbox(Vector3(sx * 0.62, 0.78, -2.13), Vector3(0.35, 0.12, 0.05), 0.03)
	n.add_child(hl.node(glow(Color(1, 0.95, 0.85), 3.0, 0.0)))
	var tl := MeshKit.new()
	for sx in [-1, 1]:
		tl.rbox(Vector3(sx * 0.65, 0.85, 2.13), Vector3(0.3, 0.12, 0.05), 0.03)
	n.add_child(tl.node(glow(Color(1, 0.08, 0.04), 2.0, 0.1)))
	var n2 := Node3D.new(); n2.rotation.y = PI / 2; n.add_child(n2)
	_wheels(n2, [-1.35, 1.35], 0.9, 0.33, 0.22)

# ---------------------------------------------------------------- végétation
func _tree_mesh(kind: int, seed: int) -> ArrayMesh:
	var kt := MeshKit.new(1.0)
	var kl := MeshKit.new()
	var r := RandomNumberGenerator.new(); r.seed = seed
	var h := r.randf_range(4.5, 7.0) if kind == 0 else r.randf_range(9.0, 13.0)
	kt.tube(Vector3.ZERO, Vector3(r.randf_range(-0.2, 0.2), h * 0.6, r.randf_range(-0.2, 0.2)), 0.22 if kind == 0 else 0.18, 7)
	if kind == 0:
		for i in 9:
			var a := r.randf() * TAU
			var rr := r.randf_range(0.6, 2.2)
			var c := Vector3(cos(a) * rr, h * 0.6 + r.randf_range(0.2, 2.8), sin(a) * rr)
			kt.tube(Vector3(0, h * 0.5, 0), c * 0.8 + Vector3(0, h * 0.1, 0), 0.07, 4)
			var s := r.randf_range(1.3, 2.1)
			kl.sphere(c, Vector3(s, s * 0.8, s), 5, 8, Color(r.randf(), 0, 0), 0.35, seed + i)
	else:
		for i in 7:
			var y := h * (0.35 + i * 0.1)
			var s := lerpf(1.5, 0.5, i / 6.0)
			kl.sphere(Vector3(r.randf_range(-0.2, 0.2), y, r.randf_range(-0.2, 0.2)), Vector3(s, 1.1, s), 5, 8, Color(r.randf(), 0, 0), 0.3, seed + i)
	var m := kt.mesh(pbr("brown_planks_05", Color(0.45, 0.38, 0.32), 1.0))
	var fm := shader_mat("res://shaders/foliage.gdshader")
	if kind == 1:
		fm.set_shader_parameter("c1", Color(0.1, 0.2, 0.08))
		fm.set_shader_parameter("c2", Color(0.22, 0.34, 0.12))
	kl.append_to(m, fm)
	return m

func _trees() -> void:
	var meshes := []
	for i in 6:
		meshes.append(_tree_mesh(0 if i < 4 else 1, 100 + i))
	var lists := []
	for i in meshes.size():
		lists.append([])
	for i in 260:
		var p := Vector3.ZERO
		var side := rng.randi() % 4
		if side == 0: p = Vector3(rng.randf_range(-170, 180), 0, rng.randf_range(-150, -100))
		elif side == 1: p = Vector3(rng.randf_range(-180, -108), 0, rng.randf_range(-120, 95))
		elif side == 2: p = Vector3(rng.randf_range(118, 190), 0, rng.randf_range(-120, 95))
		else: p = Vector3(rng.randf_range(-200, 200), 0, rng.randf_range(290, 340))
		lists[rng.randi() % meshes.size()].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), p))
	# bosquets et haies dans la campagne
	for g in 45:
		var a := rng.randf() * TAU
		var r := rng.randf_range(260, 750)
		var c := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(c.x) < 210 and c.z > 90 and c.z < 320:
			continue
		for i in rng.randi_range(12, 45):
			var o := Vector3(rng.randf_range(-35, 35), 0, rng.randf_range(-20, 20))
			lists[rng.randi() % meshes.size()].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.6)), c + o))
	# arbres d'ombrage dans le site (food court, chill)
	for p in [Vector3(-60, 0, 30), Vector3(-62, 0, 44), Vector3(-8, 0, 55), Vector3(25, 0, 52), Vector3(70, 0, 40), Vector3(85, 0, 55), Vector3(-75, 0, -50), Vector3(-80, 0, -70), Vector3(95, 0, -70)]:
		lists[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
	for i in meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		mm.instance_count = lists[i].size()
		for j in lists[i].size():
			mm.set_instance_transform(j, lists[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		root.add_child(mi)

## Collines lointaines (anneau bruité) pour casser l'horizon plat.
func _hills() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 160
	var rings := [880.0, 1050.0, 1300.0, 1600.0]
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.004
	var pts := []
	for ri in rings.size():
		var row := []
		for i in seg + 1:
			var a := TAU * i / seg
			var r: float = rings[ri]
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var h := 0.0
			if ri > 0 and ri < rings.size() - 1:
				h = (noise.get_noise_2d(p.x, p.z) * 0.5 + 0.6) * (70.0 if ri == 1 else 130.0)
			elif ri == rings.size() - 1:
				h = 40.0
			p.y = h - 2.0
			row.append(p)
		pts.append(row)
	for ri in rings.size() - 1:
		for i in seg:
			var a: Vector3 = pts[ri][i]; var b: Vector3 = pts[ri][i + 1]; var c: Vector3 = pts[ri + 1][i + 1]; var d: Vector3 = pts[ri + 1][i]
			for v in [a, c, b, a, d, c]:
				st.set_uv(Vector2(v.x, v.z) * 0.02)
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := col(Color(0.16, 0.26, 0.09), 0.95, 0.0, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _grass_tufts() -> void:
	var gm := model_mesh("grass_medium_01")
	if gm == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = gm
	var trs := []
	# le long des clôtures et en lisière
	for i in 5000:
		var p := Vector3.ZERO
		var e := rng.randi() % 5
		if e == 0: p = Vector3(rng.randf_range(-98, 108), 0, -92 + rng.randf_range(-3, 3))
		elif e == 1: p = Vector3(-98 + rng.randf_range(-3, 3), 0, rng.randf_range(-92, 76))
		elif e == 2: p = Vector3(108 + rng.randf_range(-3, 3), 0, rng.randf_range(-92, 76))
		elif e == 3: p = Vector3(rng.randf_range(-98, 108), 0, 76 + rng.randf_range(-3, 3))
		else: p = Vector3(rng.randf_range(-95, 105), 0, rng.randf_range(-88, 70))
		if e == 4 and (p.distance_to(Vector3(0, 0, -30)) < 50 or p.distance_to(Vector3(-32, 0, 36)) < 22 or absf(p.x) < 6 or absf(p.z - 15) < 5 or p.distance_to(Vector3(60, 0, -8)) < 30):
			continue
		trs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.2, 2.6)), p))
	mm.instance_count = trs.size()
	for i in trs.size():
		mm.set_instance_transform(i, trs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _scatter_props() -> void:
	# lampadaires le long des allées
	for z in [60.0, 45.0, 30.0]:
		for sx in [-1, 1]:
			prop("street_lamp_01", Vector3(sx * 5.0, 0, z), 0.0 if sx > 0 else PI, 1.3)
			omni(Vector3(sx * 5.0, 4.8, z), Color(1.0, 0.8, 0.55), 1.6, 14.0)
	for x in [-40.0, -20.0, 20.0, 40.0]:
		prop("street_lamp_01", Vector3(x, 0, 19), 0.0, 1.3)
		omni(Vector3(x, 4.8, 19), Color(1.0, 0.8, 0.55), 1.6, 14.0)
	for i in 14:
		prop("metal_trash_can", Vector3(rng.randf_range(-45, 55), 0, rng.randf_range(10, 22)), rng.randf() * TAU)
	# espace chill
	for i in 4:
		prop("modular_street_seating", Vector3(20 + i * 2.2, 0.28, 55), 0.0, 1.0)
	for p in [Vector3(16, 0, 55), Vector3(30, 0, 55)]:
		prop("potted_plant_01", p, 0.0, 1.4)
	for p in [Vector3(-64, 0, 20), Vector3(-66, 0, 52), Vector3(80, 0, 30)]:
		prop("shrub_02", p, rng.randf() * TAU, 1.5)
	# régie technique : générateurs, cuves
	for i in 3:
		prop("portable_generator", Vector3(-20 + i * 1.6, 0, -76), 0.0, 1.8)
	for i in 6:
		prop("Barrel_01", Vector3(-6 + i * 0.7, 0, -78), 0.0, 1.0)
	# drapeaux
	var fm := shader_mat("res://shaders/flag.gdshader")
	var kp := MeshKit.new()
	for i in 8:
		var p := Vector3(-28 + i * 8.0, 0, 3)
		kp.tube(p, p + Vector3(0, 8, 0), 0.05)
		var f := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(1.2, 3.2); pm.orientation = PlaneMesh.FACE_Z
		pm.subdivide_width = 6; pm.subdivide_depth = 12
		f.mesh = pm
		var m := fm.duplicate() as ShaderMaterial
		m.set_shader_parameter("col", PALETTE[i % PALETTE.size()])
		m.set_shader_parameter("col2", PALETTE[(i + 2) % PALETTE.size()])
		f.material_override = m
		f.position = p + Vector3(0.65, 6.2, 0)
		root.add_child(f)
	root.add_child(kp.node(col(Color(0.85, 0.85, 0.85), 0.3, 0.9)))

# ---------------------------------------------------------------- animation
func set_night(v: float) -> void:
	night = v
	night_lights = night_lights.filter(func(e): return is_instance_valid(e[0]))
	spots = spots.filter(func(e): return is_instance_valid(e[0]))
	for nm in night_mats:
		(nm[0] as StandardMaterial3D).emission_energy_multiplier = nm[1] * lerpf(nm[2], 1.0, v)
	for nl in night_lights:
		(nl[0] as Light3D).light_energy = nl[1] * clampf(v * 1.3, 0.0, 1.0)
		(nl[0] as Light3D).visible = v > 0.05
	for cm in crowd_mats:
		(cm[0] as ShaderMaterial).set_shader_parameter("energy", cm[1] * lerpf(0.55, 1.0, v))

func _process(dt: float) -> void:
	t += dt
	var beat := t * 126.0 / 60.0
	var bar := int(beat / 16.0)
	var c: Color = PALETTE[bar % PALETTE.size()]
	var c2: Color = PALETTE[(bar + 2) % PALETTE.size()]
	var mode := bar % 3
	for i in spots.size():
		var s: Array = spots[i]
		if not is_instance_valid(s[0]):
			continue
		var pivot: Node3D = s[0]
		var ph: float = s[1]
		var st: Node3D = s[2]
		var sp: SpotLight3D = s[3]
		var floor_fx: bool = s[5]
		var big: bool = s[6]
		var tgt: Vector3
		var reach := 30.0 if big else 18.0
		if mode == 0:
			tgt = Vector3(sin(t * 0.6 + ph) * reach * 0.7, 0.0, 10.0 + (1.0 + sin(t * 0.43 + ph * 1.7)) * reach * 0.5)
		elif mode == 1:
			tgt = Vector3(sin(t * 1.1 + i * 0.5) * reach, 20.0 + sin(t * 0.8 + i) * 10.0, 30.0)
		else:
			tgt = Vector3((i % 2 * 2 - 1) * reach * 0.6 * sin(t * 0.3), 40.0, 15.0 + 10.0 * cos(t * 0.5 + ph))
		if floor_fx:
			tgt.y += 25.0
		pivot.look_at(st.to_global(tgt), Vector3.UP)
		var cc: Color = c if i % 2 == 0 else c2
		var strobe := 1.0
		if mode == 2:
			strobe = 0.3 + 0.7 * pow(1.0 - fmod(beat + i * 0.25, 1.0), 3.0)
		sp.light_color = cc
		sp.light_energy = 16.0 * night * strobe
		sp.visible = night > 0.05
		(s[4] as StandardMaterial3D).emission = cc
		(s[4] as StandardMaterial3D).emission_energy_multiplier = 6.0 * night * strobe
		var bm: ShaderMaterial = s[7]
		bm.set_shader_parameter("color", cc)
		bm.set_shader_parameter("intensity", 0.09 * smoothstep(0.2, 0.9, night) * strobe)

# ================================================================ mode jeu : installations plaçables
## Construit l'installation `id` à l'origine d'un nouveau nœud (le jeu le positionne et l'oriente ensuite).
func make(id: String, title := "") -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var prev := root
	root = n
	match id:
		"scene_grande": _stage(Vector3.ZERO, 0.0, 22.0, 14.0, 1.8, 13.0, title if title != "" else "SCÈNE PRINCIPALE", true)
		"scene_moyenne": _stage(Vector3.ZERO, 0.0, 14.0, 10.0, 1.4, 9.5, title if title != "" else "SCÈNE 2", false)
		"scene_dj": _stage(Vector3.ZERO, 0.0, 9.0, 7.0, 1.2, 7.0, title if title != "" else "DJ", false)
		"bar": _container(Vector3.ZERO, 0.0, [Color(0.75, 0.15, 0.12), Color(0.15, 0.35, 0.6), Color(0.2, 0.5, 0.3), Color(0.9, 0.7, 0.2)][rng.randi() % 4], "BAR")
		"truck_burgers": _truck(Vector3.ZERO, 0.0, Color(0.8, 0.12, 0.1), "BURGERS", Color(1, 0.85, 0.2))
		"truck_tacos": _truck(Vector3.ZERO, 0.0, Color(0.1, 0.45, 0.35), "TACOS", Color(1, 0.6, 0.2))
		"truck_crepes": _truck(Vector3.ZERO, 0.0, Color(0.95, 0.85, 0.7), "CRÊPES", Color(0.7, 0.2, 0.3))
		"truck_pizza": _truck(Vector3.ZERO, 0.0, Color(0.15, 0.15, 0.17), "PIZZA", Color(0.95, 0.3, 0.15))
		"truck_frites": _truck(Vector3.ZERO, 0.0, Color(1.0, 0.75, 0.1), "FRITES", Color(0.8, 0.1, 0.1))
		"truck_veggie": _truck(Vector3.ZERO, 0.0, Color(0.4, 0.6, 0.25), "VEGGIE", Color(1, 1, 1))
		"toilettes": _toilets(Vector3.ZERO)
		"eau": _water_point()
		"secours": _tent_post(Color(0.95, 0.95, 0.95), "POSTE DE SECOURS", Color(0.85, 0.05, 0.05), true)
		"securite": _tent_post(Color(0.12, 0.12, 0.14), "PC SÉCURITÉ", Color(1.0, 0.55, 0.05), false)
		"entryS", "entry", "entryL", "busHub", "parking", "parking_pmr", "exit", "exitL", "assembly":
			pass
		"lampadaire":
			prop("street_lamp_01", Vector3.ZERO, 0.0, 1.3)
			omni(Vector3(0, 4.8, 0), Color(1.0, 0.8, 0.55), 1.8, 16.0)
		"groupe":
			prop("portable_generator", Vector3(-0.8, 0, 0), 0.0, 1.8)
			prop("portable_generator", Vector3(0.8, 0, 0), 0.0, 1.8)
			prop("Barrel_01", Vector3(2.0, 0, 0.3), 0.0, 1.0)
			_heras_line([Vector3(-2.5, 0, -1.8), Vector3(2.8, 0, -1.8), Vector3(2.8, 0, 1.8), Vector3(-2.5, 0, 1.8)], 1.2)
		"tables":
			for ix in 2:
				for iz in 2:
					prop("wooden_picnic_table", Vector3(-1.8 + ix * 3.6, 0, -1.6 + iz * 3.2), PI / 2, 1.0)
			prop("metal_trash_can", Vector3(4.0, 0, 0), 0.0)
		"chill":
			for i in 4:
				prop("modular_street_seating", Vector3(-3.3 + i * 2.2, 0.28, 0), 0.0, 1.0)
			prop("potted_plant_01", Vector3(-5, 0, 0), 0.0, 1.4)
			prop("potted_plant_01", Vector3(5, 0, 0), 0.0, 1.4)
			prop("shrub_02", Vector3(0, 0, -2.5), 0.0, 1.2)
	root = prev
	return n

func _water_point() -> void:
	var k := MeshKit.new()
	k.rbox(Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 0.6), 0.08)
	root.add_child(k.node(col(Color(0.75, 0.78, 0.8), 0.3, 0.8)))
	var kt := MeshKit.new()
	for i in 4:
		kt.tube(Vector3(-0.9 + i * 0.6, 0.9, 0), Vector3(-0.9 + i * 0.6, 1.15, 0.15), 0.025)
	kt.tube(Vector3(0, 0.9, -0.2), Vector3(0, 2.6, -0.2), 0.05)
	root.add_child(kt.node(col(Color(0.8, 0.8, 0.82), 0.25, 0.95)))
	var ks := MeshKit.new()
	ks.boxp(Vector3(0, 2.6, -0.2), Vector3(1.6, 0.5, 0.06))
	root.add_child(ks.node(col(Color(0.1, 0.45, 0.85), 0.5)))
	label("EAU POTABLE", Vector3(0, 2.6, -0.16), 0.32, Color.WHITE)
	prop("plastic_crate_01", Vector3(1.6, 0, 0.4), 0.3)

func _tent_post(canvas: Color, title: String, accent: Color, cross: bool) -> void:
	var k := MeshKit.new()
	for c in [Vector3(-3, 0, -2.4), Vector3(3, 0, -2.4), Vector3(-3, 0, 2.4), Vector3(3, 0, 2.4)]:
		k.tube(c, c + Vector3(0, 2.5, 0), 0.04)
	root.add_child(k.node(col(Color(0.8, 0.8, 0.8), 0.3, 0.9)))
	var kr := MeshKit.new()
	kr.quad(Vector3(-3.1, 2.5, -2.5), Vector3(3.1, 2.5, -2.5), Vector3(3.1, 3.4, 0), Vector3(-3.1, 3.4, 0), Vector3(0, 1, -0.4).normalized())
	kr.quad(Vector3(-3.1, 3.4, 0), Vector3(3.1, 3.4, 0), Vector3(3.1, 2.5, 2.5), Vector3(-3.1, 2.5, 2.5), Vector3(0, 1, 0.4).normalized())
	kr.boxp(Vector3(0, 1.25, -2.45), Vector3(6.0, 2.5, 0.03))
	for sx in [-1, 1]:
		kr.boxp(Vector3(sx * 3.0, 1.25, 0), Vector3(0.03, 2.5, 4.8))
	root.add_child(kr.node(col(canvas, 0.85, 0.0, true)))
	var kb := MeshKit.new()
	kb.boxp(Vector3(0, 2.75, 2.55), Vector3(4.6, 0.5, 0.04))
	root.add_child(kb.node(col(accent, 0.6)))
	label(title, Vector3(0, 2.75, 2.58), 0.34, Color.WHITE)
	if cross:
		var kc := MeshKit.new()
		kc.boxp(Vector3(0, 3.55, 0), Vector3(0.9, 0.25, 0.05), Color.WHITE, 0.0)
		kc.boxp(Vector3(0, 3.55, 0), Vector3(0.25, 0.9, 0.05))
		root.add_child(kc.node(glow(Color(1, 0.05, 0.05), 1.5, 0.6)))
		var kbed := MeshKit.new()
		for i in 2:
			kbed.rbox(Vector3(-1.5 + i * 3.0, 0.45, -1.0), Vector3(0.8, 0.12, 1.9), 0.04)
		root.add_child(kbed.node(col(Color(0.2, 0.5, 0.7), 0.6)))
	else:
		var kd := MeshKit.new()
		kd.boxp(Vector3(0, 0.45, -1.2), Vector3(3.0, 0.9, 0.8))
		root.add_child(kd.node(col(Color(0.15, 0.15, 0.17), 0.5)))
		var ks := MeshKit.new()
		for i in 3:
			ks.boxp(Vector3(-1.0 + i * 1.0, 1.15, -1.3), Vector3(0.6, 0.38, 0.04))
		root.add_child(ks.node(glow(Color(0.4, 0.7, 1.0), 1.2, 0.8)))
	omni(Vector3(0, 2.2, 0.5), Color(1.0, 0.95, 0.9), 1.2, 7.0)
	var staff := []
	for i in 3:
		staff.append([Vector3(-1.5 + i * 1.5, 0, 1.2), 0.0])
	_people(root, staff, 0.0, accent)

# ---------------------------------------------------------------- foule pilotée par la simulation
## Crée une foule préallouée : `points` = [Transform3D], la simulation règle ensuite le nombre visible.
func crowd_group(points: Array, energy: float, uniform_shirt := Color(0, 0, 0, 0)) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _human()
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, points[i])
		mm.set_instance_color(i, uniform_shirt if uniform_shirt.a > 0.5 else _shirt())
		var typ := 0.0
		if energy > 0.5:
			typ = 1.0 if rng.randf() < 0.35 else (2.0 if rng.randf() < 0.12 else 0.0)
		mm.set_instance_custom_data(i, Color(rng.randf(), typ, rng.randf(), rng.randf()))
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := shader_mat("res://shaders/crowd.gdshader")
	m.set_shader_parameter("energy", energy)
	mi.material_override = m
	add_child(mi)
	return mi

func human_transform(p: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)), p)
