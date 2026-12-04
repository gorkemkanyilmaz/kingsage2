extends Node3D
## HuntArena3D — Gerçek KayKit CC0 3D modüler zindan mimarisi:
## 10 farklı Orta Çağ bölüm biyomu (aydınlatma, zemin rengi, sancaklar),
## KayKit taş duvarlar, kuzey kemerli kapısı, sütunlar, sandık/fıçı barikatlar, alçak siperler,
## animasyonlu dikenli zemin tuzakları, altın ganimet sandığı ve meşale ışıkları.

const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

const TexFloor := preload("res://assets/sprites/hunt/tex_dungeon_flagstone_albedo.png")
const TexFloorNormal := preload("res://assets/sprites/hunt/tex_dungeon_flagstone_normal.png")
const TexFloorRough := preload("res://assets/sprites/hunt/tex_dungeon_flagstone_roughness.png")
const TexCarpet := preload("res://assets/sprites/hunt/tex_carpet_throne.png")
const TexTorchFlame := preload("res://assets/sprites/hunt/vfx_torch_flame.png")
const TexGroundRingGlow := preload("res://assets/sprites/hunt/vfx_ground_ring_glow.png")
const TexStarGlow := preload("res://assets/sprites/hunt/vfx_arrow_impact_star.png")

const PROP_PATHS := {
	"wall_arched": "res://assets/models/hunt/dungeon/wall_arched.gltf.glb",
	"wall_cracked": "res://assets/models/hunt/dungeon/wall_cracked.gltf.glb",
	"wall_pillar": "res://assets/models/hunt/dungeon/wall_pillar.gltf.glb",
	"wall_corner": "res://assets/models/hunt/dungeon/wall_corner.gltf.glb",
	"wall_doorway": "res://assets/models/hunt/dungeon/wall_doorway.glb",
	"wall_doorway_sides": "res://assets/models/hunt/dungeon/wall_doorway_sides.gltf.glb",
	"wall_gated": "res://assets/models/hunt/dungeon/wall_gated.gltf.glb",
	"pillar": "res://assets/models/hunt/dungeon/pillar.gltf.glb",
	"pillar_decorated": "res://assets/models/hunt/dungeon/pillar_decorated.gltf.glb",
	"column": "res://assets/models/hunt/dungeon/column.gltf.glb",
	"barrel_large": "res://assets/models/hunt/dungeon/barrel_large.gltf.glb",
	"barrel_large_decorated": "res://assets/models/hunt/dungeon/barrel_large_decorated.gltf.glb",
	"barrel_small_stack": "res://assets/models/hunt/dungeon/barrel_small_stack.gltf.glb",
	"keg_decorated": "res://assets/models/hunt/dungeon/keg_decorated.gltf.glb",
	"box_large": "res://assets/models/hunt/dungeon/box_large.gltf.glb",
	"crates_stacked": "res://assets/models/hunt/dungeon/crates_stacked.gltf.glb",
	"barrier": "res://assets/models/hunt/dungeon/barrier.gltf.glb",
	"barrier_column": "res://assets/models/hunt/dungeon/barrier_column.gltf.glb",
	"rubble_large": "res://assets/models/hunt/dungeon/rubble_large.gltf.glb",
	"floor_tile_rocks": "res://assets/models/hunt/dungeon/floor_tile_large_rocks.gltf.glb",
	"floor_tile_weeds": "res://assets/models/hunt/dungeon/floor_tile_small_weeds_A.gltf.glb",
	"spikes_tile": "res://assets/models/hunt/dungeon/floor_tile_big_spikes.glb",
	"torch_lit": "res://assets/models/hunt/dungeon/torch_lit.gltf.glb",
	"torch_mounted": "res://assets/models/hunt/dungeon/torch_mounted.gltf.glb",
	"candle_triple": "res://assets/models/hunt/dungeon/candle_triple.gltf.glb",
	"banner_red": "res://assets/models/hunt/dungeon/banner_red.gltf.glb",
	"banner_pattern_red": "res://assets/models/hunt/dungeon/banner_patternA_red.gltf.glb",
	"banner_shield_red": "res://assets/models/hunt/dungeon/banner_shield_red.gltf.glb",
	"banner_blue": "res://assets/models/hunt/dungeon/banner_blue.gltf.glb",
	"banner_green": "res://assets/models/hunt/dungeon/banner_green.gltf.glb",
	"banner_yellow": "res://assets/models/hunt/dungeon/banner_yellow.gltf.glb",
	"chest_gold": "res://assets/models/hunt/dungeon/chest_gold.glb",
}

const WORLD_SCALE := 0.02

static var _prop_cache: Dictionary = {}
static var _dark_mat_cache: Dictionary = {}

var camera: Camera3D
var sun_light: DirectionalLight3D
var env_node: WorldEnvironment
var room_root: Node3D
var portcullis_node: Node3D
var doorway_door_mesh: Node3D
var reward_chest_node: Node3D
var reward_chest_lid: Node3D
var gate_portal_glow: MeshInstance3D
var gate_portal_light: OmniLight3D
var gate_eye_nodes: Array[MeshInstance3D] = []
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
var skill_camera_active: bool = false
var skill_hero_world: Vector3 = Vector3.ZERO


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


static func world_to_arena(wp: Vector3) -> Vector2:
	return Vector2(
		wp.x / WORLD_SCALE + LordHuntModelScript.ARENA_WIDTH * 0.5,
		wp.z / WORLD_SCALE + LordHuntModelScript.ARENA_HEIGHT * 0.5
	)


func _ready() -> void:
	_setup_lighting_and_camera()


func _setup_lighting_and_camera() -> void:
	if camera != null:
		return
	var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.54)
	env.ambient_light_energy = 0.72 if is_mob else 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	# Mobilde tam ekran Bloom/Glow pasesini kapatarak GPU isinmasini sifirla
	env.glow_enabled = not is_mob
	env.glow_intensity = 0.54
	env.glow_bloom = 0.16
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-52.0, 22.0, 0.0)
	sun_light.light_color = Color(0.92, 0.90, 1.0)
	sun_light.light_energy = 1.28 if is_mob else 1.18
	sun_light.shadow_enabled = not is_mob
	add_child(sun_light)

	camera = Camera3D.new()
	camera.name = "ArcheroCamera3D"
	# KEEP_WIDTH + 29 deg Build 59 yakin yakin plan kadraji korur (9:16 ve 9:19.5 ayni yakinlikta kalir)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 31.5
	camera.near = 0.2
	camera.far = 120.0
	camera.current = true
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 15.2, 16.4), Vector3(0.0, 0.55, 1.8), Vector3.UP)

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
	env_node.environment.background_color = room_def.get("bg_color", Color(0.05, 0.05, 0.09)) as Color
	var base_amb: Color = room_def.get("ambient", Color(0.45, 0.48, 0.68)) as Color
	env_node.environment.ambient_light_color = base_amb.lerp(Color(0.24, 0.28, 0.48), 0.62)
	if sun_light != null:
		var accent: Color = room_def.get("accent", Color(0.9, 0.72, 0.35))
		sun_light.light_color = Color(0.92, 0.92, 1.0).lerp(accent, 0.16)


func set_skill_camera_mode(active: bool, hero_world: Vector3 = Vector3.ZERO) -> void:
	skill_camera_active = active
	skill_hero_world = hero_world
	if active:
		update_camera_follow(hero_world, 1.0, Vector2.ZERO)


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
	if skill_camera_active:
		var sk_cam := Vector3(clampf(skill_hero_world.x * 0.45, -2.5, 2.5), 6.2, clampf(skill_hero_world.z + 10.0, 0.0, 21.0))
		var sk_look := Vector3(clampf(skill_hero_world.x * 0.25, -1.5, 1.5), 1.15, skill_hero_world.z - 12.0)
		camera.position = camera.position.lerp(sk_cam, clampf(delta * 9.0, 0.0, 1.0))
		camera.look_at_from_position(camera.position, sk_look, Vector3.UP)
		return
	var target_z := clampf(lord_world_pos.z * 0.96, -2.5, 8.6)
	var desired_cam := Vector3(0.0, 16.2, target_z + 11.4)
	camera.position = camera.position.lerp(desired_cam, clampf(delta * 8.0, 0.0, 1.0))
	shake_offset = Vector3(shake_vec.x * 0.015, 0.0, shake_vec.y * 0.015)
	var final_pos := camera.position + shake_offset
	camera.look_at_from_position(final_pos, Vector3(0.0, 0.4, target_z - 3.2), Vector3.UP)


func clamp_arena_pos_to_screen(pos2d: Vector2, is_lord_ent: bool = false) -> Vector2:
	if camera == null or skill_camera_active:
		return pos2d
	var vp := camera.get_viewport()
	if vp == null:
		return pos2d
	var vp_size := vp.get_visible_rect().size
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		return pos2d
	var wp := arena_to_world(pos2d)
	var min_x := vp_size.x * 0.055
	var max_x := vp_size.x * 0.945
	var min_y := vp_size.y * 0.05
	var max_y := vp_size.y * 0.90
	var sp := Vector2.ZERO
	if camera.is_position_behind(wp):
		sp = Vector2(clampf(vp_size.x * 0.5, min_x, max_x), max_y)
	else:
		sp = camera.unproject_position(wp)
		if sp.x >= min_x and sp.x <= max_x and sp.y >= min_y and sp.y <= max_y:
			return pos2d
		sp.x = clampf(sp.x, min_x, max_x)
		sp.y = clampf(sp.y, min_y, max_y)
	var ro := camera.project_ray_origin(sp)
	var rd := camera.project_ray_normal(sp)
	if rd.y < -0.001:
		var hit := ro + rd * (-ro.y / rd.y)
		return world_to_arena(hit)
	return pos2d


func step(delta: float) -> void:
	anim_time += delta
	var target_t := 1.0 if gate_open else 0.0
	gate_anim_t = move_toward(gate_anim_t, target_t, delta * 2.4)

	if portcullis_node != null:
		portcullis_node.position.y = lerpf(0.0, 2.7, gate_anim_t)
		portcullis_node.visible = gate_anim_t < 0.96
	if doorway_door_mesh != null:
		doorway_door_mesh.position.y = lerpf(0.0, 2.8, gate_anim_t)
		doorway_door_mesh.visible = gate_anim_t < 0.92
	for eye_mi in gate_eye_nodes:
		if is_instance_valid(eye_mi):
			eye_mi.visible = not gate_open and gate_anim_t < 0.25

	if reward_chest_node != null:
		reward_chest_node.visible = gate_anim_t > 0.12
		if reward_chest_lid != null and reward_chest_node.visible:
			reward_chest_lid.rotation_degrees.x = lerpf(0.0, -58.0, gate_anim_t)

	if gate_portal_glow != null:
		var show_glow := (gate_anim_t > 0.05) or skill_camera_active
		gate_portal_glow.visible = show_glow
		var mat := gate_portal_glow.material_override as StandardMaterial3D
		if mat != null:
			var g_alpha := maxf(gate_anim_t, 0.85 if skill_camera_active else 0.0)
			mat.albedo_color.a = g_alpha * (0.68 + 0.24 * sin(anim_time * 5.0))
	if gate_portal_light != null:
		gate_portal_light.light_energy = lerpf(0.0, 4.5, maxf(gate_anim_t, 0.9 if skill_camera_active else 0.0))

	for i in range(gate_arrow_nodes.size()):
		var an := gate_arrow_nodes[i]
		an.visible = gate_anim_t > 0.25
		if an.visible:
			an.position.z = -11.15 - float(i) * 0.78 - fmod(anim_time * 1.3, 0.45)

	for i in range(torch_lights.size()):
		var flk := 0.86 + 0.18 * sin(anim_time * 11.5 + float(i) * 2.3)
		torch_lights[i].light_energy = 3.2 * flk
	for i in range(torch_flames.size()):
		var flk_y := 0.92 + 0.16 * sin(anim_time * 14.0 + float(i) * 1.9)
		var flk_x := 0.96 + 0.08 * cos(anim_time * 10.5 + float(i) * 1.3)
		torch_flames[i].scale = Vector3(flk_x, flk_y, 1.0)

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
	gate_eye_nodes.clear()
	gate_arrow_nodes.clear()
	spike_trap_nodes.clear()
	portcullis_node = null
	doorway_door_mesh = null
	reward_chest_node = null
	reward_chest_lid = null
	gate_portal_glow = null
	gate_portal_light = null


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
	var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (enabled and not is_mob) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# KayKit parlak beyaz tas duvarlari derin orta cag zindan tasina cevir (paylasimli cache)
		if mi.material_override == null:
			var sc := mi.get_surface_override_material_count()
			for si in range(sc):
				var sm := mi.get_active_material(si)
				if sm is StandardMaterial3D and not ("banner" in mi.name.to_lower() or "red" in mi.name.to_lower()):
					var mid := sm.get_instance_id()
					var cached_m: StandardMaterial3D = _dark_mat_cache.get(mid, null) as StandardMaterial3D
					if cached_m == null:
						cached_m = (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
						cached_m.albedo_color = cached_m.albedo_color * Color(0.56, 0.54, 0.62, 1.0)
						_dark_mat_cache[mid] = cached_m
					mi.set_surface_override_material(si, cached_m)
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


func _make_add_quad_mat(tex: Texture2D, col: Color, billboard_mode: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_DISABLED) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	mat.albedo_texture = tex
	mat.albedo_color = col
	mat.billboard_mode = billboard_mode
	return mat


func _rebuild_room_geometry() -> void:
	_clear_room_children()

	var aw: float = LordHuntModelScript.ARENA_WIDTH * WORLD_SCALE   # 18.4
	var ah: float = LordHuntModelScript.ARENA_HEIGHT * WORLD_SCALE  # 24.8
	var floor_tint: Color = (room_def.get("floor_a", Color(0.55, 0.50, 0.48)) as Color).lerp(Color.WHITE, 0.72)
	var accent: Color = room_def.get("accent", Color(0.95, 0.72, 0.28))
	var b_col: String = str(room_def.get("banner_color", "red"))
	var banner_key := "banner_pattern_red" if b_col == "red" else ("banner_" + b_col)

	# 1) PBR Oyma Taş Zemin (Albedo + Tangent Normal + Roughness)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = TexFloor
	floor_mat.albedo_color = floor_tint
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = TexFloorNormal
	floor_mat.normal_scale = 1.45
	floor_mat.roughness = 0.88
	floor_mat.roughness_texture = TexFloorRough
	floor_mat.uv1_scale = Vector3(6.2, 8.5, 1.0)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(aw + 12.0, ah + 14.0)
	_add_mesh(room_root, floor_mesh, floor_mat, Vector3(0, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Duvar diplerine organik KayKit yosun/kaya detayları (oynanabilir koridor dışındaki kenarlarda)
	for dc in [Vector3(-aw * 0.5 + 0.65, 0.01, -ah * 0.5 + 0.8), Vector3(aw * 0.5 - 0.65, 0.01, -ah * 0.5 + 0.8), Vector3(-aw * 0.5 + 0.55, 0.01, 4.2), Vector3(aw * 0.5 - 0.55, 0.01, 2.5)]:
		_spawn_prop("floor_tile_weeds", dc, Vector3(0, dc.x * 22.0, 0), Vector3(0.45, 0.45, 0.45), false)
	for dc2 in [Vector3(-aw * 0.5 + 0.52, 0.0, ah * 0.5 - 0.52), Vector3(aw * 0.5 - 0.52, 0.0, ah * 0.5 - 0.52)]:
		_spawn_prop("barrel_large_decorated", dc2, Vector3(0, 18.0, 0), Vector3(0.62, 0.62, 0.62), true)
	_spawn_prop("keg_decorated", Vector3(-aw * 0.5 + 0.55, 0.0, -ah * 0.5 + 0.72), Vector3(0, 35.0, 0), Vector3(0.60, 0.60, 0.60), true)

	# Oda 5: Kraliyet Boss Taht Salonu Halısı + Yumuşak Additive Zemin Halesi
	if room_index == 5:
		var c_mat := StandardMaterial3D.new()
		c_mat.albedo_texture = TexCarpet
		c_mat.albedo_color = Color.WHITE.lerp(accent, 0.18)
		c_mat.roughness = 0.78
		c_mat.uv1_scale = Vector3(1.0, 4.5, 1.0)
		var c_mesh := PlaneMesh.new()
		c_mesh.size = Vector2(3.4, ah - 3.0)
		_add_mesh(room_root, c_mesh, c_mat, Vector3(0, 0.015, 0.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rq := QuadMesh.new(); rq.size = Vector2(5.6, 5.6)
		var rmi := _add_mesh(room_root, rq, _make_add_quad_mat(TexGroundRingGlow, Color(accent.r, accent.g, accent.b, 0.55)), Vector3(0, 0.025, -6.2), Vector3(-90, 0, 0))
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 2) Gerçek KayKit 3D Kale Duvarları & Kemerli Kuzey Kapısı
	var nz := -ah * 0.5 - 0.35
	var door_node := _spawn_prop("wall_doorway", Vector3(0, 0, nz), Vector3.ZERO, Vector3(1.08, 0.85, 0.94), true)
	if door_node != null:
		doorway_door_mesh = _find_child_by_name_part(door_node, "doorway_door")

	for x_off in [-3.8, -7.4]:
		var wk := "wall_arched" if absf(x_off) < 5.0 else "wall_cracked"
		_spawn_prop(wk, Vector3(x_off, 0, nz), Vector3.ZERO, Vector3(0.92, 0.78, 0.85), true)
		_spawn_prop("banner_shield_red" if absf(x_off) < 5.0 and b_col == "red" else banner_key, Vector3(x_off, 0.35, nz + 0.32), Vector3.ZERO, Vector3(0.85, 0.74, 0.85))
	for x_off in [3.8, 7.4]:
		var wk := "wall_arched" if absf(x_off) < 5.0 else "wall_cracked"
		_spawn_prop(wk, Vector3(x_off, 0, nz), Vector3.ZERO, Vector3(0.92, 0.78, 0.85), true)
		_spawn_prop("banner_shield_red" if absf(x_off) < 5.0 and b_col == "red" else banner_key, Vector3(x_off, 0.35, nz + 0.32), Vector3.ZERO, Vector3(0.85, 0.74, 0.85))

	# Kuzey Köşe Kuleleri
	_spawn_prop("wall_corner", Vector3(-aw * 0.5 - 0.15, 0, nz), Vector3.ZERO, Vector3(0.85, 0.82, 0.85), true)
	_spawn_prop("wall_corner", Vector3(aw * 0.5 + 0.15, 0, nz), Vector3(0, 90, 0), Vector3(0.85, 0.82, 0.85), true)

	# Batı ve Doğu KayKit Modüler Duvar Dizisi & Altın Aslanlı Kızıl Sancaklar
	var z_slots := [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]
	for zi in range(z_slots.size()):
		var zv: float = float(z_slots[zi])
		var wk := "wall_pillar" if zi % 2 == 0 else "wall_arched"
		_spawn_prop(wk, Vector3(-aw * 0.5 - 0.35, 0, zv), Vector3(0, 90, 0), Vector3(1.0, 0.75, 0.85), true)
		_spawn_prop(wk, Vector3(aw * 0.5 + 0.35, 0, zv), Vector3(0, -90, 0), Vector3(1.0, 0.75, 0.85), true)
		if zi % 2 == 1:
			_spawn_prop(banner_key, Vector3(-aw * 0.5 - 0.08, 0.42, zv), Vector3(0, 90, 0), Vector3(0.82, 0.72, 0.82))
			_spawn_prop(banner_key, Vector3(aw * 0.5 + 0.08, 0.42, zv), Vector3(0, -90, 0), Vector3(0.82, 0.72, 0.82))

	# Güney alçak korkuluk (kamerayı kapatmaz)
	for sx in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		_spawn_prop("barrier", Vector3(sx, 0, ah * 0.5 + 0.25), Vector3.ZERO, Vector3(0.92, 0.65, 0.85))

	# 3) Gerçek KayKit Demir Kapı Parmaklığı (wall_gated.gltf.glb) + Karanlık Kapı Gözleri + Altın Portal
	portcullis_node = _spawn_prop("wall_gated", Vector3(0, 0, nz + 0.08), Vector3.ZERO, Vector3(0.86, 0.72, 0.72), true)
	var eye_qm := QuadMesh.new(); eye_qm.size = Vector2(0.32, 0.32)
	var eye_mat := _make_add_quad_mat(TexStarGlow, Color(1.0, 0.18, 0.14, 0.95), BaseMaterial3D.BILLBOARD_ENABLED)
	for ex in [-0.28, 0.28]:
		var emi := _add_mesh(room_root, eye_qm, eye_mat, Vector3(ex, 1.38, nz - 0.55))
		emi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate_eye_nodes.append(emi)

	var gw: float = LordHuntModelScript.GATE_WIDTH * WORLD_SCALE
	var g_pq := QuadMesh.new(); g_pq.size = Vector2(gw * 1.15, 2.75)
	var portal_m := _make_add_quad_mat(TexStarGlow, Color(1.0, 0.82, 0.34, 0.78), BaseMaterial3D.BILLBOARD_DISABLED)
	gate_portal_glow = _add_mesh(room_root, g_pq, portal_m, Vector3(0, 1.35, nz - 0.20))
	gate_portal_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate_portal_glow.visible = false

	var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
	if not is_mob:
		gate_portal_light = OmniLight3D.new()
		gate_portal_light.position = Vector3(0, 1.75, nz + 0.45)
		gate_portal_light.light_color = Color(1.0, 0.78, 0.32)
		gate_portal_light.light_energy = 0.0
		gate_portal_light.omni_range = 7.5
		gate_portal_light.shadow_enabled = false
		room_root.add_child(gate_portal_light)

	for ai in range(2):
		var aq := QuadMesh.new(); aq.size = Vector2(1.45, 1.45)
		var ar_m := _add_mesh(room_root, aq, _make_add_quad_mat(TexGroundRingGlow, Color(1.0, 0.88, 0.36, 0.78)), Vector3(0, 0.04, -11.2), Vector3(-90, 0, 0))
		ar_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

	# 5) 8 Duvar Meşalesi (torch_mounted + additive vfx_torch_flame.png) & Dinamik Sıcak Işık
	var torch_specs := [
		{"pos": Vector3(-2.35, 2.15, nz + 0.52), "rot": Vector3.ZERO, "f_off": Vector3(0, 0.56, 0.38), "light": true},
		{"pos": Vector3(2.35, 2.15, nz + 0.52), "rot": Vector3.ZERO, "f_off": Vector3(0, 0.56, 0.38), "light": true},
		{"pos": Vector3(-aw * 0.5 + 0.05, 1.95, -7.4), "rot": Vector3(0, 90, 0), "f_off": Vector3(0.38, 0.56, 0), "light": true},
		{"pos": Vector3(aw * 0.5 - 0.05, 1.95, -7.4), "rot": Vector3(0, -90, 0), "f_off": Vector3(-0.38, 0.56, 0), "light": true},
		{"pos": Vector3(-aw * 0.5 + 0.05, 1.95, -0.4), "rot": Vector3(0, 90, 0), "f_off": Vector3(0.38, 0.56, 0), "light": false},
		{"pos": Vector3(aw * 0.5 - 0.05, 1.95, -0.4), "rot": Vector3(0, -90, 0), "f_off": Vector3(-0.38, 0.56, 0), "light": false},
		{"pos": Vector3(-aw * 0.5 + 0.05, 1.95, 6.6), "rot": Vector3(0, 90, 0), "f_off": Vector3(0.38, 0.56, 0), "light": true},
		{"pos": Vector3(aw * 0.5 - 0.05, 1.95, 6.6), "rot": Vector3(0, -90, 0), "f_off": Vector3(-0.38, 0.56, 0), "light": true},
	]
	var flame_qm := QuadMesh.new(); flame_qm.size = Vector2(1.05, 1.35)
	var flame_mat := _make_add_quad_mat(TexTorchFlame, Color(1.0, 0.88, 0.64, 0.96), BaseMaterial3D.BILLBOARD_FIXED_Y)
	for ts in torch_specs:
		var tpos: Vector3 = ts["pos"] as Vector3
		var trot: Vector3 = ts["rot"] as Vector3
		_spawn_prop("torch_mounted", tpos, trot, Vector3(1.15, 1.15, 1.15), false)
		var fpos: Vector3 = tpos + (ts["f_off"] as Vector3)
		var fl_mi := _add_mesh(room_root, flame_qm, flame_mat, fpos)
		fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torch_flames.append(fl_mi)
		if bool(ts["light"]) and not is_mob and torch_lights.size() < 4:
			var ol := OmniLight3D.new()
			ol.position = fpos + Vector3(0, 0.25, 0)
			ol.light_color = Color(1.0, 0.56, 0.18).lerp(accent, 0.12)
			ol.light_energy = 3.2
			ol.omni_range = 10.5
			ol.shadow_enabled = false
			room_root.add_child(ol)
			torch_lights.append(ol)
