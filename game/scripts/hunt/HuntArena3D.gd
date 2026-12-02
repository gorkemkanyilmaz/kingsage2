extends Node3D
## HuntArena3D — Gerçek 3D Archero Orta Çağ zindanı:
## 5 benzersiz oda teması, el boyaması kesintisiz taş zemin & kale duvar dokuları,
## 3D taş sütun engeller, meşale ışıklı 4 mangal, açılıp kapanan demir parmaklıklı kuzey kapısı,
## oda 5 kraliyet halısı + boss rün çemberi ve yumuşak takipli Archero 3D kamera.

const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

const TexFloor := preload("res://assets/sprites/hunt/tex_dungeon_floor.png")
const TexWall := preload("res://assets/sprites/hunt/tex_castle_wall.png")
const TexCarpet := preload("res://assets/sprites/hunt/tex_carpet_throne.png")

const WORLD_SCALE := 0.02

var camera: Camera3D
var sun_light: DirectionalLight3D
var env_node: WorldEnvironment
var room_root: Node3D
var portcullis_node: Node3D
var gate_portal_glow: MeshInstance3D
var gate_arrow_nodes: Array[MeshInstance3D] = []
var torch_lights: Array[OmniLight3D] = []
var torch_flames: Array[MeshInstance3D] = []

var room_index: int = 1
var room_def: Dictionary = {}
var gate_open: bool = false
var gate_anim_t: float = 0.0
var anim_time: float = 0.0
var shake_offset: Vector3 = Vector3.ZERO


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
	env.background_color = Color(0.04, 0.035, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.60, 0.72)
	env.ambient_light_energy = 0.85
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-56.0, 26.0, 0.0)
	sun_light.light_color = Color(1.0, 0.93, 0.82)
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


func configure_room(idx: int) -> void:
	_setup_lighting_and_camera()
	room_index = clampi(idx, 1, LordHuntModelScript.TOTAL_ROOMS)
	room_def = LordHuntModelScript.ROOM_DEFS.get(room_index, LordHuntModelScript.ROOM_DEFS[1])
	gate_open = false
	gate_anim_t = 0.0
	_rebuild_room_geometry()


func set_gate_open(open: bool) -> void:
	gate_open = open


func get_gate_rect() -> Rect2:
	var gx := (LordHuntModelScript.ARENA_WIDTH - LordHuntModelScript.GATE_WIDTH) * 0.5
	return Rect2(gx, 0.0, LordHuntModelScript.GATE_WIDTH, LordHuntModelScript.GATE_HEIGHT + 24.0)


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


func _clear_room_children() -> void:
	if room_root == null:
		return
	for ch in room_root.get_children():
		room_root.remove_child(ch)
		ch.queue_free()
	torch_lights.clear()
	torch_flames.clear()
	gate_arrow_nodes.clear()
	portcullis_node = null
	gate_portal_glow = null


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _rebuild_room_geometry() -> void:
	_clear_room_children()

	var aw: float = LordHuntModelScript.ARENA_WIDTH * WORLD_SCALE   # 18.4
	var ah: float = LordHuntModelScript.ARENA_HEIGHT * WORLD_SCALE  # 24.8
	var floor_tint: Color = (room_def.get("floor_a", Color(0.22, 0.20, 0.20)) as Color).lightened(0.55)
	var accent: Color = room_def.get("accent", Color(0.85, 0.65, 0.28))

	# 1) Taş Karo Zemin (kesintisiz el boyaması doku + UV tekrarı)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = TexFloor
	floor_mat.albedo_color = floor_tint
	floor_mat.roughness = 0.82
	floor_mat.uv1_scale = Vector3(5.0, 7.0, 1.0)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(aw + 1.2, ah + 1.2)
	_add_mesh(room_root, floor_mesh, floor_mat, Vector3(0, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Oda 5 (Kraliyet Boss Taht Salonu): Merkez Kırmızı Halı + Boss Rün Çemberi
	if room_index == 5:
		var c_mat := StandardMaterial3D.new()
		c_mat.albedo_texture = TexCarpet
		c_mat.roughness = 0.76
		c_mat.uv1_scale = Vector3(1.0, 4.5, 1.0)
		var c_mesh := PlaneMesh.new()
		c_mesh.size = Vector2(3.6, ah - 3.0)
		_add_mesh(room_root, c_mesh, c_mat, Vector3(0, 0.015, 0.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_mesh(room_root, ML.get_torus("boss_floor_rune", 2.8, 3.15), ML.get_unshaded_mat("b_rune_m", Color(0.95, 0.28, 0.24, 0.55), 0.55), Vector3(0, 0.025, -6.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif room_index == 3 or room_index == 4:
		_add_mesh(room_root, ML.get_torus("mid_rune", 2.2, 2.45), ML.get_unshaded_mat("r_rune_" + str(room_index), Color(accent.r, accent.g, accent.b, 0.35), 0.35), Vector3(0, 0.02, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 2) Çevre Kale Duvarları & Siperler
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = TexWall
	wall_mat.albedo_color = floor_tint.lightened(0.18)
	wall_mat.roughness = 0.78
	wall_mat.uv1_scale = Vector3(4.5, 1.5, 1.0)

	var gw: float = LordHuntModelScript.GATE_WIDTH * WORLD_SCALE  # ~3.12
	var side_nw := (aw - gw) * 0.5
	# Kuzey duvarı (kapının solu ve sağı + kemer üstü)
	_add_mesh(room_root, ML.get_box("nw_l", Vector3(side_nw + 0.8, 2.4, 1.1)), wall_mat, Vector3(-gw * 0.5 - side_nw * 0.5 - 0.3, 1.2, -ah * 0.5 - 0.55))
	_add_mesh(room_root, ML.get_box("nw_r", Vector3(side_nw + 0.8, 2.4, 1.1)), wall_mat, Vector3(gw * 0.5 + side_nw * 0.5 + 0.3, 1.2, -ah * 0.5 - 0.55))
	_add_mesh(room_root, ML.get_box("nw_arch", Vector3(gw + 0.8, 0.9, 1.2)), wall_mat, Vector3(0, 2.65, -ah * 0.5 - 0.55))

	# Batı & Doğu kale duvarları + payanda kuleler (kenarları güzelce çerçeveler)
	var ew_mat := wall_mat.duplicate() as StandardMaterial3D
	ew_mat.uv1_scale = Vector3(6.5, 1.4, 1.0)
	_add_mesh(room_root, ML.get_box("ww_main", Vector3(1.4, 2.3, ah + 1.6)), ew_mat, Vector3(-aw * 0.5 - 0.15, 1.15, 0))
	_add_mesh(room_root, ML.get_box("ew_main", Vector3(1.4, 2.3, ah + 1.6)), ew_mat, Vector3(aw * 0.5 + 0.15, 1.15, 0))
	for bz in [-6.5, 0.0, 6.5]:
		_add_mesh(room_root, ML.get_box("wb_bt", Vector3(1.0, 2.6, 1.1)), ew_mat, Vector3(-aw * 0.5 + 0.35, 1.3, bz))
		_add_mesh(room_root, ML.get_box("eb_bt", Vector3(1.0, 2.6, 1.1)), ew_mat, Vector3(aw * 0.5 - 0.35, 1.3, bz))
	# Güney alçak korkuluk duvarı (kamerayı kapatmaz)
	_add_mesh(room_root, ML.get_box("sw_low", Vector3(aw + 1.4, 0.75, 0.9)), wall_mat, Vector3(0, 0.375, ah * 0.5 + 0.45))

	# 3) Kuzey Demir Parmaklıklı Kapı & Portal Parlaması
	portcullis_node = Node3D.new()
	portcullis_node.position = Vector3(0, 0, -ah * 0.5 - 0.25)
	room_root.add_child(portcullis_node)
	var iron_m := ML.get_mat("gate_iron", Color(0.40, 0.44, 0.52), 0.82, 0.34)
	for bi in range(6):
		var bx := -gw * 0.42 + float(bi) * (gw * 0.84 / 5.0)
		_add_mesh(portcullis_node, ML.get_cyl("gbar", 0.055, 0.055, 2.2, 8), iron_m, Vector3(bx, 1.1, 0))
	_add_mesh(portcullis_node, ML.get_box("ghbar", Vector3(gw, 0.12, 0.12)), iron_m, Vector3(0, 1.15, 0))

	var portal_m := ML.get_unshaded_mat("gate_portal", Color(1.0, 0.84, 0.34, 0.75), 0.75)
	gate_portal_glow = _add_mesh(room_root, ML.get_box("g_port", Vector3(gw - 0.15, 2.2, 0.25)), portal_m, Vector3(0, 1.1, -ah * 0.5 - 0.45))
	gate_portal_glow.visible = false

	for ai in range(2):
		var ar_m := _add_mesh(room_root, ML.get_box("g_arr", Vector3(0.75, 0.04, 0.22)), ML.get_unshaded_mat("g_ar_m", Color(1.0, 0.88, 0.36, 0.85), 0.85), Vector3(0, 0.04, -11.4))
		ar_m.visible = false
		gate_arrow_nodes.append(ar_m)

	# 4) Oda İçi Taş Sütun Engelleri (gerçek taş doku + zemin/başlık silmesi!)
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_texture = TexWall
	p_mat.albedo_color = floor_tint
	p_mat.roughness = 0.78
	p_mat.uv1_scale = Vector3(1.5, 1.5, 1.0)
	var p_trim := ML.get_mat("pillar_tr_" + str(room_index), accent, 0.45, 0.42)
	var pillars: Array = room_def.get("pillars", []) as Array
	for pr_raw in pillars:
		if not (pr_raw is Rect2):
			continue
		var r: Rect2 = pr_raw
		var pw := r.size.x * WORLD_SCALE
		var pd := r.size.y * WORLD_SCALE
		var wp := arena_to_world(r.get_center())
		_add_mesh(room_root, ML.get_box("pil_base_" + str(int(pw * 100)), Vector3(pw + 0.18, 0.24, pd + 0.18)), p_trim, Vector3(wp.x, 0.12, wp.z))
		_add_mesh(room_root, ML.get_box("pil_body_" + str(int(pw * 100)) + str(int(pd * 100)), Vector3(pw, 1.55, pd)), p_mat, Vector3(wp.x, 0.88, wp.z))
		_add_mesh(room_root, ML.get_box("pil_cap_" + str(int(pw * 100)), Vector3(pw + 0.14, 0.18, pd + 0.14)), p_trim, Vector3(wp.x, 1.74, wp.z))

	# 5) 4 Köşe Demir Meşale Mangalı + Dinamik Sıcak Işık
	var torch_coords := [
		Vector2(48, 48), Vector2(LordHuntModelScript.ARENA_WIDTH - 48, 48),
		Vector2(48, LordHuntModelScript.ARENA_HEIGHT - 48), Vector2(LordHuntModelScript.ARENA_WIDTH - 48, LordHuntModelScript.ARENA_HEIGHT - 48),
	]
	var braz_m := ML.get_mat("braz_iron", Color(0.22, 0.20, 0.24), 0.78, 0.36)
	var flame_m := ML.get_mat("braz_flame", Color(1.0, 0.62, 0.18), 0.0, 0.2, Color(1.0, 0.56, 0.14), 2.8)
	for ti in range(torch_coords.size()):
		var tc: Vector2 = torch_coords[ti]
		var twp := arena_to_world(tc)
		_add_mesh(room_root, ML.get_cyl("braz_st", 0.22, 0.30, 0.95, 10), braz_m, Vector3(twp.x, 0.48, twp.z))
		var fl := _add_mesh(room_root, ML.get_sphere("braz_fl", 0.24, 0.44), flame_m, Vector3(twp.x, 1.10, twp.z))
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torch_flames.append(fl)
		if ti < 2:
			var ol := OmniLight3D.new()
			ol.position = Vector3(twp.x, 1.95, twp.z)
			ol.light_color = Color(1.0, 0.66, 0.28)
			ol.light_energy = 2.6
			ol.omni_range = 10.5
			ol.shadow_enabled = false
			room_root.add_child(ol)
			torch_lights.append(ol)
