## Partie en cours : état, simulation minute par minute, placement des installations, sauvegarde.
extends Node

signal notify(text: String, level: int)   # 0 info, 1 attention, 2 grave
signal changed                            # l'état a changé (rafraîchir l'interface)
signal day_report(r: Dictionary)
signal selection_changed(b)

const SITE_MIN := Vector2(-96, -90)
const SITE_MAX := Vector2(106, 70)
const SAVE_PATH := "user://partie.json"
const BASE_KVA := 60.0

var world: Node3D
var cam: Camera3D

# --- paramètres de partie
var fest_name := "Mon Festival"
var difficulty := 1
var days_total := 3
# --- état
var day := 1
var phase := "prep"          # prep, open, report, end
var minute := 12 * 60.0
var speed := 1
var money := 300000.0
var reputation := 50.0
var price := 45
var buildings: Array = []    # chaque entrée : Dictionary (voir _new_building)
var rng := RandomNumberGenerator.new()

# --- simulation de la journée
var expected := 0
var arrived := 0.0
var entry_queue := 0.0
var present := 0.0
var queues := {"boire": 0.0, "manger": 0.0, "toilettes": 0.0, "eau": 0.0}
var waits := {"boire": 0.0, "manger": 0.0, "toilettes": 0.0, "eau": 0.0}
var sat := 70.0
var malus := 0.0
var overflow_ratio := 0.0
var power_factor := 1.0
var sec_ratio := 1.0
var stats := {}
var acc := 0.0
var crowd_timer := 0.0

# --- placement / sélection
var placing := ""
var ghost: Node3D
var ghost_yaw := 0.0
var ghost_ok := false
var ghost_box: MeshInstance3D
var ghost_fan: MeshInstance3D
var selected = null
var sel_box: MeshInstance3D
var wander_mi: MultiMeshInstance3D
var access: Node3D
var staff := {}
var transport: Node
var safety: Node3D
var planner: Node

func _ready() -> void:
	rng.randomize()

# ================================================================ nouvelle partie / sauvegarde
func new_game(name: String, diff: int, ndays: int) -> void:
	fest_name = name if name.strip_edges() != "" else "Mon Festival"
	difficulty = diff
	days_total = ndays
	money = [450000.0, 300000.0, 180000.0][diff]
	reputation = [55.0, 45.0, 35.0][diff]
	day = 1
	price = 45
	staff = Catalog.STAFF_DEF.duplicate()
	_reset_day()
	_init_visuals()
	var eb := _new_building("entry", Vector3(0, 0, 76), 0.0)
	access.build_entry(eb)
	_default_transport()
	access.rebuild_static()
	emit_signal("notify", "Bienvenue à %s ! Installez scènes, bars, toilettes, secours et groupes électrogènes, puis ouvrez les portes." % fest_name, 0)
	emit_signal("changed")

## Gare routière face à l'entrée et parkings entre les routes d'accès (comme l'ancien jeu).
func _default_transport() -> void:
	_new_building("busHub", Vector3(0, 0, 137), 0.0)
	_new_building("parking_pmr", Vector3(-30, 0, 160), 0.0)
	for p in [Vector3(103, 0, 150), Vector3(-103, 0, 150), Vector3(103, 0, 194), Vector3(-103, 0, 194)]:
		_new_building("parking", p, 0.0)
	transport.reset_day()

func _init_visuals() -> void:
	access = preload("res://scripts/access.gd").new()
	world.add_child(access)
	transport = preload("res://scripts/transport.gd").new()
	world.add_child(transport)
	transport.setup(self, world, access)
	access.setup(self, world)
	safety = preload("res://scripts/safety.gd").new()
	world.add_child(safety)
	safety.setup(self, world, access)
	planner = preload("res://scripts/planner.gd").new()
	add_child(planner)
	planner.setup(self)
	_rebuild_wanderers()

func save_game() -> bool:
	var bl := []
	for b in buildings:
		var e := {"id": b.id, "x": b.pos.x, "z": b.pos.z, "yaw": b.yaw, "prog": b.prog}
		if b.has("sep"):
			e["sep"] = b.sep; e["box"] = b.box
		bl.append(e)
	var d := {"v": 2, "name": fest_name, "diff": difficulty, "days": days_total, "day": day, "money": money, "rep": reputation,
		"price": price, "buildings": bl, "staff": staff, "road": access.road_mode, "cross": access.user_cross, "cross_mode": access.cross_mode,
		"search": access.search, "rfid": access.rfid,
		"plan": safety.plan, "lines": transport.lines, "last_bus": transport.last_h, "park_price": transport.park_price, "drop_bays": transport.drop_bays}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	emit_signal("notify", "Partie sauvegardée.", 0)
	return true

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	fest_name = d.get("name", "Mon Festival"); difficulty = int(d.get("diff", 1)); days_total = int(d.get("days", 3))
	day = int(d.get("day", 1)); money = float(d.get("money", 300000)); reputation = float(d.get("rep", 50)); price = int(d.get("price", 45))
	staff = Catalog.STAFF_DEF.duplicate()
	for k in d.get("staff", {}):
		staff[k] = int(d["staff"][k])
	_reset_day()
	_init_visuals()
	access.road_mode = d.get("road", "open"); access.user_cross = d.get("cross", []); access.cross_mode = d.get("cross_mode", {})
	access.search = d.get("search", "std"); access.rfid = d.get("rfid", false)
	var ls: Dictionary = d.get("lines", {})
	for k in ls:
		if transport.lines.has(k):
			transport.lines[k] = {"on": bool(ls[k].on), "bus": str(ls[k].bus), "fleet": int(ls[k].fleet)}
	var pl: Dictionary = d.get("plan", {})
	for k in pl:
		if safety.plan.has(k):
			safety.plan[k] = bool(pl[k])
	transport.last_h = float(d.get("last_bus", 26.0)); transport.park_price = int(d.get("park_price", 5)); transport.drop_bays = int(d.get("drop_bays", 2))
	for e in d.get("buildings", []):
		var b := _new_building(e["id"], Vector3(e["x"], 0, e["z"]), e["yaw"])
		b.prog = int(e.get("prog", 1))
		if e.has("sep"):
			b["sep"] = e["sep"]; b["box"] = int(e["box"])
		if Catalog.is_entry(b.id):
			access.build_entry(b)
	transport.reset_day()
	access.rebuild_static()
	_rebuild_crowds()
	emit_signal("notify", "Partie chargée : %s, jour %d." % [fest_name, day], 0)
	emit_signal("changed")
	return true

# ================================================================ installations
func _new_building(id: String, pos: Vector3, yaw: float) -> Dictionary:
	var it: Dictionary = Catalog.item(id)
	var node: Node3D = world.make(id, fest_name.to_upper() if id == "scene_grande" else "")
	node.position = pos
	node.rotation.y = yaw
	var b := {"id": id, "pos": pos, "yaw": yaw, "node": node, "prog": 1, "aud": 0.0, "cap": 0, "crowd": null, "queue": null,
		"qpts": 0, "served": 0.0, "cut": 0.0}
	buildings.append(b)
	if Catalog.is_out(id) and transport:
		transport.build_out(id, node)
		if id.begins_with("parking"):
			b["lot"] = {"cars": 0.0, "out": 0.0}
	if safety:
		if Catalog.is_exit(id):
			safety.build_exit(b)
		elif id == "assembly":
			safety.build_assembly(b)
	return b

func footprint(id: String, pos: Vector3, yaw: float) -> Array:
	var it: Dictionary = Catalog.item(id)
	var c: Vector2 = it["centre"]
	var off := Basis(Vector3.UP, yaw) * Vector3(c.x, 0, c.y)
	return [Vector2(pos.x + off.x, pos.z + off.z), it["taille"] * 0.5, yaw]

static func _obb_corners(fp: Array) -> Array:
	var c: Vector2 = fp[0]; var h: Vector2 = fp[1]; var y: float = fp[2]
	var ax := Vector2(cos(y), -sin(y)); var az := Vector2(sin(y), cos(y))
	return [c + ax * h.x + az * h.y, c - ax * h.x + az * h.y, c - ax * h.x - az * h.y, c + ax * h.x - az * h.y]

static func obb_overlap(a: Array, b: Array) -> bool:
	var ca := _obb_corners(a); var cb := _obb_corners(b)
	for fp in [a, b]:
		var y: float = fp[2]
		for axis in [Vector2(cos(y), -sin(y)), Vector2(sin(y), cos(y))]:
			var amin := INF; var amax := -INF; var bmin := INF; var bmax := -INF
			for p in ca:
				var d: float = p.dot(axis); amin = minf(amin, d); amax = maxf(amax, d)
			for p in cb:
				var d: float = p.dot(axis); bmin = minf(bmin, d); bmax = maxf(bmax, d)
			if amax < bmin or bmax < amin:
				return false
	return true

static func point_in_obb(p: Vector2, fp: Array) -> bool:
	var d: Vector2 = p - fp[0]
	var y: float = fp[2]
	var h: Vector2 = fp[1]
	return absf(d.dot(Vector2(cos(y), -sin(y)))) <= h.x and absf(d.dot(Vector2(sin(y), cos(y)))) <= h.y

func can_place(id: String, pos: Vector3, yaw: float, ignore = null) -> String:
	if Catalog.is_entry(id):
		var hw: float = Catalog.item(id).w / 2 + 6.0
		if pos.x - hw < SITE_MIN.x or pos.x + hw > SITE_MAX.x:
			return "Trop près du bout de la clôture"
		for b in buildings:
			if b != ignore and Catalog.is_entry(b.id) and absf(b.pos.x - pos.x) < hw + access.half_width(b):
				return "Trop près d'une autre entrée (les files se mélangeraient)"
	var fp := footprint(id, pos, yaw)
	if Catalog.is_exit(id):
		var why0: String = safety.can_place_exit(id, pos, ignore)
		if why0 != "":
			return why0
	if id == "assembly":
		var why1: String = safety.can_place_assembly(_obb_corners(fp), ignore)
		if why1 != "":
			return why1
	if Catalog.is_out(id):
		var why: String = transport.can_place_out(id, _obb_corners(fp), ignore)
		if why != "":
			return why
	for c in _obb_corners(fp):
		if Catalog.is_entry(id) or Catalog.is_out(id) or Catalog.is_exit(id) or id == "assembly":
			break
		if c.x < SITE_MIN.x or c.y < SITE_MIN.y or c.x > SITE_MAX.x or c.y > SITE_MAX.y:
			return "Hors de l'enceinte du festival"
	for b in buildings:
		if b == ignore:
			continue
		if obb_overlap(fp, footprint(b.id, b.pos, b.yaw)):
			return "Chevauche : " + Catalog.item(b.id)["nom"]
	if money < Catalog.item(id)["cout"]:
		return "Budget insuffisant"
	return ""

func start_placing(id: String) -> void:
	cancel_placing()
	select(null)
	if phase != "prep":
		emit_signal("notify", "On ne construit pas pendant que le public est sur le site. Attendez la fin de journée.", 1)
		return
	placing = id
	ghost = world.make(id, fest_name.to_upper() if id == "scene_grande" else "")
	if Catalog.is_out(id):
		ghost.set_meta("is_ghost", true)
		transport.build_out(id, ghost)
	if Catalog.is_exit(id):
		safety.build_exit({"id": id, "node": ghost})
	elif id == "assembly":
		ghost.set_meta("is_ghost", true)
		safety.build_assembly({"id": id, "node": ghost})
	var it: Dictionary = Catalog.item(id)
	ghost_box = MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(it["taille"].x, 0.12, it["taille"].y)
	ghost_box.mesh = bm
	ghost_box.position = Vector3(it["centre"].x, 0.06, it["centre"].y)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_box.material_override = mat
	ghost.add_child(ghost_box)
	if Catalog.is_stage(id):
		ghost_fan = MeshInstance3D.new()
		ghost_fan.mesh = _fan_mesh(it["fosse"][0], it["fosse"][1])
		var fm := StandardMaterial3D.new()
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(0.3, 0.6, 1.0, 0.22)
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ghost_fan.material_override = fm
		ghost.add_child(ghost_fan)
	emit_signal("changed")

func _fan_mesh(w: float, depth: float) -> ArrayMesh:
	var k := MeshKit.new()
	var z0 := 3.4
	var h0 := w / 2 + 2 + z0 * 0.42; var h1 := w / 2 + 2 + depth * 0.42
	k.quad(Vector3(-h0, 0.08, z0), Vector3(h0, 0.08, z0), Vector3(h1, 0.08, depth), Vector3(-h1, 0.08, depth), Vector3.UP)
	return k.mesh()

func cancel_placing() -> void:
	if ghost:
		ghost.queue_free()
	ghost = null
	placing = ""
	emit_signal("changed")

func rotate_ghost(step: float) -> void:
	ghost_yaw = fmod(ghost_yaw + step, TAU)

func ground_point(screen: Vector2) -> Variant:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return null
	var t := -o.y / d.y
	if t < 0:
		return null
	return o + d * t

var ghost_reason := ""
func update_ghost(screen: Vector2) -> void:
	if ghost == null:
		return
	var p = ground_point(screen)
	if p == null:
		return
	var snap := Vector3(round(p.x), 0, round(p.z))
	if Catalog.is_entry(placing):
		snap = Vector3(round(p.x), 0, 76.0)
		ghost_yaw = 0.0
	elif Catalog.is_out(placing):
		snap = transport.snap(placing, p)
		ghost_yaw = 0.0
	elif Catalog.is_exit(placing):
		var sy: Array = safety.snap(p)
		snap = sy[0]
		ghost_yaw = sy[1]
	elif placing == "assembly":
		snap = Vector3(round(p.x / 2.0) * 2.0, 0, round(p.z / 2.0) * 2.0)
	ghost.position = snap
	ghost.rotation.y = ghost_yaw
	ghost_reason = can_place(placing, snap, ghost_yaw)
	ghost_ok = ghost_reason == ""
	(ghost_box.material_override as StandardMaterial3D).albedo_color = Color(0.2, 1.0, 0.35, 0.35) if ghost_ok else Color(1.0, 0.15, 0.1, 0.45)

func confirm_place() -> void:
	if ghost == null:
		return
	if not ghost_ok:
		emit_signal("notify", "Impossible ici : " + ghost_reason, 1)
		return
	var id := placing
	var cost: int = Catalog.item(id)["cout"]
	money -= cost
	stats["construction"] = stats.get("construction", 0.0) + cost
	var nb := _new_building(id, ghost.position, ghost_yaw)
	if Catalog.is_entry(id):
		access.build_entry(nb)
	if Catalog.is_entry(id) or Catalog.is_out(id) or Catalog.is_exit(id):
		access.rebuild_static()
	_rebuild_crowds()
	emit_signal("notify", "%s installé(e) (%s)." % [Catalog.item(id)["nom"], Catalog.euros(cost)], 0)
	if not Input.is_key_pressed(KEY_SHIFT):
		cancel_placing()
	emit_signal("changed")

func pick(screen: Vector2) -> void:
	var p = ground_point(screen)
	if p == null:
		return
	var q := Vector2(p.x, p.z)
	for b in buildings:
		if point_in_obb(q, footprint(b.id, b.pos, b.yaw)):
			select(b)
			return
	select(null)

func select(b) -> void:
	selected = b
	if sel_box:
		sel_box.queue_free()
		sel_box = null
	if b != null:
		var it: Dictionary = Catalog.item(b.id)
		var k := MeshKit.new()
		var hx: float = it["taille"].x / 2 + 0.3; var hz: float = it["taille"].y / 2 + 0.3
		var c := Vector3(it["centre"].x, 0.08, it["centre"].y)
		for e in [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)], [Vector3(hx, 0, hz), Vector3(-hx, 0, hz)], [Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]]:
			k.tube(c + e[0], c + e[1], 0.12, 4)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.8, 0.2)
		sel_box = k.node(mat, false)
		(b.node as Node3D).add_child(sel_box)
	emit_signal("selection_changed", b)

func sell(b) -> void:
	if phase != "prep":
		emit_signal("notify", "Démontage impossible pendant l'ouverture.", 1)
		return
	var refund := int(Catalog.item(b.id)["cout"] * (0.7 if day == 1 else 0.4))
	money += refund
	select(null)
	_free_building(b)
	buildings.erase(b)
	access.rebuild_static()
	_rebuild_crowds()
	emit_signal("notify", "%s démonté(e), remboursé %s." % [Catalog.item(b.id)["nom"], Catalog.euros(refund)], 0)
	emit_signal("changed")

func _free_building(b) -> void:
	for k in ["node", "crowd", "queue", "qvis"]:
		if not b.has(k):
			continue
		if b[k] != null and is_instance_valid(b[k]):
			b[k].queue_free()
	b.crowd = null; b.queue = null

func move_building(b) -> void:
	if phase != "prep":
		return
	var id: String = b.id
	var refund: int = Catalog.item(id)["cout"]
	money += refund
	select(null)
	_free_building(b)
	buildings.erase(b)
	access.rebuild_static()
	_rebuild_crowds()
	ghost_yaw = b.yaw
	start_placing(id)

func count(id_prefix: String) -> int:
	var n := 0
	for b in buildings:
		if (b.id as String).begins_with(id_prefix):
			n += 1
	return n

# ================================================================ foule (visuels pilotés par la simulation)
func _rebuild_crowds() -> void:
	var fps := []
	for b in buildings:
		fps.append([b, footprint(b.id, b.pos, b.yaw)])
	for b in buildings:
		if b.crowd != null and is_instance_valid(b.crowd):
			b.crowd.queue_free()
		if b.queue != null and is_instance_valid(b.queue):
			b.queue.queue_free()
		b.crowd = null; b.queue = null
		var it: Dictionary = Catalog.item(b.id)
		var bas := Basis(Vector3.UP, b.yaw)
		if Catalog.is_stage(b.id):
			var w: float = it["fosse"][0]; var depth: float = it["fosse"][1]
			var pts := []
			var z := 3.4
			var target: Vector3 = b.pos + bas * Vector3(0, 0, -6)
			while z < depth:
				var hw := w / 2 + 2.0 + z * 0.42
				var x := -hw
				while x < hw:
					var lp := Vector3(x + rng.randf_range(-0.2, 0.2), 0, z + rng.randf_range(-0.2, 0.2))
					var wp: Vector3 = b.pos + bas * lp
					var q := Vector2(wp.x, wp.z)
					var ok := q.x > SITE_MIN.x and q.y > SITE_MIN.y and q.x < SITE_MAX.x and q.y < SITE_MAX.y + 4
					if ok:
						for f in fps:
							if point_in_obb(q, f[1]):
								ok = false
								break
					if ok:
						var to := target - wp
						pts.append([z + rng.randf() * 3.0 + absf(x) * 0.22, world.human_transform(wp, atan2(-to.x, -to.z) + rng.randf_range(-0.35, 0.35))])
					x += 0.62
				z += 0.62
			pts.sort_custom(func(a, c): return a[0] < c[0])
			b.cap = pts.size()
			b.crowd = world.crowd_group(pts.map(func(e): return e[1]), 1.0)
		elif it.has("service"):
			var lines := []
			match b.id:
				"bar": lines = [Vector3(-1.9, 0, 2.3), Vector3(0, 0, 2.3), Vector3(1.9, 0, 2.3)]
				"toilettes": lines = [Vector3(-5.6, 0, 1.6), Vector3(-2.8, 0, 1.6), Vector3(0, 0, 1.6), Vector3(2.8, 0, 1.6), Vector3(5.6, 0, 1.6)]
				"eau": lines = [Vector3(-0.6, 0, 1.0), Vector3(0.6, 0, 1.0)]
				_: lines = [Vector3(-1.5, 0, 2.3), Vector3(0.2, 0, 2.3)]
			var pts := []
			for k in 16:
				for l in lines:
					var lp: Vector3 = l + Vector3(rng.randf_range(-0.12, 0.12), 0, k * 0.7)
					pts.append(world.human_transform(b.pos + bas * lp, b.yaw + rng.randf_range(-0.3, 0.3)))
			b.qpts = pts.size()
			b.queue = world.crowd_group(pts, 0.0)
	_rebuild_wanderers()

func _rebuild_wanderers() -> void:
	if wander_mi:
		wander_mi.queue_free()
	var fps := []
	for b in buildings:
		var fp := footprint(b.id, b.pos, b.yaw)
		fp[1] = fp[1] + Vector2(1.5, 1.5)
		fps.append(fp)
	var pts := []
	var tries := 0
	# promeneurs : surtout près des bars, de la restauration et sur l'axe entrée → scènes
	var anchors := [Vector2(0, 50), Vector2(0, 20)]
	for b in buildings:
		if Catalog.item(b.id).has("service") or b.id in ["tables", "chill"]:
			anchors.append(Vector2(b.pos.x, b.pos.z) + Vector2(sin(b.yaw), cos(b.yaw)) * 7.0)
	while pts.size() < 1800 and tries < 8000:
		tries += 1
		var a: Vector2 = anchors[rng.randi() % anchors.size()]
		var q := a + Vector2(rng.randfn(0, 9), rng.randfn(0, 9))
		if q.x < SITE_MIN.x or q.y < SITE_MIN.y or q.x > SITE_MAX.x or q.y > SITE_MAX.y:
			continue
		var ok := true
		for f in fps:
			if point_in_obb(q, f):
				ok = false
				break
		if ok:
			pts.append(world.human_transform(Vector3(q.x, 0, q.y), rng.randf() * TAU))
	wander_mi = world.crowd_group(pts, 0.15)

func _update_crowd_visuals() -> void:
	var qtot := 0
	for b in buildings:
		if b.crowd != null and is_instance_valid(b.crowd):
			(b.crowd as MultiMeshInstance3D).multimesh.visible_instance_count = clampi(int(b.aud), 0, b.cap)
			var playing: bool = b.cut <= 0.0 and _stage_playing() and not safety.stage_stopped(b)
			((b.crowd as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("energy", 1.0 if playing else 0.12)
		if b.queue != null and is_instance_valid(b.queue):
			var it: Dictionary = Catalog.item(b.id)
			var cat: String = it["service"]
			var tot := _cap(cat)
			var share: float = queues[cat] * it["debit"] / maxf(tot, 1.0) if tot > 0 else 0.0
			var n := clampi(int(share * 0.6), 0, b.qpts)
			(b.queue as MultiMeshInstance3D).multimesh.visible_instance_count = n
			qtot += n
	safety.update_visuals()
	for b in access.entries():
		if b.get("qvis") != null and is_instance_valid(b.qvis):
			(b.qvis as MultiMeshInstance3D).multimesh.visible_instance_count = clampi(int(b.ent.Q), 0, b.qcap)
	if wander_mi:
		var aud := 0.0
		for b in buildings:
			aud += b.aud
		wander_mi.multimesh.visible_instance_count = clampi(int((present - aud) / 4.0) - qtot, 0, wander_mi.multimesh.instance_count)

# ================================================================ simulation
func _reset_day() -> void:
	minute = 12 * 60.0
	phase = "prep"
	expected = 0
	arrived = 0.0
	entry_queue = 0.0
	present = 0.0
	sat = 70.0
	malus = 0.0
	for k in queues:
		queues[k] = 0.0
		waits[k] = 0.0
	stats = {"billets": 0.0, "bars": 0.0, "resto": 0.0, "prog": 0.0, "staff": 0.0, "nettoyage": 0.0, "construction": 0.0,
		"stranded": 0.0, "jam_max": 0.0, "carried": 0.0, "parking": 0.0, "transport": 0.0, "outside": 0.0,
		"blesses": 0, "crush": 0, "evacs": 0, "evac_min": 0, "rembourse": 0.0,
		"incidents": [], "sat_sum": 0.0, "sat_n": 0, "max_present": 0, "abandons": 0.0, "malaises": 0, "bagarres": 0}
	for b in buildings:
		b.aud = 0.0; b.cut = 0.0; b.served = 0.0
	if safety:
		safety.reset_day()

func _cap(cat: String) -> float:
	var c := 0.0
	for b in buildings:
		var it: Dictionary = Catalog.item(b.id)
		if it.get("service", "") == cat:
			c += it["debit"]
	return c

func power_need() -> float:
	var n := 0.0
	for b in buildings:
		n += Catalog.item(b.id).get("kva", 0)
	return n

func power_prod() -> float:
	var p := BASE_KVA
	for b in buildings:
		p += Catalog.item(b.id).get("prod", 0)
	return p

func stage_weight(b) -> float:
	return Catalog.item(b.id)["attrait"] * Catalog.PROG[b.prog]["mult"]

func site_capacity() -> int:
	var c := 0
	for b in buildings:
		if Catalog.is_stage(b.id):
			c += b.cap
	return int(c * 1.5) + 800

func prog_cost() -> int:
	var c := 0
	for b in buildings:
		if Catalog.is_stage(b.id):
			c += Catalog.PROG[b.prog]["cout"][b.id]
	return c

func staff_cost() -> int:
	var s := 10
	for b in buildings:
		s += Catalog.item(b.id).get("staff", 0)
	var roles := 0.0
	for r in Catalog.ROLES:
		roles += staff.get(r.k, 0) * r.cost * 14.0
	var extra := 0.0
	if access.road_mode == "filter":
		extra += 3600.0
	extra += Catalog.SEARCH[access.search].cost
	extra += safety.plan_cost()
	if access.rfid:
		extra += forecast() * 0.4
	return int(s * 160 + roles + extra)

func forecast() -> int:
	var w := 0.0
	for b in buildings:
		if Catalog.is_stage(b.id):
			w += stage_weight(b)
	var demand: float = w * 3300.0 * (0.5 + reputation / 100.0) * clampf(1.45 - price / 80.0, 0.15, 1.3) * [1.0, 1.1, 1.25, 1.3, 1.3][mini(day - 1, 4)]
	return int(minf(demand, site_capacity()))

func checklist() -> Array:
	var w := []
	if count("scene_") == 0: w.append("Aucune scène : personne ne viendra !")
	if count("toilettes") == 0: w.append("Aucune toilette : files interminables, insatisfaction.")
	if count("bar") == 0: w.append("Aucun bar : pas de recettes boissons, public assoiffé.")
	if count("truck_") == 0: w.append("Aucune restauration.")
	if count("secours") == 0: w.append("Aucun poste de secours : les malaises tourneront mal.")
	if count("securite") == 0: w.append("Aucun PC sécurité : patrouilles mal coordonnées.")
	if access.entries().is_empty(): w.append("Aucune entrée sur la clôture : le public ne peut pas entrer !")
	var rate := 0.0
	for b in access.entries():
		rate += access.lane_rate(b)
	var fc := forecast()
	if fc > 0 and rate * 60.0 * 6.0 < fc * 0.8:
		w.append("Entrées trop lentes : %d pers./h pour %d billets (ajoutez palpeurs, scanneurs ou couloirs)." % [rate * 60.0, fc])
	if access.road_mode != "filter":
		var need: int = access.crossings().size() * 2
		if staff.crossAg + staff.polTraffic < need:
			w.append("Pas assez de signaleurs de traversée (%d pour %d passages) : risque de piéton renversé." % [staff.crossAg + staff.polTraffic, access.crossings().size()])
	if transport.hub().is_empty():
		w.append("Pas de gare routière : pas de navettes, tout le monde viendra en voiture.")
	elif transport.active_lines().is_empty():
		w.append("Aucune ligne de navettes active.")
	var f0 := forecast()
	var cars_need: float = f0 * transport.modal().car / 2.4
	if cars_need > transport.park_capacity() * 1.02:
		w.append("Parkings trop petits : ~%d voitures attendues pour %d places." % [cars_need, transport.park_capacity()])
	if transport.lots_list("pmr").is_empty():
		w.append("Pas de parking PMR.")
	if transport.lots_list().size() > 0 and staff.get("traffic", 0) < transport.lots_list().size():
		w.append("Pas assez d'agents de parking (au moins 1 par parking) : entrée des voitures lente.")
	if not transport.hub().is_empty() and staff.get("shuttleAg", 0) < 2 * transport.active_lines(true).size():
		w.append("Agents navettes insuffisants : quais et sas mal tenus.")
	var up: int = safety.exit_up(); var nup: int = safety.need_up()
	if up < nup:
		w.append("Issues de secours insuffisantes : %d UP pour %d exigées (1 UP pour 100 personnes, entrées comprises). Une évacuation serait lente et dangereuse." % [up, nup])
	if safety.assemblies().is_empty():
		w.append("Aucun point de rassemblement : en cas d'évacuation, le public débordera sur la route.")
	elif safety.assemblies().size() * safety.ASM_CAP < forecast() * 0.6:
		w.append("Points de rassemblement trop petits (%d places pour %d personnes)." % [safety.assemblies().size() * safety.ASM_CAP, forecast()])
	if staff.get("stewards", 0) < 4:
		w.append("Trop peu de stadiers : personne pour ouvrir les issues de secours et guider le public.")
	if access.road_mode == "filter" and staff.polRoad < 4:
		w.append("Barrages filtrants sans assez de police (4 recommandés).")
	if power_need() > power_prod(): w.append("Puissance électrique insuffisante (%d/%d kVA) : coupures !" % [power_prod(), power_need()])
	var f := forecast()
	if f > 0 and _cap("toilettes") < f * 0.3 * 0.8:
		w.append("Toilettes sous-dimensionnées pour %d personnes." % f)
	if f > 0 and _cap("boire") < f * 0.55 * 0.7:
		w.append("Bars sous-dimensionnés pour %d personnes." % f)
	return w

func open_doors() -> void:
	if phase != "prep":
		return
	cancel_placing()
	expected = forecast()
	var pc := prog_cost()
	var sc := staff_cost()
	money += expected * price
	money -= pc + sc
	stats.billets = expected * price
	stats.prog = pc
	stats.staff = sc
	phase = "open"
	minute = 14 * 60.0
	transport.start_day()
	speed = maxi(speed, 1)
	_paint_ground()
	emit_signal("notify", "Portes ouvertes ! %d billets vendus (%s). Programmation %s, personnel %s." % [expected, Catalog.euros(expected * price), Catalog.euros(pc), Catalog.euros(sc)], 0)
	emit_signal("changed")

func _paint_ground() -> void:
	var blobs := [[Vector2(0, 70), Vector2(20, 8), 0.8]]
	var lines := []
	for b in buildings:
		var it: Dictionary = Catalog.item(b.id)
		var bas := Basis(Vector3.UP, b.yaw)
		if Catalog.is_stage(b.id):
			var c: Vector3 = b.pos + bas * Vector3(0, 0, it["fosse"][1] * 0.45)
			blobs.append([Vector2(c.x, c.z), Vector2(it["fosse"][0] * 0.6 + 8, it["fosse"][1] * 0.5), 0.95])
			lines.append([Vector2(0, 70), Vector2(c.x, c.z), 4.0])
		elif it.has("service") or b.id in ["tables", "chill"]:
			var c: Vector3 = b.pos + bas * Vector3(0, 0, 4.0)
			blobs.append([Vector2(c.x, c.z), Vector2(6, 5), 0.7])
			lines.append([Vector2(0, 50), Vector2(c.x, c.z), 2.5])
	world.paint_wear(blobs, lines)

func _stage_playing() -> bool:
	var h := minute / 60.0
	return phase == "open" and h >= 15.0 and h < 25.6

func _process(dt: float) -> void:
	if phase != "open" or speed == 0:
		return
	acc += dt * [0.0, 2.0, 6.0, 16.0][speed]
	var steps := 0
	while acc >= 1.0 and steps < 40:
		acc -= 1.0
		steps += 1
		_tick()
		if phase != "open":
			break
	crowd_timer -= dt
	if crowd_timer <= 0.0:
		crowd_timer = 0.25
		_update_crowd_visuals()
		emit_signal("changed")

func _bell(h: float, c: float, s: float) -> float:
	return exp(-pow((h - c) / s, 2.0))

func _tick() -> void:
	minute += 1.0
	var h := minute / 60.0
	# arrivées (courbe cumulée 14h → 22h30), file à l'entrée, fouilles
	var cum := smoothstep(14.0, 22.5, h)
	var new_arr := maxf(0.0, expected * cum - arrived)
	arrived += new_arr
	transport.arrive(new_arr)
	transport.step(minute)
	var entered: float = access.step(minute)
	entry_queue = access.queue_total()
	present += entered
	safety.step()
	if safety.general():
		_evac_tick(h)
		return
	# départs
	var leave := 0.0
	if h > 23.5:
		leave = present * clampf((h - 23.5) / 2.5, 0.0, 1.0) * 0.03
	leave += present * maxf(0.0, 45.0 - sat) / 45.0 * 0.004
	if h >= 26.0:
		leave = present
	present = maxf(0.0, present - leave)
	access.depart(leave)
	transport.depart(leave)
	stats.max_present = maxi(stats.max_present, int(present))
	# électricité
	var need := power_need(); var prod := power_prod()
	power_factor = clampf(prod / need, 0.0, 1.0) if need > 0 else 1.0
	# scènes : public par scène
	var playing := _stage_playing()
	var listen := (0.48 if h < 19.0 else 0.74) if playing else 0.05
	var wsum := 0.0
	var nst := 0
	for b in buildings:
		if Catalog.is_stage(b.id):
			nst += 1
			b.cut = maxf(0.0, b.cut - 1.0)
			if b.cut <= 0.0 and not safety.stage_stopped(b):
				wsum += stage_weight(b)
	var overflow := 0.0
	var music := 0.0
	var aud_tot := 0.0
	for b in buildings:
		if Catalog.is_stage(b.id):
			var want := 0.0
			if b.cut <= 0.0 and wsum > 0.0 and not safety.stage_stopped(b):
				want = present * listen * stage_weight(b) / wsum
			var a: float = safety.stage_target(b, want)
			overflow += maxf(0.0, want - minf(want, b.cap))
			# la foule se tasse lentement, se disperse plus vite
			b.aud = lerpf(b.aud, a, 0.07 if a > b.aud else 0.14)
			safety.stage_step(b, nst)
			aud_tot += b.aud
			music += b.aud * Catalog.PROG[b.prog]["mult"]
	overflow_ratio = overflow / maxf(1.0, present * listen)
	# besoins : boire, manger, toilettes, eau
	var hot := 1.0 + 0.6 * _bell(h, 16.5, 2.0)
	# le public devant un concert consomme moins : il attend la fin du set (sauf toilettes)
	var rates := {"boire": 0.4 + (0.1 if h > 21.0 else 0.0), "manger": 0.05 + 0.2 * _bell(h, 19.8, 1.8), "toilettes": 0.3, "eau": 0.2 * hot}
	var hold := {"boire": 0.6, "manger": 0.5, "toilettes": 0.35, "eau": 0.5}
	for cat in rates:
		var dem: float = maxf(0.0, present - aud_tot * hold[cat]) * rates[cat] / 60.0
		var cap := _cap(cat) / 60.0 * (power_factor if cat in ["boire", "manger"] else 1.0)
		if cat == "eau" and cap <= 0.0:
			queues["boire"] += dem * 0.5
			continue
		queues[cat] += dem
		var served := minf(queues[cat], cap)
		queues[cat] -= served
		waits[cat] = queues[cat] / cap if cap > 0.0 else (99.0 if present > 50 else 0.0)
		var limit := cap * 35.0 if cap > 0.0 else present * 0.05
		if queues[cat] > limit:
			stats.abandons += queues[cat] - limit
			queues[cat] = limit
		if cat == "boire":
			var m := 0.0
			for b in buildings:
				if b.id == "bar":
					m += Catalog.item("bar")["marge"]
			var avg := m / maxf(1, count("bar"))
			money += served * avg
			stats.bars += served * avg
		elif cat == "manger":
			var m2 := 0.0; var d2 := 0.0
			for b in buildings:
				var it: Dictionary = Catalog.item(b.id)
				if it.get("service", "") == "manger":
					m2 += it["marge"] * it["debit"]; d2 += it["debit"]
			var avg2 := m2 / maxf(d2, 1.0)
			money += served * avg2
			stats.resto += served * avg2
	# sécurité, lumière, confort
	# encadrement : patrouilles + une part des agents scène + agents des PC sécurité (~1 agent pour 250 personnes)
	var pc := 0.0
	for b in buildings:
		pc += Catalog.item(b.id).get("agents", 0)
	var agents: float = (staff.secuPatrol + 0.3 * staff.secuStage + pc) * (1.0 if count("securite") > 0 else 0.6)
	sec_ratio = agents / maxf(1.0, present / 250.0)
	var dark := 0.0
	if h > 21.8:
		var needed := present / 700.0
		dark = clampf(1.0 - count("lampadaire") / maxf(needed, 1.0), 0.0, 1.0) * 8.0
	var seats := 0.0
	for b in buildings:
		seats += Catalog.item(b.id).get("confort", 0)
	# satisfaction
	var t := 68.0
	if aud_tot > 0.0:
		t += (music / aud_tot - 1.0) * 18.0
	t += minf(count("scene_"), 3) * 2.5
	t -= clampf(waits["boire"] - 6.0, 0.0, 30.0) * 0.5
	t -= clampf(waits["manger"] - 10.0, 0.0, 30.0) * 0.4
	t -= clampf(waits["toilettes"] - 5.0, 0.0, 30.0) * 0.6
	t -= overflow_ratio * 45.0 * clampf(1.3 - staff.secuStage / maxf(1.0, present / 300.0) * 0.5, 0.5, 1.3)
	t -= transport.sat_penalty()
	var ew: float = access.wait_min()
	t -= clampf(ew - 15.0, 0.0, 45.0) * 0.35
	t -= dark
	t += clampf(seats / maxf(present * 0.02, 1.0), 0.0, 1.0) * 5.0
	if count("truck_veggie") > 0: t += 1.5
	if power_factor < 1.0: t -= (1.0 - power_factor) * 20.0
	t -= malus
	malus = maxf(0.0, malus - 0.08)
	sat = clampf(sat + (clampf(t, 0.0, 100.0) - sat) * 0.03, 0.0, 100.0)
	if present > 100:
		stats.sat_sum += sat
		stats.sat_n += 1
	_incidents(h)
	if h >= 26.0 or (h > 24.0 and present < 1.0 and entry_queue < 1.0):
		_end_day()

## Minute d'évacuation générale : la musique est coupée, plus de service, le public sort.
func _evac_tick(h: float) -> void:
	for b in buildings:
		if b.has("press"):
			b.press = maxf(0.0, b.press - 3.0)
	sat = maxf(0.0, sat - 0.03)
	if present > 100:
		stats.sat_sum += sat
		stats.sat_n += 1
	stats.max_present = maxi(stats.max_present, int(present))
	if h >= 26.0:
		safety.cancel_day()

func _chance(per_hour: float) -> bool:
	return rng.randf() < per_hour / 60.0

func _stage_name(b) -> String:
	return Catalog.item(b.id)["nom"]

func _incidents(h: float) -> void:
	if present < 50:
		return
	var hot := 1.0 + (0.8 if count("eau") == 0 else 0.2) * _bell(h, 16.5, 2.0)
	if _chance(present / 3000.0 * hot):
		stats.malaises += 1
		var cap_secours: float = (count("secours") * 8000) * clampf(staff.medics / maxf(1.0, present / 1500.0), 0.0, 1.0)
		if cap_secours >= present:
			if rng.randf() < 0.25:
				emit_signal("notify", "Malaise pris en charge par le poste de secours.", 0)
		else:
			malus += 5.0
			reputation -= 0.8
			stats.incidents.append("%02d:%02d Malaise mal pris en charge" % [int(h) % 24, int(minute) % 60])
			emit_signal("notify", "Malaise : les secours sont débordés ou absents !", 2)
	if _chance(present / 7000.0 * clampf(1.8 - sec_ratio, 0.25, 2.0) * (1.5 if h > 22 else 1.0)):
		stats.bagarres += 1
		if sec_ratio >= 1.0:
			emit_signal("notify", "Altercation maîtrisée rapidement par la sécurité.", 0)
		else:
			malus += 4.0
			stats.incidents.append("%02d:%02d Bagarre (sécurité insuffisante)" % [int(h) % 24, int(minute) % 60])
			emit_signal("notify", "Bagarre près des bars : pas assez d'agents de sécurité !", 2)
	if power_factor < 1.0 and _chance(2.0 * (1.0 - power_factor) + 0.3):
		for b in buildings:
			if Catalog.is_stage(b.id) and b.cut <= 0.0:
				b.cut = 12.0
				malus += 6.0
				stats.incidents.append("%02d:%02d Coupure électrique — %s" % [int(h) % 24, int(minute) % 60, _stage_name(b)])
				emit_signal("notify", "Coupure de courant sur %s ! Ajoutez des groupes électrogènes." % _stage_name(b), 2)
				break

func _end_day() -> void:
	transport.end_day()
	for k in ["stranded", "jam_max", "carried", "parking", "transport", "outside"]:
		stats[k] = transport.stats[k]
	var clean := int(stats.max_present * 0.6)
	money -= clean
	stats.nettoyage = clean
	present = 0.0
	entry_queue = 0.0
	for b in buildings:
		b.aud = 0.0
	_update_crowd_visuals()
	var avg: float = stats.sat_sum / maxf(1, stats.sat_n)
	var drep: float = (avg - 60.0) / 3.0
	reputation = clampf(reputation + drep, 0.0, 100.0)
	phase = "report"
	var r := stats.duplicate()
	r["day"] = day
	r["avg_sat"] = avg
	r["drep"] = drep
	r["expected"] = expected
	r["money"] = money
	r["last"] = day >= days_total
	r["recettes"] = stats.billets + stats.bars + stats.resto + stats.parking
	r["depenses"] = stats.prog + stats.staff + stats.nettoyage + stats.transport + stats.get("rembourse", 0.0)
	emit_signal("day_report", r)
	emit_signal("changed")

func next_day() -> void:
	if day >= days_total:
		phase = "end"
		emit_signal("changed")
		return
	day += 1
	_reset_day()
	_update_crowd_visuals()
	emit_signal("notify", "Jour %d : ajustez votre site et la programmation, puis rouvrez les portes." % day, 0)
	emit_signal("changed")

func clock_text() -> String:
	var m := int(minute) % (24 * 60)
	return "%02d:%02d" % [m / 60, m % 60]
