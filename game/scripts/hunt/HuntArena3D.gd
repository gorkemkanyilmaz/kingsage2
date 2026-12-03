extends Node3D
## HuntArena3D — Gerçek KayKit CC0 3D modüler zindan mimarisi:
## 10 farklı Orta Çağ bölüm biyomu (aydınlatma, zemin rengi, sancaklar),
## KayKit taş duvarlar, kuzey kemerli kapısı, sütunlar, sandık/fıçı barikatlar, alçak siperler,
## animasyonlu dikenli zemin tuzakları, altın ganimet sandığı ve meşale ışıkları.

const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

const TexFloor := preload("res://assets/sprites/hunt/tex_dungeon_floor.png")
const TexWall := preload("res://assets/sprites/hunt/tex_castle_wall.png")
const TexCarpet := preload("res://assets/sprites/hunt/tex_carpet_throne.png")

const PROP_PATHS := {
	"wall_arched": "res://assets/models/hunt/dungeon/wall_arched.gltf.glb",
	"wall_cracked": "res://assets/models/hunt/dungeon/wall_cracked.gltf.glb",
	"wall_pillar": "res://assets/models/hunt/dungeon/wall_pillar.gltf.glb",
	"wall_corner": "res://assets/models/hunt/dungeon/wall_corner.gltf.glb",
	"wall_doorway": "res://assets/models/hunt/dungeon/wall_doorway.glb",
	"pillar": "res://assets/models/hunt/dungeon/pillar.gltf.glb",
	"pillar_decorated": "res://assets/models/hunt/dungeon/pillar_decorated.gltf.glb",
	"column": "res://assets/models/hunt/dungeon/column.gltf.glb",
	"barrel_large": "res://assets/models/hunt/dungeon/barrel_large.gltf.glb",
	"barrel_small_stack": "res://assets/models/hunt/dungeon/barrel_small_stack.gltf.glb",
	"box_large": "res://assets/models/hunt/dungeon/box_large.gltf.glb",
	"crates_stacked": "res://assets/models/hunt/dungeon/crates_stacked.gltf.glb",
	"barrier": "res://assets/models/hunt/dungeon/barrier.gltf.glb",
	"barrier_column": "res://assets/models/hunt/dungeon/barrier_column.gltf.glb",
	"rubble_large": "res://assets/models/hunt/dungeon/rubble_large.gltf.glb",
	"spikes_tile": "res://assets/models/hunt/dungeon/floor_tile_big_spikes.glb",
	"torch_lit": "res://assets/models/hunt/dungeon/torch_lit.gltf.glb",
	"torch_mounted": "res://assets/models/hunt/dungeon/torch_mounted.gltf.glb",
	"banner_red": "res://assets/models/hunt/dungeon/banner_red.gltf.glb",
	"banner_blue": "res://assets/models/hunt/dungeon/banner_blue.gltf.glb",
	"banner_green": "res://assets/models/hunt/dungeon/banner_green.gltf.glb",
	"banner_yellow": "res://assets/models/hunt/dungeon/banner_yellow.gltf.glb",
	"chest_gold": "res://assets/models/hunt/dungeon/chest_gold.glb",
}

const WORLD_SCALE := 0.02

static var _prop_cache: Dictionary = {}

var camera: Camera3D
var sun_light: DirectionalLight3D
var env_node: WorldEnvironment
var room_root: Node3D
var portcullis_node: Node3D
var doorway_door_mesh: Node3D
var reward_chest_node: Node3D
var reward_chest_lid: Node3D
var gate_portal_glow: MeshInstance3D
var gate_arrow_nodes: Array[MeshInstance3D] = []
var torch_lights: Array[OmniLight3D] = []
var torch_flames: Array[Node3D] = []
var spike_trap_nodes: Array[Dictionary] = []

var map_index: int = 1
var room_index: int = 1
var room_def: Dictionary = {}
var gate_open: bool = false
var gate_anim_t: float = 0.0
var anim_time: float = 0.0
var spike_phase: String = "safe"  # safe | warn | active
var spike_progress: float = 0.0
var shake_offset: Vector3 = Vector3.ZERO


static func _get_prop(key: String) -> PackedScene:
	if _prop_cache.has(key):
		return _prop_cache[key] as PackedScene
	var path := str(PROP_PATHS.get(key, ""))
	if path.is_empty():
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_prop_cache[key] = ps
	return ps


static func arena_to_world(pos2d: Vector2) -> Vector3:
	return Vector3(
		(pos2d.x - LordHuntModelScript.ARENA_WIDTH * 0.5) * WORLD_SCALE,
		0.0,
		(pos2d.y - LordHuntModelScript.ARENA_HEIGHT * 0.5) * WORLD_SCALE
	)


func _ready() -> void:
	_setup_lighting_and_camera()


func _setup_lighting_and_camera() -> void:
	if camera != null:
		return
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.65, 0.72)
	env.ambient_light_energy = 0.88
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-56.0, 26.0, 0.0)
	sun_light.light_color = Color(1.0, 0.93, 0.84)
	sun_light.light_energy = 1.45
	sun_light.shadow_enabled = true
	add_child(sun_light)

	camera = Camera3D.new()
	camera.name = "ArcheroCamera3D"
	camera.fov = 50.0
	camera.near = 0.2
	camera.far = 120.0
	camera.current = true
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 24.5, 17.5), Vector3(0.0, 0.0, 1.2), Vector3.UP)

	room_root = Node3D.new()
	room_root.name = "RoomGeometry"
	add_child(room_root)


func configure_room(idx: int, p_map_index: int = 1) -> void:
	_setup_lighting_and_camera()
	map_index = clampi(p_map_index, 1, LordHuntModelScript.TOTAL_MAPS)
	room_index = clampi(idx, 1, LordHuntModelScript.TOTAL_ROOMS)
	room_def = LordHuntModelScript.build_room_layout(map_index, room_index)
	gate_open = false
	gate_anim_t = 0.0
	spike_phase = "safe"
	spike_progress = 0.0
	_apply_biome_lighting()
	_rebuild_room_geometry()


func _apply_biome_lighting() -> void:
	if env_node == null or env_node.environment == null:
		return
	env_node.environment.background_color = room_def.get("bg_color", Color(0.05, 0.04, 0.06)) as Color
	env_node.environment.ambient_light_color = room_def.get("ambient", Color(0.66, 0.64, 0.72)) as Color
	if sun_light != null:
		var accent: Color = room_def.get("accent", Color(0.9, 0.8, 0.6))
		sun_light.light_color = Color(1.0, 0.95, 0.88).lerp(accent, 0.22)


func set_gate_open(open: bool) -> void:
	gate_open = open


func set_spike_state(phase_name: String, progress: float) -> void:
	spike_phase = phase_name
	spike_progress = clampf(progress, 0.0, 1.0)


func get_gate_rect() -> Rect2:
	var gx := (LordHuntModelScript.ARENA_WIDTH - LordHuntModelScript.GATE_WIDTH) * 0.5
	return Rect2(gx, 0.0, LordHuntModelScript.GATE_WIDTH, LordHuntModelScript.GATE_HEIGHT + 24.0)


func get_obstacles() -> Array:
	return room_def.get("obstacles", []) as Array if typeof(room_def.get("obstacles")) == TYPE_ARRAY else []


func get_pillars() -> Array:
	return room_def.get("pillars", []) as Array if typeof(room_def.get("pillars")) == TYPE_ARRAY else []


func update_camera_follow(lord_world_pos: Vector3, delta: float, shake_vec: Vector2 = Vector2.ZERO) -> void:
	if camera == null:
		return
	var target_x := clampf(lord_world_pos.x * 0.14, -1.2, 1.2)
	var target_z := clampf(lord_world_pos.z * 0.46, -4.4, 4.0)
	var desired_cam := Vector3(target_x, 24.5, target_z + 17.2)
	camera.position = camera.position.lerp(desired_cam, clampf(delta * 7.5, 0.0, 1.0))
	shake_offset = Vector3(shake_vec.x * 0.015, 0.0, shake_vec.y * 0.015)
	var final_pos := camera.position + shake_offset
	camera.look_at_from_position(final_pos, Vector3(target_x * 0.4, 0.0, target_z - 1.4), Vector3.UP)


func step(delta: float) -> void:
	anim_time += delta
	var target_t := 1.0 if gate_open else 0.0
	gate_anim_t = move_toward(gate_anim_t, target_t, delta * 2.4)

	if portcullis_node != null:
		portcullis_node.position.y = lerpf(0.0, 2.35, gate_anim_t)
		portcullis_node.visible = gate_anim_t < 0.96
	if doorway_door_mesh != null:
		doorway_door_mesh.position.y = lerpf(0.0, 2.8, gate_anim_t)
		doorway_door_mesh.visible = gate_anim_t < 0.92

	if reward_chest_node != null:
		reward_chest_node.visible = gate_anim_t > 0.12
		if reward_chest_lid != null and reward_chest_node.visible:
			reward_chest_lid.rotation_degrees.x = lerpf(0.0, -58.0, gate_anim_t)

	if gate_portal_glow != null:
		gate_portal_glow.visible = gate_anim_t > 0.05
		var mat := gate_portal_glow.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = gate_anim_t * (0.62 + 0.25 * sin(anim_time * 5.0))

	for i in range(gate_arrow_nodes.size()):
		var an := gate_arrow_nodes[i]
		an.visible = gate_anim_t > 0.25
		if an.visible:
			an.position.z = -11.35 - float(i) * 0.72 - fmod(anim_time * 1.4, 0.45)

	for i in range(torch_lights.size()):
		var flk := 0.88 + 0.14 * sin(anim_time * 12.0 + float(i) * 2.1)
		torch_lights[i].light_energy = 2.4 * flk
		if i < torch_flames.size():
			torch_flames[i].scale = Vector3(1.0, flk, 1.0)

	# Dikenli Zemin Tuzakları Animasyonu
	for st in spike_trap_nodes:
		var sp_node := st.get("spikes") as Node3D
		var warn_mi := st.get("warn_ring") as MeshInstance3D
		if sp_node != null:
			var target_y := -0.92
			if spike_phase == "warn":
				target_y = lerpf(-0.92, -0.45, spike_progress)
			elif spike_phase == "active":
				target_y = 0.08
			sp_node.position.y = move_toward(sp_node.position.y, target_y, delta * 9.0)
		if warn_mi != null:
			warn_mi.visible = (spike_phase == "warn" or spike_phase == "active")
			var wmat := warn_mi.material_override as StandardMaterial3D
			if wmat != null:
				wmat.albedo_color = Color(1.0, 0.16, 0.14, 0.55) if spike_phase == "active" else Color(1.0, 0.62, 0.18, 0.38)


func _clear_room_children() -> void:
	if room_root == null:
		return
	for ch in room_root.get_children():
		room_root.remove_child(ch)
		ch.queue_free()
	torch_lights.clear()
	torch_flames.clear()
	gate_arrow_nodes.clear()
	spike_trap_nodes.clear()
	portcullis_node = null
	doorway_door_mesh = null
	reward_chest_node = null
	reward_chest_lid = null
	gate_portal_glow = null


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _spawn_prop(key: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, cast_shadows: bool = false) -> Node3D:
	var ps := _get_prop(key)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	_set_prop_shadows(inst, cast_shadows)
	room_root.add_child(inst)
	return inst


func _set_prop_shadows(n: Node, enabled: bool) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_set_prop_shadows(ch, enabled)


func _find_child_by_name_part(n: Node, part: String) -> Node3D:
	if part in n.name.to_lower() and n is Node3D:
		return n as Node3D
	for ch in n.get_children():
		var f := _find_child_by_name_part(ch, part)
		if f != null:
			return f
	return null


func _rebuild_room_geometry() -> void:
	_clear_room_children()

	var aw: float = LordHuntModelScript.ARENA_WIDTH * WORLD_SCALE   # 18.4
	var ah: float = LordHuntModelScript.ARENA_HEIGHT * WORLD_SCALE  # 24.8
	var floor_tint: Color = (room_def.get("floor_a", Color(0.22, 0.20, 0.20)) as Color).lightened(0.60)
	var accent: Color = room_def.get("accent", Color(0.85, 0.65, 0.28))
	var b_col: String = str(room_def.get("banner_color", "red"))
	var banner_key := "banner_" + b_col

	# 1) Taş Karo Zemin
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = TexFloor
	floor_mat.albedo_color = floor_tint
	floor_mat.roughness = 0.82
	floor_mat.uv1_scale = Vector3(5.0, 7.0, 1.0)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(aw + 1.4, ah + 1.4)
	_add_mesh(room_root, floor_mesh, floor_mat, Vector3(0, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Oda 5: Kraliyet Boss Taht Salonu Halısı + Boss Rün Çemberi
	if room_index == 5:
		var c_mat := StandardMaterial3D.new()
		c_mat.albedo_texture = TexCarpet
		c_mat.albedo_color = Color.WHITE.lerp(accent, 0.25)
		c_mat.roughness = 0.76
		c_mat.uv1_scale = Vector3(1.0, 4.5, 1.0)
		var c_mesh := PlaneMesh.new()
		c_mesh.size = Vector2(3.6, ah - 3.0)
		_add_mesh(room_root, c_mesh, c_mat, Vector3(0, 0.015, 0.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_mesh(room_root, ML.get_torus("boss_floor_rune", 2.8, 3.15), ML.get_unshaded_mat("b_rune_m_" + str(map_index), Color(accent.r, accent.g, accent.b, 0.58), 0.58), Vector3(0, 0.025, -6.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_add_mesh(room_root, ML.get_torus("mid_rune_" + str(map_index) + "_" + str(room_index), 2.1, 2.35), ML.get_unshaded_mat("r_rune_" + str(map_index), Color(accent.r, accent.g, accent.b, 0.30), 0.30), Vector3(0, 0.02, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 2) Gerçek KayKit 3D Kale Duvarları & Kemerli Kuzey Kapısı
	var nz := -ah * 0.5 - 0.35
	var door_node := _spawn_prop("wall_doorway", Vector3(0, 0, nz), Vector3.ZERO, Vector3(1.0, 0.78, 0.90), true)
	if door_node != null:
		doorway_door_mesh = _find_child_by_name_part(door_node, "doorway_door")

	for x_off in [-3.8, -7.4]:
		var wk := "wall_arched" if absf(x_off) < 5.0 else "wall_cracked"
		_spawn_prop(wk, Vector3(x_off, 0, nz), Vector3.ZERO, Vector3(0.92, 0.72, 0.85))
		_spawn_prop(banner_key, Vector3(x_off, 0.15, nz + 0.25), Vector3.ZERO, Vector3(0.85, 0.70, 0.85))
	for x_off in [3.8, 7.4]:
		var wk := "wall_arched" if absf(x_off) < 5.0 else "wall_cracked"
		_spawn_prop(wk, Vector3(x_off, 0, nz), Vector3.ZERO, Vector3(0.92, 0.72, 0.85))
		_spawn_prop(banner_key, Vector3(x_off, 0.15, nz + 0.25), Vector3.ZERO, Vector3(0.85, 0.70, 0.85))

	# Kuzey Köşe Kuleleri
	_spawn_prop("wall_corner", Vector3(-aw * 0.5 - 0.15, 0, nz), Vector3.ZERO, Vector3(0.85, 0.75, 0.85))
	_spawn_prop("wall_corner", Vector3(aw * 0.5 + 0.15, 0, nz), Vector3(0, 90, 0), Vector3(0.85, 0.75, 0.85))

	# Batı ve Doğu KayKit Modüler Duvar Dizisi
	var z_slots := [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]
	for zi in range(z_slots.size()):
		var zv: float = float(z_slots[zi])
		var wk := "wall_pillar" if zi % 2 == 0 else "wall_arched"
		_spawn_prop(wk, Vector3(-aw * 0.5 - 0.35, 0, zv), Vector3(0, 90, 0), Vector3(1.0, 0.68, 0.85))
		_spawn_prop(wk, Vector3(aw * 0.5 + 0.35, 0, zv), Vector3(0, -90, 0), Vector3(1.0, 0.68, 0.85))
		if zi % 2 == 1:
			_spawn_prop(banner_key, Vector3(-aw * 0.5 - 0.10, 0.15, zv), Vector3(0, 90, 0), Vector3(0.75, 0.65, 0.75))
			_spawn_prop(banner_key, Vector3(aw * 0.5 + 0.10, 0.15, zv), Vector3(0, -90, 0), Vector3(0.75, 0.65, 0.75))

	# Güney alçak korkuluk (kamerayı kapatmaz)
	for sx in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		_spawn_prop("barrier", Vector3(sx, 0, ah * 0.5 + 0.25), Vector3.ZERO, Vector3(0.92, 0.65, 0.85))

	# 3) Kuzey Demir Parmaklık, Portal Parlaması & Ödül Sandığı
	var gw: float = LordHuntModelScript.GATE_WIDTH * WORLD_SCALE
	portcullis_node = Node3D.new()
	portcullis_node.position = Vector3(0, 0, -ah * 0.5 - 0.22)
	room_root.add_child(portcullis_node)
	var iron_m := ML.get_mat("gate_iron", Color(0.40, 0.44, 0.52), 0.82, 0.34)
	for bi in range(6):
		var bx := -gw * 0.40 + float(bi) * (gw * 0.80 / 5.0)
		_add_mesh(portcullis_node, ML.get_cyl("gbar", 0.055, 0.055, 2.2, 8), iron_m, Vector3(bx, 1.1, 0))
	_add_mesh(portcullis_node, ML.get_box("ghbar", Vector3(gw * 0.94, 0.12, 0.12)), iron_m, Vector3(0, 1.15, 0))

	var portal_m := ML.get_unshaded_mat("gate_portal", Color(1.0, 0.84, 0.34, 0.75), 0.75)
	gate_portal_glow = _add_mesh(room_root, ML.get_box("g_port", Vector3(gw - 0.25, 2.2, 0.25)), portal_m, Vector3(0, 1.1, -ah * 0.5 - 0.40))
	gate_portal_glow.visible = false

	for ai in range(2):
		var ar_m := _add_mesh(room_root, ML.get_box("g_arr", Vector3(0.75, 0.04, 0.22)), ML.get_unshaded_mat("g_ar_m", Color(1.0, 0.88, 0.36, 0.85), 0.85), Vector3(0, 0.04, -11.4))
		ar_m.visible = false
		gate_arrow_nodes.append(ar_m)

	# Oda açılınca ödül sandığı parlasın
	reward_chest_node = _spawn_prop("chest_gold", Vector3(2.35, 0.12, -ah * 0.5 + 0.95), Vector3(0, -28, 0), Vector3(0.78, 0.78, 0.78), true)
	if reward_chest_node != null:
		reward_chest_node.visible = false
		reward_chest_lid = _find_child_by_name_part(reward_chest_node, "lid")

	# 4) Gerçek KayKit 3D Engeller & Dikenli Tuzaklar
	var obs_list: Array = get_obstacles()
	for ob_raw in obs_list:
		if typeof(ob_raw) != TYPE_DICTIONARY:
			continue
		var ob: Dictionary = ob_raw as Dictionary
		var r: Rect2 = ob.get("rect", Rect2())
		var kind := str(ob.get("kind", "pillar"))
		var pw := r.size.x * WORLD_SCALE
		var pd := r.size.y * WORLD_SCALE
		var wp := arena_to_world(r.get_center())

		match kind:
			"pillar":
				var pk := "pillar_decorated" if (map_index in [5, 8, 10]) else ("column" if (map_index in [4, 6, 9]) else "pillar")
				var px := pw / (1.8 if pk == "column" else 2.0)
				var pd_s := pd / (1.8 if pk == "column" else 1.7)
				_spawn_prop(pk, Vector3(wp.x, 0.0, wp.z), Vector3.ZERO, Vector3(px, 0.55, pd_s), true)
			"crates":
				_spawn_prop("crates_stacked", Vector3(wp.x, 0.0, wp.z), Vector3(0, 15, 0), Vector3(pw / 2.05, 0.70, pd / 2.15), true)
			"barrels":
				_spawn_prop("barrel_small_stack", Vector3(wp.x, 0.0, wp.z), Vector3(0, -12, 0), Vector3(pw / 1.80, 0.76, pd / 1.15), true)
			"rubble":
				_spawn_prop("rubble_large", Vector3(wp.x, 0.0, wp.z), Vector3.ZERO, Vector3(pw / 7.2, 0.44, pd / 2.8), true)
			"barrier":
				# Alçak taş/ahşap siper — yürümeyi engeller, oklar üzerinden geçer!
				_spawn_prop("barrier", Vector3(wp.x, 0.0, wp.z), Vector3.ZERO, Vector3(pw / 3.9, 0.72, maxf(0.85, pd / 0.55)), true)
			"pit":
				# Çukur/su/lav engeli — yürümeyi engeller, oklar üzerinden geçer!
				var pit_col := Color(0.95, 0.34, 0.14, 0.85) if map_index == 8 else (Color(0.24, 0.72, 0.96, 0.82) if map_index in [4, 9] else Color(0.08, 0.12, 0.18, 0.92))
				var p_mat := ML.get_mat("pit_f_" + str(map_index), pit_col, 0.1, 0.2, pit_col if map_index in [4, 8, 9] else Color.BLACK, 1.1 if map_index in [4, 8, 9] else 0.0)
				_add_mesh(room_root, ML.get_box("pit_b", Vector3(pw, 0.12, pd)), p_mat, Vector3(wp.x, 0.04, wp.z)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_spawn_prop("barrier", Vector3(wp.x, 0.0, wp.z - pd * 0.42), Vector3.ZERO, Vector3(pw / 3.9, 0.42, 0.65))
				_spawn_prop("barrier", Vector3(wp.x, 0.0, wp.z + pd * 0.42), Vector3.ZERO, Vector3(pw / 3.9, 0.42, 0.65))
			"spike_trap":
				var sp_root := _spawn_prop("spikes_tile", Vector3(wp.x, 0.04, wp.z), Vector3.ZERO, Vector3(pw / 3.9, 0.65, pd / 3.9), false)
				var sp_mesh := _find_child_by_name_part(sp_root, "spikes") if sp_root != null else null
				# Not: spikes_tile'ın kendisi de 'spikes' kelimesini içeriyor; çocuk 'spikes' tam adı arayalım!
				if sp_root != null:
					var exact_sp := sp_root.find_child("spikes", true, false) as Node3D
					if exact_sp != null:
						sp_mesh = exact_sp
						sp_mesh.position.y = -0.92
				var warn_r := _add_mesh(room_root, ML.get_box("sp_w", Vector3(pw * 0.94, 0.04, pd * 0.94)), ML.get_unshaded_mat("sp_wm", Color(1.0, 0.4, 0.16, 0.40), 0.40), Vector3(wp.x, 0.07, wp.z))
				warn_r.visible = false
				warn_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spike_trap_nodes.append({"root": sp_root, "spikes": sp_mesh, "warn_ring": warn_r})

	# 5) 4 Köşe KayKit Meşale & Dinamik Sıcak Işık
	var torch_coords := [
		Vector2(48, 52), Vector2(LordHuntModelScript.ARENA_WIDTH - 48, 52),
		Vector2(48, LordHuntModelScript.ARENA_HEIGHT - 52), Vector2(LordHuntModelScript.ARENA_WIDTH - 48, LordHuntModelScript.ARENA_HEIGHT - 52),
	]
	for ti in range(torch_coords.size()):
		var tc: Vector2 = torch_coords[ti]
		var twp := arena_to_world(tc)
		var t_prop := _spawn_prop("torch_lit", Vector3(twp.x, 1.05, twp.z), Vector3.ZERO, Vector3(1.15, 1.15, 1.15), false)
		if t_prop != null:
			torch_flames.append(t_prop)
		if ti < 2:
			var ol := OmniLight3D.new()
			ol.position = Vector3(twp.x, 2.05, twp.z)
			ol.light_color = Color(1.0, 0.66, 0.28).lerp(accent, 0.18)
			ol.light_energy = 2.6
			ol.omni_range = 11.5
			ol.shadow_enabled = false
			room_root.add_child(ol)
			torch_lights.append(ol)
