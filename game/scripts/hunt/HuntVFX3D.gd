extends Node3D
## HuntVFX3D — Gerçek KayKit 3D Mermi Varlıkları, Element İzleri, Ağız Parlaması ve Kılıç Savurma Efektleri:
## Lord okları (arrow.gltf), düşman ok/balta/hançer/tırpan/bombaları (Skeleton_Arrow, axe_1handed, dagger,
## Skeleton_Blade, smokebomb), uçuş izi parçacıkları, kılıç yayları ve havuzlanmış uyarı halkaları.

const Arena3DScript := preload("res://scripts/hunt/HuntArena3D.gd")
const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")
const TexTrailGlow := preload("res://assets/sprites/hunt/vfx_arrow_glow_trail.png")
const TexImpactStar := preload("res://assets/sprites/hunt/vfx_arrow_impact_star.png")
const TexRingGlow := preload("res://assets/sprites/hunt/vfx_ground_ring_glow.png")

const PROJ_ASSET_PATHS := {
	"arrow": "res://assets/models/hunt/weapons/arrow.gltf",
	"Skeleton_Arrow": "res://assets/models/hunt/weapons/Skeleton_Arrow.gltf",
	"axe_1handed": "res://assets/models/hunt/weapons/axe_1handed.gltf",
	"dagger": "res://assets/models/hunt/weapons/dagger.gltf",
	"smokebomb": "res://assets/models/hunt/weapons/smokebomb.gltf",
	"Skeleton_Blade": "res://assets/models/hunt/weapons/Skeleton_Blade.gltf",
}

static var _proj_mesh_cache: Dictionary = {}
static var _overlay_cache: Dictionary = {}
static var _add_mat_cache: Dictionary = {}
static var _quad_mesh: QuadMesh = null
static var _crescent_mesh: ArrayMesh = null

var projectiles: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var trails: Array[Dictionary] = []
var hit_sparks: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var lightnings: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var orbit_nodes: Array[Dictionary] = []

var holy_aura_radius: float = 0.0
var holy_aura_center: Vector2 = Vector2.ZERO
var spirit_pos: Vector2 = Vector2.ZERO
var spirit_active: bool = false
var anim_time: float = 0.0
var shake_strength: float = 0.0
var _trail_emit_accum: float = 0.0

var _proj_pool: Array[MeshInstance3D] = []
var _disc_pool: Array[MeshInstance3D] = []
var _line_pool: Array[MeshInstance3D] = []
var _spark_pool: Array[MeshInstance3D] = []
var _trail_pool: Array[MeshInstance3D] = []
var _slash_pool: Array[MeshInstance3D] = []
var _prev_pi: int = 0
var _prev_di: int = 0
var _prev_li: int = 0
var _prev_si: int = 0
var _prev_ti: int = 0
var _prev_sli: int = 0
var _holy_ring_mesh: MeshInstance3D = null
var _spirit_mesh: MeshInstance3D = null


static func _get_proj_mesh(key: String) -> Mesh:
	if _proj_mesh_cache.has(key):
		return _proj_mesh_cache[key] as Mesh
	var path := str(PROJ_ASSET_PATHS.get(key, ""))
	if path.is_empty():
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var mi := _find_mesh_instance(inst)
	var m: Mesh = mi.mesh if mi != null else null
	inst.free()
	if m != null:
		_proj_mesh_cache[key] = m
	return m


static func _find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return n as MeshInstance3D
	for ch in n.get_children():
		var r := _find_mesh_instance(ch)
		if r != null:
			return r
	return null


static func _get_glow_overlay(key: String, col: Color, energy: float = 1.6) -> StandardMaterial3D:
	if _overlay_cache.has(key):
		return _overlay_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b, 1.0)
	mat.emission_energy_multiplier = energy
	_overlay_cache[key] = mat
	return mat


static func _get_quad() -> QuadMesh:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)
	return _quad_mesh


static func _get_add_tex_mat(key: String, tex: Texture2D, col: Color, billboard: bool = false) -> StandardMaterial3D:
	if _add_mat_cache.has(key):
		return _add_mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = col
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_add_mat_cache[key] = mat
	return mat


static func _get_crescent_slash_mesh() -> ArrayMesh:
	if _crescent_mesh != null:
		return _crescent_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var r_in := 0.58
	var r_out := 1.05
	var start_a := -deg_to_rad(68.0)
	var end_a := deg_to_rad(68.0)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(start_a, end_a, t0)
		var a1 := lerpf(start_a, end_a, t1)
		var w0 := sin(t0 * PI)
		var w1 := sin(t1 * PI)
		var ro0 := lerpf(r_in, r_out, w0)
		var ro1 := lerpf(r_in, r_out, w1)
		var p_i0 := Vector3(sin(a0) * r_in, 0.0, cos(a0) * r_in)
		var p_o0 := Vector3(sin(a0) * ro0, 0.0, cos(a0) * ro0)
		var p_i1 := Vector3(sin(a1) * r_in, 0.0, cos(a1) * r_in)
		var p_o1 := Vector3(sin(a1) * ro1, 0.0, cos(a1) * ro1)
		st.set_normal(Vector3.UP); st.add_vertex(p_i0)
		st.set_normal(Vector3.UP); st.add_vertex(p_o0)
		st.set_normal(Vector3.UP); st.add_vertex(p_o1)
		st.set_normal(Vector3.UP); st.add_vertex(p_i0)
		st.set_normal(Vector3.UP); st.add_vertex(p_o1)
		st.set_normal(Vector3.UP); st.add_vertex(p_i1)
	_crescent_mesh = st.commit()
	return _crescent_mesh


func _ready() -> void:
	_init_pools()


func _init_pools() -> void:
	if not _proj_pool.is_empty():
		return
	for i in range(96):
		var p := MeshInstance3D.new()
		p.rotation_order = EulerOrder.EULER_ORDER_YXZ
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visible = false
		add_child(p)
		_proj_pool.append(p)
	for i in range(44):
		var d := MeshInstance3D.new()
		d.mesh = _get_quad()
		d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		add_child(d)
		_disc_pool.append(d)
	for i in range(36):
		var l := MeshInstance3D.new()
		l.mesh = _get_quad()
		l.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.visible = false
		add_child(l)
		_line_pool.append(l)
	for i in range(36):
		var sp := MeshInstance3D.new()
		sp.mesh = _get_quad()
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visible = false
		add_child(sp)
		_spark_pool.append(sp)
	for i in range(72):
		var tr_m := MeshInstance3D.new()
		tr_m.mesh = _get_quad()
		tr_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr_m.visible = false
		add_child(tr_m)
		_trail_pool.append(tr_m)
	for i in range(12):
		var sl := MeshInstance3D.new()
		sl.mesh = _get_crescent_slash_mesh()
		sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sl.visible = false
		add_child(sl)
		_slash_pool.append(sl)

	_holy_ring_mesh = MeshInstance3D.new()
	_holy_ring_mesh.mesh = _get_quad()
	_holy_ring_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_holy_ring_mesh.material_override = _get_add_tex_mat("vfx_holy_q", TexRingGlow, Color(1.0, 0.90, 0.36, 0.72))
	_holy_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holy_ring_mesh.visible = false
	add_child(_holy_ring_mesh)

	_spirit_mesh = MeshInstance3D.new()
	_spirit_mesh.mesh = _get_quad()
	_spirit_mesh.material_override = _get_add_tex_mat("vfx_spirit_q", TexImpactStar, Color(0.84, 0.62, 1.0, 0.96), true)
	_spirit_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spirit_mesh.visible = false
	add_child(_spirit_mesh)


func clear_all() -> void:
	projectiles.clear()
	bombs.clear()
	zones.clear()
	bursts.clear()
	trails.clear()
	hit_sparks.clear()
	beams.clear()
	lightnings.clear()
	slash_arcs.clear()
	telegraphs.clear()
	floating_texts.clear()
	orbit_nodes.clear()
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
	for sp in _spark_pool:
		sp.visible = false
	for tr_m in _trail_pool:
		tr_m.visible = false
	for sl in _slash_pool:
		sl.visible = false
	_prev_pi = 0
	_prev_di = 0
	_prev_li = 0
	_prev_si = 0
	_prev_ti = 0
	_prev_sli = 0
	if _holy_ring_mesh != null:
		_holy_ring_mesh.visible = false
	if _spirit_mesh != null:
		_spirit_mesh.visible = false


func add_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)


func add_burst(pos: Vector2, radius: float, color: Color, duration: float = 0.35) -> void:
	bursts.append({"pos": pos, "radius": radius, "color": color, "t": 0.0, "dur": duration})


func add_muzzle_flash(pos: Vector2, color: Color) -> void:
	bursts.append({"pos": pos, "radius": 26.0, "color": color, "t": 0.0, "dur": 0.13})


func add_hit_spark(pos: Vector2, dir: Vector2, color: Color, count: int = 5) -> void:
	var base_d := dir.normalized() if dir.length() > 0.1 else Vector2.UP
	for k in range(mini(count, 8)):
		var spread := (float(k) - float(count - 1) * 0.5) * 0.48 + randf_range(-0.22, 0.22)
		var v := base_d.rotated(spread) * randf_range(160.0, 310.0)
		hit_sparks.append({
			"pos": pos,
			"vel": v,
			"y": randf_range(0.55, 1.05),
			"vy": randf_range(1.2, 2.8),
			"color": color,
			"t": 0.0,
			"dur": 0.22,
		})
	if hit_sparks.size() > 48:
		hit_sparks = hit_sparks.slice(hit_sparks.size() - 48)


func add_beam(from_pos: Vector2, to_pos: Vector2, width: float = 28.0, color: Color = Color(1.0, 0.26, 0.42)) -> void:
	beams.append({"from": from_pos, "to": to_pos, "width": width, "color": color, "t": 0.0, "dur": 0.28})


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


func _projectile_trail_color(pr: Dictionary) -> Color:
	if bool(pr.get("enemy", false)):
		var k := str(pr.get("kind", "arrow"))
		if k == "scythe": return Color(0.84, 0.36, 1.0)
		if k == "frost_shard" or k == "ice_shard": return Color(0.45, 0.94, 1.0)
		if k == "fire_orb" or k == "fireball": return Color(1.0, 0.46, 0.14)
		if k == "necro_bolt" or k == "poison_bolt": return Color(0.32, 0.96, 0.56)
		if k == "dagger": return Color(0.72, 0.42, 1.0)
		return Color(1.0, 0.30, 0.24)
	var pk := str(pr.get("kind", "arrow"))
	if pk == "holy_orb": return Color(1.0, 0.94, 0.50)
	if pk == "dark_bolt": return Color(0.76, 0.42, 1.0)
	if pk == "sword_shot":
		return pr.get("color", Color(1.0, 0.80, 0.36)) as Color
	if bool(pr.get("fire", false)): return Color(1.0, 0.46, 0.14)
	if bool(pr.get("frost", false)): return Color(0.42, 0.92, 1.0)
	if bool(pr.get("poison", false)): return Color(0.42, 0.96, 0.42)
	if pk == "spirit_bolt": return Color(0.80, 0.56, 1.0)
	return Color(1.0, 0.86, 0.34)


func step(delta: float) -> void:
	_init_pools()
	anim_time += delta
	shake_strength = maxf(0.0, shake_strength - delta * 28.0)

	_trail_emit_accum += delta
	if _trail_emit_accum >= 0.025:
		_trail_emit_accum = 0.0
		for pr in projectiles:
			if trails.size() >= 68:
				break
			var pv: Vector2 = pr.get("vel", Vector2.UP) as Vector2
			trails.append({
				"pos": pr.get("pos", Vector2.ZERO),
				"yaw": atan2(pv.x, pv.y),
				"enemy": bool(pr.get("enemy", false)),
				"y": 0.92,
				"color": _projectile_trail_color(pr),
				"t": 0.0,
				"dur": 0.16,
			})
		for bm in bombs:
			if trails.size() >= 68:
				break
			var prog := clampf(float(bm.get("t", 0.0)) / maxf(0.01, float(bm.get("fuse", 1.2))), 0.0, 1.0)
			var fl_p := minf(1.0, prog * 1.35)
			var cur_p := (bm.get("start", Vector2.ZERO) as Vector2).lerp(bm.get("target", Vector2.ZERO) as Vector2, fl_p)
			trails.append({
				"pos": cur_p,
				"yaw": 0.0,
				"enemy": true,
				"y": 0.45 + sin(fl_p * PI) * 2.4,
				"color": Color(0.45, 0.92, 1.0) if bool(bm.get("split_frost", false)) else Color(1.0, 0.48, 0.14),
				"t": 0.0,
				"dur": 0.18,
			})

	for i in range(trails.size() - 1, -1, -1):
		trails[i]["t"] = float(trails[i]["t"]) + delta
		if float(trails[i]["t"]) >= float(trails[i]["dur"]):
			trails.remove_at(i)

	for i in range(bursts.size() - 1, -1, -1):
		bursts[i]["t"] = float(bursts[i]["t"]) + delta
		if float(bursts[i]["t"]) >= float(bursts[i]["dur"]):
			bursts.remove_at(i)

	for i in range(hit_sparks.size() - 1, -1, -1):
		var hs: Dictionary = hit_sparks[i]
		hs["t"] = float(hs["t"]) + delta
		hs["pos"] = (hs["pos"] as Vector2) + (hs["vel"] as Vector2) * delta
		hs["y"] = float(hs["y"]) + float(hs["vy"]) * delta
		hs["vy"] = float(hs["vy"]) - 9.0 * delta
		if float(hs["t"]) >= float(hs["dur"]):
			hit_sparks.remove_at(i)

	for i in range(beams.size() - 1, -1, -1):
		beams[i]["t"] = float(beams[i]["t"]) + delta
		if float(beams[i]["t"]) >= float(beams[i]["dur"]):
			beams.remove_at(i)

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


func _set_mi(mi: MeshInstance3D, m: Mesh, mat: Material, overlay: Material = null) -> void:
	if mi.mesh != m:
		mi.mesh = m
	if mi.material_override != mat:
		mi.material_override = mat
	if mi.material_overlay != overlay:
		mi.material_overlay = overlay


func _sync_pools() -> void:
	var pi := 0
	var di := 0
	var li := 0
	var si := 0
	var ti := 0
	var sli := 0

	# 1) Gerçek KayKit 3D Mermiler (Oyuncu & Düşman)
	for pr in projectiles:
		if pi >= _proj_pool.size():
			break
		var mi := _proj_pool[pi]
		pi += 1
		var pos2: Vector2 = pr.get("pos", Vector2.ZERO)
		var vel2: Vector2 = pr.get("vel", Vector2.RIGHT)
		var wp := Arena3DScript.arena_to_world(pos2)
		mi.visible = true
		mi.position = Vector3(wp.x, 0.78, wp.z)
		var yaw := atan2(vel2.x, vel2.y)
		var kind := str(pr.get("kind", "arrow"))
		var is_en := bool(pr.get("enemy", false))

		if is_en:
			if kind == "boss_wave":
				mi.rotation = Vector3(0.0, yaw, 0.0)
				mi.scale = Vector3.ONE
				_set_mi(mi, _get_crescent_slash_mesh(), ML.get_mat("vfx_m_bw", Color(1.0, 0.24, 0.28), 0.0, 0.2, Color(1.0, 0.20, 0.24), 2.4))
			elif kind == "scythe":
				var sc_m := _get_proj_mesh("Skeleton_Blade")
				mi.rotation = Vector3(PI * 0.5, anim_time * 18.0, 0.0)
				mi.scale = Vector3.ONE * 1.15
				_set_mi(mi, sc_m if sc_m != null else ML.get_torus("vfx_scythe_t", 0.18, 0.34), null if sc_m != null else ML.get_mat("vfx_m_scy", Color(0.84, 0.36, 1.0), 0.3, 0.2, Color(0.76, 0.28, 1.0), 2.2), _get_glow_overlay("ov_scythe", Color(0.88, 0.34, 1.0), 1.9))
			elif kind == "spear" or kind == "axe":
				var ax_m := _get_proj_mesh("axe_1handed")
				mi.rotation = Vector3(PI * 0.5, yaw + anim_time * 15.0, 0.0)
				mi.scale = Vector3.ONE * 0.95
				_set_mi(mi, ax_m if ax_m != null else ML.get_box("vfx_spear", Vector3(0.11, 0.11, 0.85)), null if ax_m != null else ML.get_mat("vfx_m_sp", Color(0.95, 0.64, 0.24), 0.5, 0.3, Color(1.0, 0.45, 0.20), 1.4), _get_glow_overlay("ov_axe", Color(1.0, 0.48, 0.18), 1.5))
			elif kind == "dagger":
				var dg_m := _get_proj_mesh("dagger")
				mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
				mi.scale = Vector3.ONE * 1.15
				_set_mi(mi, dg_m if dg_m != null else ML.get_box("vfx_dag", Vector3(0.10, 0.10, 0.58)), null if dg_m != null else ML.get_mat("vfx_m_dg", Color(0.76, 0.36, 1.0), 0.2, 0.2, Color(0.76, 0.36, 1.0), 1.8), _get_glow_overlay("ov_dag", Color(0.78, 0.36, 1.0), 1.8))
			elif kind == "frost_shard" or kind == "ice_shard":
				var fs_m := _get_proj_mesh("dagger")
				mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
				mi.scale = Vector3.ONE * 1.10
				_set_mi(mi, fs_m if fs_m != null else ML.get_box("vfx_frost_s", Vector3(0.14, 0.14, 0.56)), null if fs_m != null else ML.get_mat("vfx_m_frs", Color(0.45, 0.94, 1.0), 0.2, 0.2, Color(0.35, 0.90, 1.0), 2.5), _get_glow_overlay("ov_frost", Color(0.42, 0.92, 1.0), 2.0))
			elif kind == "dark_orb" or kind == "necro_bolt" or kind == "fire_orb" or kind == "fireball" or kind == "poison_bolt":
				var oc := Color(1.0, 0.42, 0.14) if (kind == "fire_orb" or kind == "fireball") else (Color(0.38, 0.96, 0.44) if kind == "poison_bolt" else (Color(0.76, 0.34, 1.0) if kind == "dark_orb" else Color(0.30, 0.96, 0.62)))
				mi.rotation = Vector3(0.0, yaw, 0.0)
				mi.scale = Vector3.ONE * 0.92
				_set_mi(mi, _get_quad(), _get_add_tex_mat("vfx_q_" + kind, TexImpactStar, Color(oc.r, oc.g, oc.b, 0.98), true), null)
			else:
				var ea_m := _get_proj_mesh("Skeleton_Arrow")
				mi.rotation = Vector3(-PI * 0.5, yaw, 0.0)
				mi.scale = Vector3(1.55, 1.35, 1.55)
				_set_mi(mi, ea_m if ea_m != null else ML.get_box("vfx_en_ar", Vector3(0.10, 0.10, 0.56)), null if ea_m != null else ML.get_mat("vfx_m_ea", Color(1.0, 0.30, 0.24), 0.0, 0.2, Color(1.0, 0.24, 0.20), 2.0), _get_glow_overlay("ov_e_ar", Color(1.0, 0.26, 0.22), 1.8))
		else:
			if kind == "spirit_bolt" or kind == "holy_orb" or kind == "dark_bolt":
				var pbc := Color(1.0, 0.94, 0.52, 0.98) if kind == "holy_orb" else (Color(0.76, 0.42, 1.0, 0.96) if kind == "dark_bolt" else Color(0.84, 0.64, 1.0, 0.96))
				mi.rotation = Vector3(0.0, yaw, 0.0)
				mi.scale = Vector3.ONE * 0.88
				_set_mi(mi, _get_quad(), _get_add_tex_mat("vfx_q_" + kind, TexImpactStar, pbc, true), null)
			elif kind == "sword_shot":
				var sw_m := _get_proj_mesh("Skeleton_Blade")
				var sw_c: Color = pr.get("color", Color(1.0, 0.72, 0.26))
				var sw_k := "ov_sw_" + sw_c.to_html(false)
				mi.position.y = 0.95
				mi.rotation = Vector3(-PI * 0.5, yaw, 0.0)
				mi.scale = Vector3.ONE * 1.15
				_set_mi(mi, sw_m if sw_m != null else ML.get_box("vfx_sw_s", Vector3(0.10, 0.10, 0.72)), null if sw_m != null else ML.get_mat(sw_k, sw_c, 0.3, 0.2, sw_c, 1.8), _get_glow_overlay(sw_k, sw_c, 2.0))
			else:
				var arr_m := _get_proj_mesh("arrow")
				var col := Color(1.0, 0.86, 0.32)
				var okey := "ov_pa_gold"
				if bool(pr.get("fire", false)):
					col = Color(1.0, 0.45, 0.16); okey = "ov_pa_fire"
				elif bool(pr.get("frost", false)):
					col = Color(0.42, 0.92, 1.0); okey = "ov_pa_frost"
				elif bool(pr.get("poison", false)):
					col = Color(0.42, 0.96, 0.40); okey = "ov_pa_pois"
				mi.position.y = 0.95
				mi.rotation = Vector3(-PI * 0.5, yaw, 0.0)
				mi.scale = Vector3(1.85, 1.60, 1.85)
				_set_mi(mi, arr_m if arr_m != null else ML.get_box("vfx_proj_arrow", Vector3(0.08, 0.07, 0.68)), null if arr_m != null else ML.get_mat(okey, col, 0.2, 0.2, col, 1.6), _get_glow_overlay(okey, col, 2.2))

	# 1b) Yörünge Çemberleri & Uçan Kılıçlar (Archero Circles & Flying Swords)
	for ob in orbit_nodes:
		if pi >= _proj_pool.size():
			break
		var omi := _proj_pool[pi]; pi += 1
		var owp := Arena3DScript.arena_to_world(ob.get("pos", Vector2.ZERO) as Vector2)
		var okind := str(ob.get("kind", "orb"))
		var ocol: Color = ob.get("color", Color(1.0, 0.6, 0.2))
		var okey := "ov_ob_" + ocol.to_html(false)
		omi.visible = true
		omi.position = Vector3(owp.x, 1.05 if okind == "sword" else 0.95, owp.z)
		if okind == "sword":
			var bld_m := _get_proj_mesh("Skeleton_Blade")
			omi.rotation = Vector3(-PI * 0.5, float(ob.get("yaw", 0.0)), 0.0)
			omi.scale = Vector3.ONE * 0.95
			_set_mi(omi, bld_m if bld_m != null else ML.get_box("vfx_ob_sw", Vector3(0.09, 0.09, 0.60)), null if bld_m != null else ML.get_mat(okey, ocol, 0.3, 0.2, ocol, 1.8), _get_glow_overlay(okey, ocol, 2.0))
		else:
			omi.rotation = Vector3(0.0, anim_time * 3.0, 0.0)
			omi.scale = Vector3.ONE
			_set_mi(omi, ML.get_sphere("vfx_orb_sph", 0.22), ML.get_mat("mat_" + okey, ocol, 0.2, 0.15, ocol, 2.2), null)

	# 2) Uçan Bombalar (smokebomb.gltf) + Dokulu Additive Uyarı Halkası
	for bm in bombs:
		var prog := clampf(float(bm.get("t", 0.0)) / maxf(0.01, float(bm.get("fuse", 1.2))), 0.0, 1.0)
		var end_w := Arena3DScript.arena_to_world(bm.get("target", Vector2.ZERO) as Vector2)
		var r_w := float(bm.get("radius", 110.0)) * Arena3DScript.WORLD_SCALE * 2.0
		var is_frost_b := bool(bm.get("split_frost", false))
		if di < _disc_pool.size():
			var d := _disc_pool[di]; di += 1
			d.visible = true
			d.position = Vector3(end_w.x, 0.05, end_w.z)
			d.rotation_degrees = Vector3(-90.0, anim_time * 40.0, 0.0)
			d.scale = Vector3(r_w, r_w, 1.0)
			var bm_col := Color(0.36, 0.88, 1.0, 0.72) if is_frost_b else Color(1.0, 0.36, 0.14, 0.72)
			var dm := _get_add_tex_mat("vfx_bt_" + str(is_frost_b), TexRingGlow, bm_col)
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
			b_mi.rotation = Vector3(anim_time * 8.0, anim_time * 10.0, 0.0)
			b_mi.scale = Vector3.ONE * 1.35
			var sb_m := _get_proj_mesh("smokebomb")
			var b_ov := _get_glow_overlay("ov_bm_" + str(is_frost_b), Color(0.42, 0.92, 1.0) if is_frost_b else Color(1.0, 0.46, 0.14), 1.6)
			_set_mi(b_mi, sb_m if sb_m != null else ML.get_sphere("vfx_bmb_s", 0.22), null if sb_m != null else ML.get_mat("vfx_bmb_m", Color(0.20, 0.20, 0.24), 0.5, 0.4, Color(1.0, 0.50, 0.14), 1.4), b_ov)

	# 3) Tehlike Uyarı Halkaları, Zemin Ateşleri ve Parlak Patlama Yıldızları
	for tg in telegraphs:
		var kind := str(tg.get("kind", "circle"))
		var p := clampf(float(tg.get("progress", 0.5)), 0.0, 1.0)
		if (kind == "circle" or kind == "melee_arc") and di < _disc_pool.size():
			var tp := Arena3DScript.arena_to_world(tg.get("pos", Vector2.ZERO) as Vector2)
			var rw := float(tg.get("radius", 100.0)) * Arena3DScript.WORLD_SCALE * maxf(0.32, p) * 2.0
			var d := _disc_pool[di]; di += 1
			d.visible = true
			d.position = Vector3(tp.x, 0.055, tp.z)
			d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			d.scale = Vector3(rw, rw, 1.0)
			var t_col := Color(1.0, 0.48, 0.16, 0.68) if kind == "melee_arc" else Color(1.0, 0.20, 0.16, 0.65)
			var tc := _get_add_tex_mat("vfx_tc_" + kind, TexRingGlow, t_col)
			if d.material_override != tc:
				d.material_override = tc
		elif kind == "line" and li < _line_pool.size():
			var a := Arena3DScript.arena_to_world(tg.get("from", Vector2.ZERO) as Vector2)
			var b := Arena3DScript.arena_to_world(tg.get("to", Vector2.ZERO) as Vector2)
			var diff := b - a
			var ln := maxf(0.1, diff.length())
			var w := maxf(0.28, float(tg.get("width", 14.0)) * Arena3DScript.WORLD_SCALE * 1.4)
			var l := _line_pool[li]; li += 1
			l.visible = true
			l.position = Vector3((a.x + b.x) * 0.5, 0.06, (a.z + b.z) * 0.5)
			l.rotation = Vector3(-PI * 0.5, atan2(diff.x, diff.z), 0.0)
			l.scale = Vector3(w, ln, 1.0)
			var tl := _get_add_tex_mat("vfx_tele_lq", TexTrailGlow, Color(1.0, 0.24, 0.18, 0.78))
			if l.material_override != tl:
				l.material_override = tl

	for z in zones:
		if di >= _disc_pool.size():
			break
		var zp := Arena3DScript.arena_to_world(z.get("pos", Vector2.ZERO) as Vector2)
		var zr := float(z.get("radius", 90.0)) * Arena3DScript.WORLD_SCALE * 2.0
		var d := _disc_pool[di]; di += 1
		d.visible = true
		d.position = Vector3(zp.x, 0.05, zp.z)
		d.rotation_degrees = Vector3(-90.0, anim_time * 30.0, 0.0)
		d.scale = Vector3(zr, zr, 1.0)
		var zm := _get_add_tex_mat("vfx_fire_zq", TexRingGlow, Color(1.0, 0.44, 0.14, 0.72))
		if d.material_override != zm:
			d.material_override = zm

	for b in bursts:
		if di >= _disc_pool.size():
			break
		var prog := clampf(float(b["t"]) / maxf(0.05, float(b["dur"])), 0.0, 1.0)
		var bp := Arena3DScript.arena_to_world(b["pos"] as Vector2)
		var br := float(b["radius"]) * Arena3DScript.WORLD_SCALE * (0.45 + prog * 1.15)
		var d := _disc_pool[di]; di += 1
		d.visible = true
		d.position = Vector3(bp.x, 0.75, bp.z)
		d.rotation = Vector3.ZERO
		d.scale = Vector3(br, br, 1.0)
		var bc: Color = b["color"]
		var bm := _get_add_tex_mat("vfx_bq_" + str(bc.to_html(false)), TexImpactStar, Color(bc.r, bc.g, bc.b, 0.92), true)
		if d.material_override != bm:
			d.material_override = bm

	# 4) Lazer Işınları (additive glowing beam quads)
	for bm_l in beams:
		if li >= _line_pool.size():
			break
		var a := Arena3DScript.arena_to_world(bm_l["from"] as Vector2)
		var b := Arena3DScript.arena_to_world(bm_l["to"] as Vector2)
		var diff := b - a
		var ln := maxf(0.1, diff.length())
		var prog := clampf(float(bm_l["t"]) / maxf(0.05, float(bm_l["dur"])), 0.0, 1.0)
		var w := maxf(0.32, float(bm_l.get("width", 28.0)) * Arena3DScript.WORLD_SCALE * 1.6 * (1.25 - prog * 0.75))
		var l := _line_pool[li]; li += 1
		l.visible = true
		l.position = Vector3((a.x + b.x) * 0.5, 0.75, (a.z + b.z) * 0.5)
		l.rotation = Vector3(-PI * 0.5, atan2(diff.x, diff.z), 0.0)
		l.scale = Vector3(w, ln, 1.0)
		var bc_l: Color = bm_l.get("color", Color(1.0, 0.24, 0.42))
		var lbm := _get_add_tex_mat("vfx_beam_q_" + str(bc_l.to_html(false)), TexTrailGlow, Color(bc_l.r, bc_l.g, bc_l.b, 0.96))
		if l.material_override != lbm:
			l.material_override = lbm

	# 5) Yıldırım Zinciri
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
			l.position = Vector3((a.x + b.x) * 0.5, 0.75, (a.z + b.z) * 0.5)
			l.rotation = Vector3(-PI * 0.5, atan2(diff.x, diff.z), 0.0)
			l.scale = Vector3(0.45, ln, 1.0)
			var ltm := _get_add_tex_mat("vfx_lt_q", TexTrailGlow, Color(0.62, 0.92, 1.0, 0.98))
			if l.material_override != ltm:
				l.material_override = ltm

	# 6) Vuruş Kıvılcım Yıldızları (Additive Starburst Sprites!)
	for hs in hit_sparks:
		if si >= _spark_pool.size():
			break
		var sp := _spark_pool[si]; si += 1
		var hpos := Arena3DScript.arena_to_world(hs["pos"] as Vector2)
		var prog := clampf(float(hs["t"]) / maxf(0.05, float(hs["dur"])), 0.0, 1.0)
		var scl := maxf(0.25, 1.0 - prog) * 0.85
		sp.visible = true
		sp.position = Vector3(hpos.x, maxf(0.25, float(hs["y"])), hpos.z)
		sp.rotation = Vector3.ZERO
		sp.scale = Vector3(scl, scl, 1.0)
		var hcol: Color = hs.get("color", Color(1.0, 0.90, 0.36))
		var hmat := _get_add_tex_mat("vfx_hsq_" + str(hcol.to_html(false)), TexImpactStar, Color(hcol.r, hcol.g, hcol.b, 0.96), true)
		if sp.material_override != hmat:
			sp.material_override = hmat

	# 7) Parlak Altın/Elemental Ok Uçuş İzleri (vfx_arrow_glow_trail.png)
	for tr_e in trails:
		if ti >= _trail_pool.size():
			break
		var tr_mi := _trail_pool[ti]; ti += 1
		var tp3 := Arena3DScript.arena_to_world(tr_e["pos"] as Vector2)
		var t_prog := clampf(float(tr_e["t"]) / maxf(0.04, float(tr_e["dur"])), 0.0, 1.0)
		var ts := maxf(0.18, 1.0 - t_prog)
		var tyaw := float(tr_e.get("yaw", 0.0))
		tr_mi.visible = true
		tr_mi.position = Vector3(tp3.x, float(tr_e.get("y", 0.92)), tp3.z)
		tr_mi.rotation = Vector3(-PI * 0.5, tyaw, 0.0)
		tr_mi.scale = Vector3(0.46 * ts, 1.25 * ts, 1.0)
		var tcol: Color = tr_e.get("color", Color(1.0, 0.85, 0.32))
		var tmat := _get_add_tex_mat("vfx_trq_" + str(tcol.to_html(false)), TexTrailGlow, Color(tcol.r, tcol.g, tcol.b, 0.78))
		if tr_mi.material_override != tmat:
			tr_mi.material_override = tmat

	# 8) Yakın Dövüş Kılıç / Balta Savurma Yayları (slash_arcs)
	for sl_e in slash_arcs:
		if sli >= _slash_pool.size():
			break
		var sl_mi := _slash_pool[sli]; sli += 1
		var sc3 := Arena3DScript.arena_to_world(sl_e["center"] as Vector2)
		var s_prog := clampf(float(sl_e["t"]) / maxf(0.04, float(sl_e["dur"])), 0.0, 1.0)
		var ang2d := float(sl_e.get("angle", 0.0))
		var yaw_sl := atan2(cos(ang2d), sin(ang2d)) + lerpf(-0.65, 0.65, s_prog)
		var r_sl := maxf(0.85, float(sl_e.get("radius", 64.0)) * Arena3DScript.WORLD_SCALE * 1.15)
		sl_mi.visible = true
		sl_mi.position = Vector3(sc3.x, 0.88, sc3.z)
		sl_mi.rotation = Vector3(0.0, yaw_sl, 0.0)
		sl_mi.scale = Vector3(r_sl, 1.0, r_sl)
		var scol: Color = sl_e.get("color", Color(1.0, 0.38, 0.24))
		var smat := ML.get_unshaded_mat("vfx_sl_" + str(scol.to_html(false)), Color(scol.r, scol.g, scol.b, 0.82), 0.82)
		if sl_mi.material_override != smat:
			sl_mi.material_override = smat

	for k in range(pi, _prev_pi):
		_proj_pool[k].visible = false
	for k in range(di, _prev_di):
		_disc_pool[k].visible = false
	for k in range(li, _prev_li):
		_line_pool[k].visible = false
	for k in range(si, _prev_si):
		_spark_pool[k].visible = false
	for k in range(ti, _prev_ti):
		_trail_pool[k].visible = false
	for k in range(sli, _prev_sli):
		_slash_pool[k].visible = false
	_prev_pi = pi
	_prev_di = di
	_prev_li = li
	_prev_si = si
	_prev_ti = ti
	_prev_sli = sli

	# 9) Kutsal Aura & Ruh Muhafızı
	if _holy_ring_mesh != null:
		_holy_ring_mesh.visible = holy_aura_radius > 5.0
		if _holy_ring_mesh.visible:
			var hc := Arena3DScript.arena_to_world(holy_aura_center)
			var hr := holy_aura_radius * Arena3DScript.WORLD_SCALE * 2.0
			_holy_ring_mesh.position = Vector3(hc.x, 0.08, hc.z)
			_holy_ring_mesh.scale = Vector3(hr, hr, 1.0)
			_holy_ring_mesh.rotation = Vector3(-PI * 0.5, anim_time * 1.8, 0.0)

	if _spirit_mesh != null:
		_spirit_mesh.visible = spirit_active
		if _spirit_mesh.visible:
			var sc := Arena3DScript.arena_to_world(spirit_pos)
			_spirit_mesh.position = Vector3(sc.x, 1.15 + sin(anim_time * 6.0) * 0.14, sc.z)
			_spirit_mesh.scale = Vector3(0.82, 0.82, 1.0)
