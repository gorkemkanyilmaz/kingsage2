extends Node3D
## HuntRig3D — Gerçek KayKit CC0 3D animasyonlu karakter modelleri (.glb),
## Lord'un kuşanılmış ekipman parçalarını gerçek zamanlı yansıtan zırh/silah/kalkan seçimi,
## 20 düşman + 10 Bölüm Boss'u varyasyonları, gerçek vuruş parlaması (material_overlay) ve animasyon makinesi.

const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

const MODEL_PATHS := {
	"Knight": "res://assets/models/hunt/chars/Knight.glb",
	"Barbarian": "res://assets/models/hunt/chars/Barbarian.glb",
	"Mage": "res://assets/models/hunt/chars/Mage.glb",
	"Rogue": "res://assets/models/hunt/chars/Rogue.glb",
	"Rogue_Hooded": "res://assets/models/hunt/chars/Rogue_Hooded.glb",
	"Skeleton_Warrior": "res://assets/models/hunt/chars/Skeleton_Warrior.glb",
	"Skeleton_Minion": "res://assets/models/hunt/chars/Skeleton_Minion.glb",
	"Skeleton_Rogue": "res://assets/models/hunt/chars/Skeleton_Rogue.glb",
	"Skeleton_Mage": "res://assets/models/hunt/chars/Skeleton_Mage.glb",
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
}

static var _scene_cache: Dictionary = {}
static var _weapon_cache: Dictionary = {}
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
	var path := str(MODEL_PATHS.get(key, MODEL_PATHS["Knight"]))
	var ps := load(path) as PackedScene
	if ps != null:
		_scene_cache[key] = ps
	return ps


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
		# Mobilde golge yükünü makul tut (boss ve Lord gölge atar, küçük minyonlar opsiyonel)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_lord or is_boss or is_elite) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_collect_model_nodes(ch)


func _attach_weapon_to_bone(bone_name: String, weapon_key: String, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	if _skeleton == null or weapon_key.is_empty():
		return
	var bone_idx := _skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return
	var ps := _get_weapon_scene(weapon_key)
	if ps == null:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "WeaponAttach_" + bone_name + "_" + weapon_key
	ba.bone_name = bone_name
	_skeleton.add_child(ba)
	var w_inst := ps.instantiate() as Node3D
	w_inst.rotation_degrees = rot_deg
	w_inst.scale = scl
	ba.add_child(w_inst)
	_collect_model_nodes(w_inst)


func _ensure_looping_anims() -> void:
	if _anim_player == null:
		return
	for clip in ["Idle", "Idle_B", "Idle_Combat", "Running_A", "Running_B", "Walking_A", "Walking_B"]:
		if _anim_player.has_animation(clip):
			var anim := _anim_player.get_animation(clip)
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
	_base_overlay_mat = null
	visual_gear = gear.duplicate(true)
	_mount_kaykit_model("Knight", 0.96, 0.50)

	var sw_inf: Dictionary = gear.get("sword", {}) as Dictionary
	var sh_inf: Dictionary = gear.get("shield", {}) as Dictionary
	var hm_inf: Dictionary = gear.get("helmet", {}) as Dictionary
	var ch_inf: Dictionary = gear.get("chest", {}) as Dictionary
	var acc_cnt: int = int(gear.get("accessories_count", 0))

	var has_sword := bool(sw_inf.get("equipped", false))
	var has_shield := bool(sh_inf.get("equipped", false))
	var has_helm := bool(hm_inf.get("equipped", false))
	var has_chest := bool(ch_inf.get("equipped", false))

	var knight_toggles: Array[String] = [
		"1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield",
		"1H_Sword", "2H_Sword", "Knight_Helmet", "Knight_Cape",
	]
	var keep: Array[String] = []
	if has_helm:
		keep.append("Knight_Helmet")
	if has_chest:
		keep.append("Knight_Cape")
	if has_sword:
		var sw_rar := str(sw_inf.get("rarity", "common"))
		var sw_plus := int(sw_inf.get("plus", 0))
		if sw_rar == "rare" or sw_plus >= 5:
			keep.append("2H_Sword")
		else:
			keep.append("1H_Sword")
	if has_shield:
		var sh_rar := str(sh_inf.get("rarity", "common"))
		if sh_rar == "rare":
			keep.append("Spike_Shield")
		elif sh_rar == "uncommon":
			keep.append("Badge_Shield")
		else:
			keep.append("Round_Shield")
	_set_mesh_visibility(keep, knight_toggles)

	# Takılı ekipman nadirliği alt rün halkası ile hafifçe parlasın
	if acc_cnt > 0 or (has_sword and str(sw_inf.get("rarity", "common")) == "rare"):
		var aura_col := Color(0.84, 0.52, 1.0, 0.45) if (has_sword and str(sw_inf.get("rarity", "")) == "rare") else Color(0.32, 0.88, 1.0, 0.40)
		aura_ring = _add_part(self, ML.get_torus("lord_rar_ring", 0.46, 0.54), ML.get_unshaded_mat("lord_rar_rm", aura_col, 0.45), Vector3(0, 0.04, 0))
		aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh_ring_m := ML.get_unshaded_mat("shield_flash_ring", Color(0.42, 0.88, 1.0, 0.72), 0.72)
	shield_aura_mesh = _add_part(body_pivot, ML.get_torus("lord_sh_aura", 0.62, 0.70), sh_ring_m, Vector3(0, 0.90, 0))
	shield_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_aura_mesh.visible = false

	_attack_anim_name = _pick_first_anim(["1H_Ranged_Shoot", "Throw", "1H_Melee_Attack_Slice_Diagonal"])
	_special_anim_name = _pick_first_anim(["Spellcast_Shoot", "Cheer"])
	set_anim("idle", true)


func configure_enemy(etype: String, elite: bool = false, boss: bool = false) -> void:
	is_lord = false
	enemy_type = etype
	is_elite = elite
	is_boss = boss
	is_flying = etype in ["crypt_wraith", "laser_wraith"]

	var cfg := _resolve_enemy_visual(etype, elite, boss)
	var mkey: String = str(cfg.get("model", "Skeleton_Warrior"))
	var scl: float = float(cfg.get("scale", 0.90))
	var sh_r: float = 0.88 if boss else (0.64 if scl >= 1.25 else 0.44)
	_base_overlay_mat = cfg.get("overlay", null) as Material
	_mount_kaykit_model(mkey, scl, sh_r)

	var keep: Array = cfg.get("keep_meshes", []) as Array
	var pool: Array = cfg.get("pool_meshes", []) as Array
	if not pool.is_empty():
		_set_mesh_visibility(keep, pool)

	var r_weap := str(cfg.get("r_weapon", ""))
	var l_weap := str(cfg.get("l_weapon", ""))
	if not r_weap.is_empty():
		_attach_weapon_to_bone("handslot.r", r_weap, Vector3(90.0, 0.0, 0.0) if r_weap == "Skeleton_Crossbow" else Vector3.ZERO)
	if not l_weap.is_empty():
		_attach_weapon_to_bone("handslot.l", l_weap, Vector3(0.0, 90.0, 0.0) if "Shield" in l_weap else Vector3.ZERO)

	_attack_anim_name = _pick_first_anim(cfg.get("attack_anims", ["1H_Melee_Attack_Slice_Diagonal", "Throw"]))
	_special_anim_name = _pick_first_anim(cfg.get("special_anims", ["Spellcast_Shoot", "Taunt", "Cheer"]))

	if not boss:
		hp_bar_root = Node3D.new()
		hp_bar_root.position = Vector3(0, (2.35 if is_flying else 2.05) * scl, 0)
		hp_bar_root.visible = false
		add_child(hp_bar_root)
		_add_part(hp_bar_root, ML.get_box("hp_bg", Vector3(0.95, 0.11, 0.04)), ML.get_unshaded_mat("hp_bg_m", Color(0.06, 0.05, 0.08, 0.9), 0.9), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hp_bar_fill = _add_part(hp_bar_root, ML.get_box("hp_fill", Vector3(0.89, 0.08, 0.06)), ML.get_unshaded_mat("hp_fill_m" + str(elite), Color(0.95, 0.24, 0.22) if not elite else Color(1.0, 0.68, 0.16)), Vector3(0, 0, 0.01))
		hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if boss or elite:
		var rc: Color = cfg.get("ring_color", Color(0.95, 0.22, 0.24, 0.82) if boss else Color(1.0, 0.72, 0.22, 0.78))
		aura_ring = _add_part(self, ML.get_torus("el_ring_" + etype, sh_r * 0.96, sh_r * 1.10), ML.get_unshaded_mat("el_rm_" + etype + str(boss), rc, 0.78), Vector3(0, 0.04, 0))
		aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if etype == "armored_guard" or etype == "boss_iron_bastion":
		var s_ring := ML.get_unshaded_mat("ag_sh_flash", Color(0.45, 0.92, 1.0, 0.8), 0.8)
		shield_aura_mesh = _add_part(body_pivot, ML.get_torus("ag_fl_r", 0.72, 0.80), s_ring, Vector3(0, 0.95, 0.18))
		shield_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shield_aura_mesh.visible = false

	_apply_current_overlay()
	set_anim("idle", true)


func _resolve_enemy_visual(etype: String, elite: bool, boss: bool) -> Dictionary:
	var rogue_pool: Array[String] = ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable", "Rogue_Cape"]
	var barb_pool: Array[String] = ["1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug", "Barbarian_Hat", "Barbarian_Cape"]
	var mage_pool: Array[String] = ["Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff", "Mage_Hat", "Mage_Cape"]
	var knight_pool: Array[String] = ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "1H_Sword", "2H_Sword", "Knight_Helmet", "Knight_Cape"]

	match etype:
		"goblin_raider":
			return {"model": "Skeleton_Rogue", "scale": 0.78, "r_weapon": "Skeleton_Blade", "l_weapon": "dagger", "overlay": _get_overlay_mat("tint_gob", Color(0.24, 0.78, 0.22, 0.22)), "attack_anims": ["Dualwield_Melee_Attack_Chop", "1H_Melee_Attack_Chop"]}
		"skeleton_warrior":
			return {"model": "Skeleton_Warrior", "scale": 0.88, "r_weapon": "Skeleton_Blade", "l_weapon": "Skeleton_Shield_Large_A", "attack_anims": ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Chop"]}
		"armored_knight":
			return {"model": "Knight", "scale": 0.98, "pool_meshes": knight_pool, "keep_meshes": ["1H_Sword", "Rectangle_Shield", "Knight_Helmet"] as Array[String], "overlay": _get_overlay_mat("tint_darkstl", Color(0.18, 0.22, 0.30, 0.26)), "attack_anims": ["1H_Melee_Attack_Slice_Diagonal"]}
		"armored_guard":
			return {"model": "Knight", "scale": 1.06, "pool_meshes": knight_pool, "keep_meshes": ["1H_Sword", "Spike_Shield", "Knight_Helmet", "Knight_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_guard", Color(0.22, 0.56, 0.88, 0.26)), "attack_anims": ["1H_Melee_Attack_Chop"]}
		"barbarian_berserker":
			return {"model": "Barbarian", "scale": 0.96, "pool_meshes": barb_pool, "keep_meshes": ["1H_Axe", "1H_Axe_Offhand", "Barbarian_Cape"] as Array[String], "attack_anims": ["Dualwield_Melee_Attack_Chop", "2H_Melee_Attack_Spin"]}
		"wolf":
			return {"model": "Skeleton_Minion", "scale": 0.74, "r_weapon": "dagger", "overlay": _get_overlay_mat("tint_wolf", Color(0.45, 0.48, 0.55, 0.28)), "attack_anims": ["Unarmed_Melee_Attack_Punch_A", "1H_Melee_Attack_Jump_Chop"]}
		"goblin_archer":
			return {"model": "Rogue", "scale": 0.80, "pool_meshes": rogue_pool, "keep_meshes": ["2H_Crossbow"] as Array[String], "overlay": _get_overlay_mat("tint_goba", Color(0.22, 0.72, 0.24, 0.22)), "attack_anims": ["2H_Ranged_Shoot"]}
		"skeleton_spearman":
			return {"model": "Skeleton_Rogue", "scale": 0.88, "r_weapon": "Skeleton_Crossbow", "attack_anims": ["2H_Ranged_Shoot", "1H_Ranged_Shoot"]}
		"bomber_goblin":
			return {"model": "Rogue", "scale": 0.82, "pool_meshes": rogue_pool, "keep_meshes": ["Throwable", "Rogue_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_bomb", Color(0.95, 0.40, 0.14, 0.22)), "attack_anims": ["Throw"]}
		"dark_mage":
			return {"model": "Mage", "scale": 0.88, "pool_meshes": mage_pool, "keep_meshes": ["2H_Staff", "Mage_Hat", "Mage_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_dm", Color(0.54, 0.20, 0.88, 0.28)), "attack_anims": ["Spellcast_Shoot"]}
		"necromancer":
			return {"model": "Skeleton_Mage", "scale": 0.92, "r_weapon": "Skeleton_Staff", "overlay": _get_overlay_mat("tint_nec", Color(0.18, 0.82, 0.45, 0.24)), "attack_anims": ["Spellcast_Summon", "Spellcast_Shoot"]}
		"flame_mage":
			return {"model": "Mage", "scale": 0.90, "pool_meshes": mage_pool, "keep_meshes": ["1H_Wand", "Spellbook_open", "Mage_Hat", "Mage_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_fire", Color(1.0, 0.36, 0.12, 0.28)), "attack_anims": ["Spellcast_Shoot"]}
		"troll":
			return {"model": "Barbarian", "scale": 1.24, "pool_meshes": barb_pool, "keep_meshes": ["2H_Axe", "Barbarian_Hat"] as Array[String], "overlay": _get_overlay_mat("tint_troll", Color(0.32, 0.65, 0.24, 0.26)), "attack_anims": ["2H_Melee_Attack_Chop"]}
		"shadow_assassin":
			return {"model": "Rogue_Hooded", "scale": 0.90, "pool_meshes": rogue_pool, "keep_meshes": ["Knife", "Knife_Offhand", "Rogue_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_shd", Color(0.32, 0.12, 0.56, 0.34)), "attack_anims": ["Dualwield_Melee_Attack_Stab", "1H_Melee_Attack_Stab"]}
		"bone_splitter":
			return {"model": "Skeleton_Minion", "scale": 0.96, "r_weapon": "Skeleton_Axe", "overlay": _get_overlay_mat("tint_split", Color(0.95, 0.72, 0.20, 0.26)), "attack_anims": ["1H_Melee_Attack_Chop"]}
		"mini_skeleton":
			return {"model": "Skeleton_Minion", "scale": 0.62, "r_weapon": "dagger", "overlay": _get_overlay_mat("tint_mini", Color(0.96, 0.56, 0.20, 0.18)), "attack_anims": ["1H_Melee_Attack_Stab", "Unarmed_Melee_Attack_Punch_A"]}
		"crypt_wraith":
			return {"model": "Skeleton_Mage", "scale": 0.86, "r_weapon": "Skeleton_Staff", "overlay": _get_overlay_mat("tint_wraith", Color(0.45, 0.28, 0.95, 0.34), 0.25), "attack_anims": ["Spellcast_Shoot"]}
		"laser_wraith":
			return {"model": "Mage", "scale": 0.90, "pool_meshes": mage_pool, "keep_meshes": ["2H_Staff", "Mage_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_laser", Color(1.0, 0.18, 0.36, 0.34), 0.30), "attack_anims": ["Spellcast_Long", "Spellcast_Shoot"]}
		"scythe_mage":
			return {"model": "Skeleton_Mage", "scale": 0.92, "r_weapon": "Skeleton_Staff", "overlay": _get_overlay_mat("tint_scythe", Color(0.68, 0.28, 0.96, 0.26)), "attack_anims": ["Throw", "Spellcast_Shoot"]}
		"frost_bomber":
			return {"model": "Skeleton_Rogue", "scale": 0.88, "r_weapon": "smokebomb", "overlay": _get_overlay_mat("tint_frostm", Color(0.32, 0.84, 1.0, 0.30)), "attack_anims": ["Throw"]}
		# --- 10 Chapter Bosses + Legacy dark_knight ---
		"boss_skeleton_commander":
			return {"model": "Skeleton_Warrior", "scale": 1.48, "r_weapon": "Skeleton_Blade", "l_weapon": "Skeleton_Shield_Large_A", "overlay": _get_overlay_mat("tint_b1", Color(0.96, 0.62, 0.22, 0.20)), "attack_anims": ["2H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal"], "ring_color": Color(1.0, 0.60, 0.22, 0.85)}
		"boss_bone_broodlord":
			return {"model": "Skeleton_Minion", "scale": 1.54, "r_weapon": "Skeleton_Axe", "l_weapon": "Skeleton_Shield_Large_A", "overlay": _get_overlay_mat("tint_b2", Color(0.32, 0.92, 0.42, 0.26)), "attack_anims": ["Spellcast_Summon", "1H_Melee_Attack_Chop"], "ring_color": Color(0.34, 0.96, 0.48, 0.85)}
		"boss_crimson_warchief":
			return {"model": "Barbarian", "scale": 1.58, "pool_meshes": barb_pool, "keep_meshes": ["2H_Axe", "Barbarian_Hat", "Barbarian_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b3", Color(0.95, 0.20, 0.18, 0.28)), "attack_anims": ["2H_Melee_Attack_Chop", "2H_Melee_Attack_Spin"], "ring_color": Color(1.0, 0.28, 0.24, 0.88)}
		"boss_scythe_archmage":
			return {"model": "Skeleton_Mage", "scale": 1.52, "r_weapon": "Skeleton_Staff", "overlay": _get_overlay_mat("tint_b4", Color(0.45, 0.78, 1.0, 0.28)), "attack_anims": ["Spellcast_Shoot", "Throw"], "ring_color": Color(0.42, 0.88, 1.0, 0.88)}
		"boss_iron_bastion":
			return {"model": "Knight", "scale": 1.60, "pool_meshes": knight_pool, "keep_meshes": ["2H_Sword", "Spike_Shield", "Knight_Helmet", "Knight_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b5", Color(0.92, 0.74, 0.28, 0.24)), "attack_anims": ["2H_Melee_Attack_Chop"], "ring_color": Color(0.98, 0.82, 0.34, 0.88)}
		"boss_dread_necromancer":
			return {"model": "Skeleton_Mage", "scale": 1.54, "r_weapon": "Skeleton_Staff", "overlay": _get_overlay_mat("tint_b6", Color(0.24, 0.96, 0.56, 0.30), 0.22), "attack_anims": ["Spellcast_Summon", "Spellcast_Shoot"], "ring_color": Color(0.32, 0.96, 0.62, 0.88)}
		"boss_shadow_sovereign":
			return {"model": "Rogue_Hooded", "scale": 1.50, "pool_meshes": rogue_pool, "keep_meshes": ["Knife", "Knife_Offhand", "Rogue_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b7", Color(0.56, 0.24, 0.96, 0.34), 0.25), "attack_anims": ["Dualwield_Melee_Attack_Chop", "Throw"], "ring_color": Color(0.74, 0.38, 1.0, 0.90)}
		"boss_inferno_lord":
			return {"model": "Mage", "scale": 1.58, "pool_meshes": mage_pool, "keep_meshes": ["2H_Staff", "Spellbook_open", "Mage_Hat", "Mage_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b8", Color(1.0, 0.34, 0.12, 0.32), 0.30), "attack_anims": ["Spellcast_Shoot"], "ring_color": Color(1.0, 0.44, 0.18, 0.92)}
		"boss_frost_knight":
			return {"model": "Knight", "scale": 1.62, "pool_meshes": knight_pool, "keep_meshes": ["2H_Sword", "Badge_Shield", "Knight_Helmet", "Knight_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b9", Color(0.38, 0.88, 1.0, 0.32), 0.28), "attack_anims": ["2H_Melee_Attack_Chop"], "ring_color": Color(0.45, 0.92, 1.0, 0.92)}
		"boss_dark_emperor", "dark_knight":
			return {"model": "Knight", "scale": 1.72, "pool_meshes": knight_pool, "keep_meshes": ["2H_Sword", "Spike_Shield", "Knight_Helmet", "Knight_Cape"] as Array[String], "overlay": _get_overlay_mat("tint_b10", Color(0.75, 0.14, 0.28, 0.32), 0.32), "attack_anims": ["2H_Melee_Attack_Chop", "Spellcast_Shoot"], "ring_color": Color(1.0, 0.24, 0.32, 0.95)}
		_:
			return {"model": "Skeleton_Warrior", "scale": 1.08 if elite else (1.55 if boss else 0.88), "attack_anims": ["1H_Melee_Attack_Slice_Diagonal"]}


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
			var w := _pick_first_anim(["Running_A", "Walking_A"])
			_play_clip(w, 0.08, 1.15 if not is_boss else 0.95)
		"attack":
			if force_reset:
				_anim_player.stop()
			_play_clip(_attack_anim_name, 0.05, 1.95 if is_lord else 1.45)
		"special":
			if force_reset:
				_anim_player.stop()
			_play_clip(_special_anim_name, 0.06, 1.35)
		"hit":
			if force_reset:
				_anim_player.stop()
			var h := _pick_first_anim(["Hit_A", "Hit_B"])
			_play_clip(h, 0.04, 1.5)
		"death":
			_play_clip("Death_A", 0.06, 1.25)
		"victory":
			_play_clip("Cheer", 0.10, 1.0)
		_:
			_play_clip("Idle", 0.10, 1.0)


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

	body_pivot.rotation.y = facing_angle
	body_pivot.visible = stealth_alpha > 0.30 or int(anim_time * 16.0) % 2 == 0
	body_pivot.scale = Vector3.ONE * (_base_scale * (1.0 + _hit_punch))

	if is_flying and anim_state != "death":
		body_pivot.position.y = 0.62 + sin(anim_time * 4.2) * 0.16
	else:
		body_pivot.position.y = 0.0
