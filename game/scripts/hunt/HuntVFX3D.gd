extends Node3D
## HuntVFX3D — Havuzlanmış (Pooled) 3D Archero efekt motoru:
## 3D parlayan oklar, alev/buz/zehir/karanlık büyü mermileri, düşen demir bombalar,
## kırmızı/turuncu zemin uyarı halkaları & şeritleri, ateş havuzları, yıldırım zinciri,
## kutsal aura, koruyucu ruh küresi ve patlama dalgaları (sıfır kare-başı bellek ayırma!).

const Arena3DScript := preload("res://scripts/hunt/HuntArena3D.gd")
const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

var projectiles: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var lightnings: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []

var holy_aura_radius: float = 0.0
var holy_aura_center: Vector2 = Vector2.ZERO
var spirit_pos: Vector2 = Vector2.ZERO
var spirit_active: bool = false
var anim_time: float = 0.0
var shake_strength: float = 0.0

var _proj_pool: Array[MeshInstance3D] = []
var _disc_pool: Array[MeshInstance3D] = []
var _line_pool: Array[MeshInstance3D] = []
var _prev_pi: int = 0
var _prev_di: int = 0
var _prev_li: int = 0
var _holy_ring_mesh: MeshInstance3D = null
var _spirit_mesh: MeshInstance3D = null


func _ready() -> void:
	_init_pools()


func _init_pools() -> void:
	if not _proj_pool.is_empty():
		return
	for i in range(64):
		var p := MeshInstance3D.new()
		p.mesh = ML.get_box("vfx_proj_arrow", Vector3(0.11, 0.09, 0.62))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visible = false
		add_child(p)
		_proj_pool.append(p)
	for i in range(36):
		var d := MeshInstance3D.new()
		d.mesh = ML.get_cyl("vfx_disc", 1.0, 1.0, 0.03, 24)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		add_child(d)
		_disc_pool.append(d)
	for i in range(28):
		var l := MeshInstance3D.new()
		l.mesh = ML.get_box("vfx_line", Vector3(1.0, 0.04, 1.0))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.visible = false
		add_child(l)
		_line_pool.append(l)
	_holy_ring_mesh = MeshInstance3D.new()
	_holy_ring_mesh.mesh = ML.get_torus("vfx_holy_t", 0.94, 1.02)
	_holy_ring_mesh.material_override = ML.get_unshaded_mat("vfx_holy_m", Color(1.0, 0.92, 0.42, 0.65), 0.65)
	_holy_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holy_ring_mesh.visible = false
	add_child(_holy_ring_mesh)

	_spirit_mesh = MeshInstance3D.new()
	_spirit_mesh.mesh = ML.get_sphere("vfx_spirit_s", 0.22)
	_spirit_mesh.material_override = ML.get_mat("vfx_spirit_m", Color(0.84, 0.70, 1.0), 0.2, 0.2, Color(0.76, 0.52, 1.0), 2.4)
	_spirit_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spirit_mesh.visible = false
	add_child(_spirit_mesh)


func clear_all() -> void:
	projectiles.clear()
	bombs.clear()
	zones.clear()
	bursts.clear()
	lightnings.clear()
	slash_arcs.clear()
	telegraphs.clear()
	floating_texts.clear()
	holy_aura_radius = 0.0
	spirit_active = false
	shake_strength = 0.0
	_hide_pools()


func _hide_pools() -> void:
	for p in _proj_pool:
		p.visible = false
	for d in _disc_pool:
		d.visible = false
	for l in _line_pool:
		l.visible = false
	_prev_pi = 0
	_prev_di = 0
	_prev_li = 0
	if _holy_ring_mesh != null:
		_holy_ring_mesh.visible = false
	if _spirit_mesh != null:
		_spirit_mesh.visible = false


func add_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)


func add_burst(pos: Vector2, radius: float, color: Color, duration: float = 0.35) -> void:
	bursts.append({"pos": pos, "radius": radius, "color": color, "t": 0.0, "dur": duration})


func add_lightning(points: PackedVector2Array, color: Color = Color(0.62, 0.88, 1.0)) -> void:
	lightnings.append({"points": points, "color": color, "t": 0.0, "dur": 0.24})


func add_slash_arc(center: Vector2, angle: float, radius: float, color: Color) -> void:
	slash_arcs.append({"center": center, "angle": angle, "radius": radius, "color": color, "t": 0.0, "dur": 0.24})


func add_floating_text(pos: Vector2, text: String, color: Color, scale_mult: float = 1.0) -> void:
	floating_texts.append({
		"pos": pos + Vector2(randf_range(-14.0, 14.0), -20.0),
		"text": text,
		"color": color,
		"scale": scale_mult,
		"t": 0.0,
		"dur": 0.72,
	})


func step(delta: float) -> void:
	_init_pools()
	anim_time += delta
	shake_strength = maxf(0.0, shake_strength - delta * 28.0)

	for i in range(bursts.size() - 1, -1, -1):
		bursts[i]["t"] = float(bursts[i]["t"]) + delta
		if float(bursts[i]["t"]) >= float(bursts[i]["dur"]):
			bursts.remove_at(i)

	for i in range(lightnings.size() - 1, -1, -1):
		lightnings[i]["t"] = float(lightnings[i]["t"]) + delta
		if float(lightnings[i]["t"]) >= float(lightnings[i]["dur"]):
			lightnings.remove_at(i)

	for i in range(slash_arcs.size() - 1, -1, -1):
		slash_arcs[i]["t"] = float(slash_arcs[i]["t"]) + delta
		if float(slash_arcs[i]["t"]) >= float(slash_arcs[i]["dur"]):
			slash_arcs.remove_at(i)

	for i in range(floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = floating_texts[i]
		ft["t"] = float(ft["t"]) + delta
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0, -48.0 * delta)
		if float(ft["t"]) >= float(ft["dur"]):
			floating_texts.remove_at(i)

	_sync_pools()


func _set_mi(mi: MeshInstance3D, m: Mesh, mat: Material) -> void:
	if mi.mesh != m:
		mi.mesh = m
	if mi.material_override != mat:
		mi.material_override = mat


func _sync_pools() -> void:
	var pi := 0
	var di := 0
	var li := 0

	# 1) Mermiler (Oyuncu & Düşman)
	for pr in projectiles:
		if pi >= _proj_pool.size():
			break
		var mi := _proj_pool[pi]
		pi += 1
		var pos2: Vector2 = pr.get("pos", Vector2.ZERO)
		var vel2: Vector2 = pr.get("vel", Vector2.RIGHT)
		var wp := Arena3DScript.arena_to_world(pos2)
		mi.visible = true
		mi.position = Vector3(wp.x, 0.72, wp.z)
		mi.rotation = Vector3(0.0, atan2(vel2.x, vel2.y), 0.0)
		var kind := str(pr.get("kind", "arrow"))
		var is_en := bool(pr.get("enemy", false))
		if is_en:
			if kind == "boss_wave":
				_set_mi(mi, ML.get_box("vfx_boss_wave", Vector3(0.95, 0.16, 0.24)), ML.get_mat("vfx_m_bw", Color(1.0, 0.24, 0.28), 0.0, 0.2, Color(1.0, 0.20, 0.24), 2.4))
			elif kind == "dark_orb" or kind == "necro_bolt":
				var oc := Color(0.76, 0.34, 1.0) if kind == "dark_orb" else Color(0.30, 0.96, 0.62)
				_set_mi(mi, ML.get_sphere("vfx_orb_s", 0.20), ML.get_mat("vfx_m_" + kind, oc, 0.0, 0.2, oc, 2.2))
			elif kind == "spear":
				_set_mi(mi, ML.get_box("vfx_spear", Vector3(0.11, 0.11, 0.85)), ML.get_mat("vfx_m_sp", Color(0.90, 0.82, 0.66), 0.5, 0.3, Color(1.0, 0.50, 0.30), 0.8))
			else:
				_set_mi(mi, ML.get_box("vfx_en_ar", Vector3(0.10, 0.10, 0.56)), ML.get_mat("vfx_m_ea", Color(1.0, 0.30, 0.24), 0.0, 0.2, Color(1.0, 0.24, 0.20), 2.0))
		else:
			var col := Color(1.0, 0.88, 0.36)
			var mkey := "vfx_pa_gold"
			if bool(pr.get("fire", false)):
				col = Color(1.0, 0.45, 0.16); mkey = "vfx_pa_fire"
			elif bool(pr.get("frost", false)):
				col = Color(0.42, 0.92, 1.0); mkey = "vfx_pa_frost"
			elif bool(pr.get("poison", false)):
				col = Color(0.42, 0.96, 0.40); mkey = "vfx_pa_pois"
			_set_mi(mi, ML.get_box("vfx_proj_arrow", Vector3(0.11, 0.09, 0.64)), ML.get_mat(mkey, col, 0.2, 0.2, col, 2.2))

	# 2) Uçan Bombalar + Zemin Patlama Uyarı Diski
	for bm in bombs:
		var prog := clampf(float(bm.get("t", 0.0)) / maxf(0.01, float(bm.get("fuse", 1.2))), 0.0, 1.0)
		var end_w := Arena3DScript.arena_to_world(bm.get("target", Vector2.ZERO) as Vector2)
		var r_w := float(bm.get("radius", 110.0)) * Arena3DScript.WORLD_SCALE
		if di < _disc_pool.size():
			var d := _disc_pool[di]; di += 1
			d.visible = true
			d.position = Vector3(end_w.x, 0.05, end_w.z)
			d.scale = Vector3(r_w, 1.0, r_w)
			var dm := ML.get_unshaded_mat("vfx_bomb_tele", Color(1.0, 0.38, 0.12, 0.34), 0.34)
			if d.material_override != dm:
				d.material_override = dm
		if pi < _proj_pool.size():
			var b_mi := _proj_pool[pi]; pi += 1
			var st_w := Arena3DScript.arena_to_world(bm.get("start", Vector2.ZERO) as Vector2)
			var fl_p := minf(1.0, prog * 1.35)
			var cur_w := st_w.lerp(end_w, fl_p)
			cur_w.y = 0.4 + sin(fl_p * PI) * 2.4
			b_mi.visible = true
			b_mi.position = cur_w
			_set_mi(b_mi, ML.get_sphere("vfx_bmb_s", 0.22), ML.get_mat("vfx_bmb_m", Color(0.20, 0.20, 0.24), 0.5, 0.4, Color(1.0, 0.50, 0.14), 1.4))

	# 3) Tehlike Uyarı Alanları, Zemin Ateş Havuzları ve Patlamalar
	for tg in telegraphs:
		var kind := str(tg.get("kind", "circle"))
		var p := clampf(float(tg.get("progress", 0.5)), 0.0, 1.0)
		if kind == "circle" and di < _disc_pool.size():
			var tp := Arena3DScript.arena_to_world(tg.get("pos", Vector2.ZERO) as Vector2)
			var rw := float(tg.get("radius", 100.0)) * Arena3DScript.WORLD_SCALE * maxf(0.18, p)
			var d := _disc_pool[di]; di += 1
			d.visible = true
			d.position = Vector3(tp.x, 0.055, tp.z)
			d.scale = Vector3(rw, 1.0, rw)
			var tc := ML.get_unshaded_mat("vfx_tele_c", Color(1.0, 0.20, 0.16, 0.36), 0.36)
			if d.material_override != tc:
				d.material_override = tc
		elif kind == "line" and li < _line_pool.size():
			var a := Arena3DScript.arena_to_world(tg.get("from", Vector2.ZERO) as Vector2)
			var b := Arena3DScript.arena_to_world(tg.get("to", Vector2.ZERO) as Vector2)
			var diff := b - a
			var ln := maxf(0.1, diff.length())
			var w := maxf(0.12, float(tg.get("width", 14.0)) * Arena3DScript.WORLD_SCALE)
			var l := _line_pool[li]; li += 1
			l.visible = true
			l.position = Vector3((a.x + b.x) * 0.5, 0.055, (a.z + b.z) * 0.5)
			l.rotation = Vector3(0.0, atan2(diff.x, diff.z), 0.0)
			l.scale = Vector3(w, 1.0, ln)
			var tl := ML.get_unshaded_mat("vfx_tele_l", Color(1.0, 0.24, 0.18, 0.38), 0.38)
			if l.material_override != tl:
				l.material_override = tl

	for z in zones:
		if di >= _disc_pool.size():
			break
		var zp := Arena3DScript.arena_to_world(z.get("pos", Vector2.ZERO) as Vector2)
		var zr := float(z.get("radius", 90.0)) * Arena3DScript.WORLD_SCALE
		var d := _disc_pool[di]; di += 1
		d.visible = true
		d.position = Vector3(zp.x, 0.05, zp.z)
		d.scale = Vector3(zr, 1.0, zr)
		var zm := ML.get_unshaded_mat("vfx_fire_z", Color(1.0, 0.44, 0.14, 0.42), 0.42)
		if d.material_override != zm:
			d.material_override = zm

	for b in bursts:
		if di >= _disc_pool.size():
			break
		var prog := clampf(float(b["t"]) / maxf(0.05, float(b["dur"])), 0.0, 1.0)
		var bp := Arena3DScript.arena_to_world(b["pos"] as Vector2)
		var br := float(b["radius"]) * Arena3DScript.WORLD_SCALE * (0.35 + prog * 0.65)
		var d := _disc_pool[di]; di += 1
		d.visible = true
		d.position = Vector3(bp.x, 0.12, bp.z)
		d.scale = Vector3(br, 1.0, br)
		var bc: Color = b["color"]
		var bm := ML.get_unshaded_mat("vfx_burst_g", Color(bc.r, bc.g, bc.b, 0.48), 0.48)
		if d.material_override != bm:
			d.material_override = bm

	# 4) Yıldırım Zinciri
	for lt in lightnings:
		var pts: PackedVector2Array = lt["points"]
		for k in range(pts.size() - 1):
			if li >= _line_pool.size():
				break
			var a := Arena3DScript.arena_to_world(pts[k])
			var b := Arena3DScript.arena_to_world(pts[k + 1])
			var diff := b - a
			var ln := maxf(0.05, diff.length())
			var l := _line_pool[li]; li += 1
			l.visible = true
			l.position = Vector3((a.x + b.x) * 0.5, 0.72, (a.z + b.z) * 0.5)
			l.rotation = Vector3(0.0, atan2(diff.x, diff.z), 0.0)
			l.scale = Vector3(0.14, 1.0, ln)
			var ltm := ML.get_unshaded_mat("vfx_lt_m", Color(0.62, 0.90, 1.0, 0.95), 0.95)
			if l.material_override != ltm:
				l.material_override = ltm

	for k in range(pi, _prev_pi):
		_proj_pool[k].visible = false
	for k in range(di, _prev_di):
		_disc_pool[k].visible = false
	for k in range(li, _prev_li):
		_line_pool[k].visible = false
	_prev_pi = pi
	_prev_di = di
	_prev_li = li

	# 5) Kutsal Aura & Ruh Muhafızı
	if _holy_ring_mesh != null:
		_holy_ring_mesh.visible = holy_aura_radius > 5.0
		if _holy_ring_mesh.visible:
			var hc := Arena3DScript.arena_to_world(holy_aura_center)
			var hr := holy_aura_radius * Arena3DScript.WORLD_SCALE
			_holy_ring_mesh.position = Vector3(hc.x, 0.08, hc.z)
			_holy_ring_mesh.scale = Vector3(hr, 1.0, hr)
			_holy_ring_mesh.rotation.y = anim_time * 1.8

	if _spirit_mesh != null:
		_spirit_mesh.visible = spirit_active
		if _spirit_mesh.visible:
			var sc := Arena3DScript.arena_to_world(spirit_pos)
			_spirit_mesh.position = Vector3(sc.x, 1.15 + sin(anim_time * 6.0) * 0.14, sc.z)
