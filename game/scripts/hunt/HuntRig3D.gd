extends Node3D
## HuntRig3D — Gerçek KayKit CC0 3D animasyonlu karakter modelleri (.glb),
## Lord'un kuşanılmış ekipman parçalarını gerçek zamanlı yansıtan zırh/silah/kalkan seçimi,
## 20 düşman + 10 Bölüm Boss'u varyasyonları, gerçek vuruş parlaması (material_overlay) ve animasyon makinesi.

const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")
const TexGroundRing := preload("res://assets/sprites/hunt/vfx_ground_ring_glow.png")
const TexRoyalCape := preload("res://assets/sprites/hunt/tex_royal_lion_cape.png")

const UAL_ANIM_PATH := "res://assets/models/hunt/anims/UAL1_Standard.glb"

const MODEL_PATHS := {
	"Lord_LionKnight": "res://assets/models/hunt/chars/Lord_LionKnight.glb",
	"Boss_VikingWarlord": "res://assets/models/hunt/chars/Boss_VikingWarlord.glb",
	"Boss_ArcaneWizard": "res://assets/models/hunt/chars/Boss_ArcaneWizard.glb",
	"Orc_Male": "res://assets/models/hunt/monsters/Orc_Male.glb",
	"Elf_Female": "res://assets/models/hunt/monsters/Elf_Female.glb",
	"Puglin": "res://assets/models/hunt/monsters/Puglin.glb",
	"Imp": "res://assets/models/hunt/monsters/Imp.glb",
	"Dragon": "res://assets/models/hunt/monsters/Dragon.glb",
	"Spider": "res://assets/models/hunt/monsters/Spider.glb",
	"Snake_Angry": "res://assets/models/hunt/monsters/Snake_Angry.glb",
	"Bat": "res://assets/models/hunt/monsters/Bat.glb",
	"Wolf": "res://assets/models/hunt/monsters/Wolf.glb",
}

const OUTFIT_PATHS := {
	"Male_Ranger": "res://assets/models/hunt/outfits/Male_Ranger.glb",
	"Male_Peasant": "res://assets/models/hunt/outfits/Male_Peasant.glb",
	"Female_Peasant": "res://assets/models/hunt/outfits/Female_Peasant.glb",
}

const WEAPON_PATHS := {
	"Skeleton_Blade": "res://assets/models/hunt/weapons/Skeleton_Blade.gltf",
	"Skeleton_Axe": "res://assets/models/hunt/weapons/Skeleton_Axe.gltf",
	"Skeleton_Shield_Large_A": "res://assets/models/hunt/weapons/Skeleton_Shield_Large_A.gltf",
	"Skeleton_Staff": "res://assets/models/hunt/weapons/Skeleton_Staff.gltf",
	"Skeleton_Crossbow": "res://assets/models/hunt/weapons/Skeleton_Crossbow.gltf",
	"dagger": "res://assets/models/hunt/weapons/dagger.gltf",
	"axe_1handed": "res://assets/models/hunt/weapons/axe_1handed.gltf",
	"smokebomb": "res://assets/models/hunt/weapons/smokebomb.gltf",
	"Wooden_Bow": "res://assets/models/hunt/weapons/Wooden_Bow.glb",
	"quiver": "res://assets/models/hunt/weapons/quiver.gltf",
}

static var _scene_cache: Dictionary = {}
static var _outfit_cache: Dictionary = {}
static var _weapon_cache: Dictionary = {}
static var _ual_lib_cache: AnimationLibrary = null
static var _ual_remapped_cache: Dictionary = {}
static var _bow_gold_mat: StandardMaterial3D = null
static var _ring_quad_cache: Dictionary = {}
static var _ring_mat_cache: Dictionary = {}
static var _overlay_mats: Dictionary = {}

var is_lord: bool = true
var enemy_type: String = ""
var model_key: String = "Knight"
var is_elite: bool = false
var is_boss: bool = false
var is_flying: bool = false
var boss_phase2: bool = false
var visual_gear: Dictionary = {}

var anim_state: String = "idle"
var anim_time: float = 0.0
var state_timer: float = 0.0
var facing_angle: float = 0.0
var hp_ratio: float = 1.0
var hit_flash: float = 0.0
var _hit_is_crit: bool = false
var _hit_punch: float = 0.0
var frost_tint: float = 0.0
var burn_tint: float = 0.0
var poison_tint: float = 0.0
var windup_ratio: float = 0.0
var shield_flash: float = 0.0
var stealth_alpha: float = 1.0

var _base_scale: float = 1.0
var _model_yaw_offset: float = 0.0
var _attack_anim_name: String = "1H_Ranged_Shoot"
var _special_anim_name: String = "Spellcast_Shoot"
var _base_overlay_mat: Material = null

var body_pivot: Node3D
var model_root: Node3D
var _anim_player: AnimationPlayer = null
var _skeleton: Skeleton3D = null
var _model_meshes: Array[MeshInstance3D] = []
var _last_overlay_ref: Material = null

var aura_ring: MeshInstance3D
var hp_bar_root: Node3D
var hp_bar_fill: MeshInstance3D
var shield_aura_mesh: MeshInstance3D


static func _get_scene(key: String) -> PackedScene:
	if _scene_cache.has(key):
		return _scene_cache[key] as PackedScene
	var path := str(MODEL_PATHS.get(key, MODEL_PATHS["Lord_LionKnight"]))
	var ps := load(path) as PackedScene
	if ps != null:
		_scene_cache[key] = ps
	return ps


static func _get_outfit_scene(key: String) -> PackedScene:
	if _outfit_cache.has(key):
		return _outfit_cache[key] as PackedScene
	var path := str(OUTFIT_PATHS.get(key, ""))
	if path.is_empty():
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_outfit_cache[key] = ps
	return ps


static func _get_ual_library() -> AnimationLibrary:
	if _ual_lib_cache != null:
		return _ual_lib_cache
	var ps := load(UAL_ANIM_PATH) as PackedScene
	if ps == null:
		return null
	var tmp := ps.instantiate()
	var ap: AnimationPlayer = null
	if tmp is AnimationPlayer:
		ap = tmp as AnimationPlayer
	else:
		var found := tmp.find_children("*", "AnimationPlayer", true, false)
		if not found.is_empty():
			ap = found[0] as AnimationPlayer
	if ap != null:
		var lib := ap.get_animation_library("")
		if lib != null:
			_ual_lib_cache = lib.duplicate() as AnimationLibrary
	tmp.queue_free()
	return _ual_lib_cache


static func _get_weapon_scene(key: String) -> PackedScene:
	if _weapon_cache.has(key):
		return _weapon_cache[key] as PackedScene
	var path := str(WEAPON_PATHS.get(key, ""))
	if path.is_empty():
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_weapon_cache[key] = ps
	return ps


static func _get_overlay_mat(key: String, col: Color, emission_energy: float = 0.0) -> StandardMaterial3D:
	if _overlay_mats.has(key):
		return _overlay_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if emission_energy > 0.0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b, 1.0)
		mat.emission_energy_multiplier = emission_energy
	_overlay_mats[key] = mat
	return mat


func _clear_children() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	body_pivot = null
	model_root = null
	_anim_player = null
	_skeleton = null
	_model_meshes.clear()
	_last_overlay_ref = null
	aura_ring = null
	hp_bar_root = null
	hp_bar_fill = null
	shield_aura_mesh = null


func _add_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _mount_kaykit_model(key: String, base_scl: float, shadow_r: float) -> void:
	_clear_children()
	model_key = key
	_base_scale = base_scl

	var sh_mat := ML.get_unshaded_mat("ground_shadow", Color(0.02, 0.02, 0.04, 0.48), 0.48)
	var sh_mi := _add_part(self, ML.get_cyl("sh_" + str(int(shadow_r * 100)), shadow_r, shadow_r, 0.02, 18), sh_mat, Vector3(0, 0.02, 0))
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.scale = Vector3.ONE * base_scl
	add_child(body_pivot)

	var ps := _get_scene(key)
	if ps != null:
		model_root = ps.instantiate() as Node3D
		model_root.name = "KayKitModel"
		body_pivot.add_child(model_root)
		_collect_model_nodes(model_root)
		_ensure_looping_anims()
		_play_clip("Idle", 0.0, 1.0)
	else:
		model_root = Node3D.new()
		body_pivot.add_child(model_root)


func _collect_model_nodes(n: Node) -> void:
	if n is AnimationPlayer and _anim_player == null:
		_anim_player = n as AnimationPlayer
	elif n is Skeleton3D and _skeleton == null:
		_skeleton = n as Skeleton3D
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		_model_meshes.append(mi)
		var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
		# Mobilde golge yukunu kapat (temas halkasi yeterince derinlik verir), masaustunde boss/Lord golge atar
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (not is_mob and (is_lord or is_boss or is_elite)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_collect_model_nodes(ch)


func _attach_weapon_to_bone(bone_name: String, weapon_key: String, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, pos_offset: Vector3 = Vector3.ZERO, override_mat: Material = null) -> void:
	if _skeleton == null or weapon_key.is_empty():
		return
	var bone_idx := _skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return
	var ps := _get_weapon_scene(weapon_key)
	if ps == null:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "WeaponAttach_" + bone_name.replace(".", "_") + "_" + weapon_key
	ba.bone_name = bone_name
	_skeleton.add_child(ba)
	var w_inst := ps.instantiate() as Node3D
	w_inst.position = pos_offset
	w_inst.rotation_degrees = rot_deg
	w_inst.scale = scl
	ba.add_child(w_inst)
	if override_mat != null:
		_apply_override_recursive(w_inst, override_mat)
	_collect_model_nodes(w_inst)


func _attach_weapon_any_bone(bone_candidates: Array, weapon_key: String, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, pos_offset: Vector3 = Vector3.ZERO, override_mat: Material = null) -> void:
	if _skeleton == null:
		return
	for b_raw in bone_candidates:
		var bname := str(b_raw)
		if _skeleton.find_bone(bname) >= 0:
			_attach_weapon_to_bone(bname, weapon_key, rot_deg, scl, pos_offset, override_mat)
			return


func _attach_outfit(outfit_key: String) -> void:
	if _skeleton == null or outfit_key.is_empty():
		return
	var ps := _get_outfit_scene(outfit_key)
	if ps == null:
		return
	var tmp := ps.instantiate()
	var meshes := tmp.find_children("*", "MeshInstance3D", true, false)
	for m_raw in meshes:
		var mi := m_raw as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var dup := MeshInstance3D.new()
		dup.name = "Outfit_" + mi.name
		dup.mesh = mi.mesh
		dup.skeleton = NodePath("..")
		var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
		dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (not is_mob and (is_lord or is_boss or is_elite)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skeleton.add_child(dup)
		_model_meshes.append(dup)
	tmp.queue_free()


func _bind_ual_animations() -> void:
	if _skeleton == null or model_root == null:
		return
	var base_lib := _get_ual_library()
	if base_lib == null:
		return
	var skel_parent: Node = _skeleton.get_parent()
	if skel_parent == null:
		skel_parent = model_root
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "UALAnimPlayer"
		skel_parent.add_child(_anim_player)
	_anim_player.root_node = _anim_player.get_path_to(skel_parent)
	var skel_name := str(_skeleton.name)
	var remapped: AnimationLibrary = _ual_remapped_cache.get(skel_name, null) as AnimationLibrary
	if remapped == null:
		remapped = AnimationLibrary.new()
		var needed := {
			"Idle": true,
			"Idle_Loop": true,
			"Jog_Fwd": true,
			"Jog_Fwd_Loop": true,
			"Walk": true,
			"Walk_Loop": true,
			"Sprint": true,
			"Sprint_Loop": true,
			"Sword_Idle": true,
			"Sword_Attack": true,
			"Spell_Simple_Shoot": true,
			"Hit_Chest": true,
			"Death01": true,
			"Jump_Start": true,
			"Punch_Jab": true,
		}
		for anim_name in base_lib.get_animation_list():
			if not needed.has(str(anim_name)):
				continue
			var src_anim := base_lib.get_animation(anim_name)
			if src_anim == null:
				continue
			var dst_anim := src_anim.duplicate() as Animation
			for t_i in range(dst_anim.get_track_count()):
				var tp := str(dst_anim.track_get_path(t_i))
				var colon := tp.find(":")
				if colon >= 0:
					var bone_sub := tp.substr(colon + 1)
					dst_anim.track_set_path(t_i, NodePath(skel_name + ":" + bone_sub))
			remapped.add_animation(anim_name, dst_anim)
		_ual_remapped_cache[skel_name] = remapped
	if _anim_player.has_animation_library(""):
		_anim_player.remove_animation_library("")
	_anim_player.add_animation_library("", remapped)
	_ensure_looping_anims()


func _apply_override_recursive(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for ch in n.get_children():
		_apply_override_recursive(ch, mat)


func _make_ring_quad(radius: float, col: Color) -> MeshInstance3D:
	var r_key := "%d" % int(round(radius * 100.0))
	var qm: QuadMesh = _ring_quad_cache.get(r_key, null) as QuadMesh
	if qm == null:
		qm = QuadMesh.new()
		qm.size = Vector2(radius * 2.0, radius * 2.0)
		_ring_quad_cache[r_key] = qm
	var m_key := col.to_html(true)
	var mat: StandardMaterial3D = _ring_mat_cache.get(m_key, null) as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_texture = TexGroundRing
		mat.albedo_color = col
		_ring_mat_cache[m_key] = mat
	var mi := _add_part(self, qm, mat, Vector3(0, 0.035, 0), Vector3(-90.0, 0.0, 0.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ensure_looping_anims() -> void:
	if _anim_player == null:
		return
	for aname in _anim_player.get_animation_list():
		var low := str(aname).to_lower()
		if "idle" in low or "run" in low or "walk" in low or "jog" in low or "sprint" in low or "gallop" in low or "flying" in low:
			var anim := _anim_player.get_animation(aname)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR


func _set_mesh_visibility(allowed_names: Array, toggle_pool: Array) -> void:
	for mi in _model_meshes:
		if mi.name in toggle_pool:
			mi.visible = (mi.name in allowed_names)


func _pick_first_anim(candidates: Array) -> String:
	if _anim_player == null:
		return ""
	for c_raw in candidates:
		var c := str(c_raw)
		if _anim_player.has_animation(c):
			return c
	var all_anims := _anim_player.get_animation_list()
	for c_raw in candidates:
		var c_low := str(c_raw).to_lower()
		for aname in all_anims:
			var a_str := str(aname)
			var a_low := a_str.to_lower()
			if a_low.ends_with("|" + c_low) or a_low == c_low:
				return a_str
	for c_raw in candidates:
		var c_low2 := str(c_raw).to_lower()
		for aname in all_anims:
			if c_low2 in str(aname).to_lower():
				return str(aname)
	return ""


func _play_clip(clip_name: String, blend: float = 0.10, speed: float = 1.0) -> void:
	if _anim_player == null or clip_name.is_empty():
		return
	if not _anim_player.has_animation(clip_name):
		return
	if _anim_player.current_animation == clip_name and _anim_player.is_playing() and absf(_anim_player.speed_scale - speed) < 0.05:
		return
	_anim_player.play(clip_name, blend, speed)


func configure_lord(gear: Dictionary) -> void:
	is_lord = true
	enemy_type = ""
	is_elite = false
	is_boss = false
	is_flying = false
	_model_yaw_offset = 0.0
	_base_overlay_mat = null
	visual_gear = gear.duplicate(true)
	_mount_kaykit_model("Lord_LionKnight", 1.16, 0.56)

	var sw_inf: Dictionary = gear.get("sword", {}) as Dictionary
	var has_sword := bool(sw_inf.get("equipped", false))
	var acc_cnt: int = int(gear.get("accessories_count", 0))

	# Sırtına gerçek ok sadağı (quiver) ve sol eline altın dokulu Yay (Wooden_Bow) tak
	_attach_weapon_any_bone(["Chest", "spine_03", "chest"], "quiver", Vector3(10.0, 180.0, -22.0), Vector3(0.64, 0.64, 0.64), Vector3(0.08, 0.14, -0.32))
	if _bow_gold_mat == null:
		_bow_gold_mat = StandardMaterial3D.new()
		_bow_gold_mat.albedo_color = Color(0.98, 0.74, 0.24)
		_bow_gold_mat.metallic = 0.65
		_bow_gold_mat.roughness = 0.30
		_bow_gold_mat.emission_enabled = true
		_bow_gold_mat.emission = Color(0.85, 0.52, 0.10)
		_bow_gold_mat.emission_energy_multiplier = 0.45
	_attach_weapon_any_bone(["Hand.L", "hand_l", "handslot.l"], "Wooden_Bow", Vector3(-15.0, 110.0, -18.0), Vector3(0.62, 0.62, 0.62), Vector3(0.10, 0.02, 0.12), _bow_gold_mat)

	# Kahraman zemin enerji halkası
	var ring_col := Color(0.84, 0.52, 1.0, 0.90) if (has_sword and str(sw_inf.get("rarity", "")) == "rare") else (Color(0.32, 0.96, 0.64, 0.88) if acc_cnt > 0 else Color(0.34, 0.88, 1.0, 0.88))
	aura_ring = _make_ring_quad(0.95, ring_col)

	shield_aura_mesh = _make_ring_quad(1.12, Color(0.45, 0.92, 1.0, 0.85))
	shield_aura_mesh.position.y = 0.12
	shield_aura_mesh.visible = false

	_attack_anim_name = _pick_first_anim(["Attack", "Sword_Attack"])
	_special_anim_name = _pick_first_anim(["Special", "Attack"])
	set_anim("idle", true)


func configure_enemy(etype: String, elite: bool = false, boss: bool = false) -> void:
	is_lord = false
	enemy_type = etype
	is_elite = elite
	is_boss = boss
	is_flying = etype in ["crypt_wraith", "laser_wraith", "void_bat", "crimson_drake", "void_drake", "boss_inferno_lord", "boss_dark_emperor", "dark_knight"]

	var cfg := _resolve_enemy_visual(etype, elite, boss)
	var mkey: String = str(cfg.get("model", "Puglin"))
	var scl: float = float(cfg.get("scale", 0.95))
	_model_yaw_offset = float(cfg.get("yaw_offset", 0.0))
	var sh_r: float = 0.95 if boss else (0.72 if scl >= 1.08 else 0.48)
	_base_overlay_mat = cfg.get("overlay", null) as Material
	_mount_kaykit_model(mkey, scl, sh_r)

	var outfit_key := str(cfg.get("outfit", ""))
	if not outfit_key.is_empty():
		_attach_outfit(outfit_key)

	if bool(cfg.get("use_ual", false)):
		_bind_ual_animations()

	var r_weap := str(cfg.get("r_weapon", ""))
	var l_weap := str(cfg.get("l_weapon", ""))
	if not r_weap.is_empty():
		_attach_weapon_any_bone(["Hand.R", "hand_r", "handslot.r"], r_weap, Vector3(90.0, 0.0, 0.0) if r_weap == "Skeleton_Crossbow" else Vector3.ZERO, Vector3(0.55, 0.55, 0.55))
	if not l_weap.is_empty():
		_attach_weapon_any_bone(["Hand.L", "hand_l", "handslot.l"], l_weap, Vector3(0.0, 90.0, 0.0) if ("Shield" in l_weap or "Bow" in l_weap) else Vector3.ZERO, Vector3(0.55, 0.55, 0.55))

	_attack_anim_name = _pick_first_anim(cfg.get("attack_anims", ["Attack", "Sword_Attack", "Punch_Cross", "Spell_Simple_Shoot", "Dragon_Attack"]))
	_special_anim_name = _pick_first_anim(cfg.get("special_anims", ["Special", "Spell_Simple_Shoot", "Sword_Attack", "Dragon_Attack2"]))

	if boss or elite:
		var rc: Color = cfg.get("ring_color", Color(1.0, 0.24, 0.22, 0.88) if boss else Color(1.0, 0.72, 0.22, 0.80))
		aura_ring = _make_ring_quad(sh_r * 1.45, rc)

	if etype == "armored_guard" or etype == "boss_iron_bastion":
		shield_aura_mesh = _make_ring_quad(1.1, Color(0.45, 0.92, 1.0, 0.82))
		shield_aura_mesh.visible = false

	_apply_current_overlay()
	set_anim("idle", true)


func _resolve_enemy_visual(etype: String, elite: bool, boss: bool) -> Dictionary:
	match etype:
		"goblin_raider":
			return {"model": "Puglin", "scale": 0.92, "use_ual": true, "attack_anims": ["Punch_Cross", "Punch_Jab", "Sword_Attack"]}
		"skeleton_warrior":
			return {"model": "Orc_Male", "outfit": "Male_Ranger", "scale": 0.96, "use_ual": true, "r_weapon": "Skeleton_Blade", "attack_anims": ["Sword_Attack", "Punch_Cross"]}
		"armored_knight":
			return {"model": "Orc_Male", "outfit": "Male_Ranger", "scale": 1.04, "use_ual": true, "r_weapon": "Skeleton_Blade", "l_weapon": "Skeleton_Shield_Large_A", "attack_anims": ["Sword_Attack"]}
		"armored_guard":
			return {"model": "Boss_VikingWarlord", "scale": 1.02, "attack_anims": ["Attack", "Special"]}
		"barbarian_berserker":
			return {"model": "Orc_Male", "outfit": "Male_Peasant", "scale": 1.08, "use_ual": true, "r_weapon": "axe_1handed", "attack_anims": ["Sword_Attack", "Punch_Cross"]}
		"wolf":
			return {"model": "Wolf", "scale": 0.48, "attack_anims": ["Attack", "Gallop"]}
		"goblin_archer":
			return {"model": "Elf_Female", "outfit": "Female_Peasant", "scale": 0.94, "use_ual": true, "l_weapon": "Wooden_Bow", "attack_anims": ["Pistol_Shoot", "Spell_Simple_Shoot"]}
		"skeleton_spearman":
			return {"model": "Elf_Female", "outfit": "Female_Peasant", "scale": 0.96, "use_ual": true, "r_weapon": "Skeleton_Crossbow", "attack_anims": ["Pistol_Shoot", "Sword_Attack"]}
		"bomber_goblin":
			return {"model": "Puglin", "scale": 0.94, "use_ual": true, "r_weapon": "smokebomb", "attack_anims": ["Punch_Jab", "Punch_Cross"]}
		"dark_mage":
			return {"model": "Boss_ArcaneWizard", "scale": 0.94, "attack_anims": ["Attack", "Special"]}
		"necromancer":
			return {"model": "Boss_ArcaneWizard", "scale": 0.98, "attack_anims": ["Special", "Attack"]}
		"flame_mage":
			return {"model": "Imp", "scale": 0.98, "use_ual": true, "attack_anims": ["Spell_Simple_Shoot", "Punch_Cross"]}
		"troll":
			return {"model": "Orc_Male", "outfit": "Male_Peasant", "scale": 1.24, "use_ual": true, "r_weapon": "axe_1handed", "attack_anims": ["Sword_Attack", "Punch_Cross"]}
		"shadow_assassin":
			return {"model": "Elf_Female", "outfit": "Female_Peasant", "scale": 0.96, "use_ual": true, "r_weapon": "dagger", "l_weapon": "dagger", "attack_anims": ["Sword_Attack", "Punch_Jab"]}
		"bone_splitter":
			return {"model": "Spider", "scale": 0.56, "attack_anims": ["Attack"]}
		"mini_skeleton":
			return {"model": "Snake_Angry", "scale": 0.42, "attack_anims": ["Attack"]}
		"crypt_wraith":
			return {"model": "Bat", "scale": 0.46, "attack_anims": ["Attack", "Flying"]}
		"laser_wraith":
			return {"model": "Imp", "scale": 1.00, "use_ual": true, "attack_anims": ["Spell_Simple_Shoot", "Punch_Cross"]}
		"scythe_mage":
			return {"model": "Snake_Angry", "scale": 0.52, "attack_anims": ["Attack"]}
		"frost_bomber":
			return {"model": "Imp", "scale": 0.92, "use_ual": true, "r_weapon": "smokebomb", "overlay": _get_overlay_mat("tint_ice", Color(0.32, 0.84, 1.0, 0.22), 0.22), "attack_anims": ["Spell_Simple_Shoot", "Punch_Jab"]}
		# --- 8 Chapter-Themed Distinct Monsters ---
		"venom_viper":
			return {"model": "Snake_Angry", "scale": 0.54, "overlay": _get_overlay_mat("tint_venom", Color(0.24, 0.92, 0.34, 0.24), 0.24), "attack_anims": ["Attack"], "ring_color": Color(0.32, 0.96, 0.38, 0.78)}
		"plague_spider":
			return {"model": "Spider", "scale": 0.62, "overlay": _get_overlay_mat("tint_plague", Color(0.40, 0.88, 0.22, 0.24), 0.22), "attack_anims": ["Attack"], "ring_color": Color(0.52, 0.94, 0.28, 0.78)}
		"crystal_golem":
			return {"model": "Boss_VikingWarlord", "scale": 1.18, "overlay": _get_overlay_mat("tint_crystal", Color(0.28, 0.84, 1.0, 0.25), 0.26), "attack_anims": ["Attack", "Special"], "ring_color": Color(0.36, 0.90, 1.0, 0.88)}
		"void_bat":
			return {"model": "Bat", "scale": 0.52, "overlay": _get_overlay_mat("tint_void", Color(0.64, 0.24, 1.0, 0.25), 0.25), "attack_anims": ["Attack", "Flying"], "ring_color": Color(0.74, 0.36, 1.0, 0.78)}
		"crimson_drake":
			return {"model": "Dragon", "scale": 0.44, "overlay": _get_overlay_mat("tint_crimson", Color(1.0, 0.28, 0.14, 0.22), 0.24), "attack_anims": ["Dragon_Attack", "Dragon_Attack2"], "ring_color": Color(1.0, 0.40, 0.18, 0.86)}
		"frost_wolf":
			return {"model": "Wolf", "scale": 0.54, "overlay": _get_overlay_mat("tint_frost", Color(0.34, 0.86, 1.0, 0.24), 0.24), "attack_anims": ["Attack", "Gallop"], "ring_color": Color(0.46, 0.92, 1.0, 0.80)}
		"ice_spider":
			return {"model": "Spider", "scale": 0.54, "overlay": _get_overlay_mat("tint_frost", Color(0.34, 0.86, 1.0, 0.24), 0.24), "attack_anims": ["Attack"], "ring_color": Color(0.52, 0.94, 1.0, 0.78)}
		"void_drake":
			return {"model": "Dragon", "scale": 0.48, "overlay": _get_overlay_mat("tint_void_drake", Color(0.62, 0.24, 1.0, 0.26), 0.28), "attack_anims": ["Dragon_Attack", "Dragon_Attack2"], "ring_color": Color(0.76, 0.34, 1.0, 0.90)}
		# --- 10 Chapter Bosses + Legacy dark_knight ---
		"boss_skeleton_commander":
			return {"model": "Boss_VikingWarlord", "scale": 1.32, "attack_anims": ["Attack", "Special"], "ring_color": Color(1.0, 0.60, 0.22, 0.90)}
		"boss_bone_broodlord":
			return {"model": "Orc_Male", "outfit": "Male_Ranger", "scale": 1.36, "use_ual": true, "r_weapon": "axe_1handed", "attack_anims": ["Sword_Attack", "Punch_Cross"], "ring_color": Color(0.34, 0.96, 0.48, 0.90)}
		"boss_crimson_warchief":
			return {"model": "Imp", "scale": 1.34, "use_ual": true, "attack_anims": ["Punch_Cross", "Spell_Simple_Shoot"], "ring_color": Color(1.0, 0.28, 0.24, 0.92)}
		"boss_scythe_archmage":
			return {"model": "Boss_ArcaneWizard", "scale": 1.30, "attack_anims": ["Attack", "Special"], "ring_color": Color(0.42, 0.88, 1.0, 0.90)}
		"boss_iron_bastion":
			return {"model": "Boss_VikingWarlord", "scale": 1.38, "attack_anims": ["Attack", "Special"], "ring_color": Color(0.98, 0.82, 0.34, 0.90)}
		"boss_dread_necromancer":
			return {"model": "Boss_ArcaneWizard", "scale": 1.34, "attack_anims": ["Special", "Attack"], "ring_color": Color(0.32, 0.96, 0.62, 0.90)}
		"boss_shadow_sovereign":
			return {"model": "Elf_Female", "outfit": "Female_Peasant", "scale": 1.28, "use_ual": true, "r_weapon": "Skeleton_Blade", "attack_anims": ["Sword_Attack", "Spell_Simple_Shoot"], "ring_color": Color(0.74, 0.38, 1.0, 0.92)}
		"boss_inferno_lord":
			return {"model": "Dragon", "scale": 0.68, "attack_anims": ["Dragon_Attack", "Dragon_Attack2"], "ring_color": Color(1.0, 0.44, 0.18, 0.94)}
		"boss_frost_knight":
			return {"model": "Boss_VikingWarlord", "scale": 1.36, "attack_anims": ["Attack", "Special"], "ring_color": Color(0.45, 0.92, 1.0, 0.94)}
		"boss_dark_emperor", "dark_knight":
			return {"model": "Dragon", "scale": 0.72, "attack_anims": ["Dragon_Attack", "Dragon_Attack2"], "ring_color": Color(1.0, 0.24, 0.32, 0.96)}
		_:
			return {"model": "Puglin", "scale": 1.08 if elite else (1.30 if boss else 0.92), "use_ual": true, "attack_anims": ["Punch_Cross", "Sword_Attack"]}


func trigger_hit_flash(is_crit: bool = false) -> void:
	hit_flash = 0.13
	_hit_is_crit = is_crit
	_hit_punch = 0.14 if is_crit else 0.09
	_apply_current_overlay()


func _apply_current_overlay() -> void:
	var target_mat: Material = _base_overlay_mat
	if hit_flash > 0.0:
		if _hit_is_crit:
			target_mat = _get_overlay_mat("hit_crit", Color(1.0, 0.86, 0.32, 0.92), 2.4)
		else:
			target_mat = _get_overlay_mat("hit_white", Color(1.0, 1.0, 1.0, 0.88), 2.0)
	elif burn_tint > 0.0:
		target_mat = _get_overlay_mat("st_burn", Color(1.0, 0.42, 0.14, 0.46), 0.9)
	elif frost_tint > 0.0:
		target_mat = _get_overlay_mat("st_frost", Color(0.42, 0.88, 1.0, 0.46), 0.8)
	elif poison_tint > 0.0:
		target_mat = _get_overlay_mat("st_poison", Color(0.40, 0.95, 0.38, 0.46), 0.7)

	if target_mat == _last_overlay_ref:
		return
	_last_overlay_ref = target_mat
	for mi in _model_meshes:
		if is_instance_valid(mi):
			mi.material_overlay = target_mat


func get_anim_player() -> AnimationPlayer:
	return _anim_player


func set_anim(state_name: String, force_reset: bool = false) -> void:
	if anim_state == state_name and not force_reset:
		return
	anim_state = state_name
	state_timer = 0.0
	if _anim_player == null:
		return
	match state_name:
		"walk":
			var w := _pick_first_anim(["Run", "Jog_Fwd", "Jog_Fwd_Loop", "Running_A", "Dragon_Flying", "Gallop", "Walking_A", "Walk", "Fast_Flying"])
			_play_clip(w, 0.08, 1.15 if not is_boss else 0.95)
		"attack":
			if force_reset:
				_anim_player.stop()
			_play_clip(_attack_anim_name, 0.05, 1.65 if is_lord else 1.35)
		"special":
			if force_reset:
				_anim_player.stop()
			_play_clip(_special_anim_name, 0.06, 1.25)
		"hit":
			if force_reset:
				_anim_player.stop()
			var h := _pick_first_anim(["Hit", "Hit_Chest", "Hit_A", "Hit_B", "Dragon_Hit", "HitReact"])
			_play_clip(h, 0.04, 1.45)
		"death":
			_play_clip(_pick_first_anim(["Death", "Death01", "Death_A", "Dragon_Death"]), 0.06, 1.25)
		"victory":
			_play_clip(_pick_first_anim(["Special", "Idle", "Idle_Loop", "Cheer"]), 0.10, 1.0)
		_:
			_play_clip(_pick_first_anim(["Idle", "Idle_Loop", "Sword_Idle", "Dragon_Flying", "Flying_Idle"]), 0.10, 1.0)


func step(delta: float) -> void:
	anim_time += delta
	state_timer += delta
	hit_flash = maxf(0.0, hit_flash - delta)
	_hit_punch = maxf(0.0, _hit_punch - delta * 1.1)
	frost_tint = maxf(0.0, frost_tint - delta * 3.0)
	burn_tint = maxf(0.0, burn_tint - delta * 3.0)
	poison_tint = maxf(0.0, poison_tint - delta * 3.0)
	shield_flash = maxf(0.0, shield_flash - delta * 3.5)

	_apply_current_overlay()

	if (anim_state == "attack" or anim_state == "special" or anim_state == "hit") and state_timer >= 0.34:
		set_anim("idle", false)

	if hp_bar_root != null:
		hp_bar_root.visible = (hp_ratio < 0.999 and hp_ratio > 0.0)
		if hp_bar_fill != null:
			var clamped := clampf(hp_ratio, 0.0, 1.0)
			hp_bar_fill.scale.x = maxf(0.02, clamped)
			hp_bar_fill.position.x = -0.445 * (1.0 - clamped)

	if shield_aura_mesh != null:
		shield_aura_mesh.visible = shield_flash > 0.05

	if body_pivot == null:
		return

	body_pivot.rotation.y = facing_angle + _model_yaw_offset
	body_pivot.visible = stealth_alpha > 0.30 or int(anim_time * 16.0) % 2 == 0
	body_pivot.scale = Vector3.ONE * (_base_scale * (1.0 + _hit_punch))

	if is_flying and anim_state != "death":
		body_pivot.position.y = 0.62 + sin(anim_time * 4.2) * 0.16
	else:
		body_pivot.position.y = 0.0
