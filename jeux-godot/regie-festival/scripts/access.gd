## Accès au site (porté de l'ancien jeu) : entrées et leurs files, route, passages piétons, signaleurs,
## voitures et piétons visibles. Repère d'une entrée : a = le long de la clôture (+x), d = vers l'extérieur (+z).
extends Node3D

const PLAZA := 42.0
const FENCE_Z := 76.0
const ROAD_Z := 123.0
const SITE_X0 := -98.0
const SITE_X1 := 108.0
const E_SCAN := 0.3
const E_FOUILLE0 := 2.4
const E_FOUILLE1 := 5.8
const E_PRE := 18.4
const E_SIDE := 7.0
const L1 := 13.0
const DV := 148.0           # bout de la zone de circulation gérée
const BLOCK_X := 121.0      # emplacement des barrages filtrants
const WALK := 1.35          # m/s, vitesse de marche visuelle

var game: Node
var world: Node3D
var road_mode := "open"
var user_cross: Array = []
var cross_mode := {}
var search := "std"
var rfid := false
var cross := {}              # id -> état du passage
var cap_f := 1.0
var hit_t := -999.0
var fence_node: Node3D
var road_node: Node3D
var vis_t := 0.0
var rng := RandomNumberGenerator.new()

# piétons visibles
const POOL := 600
var walk_mi: MultiMeshInstance3D
var walkers: Array = []
var spawn_acc := 0.0
var spawn_out := 0.0
var arr_rate := 0.0          # personnes / minute de jeu (arrivées)
var dep_rate := 0.0
# voitures
var cars: Array = []
var car_spawn := {1: 0.0, -1: 0.0}
# agents aux passages
var cross_vis := {}

func _ready() -> void:
	rng.randomize()

func setup(g: Node, w: Node3D) -> void:
	game = g
	world = w
	fence_node = Node3D.new(); add_child(fence_node)
	road_node = Node3D.new(); add_child(road_node)
	_init_walkers()
	rebuild_static()

# ================================================================ géométrie des entrées (port de Sim.entryGeo / Sim.queueLayout)
func entries() -> Array:
	return game.buildings.filter(func(b): return Catalog.is_entry(b.id))

func init_entry(b: Dictionary) -> void:
	if not b.has("sep"):
		b["sep"] = {"vip": true, "pmr": true, "press": false, "exit": true}
	if not b.has("box"):
		b["box"] = 2
	if not b.has("ent"):
		b["ent"] = {"Q": 0.0, "boxQ": 0.0, "out": 0.0, "closed": false, "served": 0.0, "rate": 0.0}

func kinds(b: Dictionary) -> Array:
	var T: Dictionary = Catalog.item(b.id)
	var ks := []
	for i in T.lanes:
		ks.append("std")
	var n := 0
	var sep: Dictionary = b.sep
	for k in ["vip", "pmr", "press"]:
		if sep.get(k, false):
			ks[n] = k
			n += 1
	if sep.get("exit", false):
		ks[T.lanes - 1] = "exit"
	return ks

func geo(b: Dictionary) -> Dictionary:
	var T: Dictionary = Catalog.item(b.id)
	var lanes: int = T.lanes
	var LW := minf(2.2, (T.w - 1.0) / lanes)
	return {"LW": LW, "SW": LW * lanes, "lanes": lanes}

func layout(b: Dictionary) -> Dictionary:
	var G := geo(b)
	var ks := kinds(b)
	var LW: float = G.LW; var SW: float = G.SW
	var nL := 0
	var hasX := ks.has("exit")
	for k in ks:
		if k != "std" and k != "exit":
			nL += 1
	var genL := -SW / 2 + nL * LW
	var genR := SW / 2 - (LW if hasX else 0.0)
	var genC := (genL + genR) / 2
	var hw := (genR - genL) / 2
	var aEnd := PLAZA - 6.0
	var AW := clampf(hw * 1.1, 5.0, 12.0)
	var mouth := 4.2
	var bars := []; var heras := []; var lanes := []; var spec := {}
	for k in range(nL, ks.size() - (1 if hasX else 0) + 1):
		var xa := -SW / 2 + k * LW
		bars.append([Vector2(xa, 6.8), Vector2(xa, L1)])
	for i in ks.size():
		var a := -SW / 2 + (i + 0.5) * LW
		if ks[i] == "std":
			lanes.append([Vector2(a, 6.6), Vector2(a, L1 - 0.3)])
		elif ks[i] != "exit":
			spec[ks[i]] = [Vector2(a, 6.6), Vector2(a, 15)]
	for k2 in nL:
		bars.append([Vector2(-SW / 2 + k2 * LW, 6.8), Vector2(-SW / 2 + k2 * LW, 15.2)])
	bars.append([Vector2(genL, L1), Vector2(genC - AW / 2, E_PRE)])
	bars.append([Vector2(genR, L1), Vector2(genC + AW / 2, E_PRE)])
	heras.append([Vector2(genC - AW / 2, E_PRE), Vector2(genC - AW / 2, aEnd - 4), Vector2(-mouth, aEnd + 4.4)])
	heras.append([Vector2(genC + AW / 2, E_PRE), Vector2(genC + AW / 2, aEnd - 4), Vector2(mouth, aEnd + 4.4)])
	if AW >= 7:
		bars.append([Vector2(genC, E_PRE + 2.5), Vector2(genC, aEnd - 5)])
	var exitPt := Vector2(SW / 2 + 2, minf(aEnd - 3, E_PRE + 10)) if hasX else Vector2(genC, 1)
	if hasX:
		heras.append([Vector2(SW / 2 - LW, 6.8), Vector2(genR, minf(aEnd - 4, E_PRE + 8))])
		heras.append([Vector2(SW / 2 + 0.2, 6.8), Vector2(SW / 2 + 4.5, 10), Vector2(SW / 2 + 4.5, minf(aEnd - 4, E_PRE + 8))])
	var box := []
	for c in mini(3, int(b.box)):
		box.append(Vector2(-(SW / 2 + 2.4 + c * 2.35), E_PRE + 3.8))
	return {"bars": bars, "heras": heras, "lanes": lanes, "spec": spec, "box": box, "genL": genL, "genR": genR, "genC": genC,
		"AW": AW, "aEnd": aEnd, "mouth": mouth, "exitPt": exitPt, "hasX": hasX, "SW": SW, "LW": LW, "kinds": ks, "nL": nL}

func P(b: Dictionary, a: float, d: float) -> Vector3:
	return Vector3(b.pos.x + a, 0, FENCE_Z + d)

func half_width(b: Dictionary) -> float:
	var Q := layout(b)
	return maxf(Q.SW / 2 + (2.4 + 2.35 * mini(3, int(b.box)) if int(b.box) > 0 else 1.0), maxf(Q.AW / 2, Q.mouth)) + 4.5

# ================================================================ visuels d'une entrée
func build_entry(b: Dictionary) -> void:
	init_entry(b)
	var n: Node3D = b.node
	for c in n.get_children():
		if c.has_meta("entry_vis"):
			c.queue_free()
	var root := Node3D.new()
	root.set_meta("entry_vis", true)
	n.add_child(root)
	root.position = Vector3(0, 0, FENCE_Z - b.pos.z)
	var Q := layout(b)
	var SW: float = Q.SW
	var prev: Node3D = world.root
	world.root = root
	var alu: Material = world.col(Color(0.8, 0.82, 0.84), 0.35, 0.9)
	# arche
	var k := MeshKit.new()
	var ax := SW / 2 + 0.7
	k.truss(Vector3(-ax, 0, 0), Vector3(-ax, 5.2, 0), 0.29)
	k.truss(Vector3(ax, 0, 0), Vector3(ax, 5.2, 0), 0.29)
	k.truss(Vector3(-ax - 0.2, 5.2, 0), Vector3(ax + 0.2, 5.2, 0), 0.29)
	# portiques de scan
	for i in Q.kinds.size() + 1:
		var x: float = -SW / 2 + i * Q.LW
		k.tube(Vector3(x, 0, E_SCAN), Vector3(x, 2.1, E_SCAN), 0.04)
	k.tube(Vector3(-SW / 2, 2.1, E_SCAN), Vector3(SW / 2, 2.1, E_SCAN), 0.04)
	root.add_child(k.node(alu))
	var kb := MeshKit.new()
	kb.boxp(Vector3(0, 6.0, 0), Vector3(minf(2 * ax, 16.0), 1.3, 0.1))
	root.add_child(kb.node(world.col(Color(0.08, 0.05, 0.15), 0.8)))
	world.label(game.fest_name.to_upper(), Vector3(0, 6.15, 0.07), 0.75, Color(1, 0.8, 0.3))
	world.label("ENTRÉE", Vector3(0, 5.65, 0.07), 0.38, Color.WHITE)
	world.label(game.fest_name.to_upper(), Vector3(0, 6.15, -0.07), 0.75, Color(1, 0.8, 0.3), null, PI)
	# tente de fouille au-dessus des couloirs
	var kt := MeshKit.new()
	var tz0 := E_FOUILLE0; var tz1 := E_FOUILLE1
	for x in [-SW / 2, SW / 2]:
		for z in [tz0, tz1]:
			kt.tube(Vector3(x, 0, z), Vector3(x, 2.4, z), 0.04)
	root.add_child(kt.node(alu))
	var kr := MeshKit.new()
	kr.quad(Vector3(-SW / 2 - 0.3, 2.4, tz0 - 0.2), Vector3(SW / 2 + 0.3, 2.4, tz0 - 0.2), Vector3(SW / 2 + 0.3, 3.1, (tz0 + tz1) / 2), Vector3(-SW / 2 - 0.3, 3.1, (tz0 + tz1) / 2), Vector3(0, 1, -0.6).normalized())
	kr.quad(Vector3(-SW / 2 - 0.3, 3.1, (tz0 + tz1) / 2), Vector3(SW / 2 + 0.3, 3.1, (tz0 + tz1) / 2), Vector3(SW / 2 + 0.3, 2.4, tz1 + 0.2), Vector3(-SW / 2 - 0.3, 2.4, tz1 + 0.2), Vector3(0, 1, 0.6).normalized())
	root.add_child(kr.node(world.col(Color(0.95, 0.95, 0.95), 0.8, 0.0, true)))
	# tables de fouille
	var ktab := MeshKit.new()
	for i in Q.kinds.size():
		if Q.kinds[i] == "exit":
			continue
		var x: float = -SW / 2 + (i + 0.5) * Q.LW
		ktab.boxp(Vector3(x - Q.LW * 0.3, 0.45, 4.1), Vector3(0.35, 0.9, 1.2))
	root.add_child(ktab.node(world.col(Color(0.15, 0.15, 0.17), 0.6)))
	# barrières Vauban (séparations de couloirs, entonnoir, séparateur d'allée)
	_vauban(root, Q.bars)
	# Heras de l'allée et du couloir de sortie
	var hl := []
	for l in Q.heras:
		var pts := []
		for p in l:
			pts.append(Vector3(p.x, 0, p.y))
		world.heras_line(pts, 2.0)
	# couloirs spéciaux : panneaux
	for kname in Q.spec:
		var seg: Array = Q.spec[kname]
		var txt: String = {"vip": "VIP", "pmr": "PMR", "press": "PRESSE"}[kname]
		_sign(root, Vector3(seg[0].x, 0, 15.6), txt, Color(0.85, 0.7, 0.2) if kname == "vip" else (Color(0.2, 0.45, 0.9) if kname == "pmr" else Color(0.6, 0.6, 0.65)))
	if Q.hasX:
		_sign(root, Vector3(SW / 2 + 2.3, 0, 11.0), "SORTIE", Color(0.15, 0.6, 0.25))
	# billetterie sur place
	var kbo := MeshKit.new()
	for p in Q.box:
		kbo.rbox(Vector3(p.x, 1.2, p.y), Vector3(2.0, 2.4, 2.0), 0.1)
	if Q.box.size() > 0:
		root.add_child(kbo.node(world.col(Color(0.12, 0.3, 0.55), 0.5)))
		for p in Q.box:
			world.label("BILLETTERIE", Vector3(p.x, 2.0, p.y + 1.02), 0.22, Color.WHITE)
	# personnel visible : palpeurs dans les couloirs, scanneurs aux portiques, signaleurs dans l'allée
	var sh: float = float(Catalog.item(b.id).lanes) / maxf(1.0, _total_lanes())
	var nsec := clampi(int(round(game.staff.secuIn * sh)), 0, Q.kinds.size() * 2)
	var nscan := clampi(int(round(game.staff.scanners * sh)), 0, Q.kinds.size())
	var people := []
	for i in nsec:
		var lane: int = i % Q.kinds.size()
		people.append([Vector3(-SW / 2 + (lane + 0.5) * Q.LW - Q.LW * 0.3, 0, 4.1 + (0.6 if i >= Q.kinds.size() else 0.0)), PI / 2])
	world._people(root, people, 0.0, Color(0.05, 0.05, 0.06))
	var sc := []
	for i in nscan:
		sc.append([Vector3(-SW / 2 + (i + 0.5) * Q.LW + Q.LW * 0.3, 0, E_SCAN - 0.4), 0.0])
	world._people(root, sc, 0.0, Color(0.1, 0.45, 0.85))
	var st := []
	var nst := clampi(int(game.staff.stewards / maxf(1, entries().size())), 0, 6)
	for i in nst:
		st.append([Vector3(Q.genC + (Q.AW / 2 + 0.8) * (1 if i % 2 else -1), 0, E_PRE + 3 + i * 3.0), PI / 2 * (1 if i % 2 else -1)])
	world._people(root, st, 0.0, Color(1.0, 0.55, 0.05))
	world.root = prev
	# file d'attente : points ordonnés depuis la tête (fouille) vers la queue (esplanade)
	if b.get("qvis") != null and is_instance_valid(b.qvis):
		b.qvis.queue_free()
	var pts := _queue_points(b, Q)
	b["qvis"] = world.crowd_group(pts, 0.0)
	b["qcap"] = pts.size()

func _total_lanes() -> float:
	var t := 0.0
	for b in entries():
		if not b.ent.closed:
			t += Catalog.item(b.id).lanes
	return t

func _vauban(root: Node3D, segs: Array) -> void:
	var kf := MeshKit.new()
	var km := MeshKit.new()
	for s in segs:
		var a := Vector3(s[0].x, 0, s[0].y); var c := Vector3(s[1].x, 0, s[1].y)
		var l := a.distance_to(c)
		var n := maxi(1, int(ceil(l / 2.0)))
		for j in n:
			var p0 := a.lerp(c, float(j) / n); var p1 := a.lerp(c, float(j + 1) / n)
			kf.tube(p0 + Vector3(0, 1.1, 0), p1 + Vector3(0, 1.1, 0), 0.022, 4)
			kf.tube(p0 + Vector3(0, 0.15, 0), p1 + Vector3(0, 0.15, 0), 0.02, 4)
			var dir := (p1 - p0).normalized()
			var nrm := dir.cross(Vector3.UP)
			for e in [p0 + dir * 0.05, p1 - dir * 0.05]:
				kf.tube(e + Vector3(0, 1.1, 0), e, 0.022, 4)
				kf.tube(e, e + nrm * 0.25, 0.02, 3)
				kf.tube(e, e - nrm * 0.25, 0.02, 3)
			km.quad(p0 + Vector3(0, 1.1, 0), p1 + Vector3(0, 1.1, 0), p1 + Vector3(0, 0.15, 0), p0 + Vector3(0, 0.15, 0), nrm, Vector2.ZERO, Vector2(p0.distance_to(p1), 1))
	root.add_child(kf.node(world.col(Color(0.72, 0.74, 0.76), 0.35, 0.9)))
	var vm: ShaderMaterial = world.shader_mat("res://shaders/fence.gdshader")
	vm.set_shader_parameter("cells", Vector2(9.0, 1.0))
	root.add_child(km.node(vm))

func _sign(root: Node3D, p: Vector3, txt: String, c: Color) -> void:
	var k := MeshKit.new()
	k.tube(p, p + Vector3(0, 2.4, 0), 0.03)
	root.add_child(k.node(world.col(Color(0.6, 0.6, 0.6), 0.4, 0.8)))
	var kb := MeshKit.new()
	kb.boxp(p + Vector3(0, 2.4, 0), Vector3(1.4, 0.5, 0.04))
	root.add_child(kb.node(world.col(c, 0.6)))
	world.label(txt, p + Vector3(0, 2.4, 0.03), 0.3, Color.WHITE, root)
	world.label(txt, p + Vector3(0, 2.4, -0.03), 0.3, Color.WHITE, root, PI)

func _queue_points(b: Dictionary, Q: Dictionary) -> Array:
	var pts := []
	var sp := 0.62
	# couloirs de fouille : une file par couloir
	for l in Q.lanes:
		var d: float = l[0].y
		while d <= l[1].y:
			pts.append([d, Vector2(l[0].x + rng.randf_range(-0.12, 0.12), d)])
			d += 0.7
	# entonnoir
	var d2 := L1 + 0.4
	while d2 < E_PRE:
		var f := (d2 - L1) / (E_PRE - L1)
		var a0 := lerpf(Q.genL, Q.genC - Q.AW / 2, f) + 0.35
		var a1 := lerpf(Q.genR, Q.genC + Q.AW / 2, f) - 0.35
		var a := a0
		while a <= a1:
			pts.append([d2, Vector2(a, d2)])
			a += sp
		d2 += sp
	# allée en deux files
	var d3 := E_PRE + 0.6
	while d3 < Q.aEnd + 4.0:
		var w: float = Q.AW / 2 if d3 < Q.aEnd - 4 else lerpf(Q.AW / 2, Q.mouth, (d3 - (Q.aEnd - 4)) / 8.4)
		var cx: float = Q.genC if d3 < Q.aEnd - 4 else lerpf(Q.genC, 0.0, (d3 - (Q.aEnd - 4)) / 8.4)
		var a := cx - w + 0.4
		while a <= cx + w - 0.4:
			if not (Q.AW >= 7 and absf(a - Q.genC) < 0.3 and d3 < Q.aEnd - 5):
				pts.append([d3, Vector2(a, d3)])
			a += sp
		d3 += sp
	# débordement sur l'esplanade, en éventail vers la route
	var d4: float = Q.aEnd + 4.6
	while d4 < PLAZA - 1.0:
		var w4: float = 4.0 + (d4 - Q.aEnd - 4.6) * 2.6
		var a: float = -w4
		while a <= w4:
			pts.append([d4 + absf(a) * 0.05, Vector2(a, d4)])
			a += sp
		d4 += sp
	pts.sort_custom(func(x, y): return x[0] < y[0])
	var out := []
	for p in pts:
		var v: Vector2 = p[1]
		out.append(world.human_transform(P(b, v.x + rng.randf_range(-0.1, 0.1), v.y + rng.randf_range(-0.1, 0.1)), rng.randf_range(-0.35, 0.35)))
	return out

# ================================================================ clôture sud, route, passages
func rebuild_static() -> void:
	for c in fence_node.get_children():
		c.queue_free()
	var G: Dictionary = game.safety.gaps() if game.get("safety") else {"s": [], "n": [], "w": [], "e": []}
	for b in entries():
		var Q := layout(b)
		G.s.append([b.pos.x - Q.SW / 2 - 0.9, b.pos.x + Q.SW / 2 + 0.9])
	var prev: Node3D = world.root
	world.root = fence_node
	var z0 := -92.0
	# périmètre complet, avec les ouvertures des entrées et des issues de secours
	_fence_side(G.s, SITE_X0, SITE_X1, func(a): return Vector3(a, 0, FENCE_Z))
	_fence_side(G.n, SITE_X0, SITE_X1, func(a): return Vector3(a, 0, z0))
	_fence_side(G.w, z0, FENCE_Z, func(a): return Vector3(SITE_X0, 0, a))
	_fence_side(G.e, z0, FENCE_Z, func(a): return Vector3(SITE_X1, 0, a))
	world.root = prev
	_rebuild_road()

func _fence_side(gaps: Array, lo: float, hi: float, P3: Callable) -> void:
	gaps.sort_custom(func(x, y): return x[0] < y[0])
	var cur := lo
	for g in gaps:
		if g[0] > cur + 0.5:
			world.heras_line([P3.call(cur), P3.call(g[0])], 2.0, true)
		cur = maxf(cur, g[1])
	if cur < hi - 0.5:
		world.heras_line([P3.call(cur), P3.call(hi)], 2.0, true)

func crossings() -> Array:
	var xs := []
	var add := func(x: float, user: bool):
		x = round(x / 2.0) * 2.0
		for c in xs:
			if absf(c.x - x) < 10:
				return
		xs.append({"id": "c%d" % int(x), "x": x, "user": user})
	for b in entries():
		add.call(b.pos.x, false)
	for x in user_cross:
		add.call(float(x), true)
	if game.transport:
		for x in game.transport.cross_points():
			add.call(float(x), false)
	xs.sort_custom(func(a, c): return a.x < c.x)
	return xs

func _rebuild_road() -> void:
	for c in road_node.get_children():
		c.queue_free()
	cross_vis.clear()
	var cs := crossings()
	# passages piétons (zébras)
	var kz := MeshKit.new()
	for c in cs:
		var z := ROAD_Z - 4.5
		while z <= ROAD_Z + 4.6:
			kz.boxp(Vector3(c.x, 0.05, z), Vector3(4.0, 0.012, 0.5))
			z += 1.0
	if kz.count > 0:
		road_node.add_child(kz.node(world.col(Color(0.92, 0.92, 0.9), 0.7), false))
	# garde-corps des deux côtés, ouverts aux passages
	var kr := MeshKit.new()
	for side in [-1.0, 1.0]:
		var zr: float = ROAD_Z + side * 5.6
		var gaps := []
		for c in cs:
			gaps.append([c.x - 4.2, c.x + 4.2])
		if side > 0.0 and game.transport:
			gaps.append_array(game.transport.rail_gaps())
		gaps.sort_custom(func(p, q): return p[0] < q[0])
		var cur := -DV + 6
		var segs := []
		for g in gaps:
			if g[0] > cur + 1:
				segs.append([cur, g[0]])
			cur = maxf(cur, g[1])
		if cur < DV - 7:
			segs.append([cur, DV - 6])
		for sg in segs:
			var x0: float = sg[0]; var x1: float = sg[1]
			kr.tube(Vector3(x0, 1.0, zr), Vector3(x1, 1.0, zr), 0.03, 5)
			kr.tube(Vector3(x0, 0.5, zr), Vector3(x1, 0.5, zr), 0.025, 5)
			var x := x0
			while x <= x1 + 0.01:
				kr.tube(Vector3(x, 0, zr), Vector3(x, 1.02, zr), 0.03, 5)
				x += 2.0
	road_node.add_child(kr.node(world.col(Color(0.75, 0.77, 0.8), 0.35, 0.9)))
	# barrages filtrants
	if road_mode == "filter":
		for sx in [-1.0, 1.0]:
			_road_block(Vector3(sx * BLOCK_X, 0, ROAD_Z))
	# voie fermée : cônes
	if road_mode == "lane":
		var kc := MeshKit.new()
		var x := -DV
		while x <= DV:
			kc.cone(Vector3(x, 0, ROAD_Z - 0.2), Vector3(x, 0.7, ROAD_Z - 0.2), 0.18, 0.02, 8)
			x += 6.0
		road_node.add_child(kc.node(world.glow(Color(1.0, 0.35, 0.05), 0.6, 0.3)))
	# agents de traversée (pilotés image par image)
	for c in cs:
		var cv := {"agents": null, "bars": null, "x": c.x, "ped": false, "on_road": 0, "t": rng.randf() * 40.0}
		var pts := []
		for i in 6:
			pts.append(world.human_transform(Vector3(c.x, 0, ROAD_Z + 6.5), PI))
		var prev: Node3D = world.root
		world.root = road_node
		cv.agents = world.crowd_group(pts, 0.0, Color(1.0, 0.55, 0.05))
		world.root = prev
		cv.agents.reparent(road_node)
		var kb := MeshKit.new()
		_vauban_unit(kb, Vector3(-1.0, 0, 0), Vector3(1.0, 0, 0))
		var bm := kb.mesh(world.col(Color(0.75, 0.77, 0.8), 0.35, 0.9))
		cv.bars = []
		for i in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.position = Vector3(c.x + (-3.0 if i % 2 == 0 else 3.0), 0, ROAD_Z + (6.2 if i < 2 else -6.2))
			road_node.add_child(mi)
			cv.bars.append(mi)
		cross_vis[c.id] = cv

func _vauban_unit(k: MeshKit, a: Vector3, c: Vector3) -> void:
	k.tube(a + Vector3(0, 1.1, 0), c + Vector3(0, 1.1, 0), 0.022, 4)
	k.tube(a + Vector3(0, 0.15, 0), c + Vector3(0, 0.15, 0), 0.02, 4)
	var x := a
	var dir := (c - a).normalized()
	var n := int(a.distance_to(c) / 0.12)
	for i in n + 1:
		var p := a + dir * (i * 0.12)
		k.tube(p + Vector3(0, 0.15, 0), p + Vector3(0, 1.1, 0), 0.008, 3)
	for e in [a, c]:
		k.tube(e, e + Vector3(0, 1.1, 0), 0.022, 4)
		k.tube(e + Vector3(0, 0, -0.25), e + Vector3(0, 0, 0.25), 0.02, 3)

func _road_block(p: Vector3) -> void:
	var k := MeshKit.new()
	for i in 5:
		k.rbox(p + Vector3(0, 0.4, -4.0 + i * 2.0), Vector3(0.6, 0.8, 1.5), 0.08)
	road_node.add_child(k.node(world.col(Color(0.7, 0.7, 0.68), 0.9)))
	var kb := MeshKit.new()
	kb.boxp(p + Vector3(-2.5, 0.9, 0), Vector3(0.1, 0.25, 9.0))
	road_node.add_child(kb.node(world.glow(Color(1, 0.15, 0.1), 1.2, 0.5)))
	var prev: Node3D = world.root
	world.root = road_node
	var n := mini(2, int(game.staff.polRoad / 2.0) + 1)
	var people := []
	for i in 2:
		people.append([p + Vector3(-3.5, 0, -1.5 + i * 3.0), PI / 2 * signf(p.x)])
	world._people(road_node, people, 0.0, Color(0.05, 0.1, 0.3) if game.staff.polRoad >= 2 else Color(1.0, 0.55, 0.05))
	world.root = prev

# ================================================================ simulation (port de laneRate / crossStep)
func lane_rate(b: Dictionary) -> float:
	var e: Dictionary = b.ent
	if e.closed:
		return 0.0
	var lanes := float(kinds(b).count("std"))
	if lanes <= 0:
		return 0.0
	var tot := _total_lanes()
	var share: float = float(Catalog.item(b.id).lanes) / maxf(1.0, tot)
	var SE: Dictionary = Catalog.SEARCH[search]
	var palp: float = game.staff.secuIn * share
	var per := palp / lanes
	var palpCap: float = lanes * 4.6 * SE.speed * ((1.0 + 0.3 * minf(1.0, per - 1.0)) if per >= 1.0 else maxf(0.15, per))
	var scanCap: float = maxf(0.5, game.staff.scanners * share) * 14.0 * (1.35 if rfid else 1.0)
	var pref: float = 1.08 if (game.staff.stewards / maxf(1, entries().size())) >= 2 else 0.92
	var r := minf(palpCap, scanCap) * pref
	if not b.sep.get("exit", false):
		r *= clampf(1.0 - e.out / maxf(1.0, r * 3.0), 0.6, 1.0)
	return r

func entry_wait(b: Dictionary) -> float:
	var r := lane_rate(b)
	var q: float = b.ent.Q
	return 0.0 if q < 3 else (q / r if r > 0 else 999.0)

func queue_total() -> float:
	var t := 0.0
	for b in entries():
		t += b.ent.Q + b.ent.boxQ
	return t

func wait_min() -> float:
	var q := 0.0; var r := 0.0
	for b in entries():
		q += b.ent.Q
		r += lane_rate(b)
	return 0.0 if q < 5 else (q / r if r > 0 else 999.0)

func _nearest_entry(x: float) -> Dictionary:
	var best: Dictionary = {}
	for b in entries():
		if b.ent.closed:
			continue
		if best.is_empty() or absf(b.pos.x - x) < absf(best.pos.x - x):
			best = b
	return best if not best.is_empty() else entries()[0]

func _nearest_cross(x: float) -> Dictionary:
	var best := {}
	var bd := 1e9
	for c in crossings():
		var d := absf(c.x - x)
		if d < bd:
			bd = d; best = c
	return best

func _cstate(id: String) -> Dictionary:
	if not cross.has(id):
		cross[id] = {"acc": 0.0, "flow": 0.0, "wait": 0.0, "carF": 1.0, "tended": false, "ag": 0, "free": false}
	return cross[id]

## Arrivées de la minute : réparties entre les entrées ouvertes (les files courtes attirent), traversée au passage le plus proche.
func arrive(n: float, from_x := INF) -> void:
	arr_rate = lerpf(arr_rate, n, 0.2)
	var es := entries().filter(func(b): return not b.ent.closed)
	if n <= 0.0:
		return
	if es.is_empty():
		# entrées fermées (évacuation) : les arrivants restent dehors avec le public évacué
		if game.safety and game.safety.general():
			game.safety.E.out += n
		return
	var ws := []
	var tot := 0.0
	for b in es:
		var w := 1.0 / (1.0 + entry_wait(b) / 6.0) * float(Catalog.item(b.id).lanes)
		ws.append(w); tot += w
	for i in es.size():
		var b: Dictionary = es[i]
		var part: float = n * ws[i] / tot
		var on_site: float = part * (0.08 if int(b.box) > 0 else 0.0)
		b.ent.boxQ += on_site
		b.ent.Q += part - on_site
		var c := _nearest_cross(b.pos.x if from_x == INF else from_x)
		if not c.is_empty():
			_cstate(c.id).acc += part

func depart(n: float) -> void:
	dep_rate = lerpf(dep_rate, n, 0.2)
	var es := entries()
	if es.is_empty() or n <= 0.0:
		return
	for b in es:
		b.ent.out = n / es.size()
		var c := _nearest_cross(b.pos.x)
		if not c.is_empty():
			_cstate(c.id).acc += n / es.size()

## Une minute de jeu : fouilles, billetterie sur place, passages piétons. Retourne le nombre d'entrées sur le site.
func step(minute: float) -> float:
	var entered := 0.0
	var box_rate: float = game.staff.boxOffice * 1.1
	var nbox := 0
	for b in entries():
		nbox += mini(3, int(b.box))
	for b in entries():
		var e: Dictionary = b.ent
		if nbox > 0 and e.boxQ > 0:
			var bs := minf(e.boxQ, box_rate * mini(3, int(b.box)) / nbox)
			e.boxQ -= bs
			e.Q += bs
			game.money += bs * 2.0
		var r := lane_rate(b)
		e.rate = r
		var s := minf(e.Q, r)
		e.Q -= s
		e.served += s
		entered += s
		e.out = maxf(0.0, e.out * 0.8)
	_cross_step(minute)
	return entered

func road_mode_eff() -> String:
	if road_mode == "filter":
		return "filter"
	return road_mode

func _cross_step(minute: float) -> void:
	var mode := road_mode_eff()
	var conflict := 0.0 if mode == "filter" else (1.0 if mode == "open" else 0.5)
	var cs := crossings()
	for c in cs:
		var st := _cstate(c.id)
		st.flow += (st.acc - st.flow) * 0.25
		st.acc = 0.0
	var order := cs.duplicate()
	order.sort_custom(func(a, c): return cross[a.id].flow > cross[c.id].flow)
	var alloc := {}
	var left: int = int(game.staff.crossAg + game.staff.polTraffic)
	# 1) au moins deux agents (palettes) par passage, les plus fréquentés d'abord
	for c in order:
		if left >= 2:
			alloc[c.id] = 2; left -= 2
	# 2) renforts (4 = barrières, 6 = chaîne humaine) selon le flux
	for c in order:
		if not alloc.has(c.id):
			continue
		var f0: float = cross[c.id].flow
		var want := 6 if f0 > 14 else (4 if f0 > 6 else 2)
		var add := mini(want - alloc[c.id], left)
		if add > 0:
			alloc[c.id] += add; left -= add
	for c in order:
		if left > 0 and alloc.has(c.id) and alloc[c.id] < 6:
			var add2 := mini(6 - alloc[c.id], left)
			alloc[c.id] += add2; left -= add2
	var capF := 1.0
	for c in order:
		var st: Dictionary = cross[c.id]
		var sh: float = {"ped": 0.65, "bal": 0.5, "car": 0.3}[cross_mode.get(c.id, "bal")]
		var f: float = st.flow
		st.ag = alloc.get(c.id, 0)
		st.tended = st.ag >= 2
		st.free = mode == "filter"
		if st.free:
			st.wait = 0.0; st.carF = 1.0
			continue
		if st.tended:
			st.wait = (1.0 - sh) * 1.6 * conflict
			st.carF = 1.0 - sh * minf(1.0, f / 25.0) * conflict * 0.9
		else:
			st.wait = 0.1
			st.carF = 1.0 - minf(0.75, f / 35.0) * conflict
			if f > 12 and conflict > 0 and minute - hit_t > 30 and rng.randf() < 1.0 - exp(-0.0015 * f / 12.0 * conflict):
				hit_t = minute
				game.sat -= 5
				game.malus += 6
				game.stats.incidents.append("%s Piéton renversé au passage x = %d m" % [game.clock_text(), int(c.x)])
				game.emit_signal("notify", "Piéton renversé au passage x = %d m : la foule traverse sans signaleur !" % int(c.x), 2)
		capF = minf(capF, st.carF)
	cap_f = clampf(capF, 0.25, 1.0)

# ================================================================ piétons visibles
func _init_walkers() -> void:
	var pts := []
	for i in POOL:
		pts.append(Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	walk_mi = world.crowd_group(pts, 0.0)
	walk_mi.multimesh.visible_instance_count = -1
	walk_mi.reparent(self)
	for i in POOL:
		walkers.append({"on": false, "path": [], "seg": 0, "t": 0.0, "spd": 1.3, "cross": "", "cross_seg": -1, "s": 1.0})

func _spawn(path: Array, cross_id: String, cross_seg: int) -> void:
	for i in POOL:
		var w: Dictionary = walkers[i]
		if not w.on:
			w.on = true
			w.path = path
			w.seg = 0
			w.t = 0.0
			w.spd = rng.randf_range(1.1, 1.6)
			w.cross = cross_id
			w.cross_seg = cross_seg
			w.s = rng.randf_range(0.92, 1.08)
			return

func _cross_allows(id: String) -> bool:
	if not cross_vis.has(id):
		return true
	var st := _cstate(id)
	if st.free:
		return true
	var cv: Dictionary = cross_vis[id]
	if st.tended:
		return cv.ped
	# sans signaleur : on traverse quand il y a un trou entre les voitures
	for c in cars:
		if c.on and absf(c.x - cv.x) < 22.0 and signf(cv.x - c.x) == c.dir:
			return false
	return true

func _process(dt: float) -> void:
	if game == null:
		return
	var open: bool = game.phase == "open"
	var gm_per_s: float = [0.0, 2.0, 6.0, 16.0][game.speed] if open else 0.0
	# apparition des piétons (1 visible ≈ 6 personnes)
	if open:
		spawn_acc += arr_rate / 6.0 * gm_per_s * dt
		spawn_out += dep_rate / 6.0 * gm_per_s * dt
	var es := entries()
	var guard := 0
	while spawn_acc >= 1.0 and es.size() > 0 and guard < 20:
		spawn_acc -= 1.0; guard += 1
		var start: Vector3 = game.transport.pick_origin() if game.transport else Vector3(INF, 0, 0)
		var c := _nearest_cross(start.x if start.x != INF else es[rng.randi() % es.size()].pos.x)
		if c.is_empty():
			continue
		var b: Dictionary = _nearest_entry(c.x)
		var Q := layout(b)
		var cx: float = c.x + rng.randf_range(-1.6, 1.6)
		if start.x == INF:
			start = Vector3(c.x + rng.randf_range(-30, 30), 0, ROAD_Z + rng.randf_range(14, 40))
		var path := [start, Vector3(cx, 0, ROAD_Z + 6.6), Vector3(cx, 0, ROAD_Z - 6.6), P(b, rng.randf_range(-Q.mouth, Q.mouth), Q.aEnd + 6.5 + rng.randf_range(0, 3))]
		_spawn(path, c.id, 1)
	guard = 0
	while spawn_out >= 1.0 and es.size() > 0 and guard < 20:
		spawn_out -= 1.0; guard += 1
		var dest: Vector3 = game.transport.pick_dest() if game.transport else Vector3(INF, 0, 0)
		var c := _nearest_cross(dest.x if dest.x != INF else es[rng.randi() % es.size()].pos.x)
		if c.is_empty():
			continue
		var b: Dictionary = _nearest_entry(c.x)
		var Q := layout(b)
		var cx: float = c.x + rng.randf_range(-1.6, 1.6)
		var a0: Vector2 = Q.exitPt
		if dest.x == INF:
			dest = Vector3(c.x + rng.randf_range(-30, 30), 0, ROAD_Z + rng.randf_range(14, 40))
		var path := [P(b, a0.x, 7.0), P(b, a0.x + rng.randf_range(-1, 1), a0.y), Vector3(cx, 0, ROAD_Z - 6.6), Vector3(cx, 0, ROAD_Z + 6.6), dest]
		_spawn(path, c.id, 2)
	spawn_acc = minf(spawn_acc, 5.0); spawn_out = minf(spawn_out, 5.0)
	# cycle des passages tenus
	for id in cross_vis:
		var cv: Dictionary = cross_vis[id]
		var st := _cstate(id)
		cv.t += dt
		var sh: float = {"ped": 0.65, "bal": 0.5, "car": 0.3}[cross_mode.get(id, "bal")]
		var period := 40.0
		var busy: bool = st.flow > 0.3 or cv.on_road > 0
		cv.ped = st.tended and busy and fmod(cv.t, period) < sh * period
		cv.on_road = 0
	# déplacement des piétons
	var mm := walk_mi.multimesh
	for i in POOL:
		var w: Dictionary = walkers[i]
		if not w.on:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			continue
		var a: Vector3 = w.path[w.seg]
		var b: Vector3 = w.path[w.seg + 1]
		var L := maxf(0.01, a.distance_to(b))
		var on_crossing: bool = w.seg == w.cross_seg
		if on_crossing and w.t == 0.0 and not _cross_allows(w.cross):
			pass
		else:
			w.t += w.spd * dt / L
		if on_crossing and cross_vis.has(w.cross):
			cross_vis[w.cross].on_road += 1
		if w.t >= 1.0:
			w.t = 0.0
			w.seg += 1
			if w.seg >= w.path.size() - 1:
				w.on = false
				continue
			a = w.path[w.seg]; b = w.path[w.seg + 1]
		var p := a.lerp(b, w.t)
		var dir := b - a
		var yaw := atan2(-dir.x, -dir.z)
		var bob := absf(sin(vis_t * 7.0 + i)) * 0.03
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * w.s), p + Vector3(0, bob, 0)))
	vis_t += dt
	_agents_update()
	_cars_update(dt)

func _agents_update() -> void:
	for id in cross_vis:
		var cv: Dictionary = cross_vis[id]
		var st := _cstate(id)
		var n: int = st.ag
		var mm: MultiMesh = cv.agents.multimesh
		mm.visible_instance_count = n
		var x: float = cv.x
		for i in n:
			var side := 1.0 if i % 2 == 0 else -1.0
			var p := Vector3(x + (2.6 if i < 2 else 0.0) * side, 0, ROAD_Z + side * 6.3)
			var yaw := 0.0 if side > 0 else PI
			if cv.ped:
				if n >= 6:
					# chaîne humaine en travers de la route, des deux côtés du passage
					var k := i / 2
					p = Vector3(x + side * 2.6, 0, ROAD_Z - 4.0 + k * 4.0)
					yaw = PI / 2 * side
				elif i < 2:
					# deux signaleurs au milieu des voies, bras levés face aux voitures
					p = Vector3(x + side * 2.4, 0, ROAD_Z + side * 2.5)
					yaw = PI / 2 * side
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), p))
		# barrières mobiles (4 agents et plus) tirées sur les voies pendant la traversée
		for j in cv.bars.size():
			var mi: MeshInstance3D = cv.bars[j]
			var side := -1.0 if j % 2 == 0 else 1.0
			var lane_z := ROAD_Z + (2.5 if j < 2 else -2.5)
			var out_z := ROAD_Z + (6.9 if j < 2 else -6.9)
			var on: bool = cv.ped and n >= 4 and n < 6
			mi.visible = n >= 4 and n < 6
			mi.position = Vector3(x + side * 3.2, 0, lane_z if on else out_z)
			mi.rotation.y = PI / 2 if on else 0.0

# ================================================================ voitures
func _cars_update(dt: float) -> void:
	var mode := road_mode_eff()
	if cars.is_empty():
		for i in 18:
			var prev: Node3D = world.root
			world.root = road_node
			var n := Node3D.new()
			road_node.add_child(n)
			world.root = n
			world._car(Vector3.ZERO, 0.0)
			world.root = prev
			n.visible = false
			cars.append({"node": n, "on": false, "x": 0.0, "v": 0.0, "dir": 1, "z": 0.0})
		# trafic déjà présent au lancement
		if mode != "filter":
			for i in 8:
				var c0: Dictionary = cars[i]
				var d0 := 1 if i % 2 == 0 else -1
				if mode == "oneway":
					d0 = 1
				c0.on = true; c0.dir = d0; c0.v = 13.9
				c0.x = -300.0 * d0 + d0 * (i / 2) * 80.0 + rng.randf_range(0, 30)
				c0.z = ROAD_Z + (2.5 if d0 == 1 or mode == "lane" else -2.5)
				c0.node.visible = true
	# apparitions
	var rate := 0.0 if mode == "filter" else (0.16 if mode == "open" else 0.1)
	for d in [1, -1]:
		if mode == "oneway" and d == -1:
			continue
		car_spawn[d] += dt * rate * (1.0 if game.phase == "open" else 0.6)
		if car_spawn[d] >= 1.0:
			car_spawn[d] = 0.0
			for c in cars:
				if not c.on:
					var lz := ROAD_Z + (2.5 if d == 1 else -2.5)
					if mode == "lane":
						lz = ROAD_Z + 2.5
					if mode == "oneway":
						lz = ROAD_Z + (2.5 if rng.randf() < 0.5 else -2.5)
					var x0: float = -320.0 * d
					var clear := true
					for o in cars:
						if o.on and o.dir == d and absf(o.z - lz) < 1 and absf(o.x - x0) < 14:
							clear = false
					if clear:
						c.on = true; c.x = x0; c.v = 13.9; c.dir = d; c.z = lz
						c.node.visible = true
					break
	# alternat : la voie restante change de sens toutes les 50 s
	var alt_dir := 1 if fmod(vis_t, 100.0) < 50.0 else -1
	for c in cars:
		if not c.on:
			continue
		var d: int = c.dir
		var limit := 8.3 if absf(c.x) < 170.0 else 13.9
		var stop_at := INF
		# passages : arrêt si traversée en cours ou piétons sur la chaussée
		for id in cross_vis:
			var cv: Dictionary = cross_vis[id]
			var line: float = cv.x - d * 6.5
			var ahead: float = (line - c.x) * d
			if ahead > 0.0 and ahead < stop_at and (cv.ped or cv.on_road > 0):
				stop_at = ahead
		if mode == "lane" and d != alt_dir:
			var line2 := -165.0 * d
			var ahead2: float = (line2 - c.x) * d
			if ahead2 > 0.0:
				stop_at = minf(stop_at, ahead2)
		# véhicule devant
		for o in cars:
			if o == c or not o.on or o.dir != d or absf(o.z - c.z) > 1.0:
				continue
			var gap: float = (o.x - c.x) * d
			if gap > 0.0 and gap - 7.5 < stop_at:
				stop_at = gap - 7.5
		var target := limit
		if stop_at < INF:
			target = minf(limit, sqrt(maxf(0.0, 2.0 * 3.5 * (stop_at - 1.0))))
		c.v = move_toward(c.v, target, (2.5 if target > c.v else 5.0) * dt)
		c.x += c.v * d * dt
		var n: Node3D = c.node
		n.position = Vector3(c.x, 0, c.z)
		n.rotation.y = -PI / 2 * d
		if absf(c.x) > 330.0:
			c.on = false
			n.visible = false
