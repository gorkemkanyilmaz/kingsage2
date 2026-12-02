extends Node3D
## HuntRig3D — Gerçek ekipmanlı Orta Çağ Lord'u, 14 düşman sınıfı ve Karanlık Şövalye Boss için
## stilize Archero oranlarında eklemli 3D karakter ve animasyon sistemi.

const ML := preload("res://scripts/hunt/HuntMeshLibrary.gd")

var is_lord: bool = true
var enemy_type: String = ""
var is_elite: bool = false
var is_boss: bool = false
var boss_phase2: bool = false
var visual_gear: Dictionary = {}

var anim_state: String = "idle"
var anim_time: float = 0.0
var state_timer: float = 0.0
var facing_angle: float = 0.0
var hp_ratio: float = 1.0
var hit_flash: float = 0.0
var frost_tint: float = 0.0
var burn_tint: float = 0.0
var poison_tint: float = 0.0
var windup_ratio: float = 0.0
var shield_flash: float = 0.0
var stealth_alpha: float = 1.0

var body_pivot: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var arm_l_pivot: Node3D
var arm_r_pivot: Node3D
var leg_l_pivot: Node3D
var leg_r_pivot: Node3D
var cape_pivot: Node3D
var aura_ring: MeshInstance3D
var hp_bar_root: Node3D
var hp_bar_fill: MeshInstance3D
var shield_aura_mesh: MeshInstance3D


func _add_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _clear_children() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	body_pivot = null
	torso_pivot = null
	head_pivot = null
	arm_l_pivot = null
	arm_r_pivot = null
	leg_l_pivot = null
	leg_r_pivot = null
	cape_pivot = null
	aura_ring = null
	hp_bar_root = null
	hp_bar_fill = null
	shield_aura_mesh = null


func _init_skeleton(base_scale: float = 1.0, shadow_r: float = 0.45) -> void:
	_clear_children()
	var sh_mat := ML.get_unshaded_mat("ground_shadow", Color(0.02, 0.02, 0.04, 0.48), 0.48)
	var sh_mi := _add_part(self, ML.get_cyl("sh_" + str(int(shadow_r * 100)), shadow_r, shadow_r, 0.02, 18), sh_mat, Vector3(0, 0.02, 0))
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.scale = Vector3.ONE * base_scale
	add_child(body_pivot)

	torso_pivot = Node3D.new(); torso_pivot.position = Vector3(0, 0.62, 0); body_pivot.add_child(torso_pivot)
	head_pivot = Node3D.new(); head_pivot.position = Vector3(0, 0.45, 0); torso_pivot.add_child(head_pivot)
	arm_l_pivot = Node3D.new(); arm_l_pivot.position = Vector3(-0.30, 0.36, 0); torso_pivot.add_child(arm_l_pivot)
	arm_r_pivot = Node3D.new(); arm_r_pivot.position = Vector3(0.30, 0.36, 0); torso_pivot.add_child(arm_r_pivot)
	leg_l_pivot = Node3D.new(); leg_l_pivot.position = Vector3(-0.13, 0.54, 0); body_pivot.add_child(leg_l_pivot)
	leg_r_pivot = Node3D.new(); leg_r_pivot.position = Vector3(0.13, 0.54, 0); body_pivot.add_child(leg_r_pivot)
	cape_pivot = Node3D.new(); cape_pivot.position = Vector3(0, 0.44, -0.18); torso_pivot.add_child(cape_pivot)


func _rarity_colors(rarity: String, def_col: Color) -> Array:
	if rarity == "rare":
		return [Color(0.84, 0.65, 0.24), Color(0.80, 0.46, 1.0)]
	if rarity == "uncommon":
		return [Color(0.42, 0.58, 0.72), Color(0.34, 0.90, 0.54)]
	return [def_col, Color(0.75, 0.80, 0.88)]


func _add_face_features(parent: Node3D, head_y: float, head_z: float, eye_col: Color, brow_col: Color, has_beard: bool = false) -> void:
	var em := ML.get_mat("eye_" + str(eye_col.to_html()), eye_col, 0.0, 0.2, eye_col, 0.8)
	var wh := ML.get_mat("eye_white", Color(0.96, 0.96, 0.98), 0.0, 0.3)
	var bm := ML.get_mat("brow_" + str(brow_col.to_html()), brow_col, 0.0, 0.8)
	_add_part(parent, ML.get_sphere("eyew", 0.036), wh, Vector3(-0.068, head_y + 0.01, head_z + 0.145))
	_add_part(parent, ML.get_sphere("eyew", 0.036), wh, Vector3(0.068, head_y + 0.01, head_z + 0.145))
	_add_part(parent, ML.get_sphere("eyep", 0.022), em, Vector3(-0.066, head_y + 0.01, head_z + 0.165))
	_add_part(parent, ML.get_sphere("eyep", 0.022), em, Vector3(0.066, head_y + 0.01, head_z + 0.165))
	_add_part(parent, ML.get_box("brow", Vector3(0.07, 0.022, 0.03)), bm, Vector3(-0.068, head_y + 0.055, head_z + 0.155), Vector3(0, 0, -10))
	_add_part(parent, ML.get_box("brow", Vector3(0.07, 0.022, 0.03)), bm, Vector3(0.068, head_y + 0.055, head_z + 0.155), Vector3(0, 0, 10))
	if has_beard:
		_add_part(parent, ML.get_cyl("beard", 0.13, 0.04, 0.14, 10), bm, Vector3(0, head_y - 0.10, head_z + 0.08))


func configure_lord(gear: Dictionary) -> void:
	is_lord = true
	enemy_type = ""
	is_elite = false
	is_boss = false
	visual_gear = gear.duplicate(true)
	_init_skeleton(1.12, 0.50)

	var sw_inf: Dictionary = gear.get("sword", {}) as Dictionary
	var sh_inf: Dictionary = gear.get("shield", {}) as Dictionary
	var hm_inf: Dictionary = gear.get("helmet", {}) as Dictionary
	var ch_inf: Dictionary = gear.get("chest", {}) as Dictionary
	var gl_inf: Dictionary = gear.get("gloves", {}) as Dictionary
	var bt_inf: Dictionary = gear.get("boots", {}) as Dictionary
	var acc_cnt: int = int(gear.get("accessories_count", 0))

	var skin_m := ML.get_mat("lord_skin", Color(0.92, 0.74, 0.60), 0.0, 0.72)
	var gold_m := ML.get_mat("lord_gold", Color(0.94, 0.74, 0.24), 0.85, 0.25)
	var cape_m := ML.get_mat("lord_cape", Color(0.68, 0.12, 0.16), 0.0, 0.75)
	var leather_m := ML.get_mat("lord_leather", Color(0.32, 0.20, 0.13), 0.05, 0.82)
	var dark_m := ML.get_mat("lord_dark", Color(0.18, 0.17, 0.22), 0.2, 0.65)

	var has_chest := bool(ch_inf.get("equipped", false))
	var ch_cols := _rarity_colors(str(ch_inf.get("rarity", "common")), Color(0.56, 0.62, 0.70))
	var chest_m := ML.get_mat("lord_ch_" + str(ch_inf.get("rarity", "none")) + str(has_chest), ch_cols[0] if has_chest else Color(0.34, 0.26, 0.22), 0.74 if has_chest else 0.08, 0.34 if has_chest else 0.76)

	var has_boots := bool(bt_inf.get("equipped", false))
	var bt_cols := _rarity_colors(str(bt_inf.get("rarity", "common")), Color(0.46, 0.52, 0.60))
	var boot_m := ML.get_mat("lord_bt_" + str(bt_inf.get("rarity", "none")) + str(has_boots), bt_cols[0] if has_boots else Color(0.28, 0.19, 0.13), 0.68 if has_boots else 0.06, 0.38 if has_boots else 0.82)

	var has_gloves := bool(gl_inf.get("equipped", false))
	var glove_m := gold_m if (has_gloves and str(gl_inf.get("rarity", "")) == "rare") else (chest_m if has_gloves else skin_m)

	# 1) Şekillendirilmiş Bacaklar ve Yuvarlak Orta Çağ Çizmeleri (Küp yok!)
	for lp in [leg_l_pivot, leg_r_pivot]:
		_add_part(lp, ML.get_capsule("l_thigh", 0.095, 0.28), dark_m, Vector3(0, -0.14, 0))
		_add_part(lp, ML.get_cyl("l_boot_shaft", 0.095, 0.082, 0.22, 12), boot_m, Vector3(0, -0.35, 0))
		_add_part(lp, ML.get_cyl("l_boot_cuff", 0.112, 0.10, 0.07, 12), gold_m if has_boots else leather_m, Vector3(0, -0.25, 0))
		_add_part(lp, ML.get_capsule("l_boot_foot", 0.085, 0.22), boot_m, Vector3(0, -0.46, 0.05), Vector3(90, 0, 0))

	var has_helm := bool(hm_inf.get("equipped", false))

	# 2) Atletik V-kesim Göğüs Zırhı, Gorget Boyunluk, Deri Tunik Eteği & Kemer
	_add_part(torso_pivot, ML.get_cyl("l_cuirass", 0.27, 0.19, 0.48, 14), chest_m, Vector3(0, 0.21, 0), Vector3.ZERO, Vector3(1.10, 1.0, 0.78))
	_add_part(torso_pivot, ML.get_cyl("l_chest_pl", 0.21, 0.16, 0.26, 12), gold_m if (has_chest and str(ch_inf.get("rarity", "")) == "rare") else chest_m, Vector3(0, 0.26, 0.06), Vector3.ZERO, Vector3(0.92, 1.0, 0.72))
	_add_part(torso_pivot, ML.get_cyl("l_gorget", 0.14, 0.19, 0.16, 12), gold_m, Vector3(0, 0.44, 0.01), Vector3.ZERO, Vector3(1.05, 1.0, 0.88))
	_add_part(torso_pivot, ML.get_cyl("l_neck", 0.088, 0.105, 0.16, 10), dark_m if has_helm else skin_m, Vector3(0, 0.49, 0))
	_add_part(torso_pivot, ML.get_cyl("l_skirt", 0.20, 0.27, 0.22, 12), cape_m if has_chest else leather_m, Vector3(0, -0.06, 0), Vector3.ZERO, Vector3(1.05, 1.0, 0.82))
	_add_part(torso_pivot, ML.get_cyl("l_belt", 0.205, 0.205, 0.08, 14), leather_m, Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1.08, 1.0, 0.82))
	_add_part(torso_pivot, ML.get_sphere("l_buckle", 0.065), gold_m, Vector3(0, 0.01, 0.16))
	if acc_cnt > 0:
		var gem_m := ML.get_mat("lord_acc_gem", Color(0.28, 0.90, 1.0), 0.2, 0.2, Color(0.28, 0.90, 1.0), 1.5)
		_add_part(torso_pivot, ML.get_cyl("l_amulet_rim", 0.056, 0.056, 0.03, 10), gold_m, Vector3(0, 0.37, 0.18), Vector3(90, 0, 0))
		_add_part(torso_pivot, ML.get_sphere("l_amulet", 0.040), gem_m, Vector3(0, 0.37, 0.195))

	# Şövalye Omuzlukları & Sırt Pelerini + Ok Sadağı
	var pauldron_m := gold_m if (has_chest and str(ch_inf.get("rarity", "")) == "rare") else chest_m
	_add_part(torso_pivot, ML.get_sphere("l_paul", 0.155), pauldron_m, Vector3(-0.30, 0.37, 0), Vector3.ZERO, Vector3(1.12, 0.92, 1.0))
	_add_part(torso_pivot, ML.get_sphere("l_paul", 0.155), pauldron_m, Vector3(0.30, 0.37, 0), Vector3.ZERO, Vector3(1.12, 0.92, 1.0))
	_add_part(cape_pivot, ML.get_cyl("l_cape_c", 0.18, 0.30, 0.66, 10), cape_m, Vector3(0, -0.32, -0.04), Vector3(-12, 0, 0), Vector3(1.1, 1.0, 0.22))
	# Sırtta Ok Sadağı & Tüylü Oklar
	_add_part(torso_pivot, ML.get_cyl("l_quiver", 0.065, 0.05, 0.38, 10), leather_m, Vector3(-0.14, 0.22, -0.22), Vector3(12, 0, -24))
	_add_part(torso_pivot, ML.get_sphere("l_fletch", 0.055), gold_m, Vector3(-0.22, 0.42, -0.25))

	# 3) Kafa & Yüz veya Şövalye Miğferi (boyunla birleşik!)
	_add_part(head_pivot, ML.get_sphere("l_head", 0.175), skin_m, Vector3(0, 0.14, 0))
	if has_helm:
		var h_cols := _rarity_colors(str(hm_inf.get("rarity", "common")), Color(0.62, 0.68, 0.76))
		var helm_m := ML.get_mat("lord_hm_" + str(hm_inf.get("rarity", "c")), h_cols[0], 0.84, 0.24)
		var slit_m := ML.get_mat("lord_visor_slit", Color(0.05, 0.06, 0.09), 0.1, 0.9)
		_add_part(head_pivot, ML.get_sphere("l_helm_d", 0.198), helm_m, Vector3(0, 0.15, 0))
		_add_part(head_pivot, ML.get_cyl("l_helm_ch", 0.185, 0.165, 0.14, 14), helm_m, Vector3(0, 0.05, 0.01))
		_add_part(head_pivot, ML.get_box("l_brow", Vector3(0.26, 0.045, 0.08)), gold_m, Vector3(0, 0.20, 0.165))
		_add_part(head_pivot, ML.get_box("l_visor", Vector3(0.22, 0.036, 0.06)), slit_m, Vector3(0, 0.155, 0.175))
		_add_part(head_pivot, ML.get_box("l_crest", Vector3(0.045, 0.09, 0.28)), gold_m, Vector3(0, 0.34, -0.01))
		_add_part(head_pivot, ML.get_cyl("l_plume", 0.028, 0.088, 0.34, 10), cape_m, Vector3(0, 0.36, -0.10), Vector3(-48, 0, 0))
	else:
		var hair_m := ML.get_mat("l_hair", Color(0.22, 0.14, 0.10), 0.0, 0.84)
		_add_part(head_pivot, ML.get_sphere("l_hair_top", 0.182), hair_m, Vector3(0, 0.18, -0.02))
		_add_part(head_pivot, ML.get_torus("l_crown", 0.145, 0.180), gold_m, Vector3(0, 0.24, 0))
		_add_face_features(head_pivot, 0.14, 0.0, Color(0.18, 0.44, 0.86), Color(0.22, 0.14, 0.10), true)

	# 4) Kollar, Eldivenler, Sol Elde Savaş Yayı & Kalkan, Sağ Elde Şövalye Kılıcı
	_add_part(arm_l_pivot, ML.get_capsule("l_arm", 0.072, 0.30), chest_m, Vector3(0, -0.14, 0.06), Vector3(-26, 0, 0))
	_add_part(arm_l_pivot, ML.get_sphere("l_hand", 0.082), glove_m, Vector3(0, -0.26, 0.14))
	_add_part(arm_r_pivot, ML.get_capsule("l_arm", 0.072, 0.30), chest_m, Vector3(0, -0.14, 0.06), Vector3(-20, 0, 0))
	_add_part(arm_r_pivot, ML.get_sphere("l_hand", 0.082), glove_m, Vector3(0, -0.26, 0.14))

	# Sol Kolda Yatay Gerili Orta Çağ Yayı + Parlayan Ok (Archero atış silahı — dikey tutuş!)
	var bow_m := ML.get_mat("lord_bow_w", Color(0.62, 0.38, 0.16), 0.2, 0.48)
	_add_part(arm_l_pivot, ML.get_cyl("bow_grip", 0.032, 0.032, 0.22, 8), gold_m, Vector3(0.06, -0.24, 0.24))
	_add_part(arm_l_pivot, ML.get_cyl("bow_u", 0.020, 0.032, 0.34, 8), bow_m, Vector3(0.06, -0.05, 0.18), Vector3(-34, 0, 0))
	_add_part(arm_l_pivot, ML.get_cyl("bow_d", 0.032, 0.020, 0.34, 8), bow_m, Vector3(0.06, -0.43, 0.18), Vector3(34, 0, 0))
	_add_part(arm_l_pivot, ML.get_cyl("bow_str", 0.008, 0.008, 0.68, 6), ML.get_unshaded_mat("bow_str_m", Color(0.95, 0.92, 0.80, 0.85), 0.85), Vector3(0.06, -0.24, 0.08))
	_add_part(arm_l_pivot, ML.get_cyl("nock_arr", 0.018, 0.018, 0.56, 6), gold_m, Vector3(0.06, -0.24, 0.28), Vector3(90, 0, 0))

	# Kalkan (takılıysa sol ön kolda şık kalkan)
	if bool(sh_inf.get("equipped", false)):
		var sh_cols := _rarity_colors(str(sh_inf.get("rarity", "common")), Color(0.46, 0.56, 0.68))
		var sh_m := ML.get_mat("lord_sh_" + str(sh_inf.get("rarity", "c")), sh_cols[0], 0.72, 0.30)
		_add_part(arm_l_pivot, ML.get_cyl("l_shield", 0.26, 0.22, 0.08, 12), sh_m, Vector3(-0.14, -0.22, 0.14), Vector3(0, 0, 90))
		_add_part(arm_l_pivot, ML.get_sphere("l_sh_boss", 0.075), gold_m, Vector3(-0.18, -0.22, 0.14))

	# Sağ Elde Şövalye Kılıcı (hafif parlama, abartısız metalik yansıma)
	var has_sword := bool(sw_inf.get("equipped", false))
	var sw_rar := str(sw_inf.get("rarity", "common"))
	var sw_plus := int(sw_inf.get("plus", 0))
	var sw_cols := _rarity_colors(sw_rar, Color(0.84, 0.88, 0.94))
	var blade_glow: Color = sw_cols[1] if (has_sword and sw_plus >= 3) else Color(0, 0, 0)
	var blade_m := ML.get_mat("lord_bl2_" + sw_rar + str(sw_plus >= 3), Color(0.88, 0.92, 0.98), 0.88, 0.22, blade_glow, 0.45 if sw_plus >= 3 else 0.0)
	if has_sword:
		_add_part(arm_r_pivot, ML.get_box("l_guard", Vector3(0.24, 0.055, 0.065)), gold_m, Vector3(0.04, -0.26, 0.16))
		_add_part(arm_r_pivot, ML.get_cyl("l_blade", 0.015, 0.065, 0.72, 8), blade_m, Vector3(0.04, -0.14, 0.50), Vector3(72, 0, 0), Vector3(0.45, 1.0, 1.35))

	var sh_ring_m := ML.get_unshaded_mat("shield_flash_ring", Color(0.42, 0.88, 1.0, 0.72), 0.72)
	shield_aura_mesh = _add_part(body_pivot, ML.get_torus("lord_sh_aura", 0.56, 0.62), sh_ring_m, Vector3(0, 0.65, 0))
	shield_aura_mesh.visible = false


func configure_enemy(etype: String, elite: bool = false, boss: bool = false) -> void:
	is_lord = false
	enemy_type = etype
	is_elite = elite
	is_boss = boss

	var scl := 2.05 if boss else (1.48 if etype == "troll" else (1.16 if elite else 0.98))
	var sh_r := 0.88 if boss else (0.68 if etype == "troll" else 0.44)
	_init_skeleton(scl, sh_r)

	if not boss:
		hp_bar_root = Node3D.new()
		hp_bar_root.position = Vector3(0, 1.65 * scl, 0)
		hp_bar_root.visible = false
		add_child(hp_bar_root)
		_add_part(hp_bar_root, ML.get_box("hp_bg", Vector3(0.95, 0.11, 0.04)), ML.get_unshaded_mat("hp_bg_m", Color(0.06, 0.05, 0.08, 0.9), 0.9), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hp_bar_fill = _add_part(hp_bar_root, ML.get_box("hp_fill", Vector3(0.89, 0.08, 0.06)), ML.get_unshaded_mat("hp_fill_m" + str(elite), Color(0.95, 0.24, 0.22) if not elite else Color(1.0, 0.68, 0.16)), Vector3(0, 0, 0.01))
		hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if boss or elite:
		var rc := Color(0.95, 0.22, 0.24, 0.82) if boss else Color(1.0, 0.72, 0.22, 0.78)
		aura_ring = _add_part(self, ML.get_torus("el_ring_" + etype, sh_r * 0.95, sh_r * 1.06), ML.get_unshaded_mat("el_rm_" + etype + str(boss), rc, 0.78), Vector3(0, 0.04, 0))

	match etype:
		"wolf":
			var fur := ML.get_mat("wolf_fur", Color(0.48, 0.50, 0.56), 0.0, 0.85)
			var fur_d := ML.get_mat("wolf_fur_d", Color(0.28, 0.30, 0.34), 0.0, 0.9)
			var eye_m := ML.get_mat("wolf_eye", Color(1.0, 0.62, 0.14), 0.0, 0.3, Color(1.0, 0.62, 0.14), 1.6)
			torso_pivot.position = Vector3(0, 0.42, 0)
			_add_part(torso_pivot, ML.get_capsule("wolf_body", 0.22, 0.72), fur, Vector3(0, 0, 0), Vector3(90, 0, 0))
			_add_part(torso_pivot, ML.get_capsule("wolf_tail", 0.07, 0.36), fur_d, Vector3(0, 0.06, -0.45), Vector3(60, 0, 0))
			head_pivot.position = Vector3(0, 0.12, 0.42)
			_add_part(head_pivot, ML.get_capsule("wolf_head", 0.14, 0.32), fur, Vector3(0, 0, 0.12), Vector3(80, 0, 0))
			_add_part(head_pivot, ML.get_cyl("wolf_ear", 0.01, 0.06, 0.16, 6), fur_d, Vector3(-0.09, 0.16, 0.04))
			_add_part(head_pivot, ML.get_cyl("wolf_ear", 0.01, 0.06, 0.16, 6), fur_d, Vector3(0.09, 0.16, 0.04))
			_add_part(head_pivot, ML.get_sphere("wolf_ey", 0.035), eye_m, Vector3(-0.07, 0.05, 0.24))
			_add_part(head_pivot, ML.get_sphere("wolf_ey", 0.035), eye_m, Vector3(0.07, 0.05, 0.24))
			for lp in [leg_l_pivot, leg_r_pivot]:
				lp.position.z = 0.22
				_add_part(lp, ML.get_capsule("w_leg", 0.065, 0.34), fur_d, Vector3(0, -0.22, 0))
			for ap in [arm_l_pivot, arm_r_pivot]:
				ap.position = Vector3(-0.14 if ap == arm_l_pivot else 0.14, -0.05, -0.24)
				_add_part(ap, ML.get_capsule("w_leg", 0.065, 0.34), fur_d, Vector3(0, -0.18, 0))

		"goblin_raider", "goblin_archer", "bomber_goblin":
			var g_skin := ML.get_mat("gob_skin", Color(0.36, 0.68, 0.26), 0.0, 0.72)
			var g_cloth := ML.get_mat("gob_cl_" + etype, Color(0.46, 0.26, 0.16) if etype == "goblin_raider" else (Color(0.22, 0.44, 0.22) if etype == "goblin_archer" else Color(0.62, 0.22, 0.14)), 0.0, 0.85)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("g_leg", 0.078, 0.32), g_skin, Vector3(0, -0.24, 0))
			_add_part(torso_pivot, ML.get_cyl("g_tor", 0.21, 0.16, 0.44, 12), g_cloth, Vector3(0, 0.14, 0))
			_add_part(head_pivot, ML.get_sphere("g_hd", 0.18), g_skin, Vector3(0, 0.12, 0))
			_add_part(head_pivot, ML.get_cyl("g_ear", 0.01, 0.065, 0.24, 6), g_skin, Vector3(-0.21, 0.15, 0), Vector3(0, 0, 78))
			_add_part(head_pivot, ML.get_cyl("g_ear", 0.01, 0.065, 0.24, 6), g_skin, Vector3(0.21, 0.15, 0), Vector3(0, 0, -78))
			_add_face_features(head_pivot, 0.12, 0.0, Color(1.0, 0.82, 0.16), Color(0.18, 0.36, 0.12))
			_add_part(arm_l_pivot, ML.get_capsule("g_arm", 0.068, 0.28), g_skin, Vector3(0, -0.14, 0))
			_add_part(arm_r_pivot, ML.get_capsule("g_arm", 0.068, 0.28), g_skin, Vector3(0, -0.14, 0))
			if etype == "goblin_raider":
				_add_part(arm_r_pivot, ML.get_cyl("g_knf", 0.01, 0.055, 0.48, 6), ML.get_mat("iron_b", Color(0.76, 0.80, 0.86), 0.8, 0.3), Vector3(0, -0.26, 0.26), Vector3(84, 0, 0))
			elif etype == "goblin_archer":
				var b_m := ML.get_mat("wood_b", Color(0.55, 0.36, 0.18), 0.0, 0.7)
				_add_part(arm_l_pivot, ML.get_cyl("g_bow", 0.025, 0.025, 0.56, 8), b_m, Vector3(0.12, -0.22, 0.24))
			else:
				var bm := ML.get_mat("iron_bomb", Color(0.16, 0.16, 0.20), 0.6, 0.4)
				var fuse := ML.get_mat("bomb_sp", Color(1.0, 0.55, 0.14), 0.0, 0.2, Color(1.0, 0.55, 0.14), 2.2)
				_add_part(arm_r_pivot, ML.get_sphere("bmb", 0.17), bm, Vector3(0, 0.04, 0.22))
				_add_part(arm_r_pivot, ML.get_sphere("bmbf", 0.06), fuse, Vector3(0, 0.22, 0.22))

		"skeleton_warrior", "skeleton_spearman":
			var bone := ML.get_mat("sk_bone", Color(0.88, 0.85, 0.76), 0.05, 0.62)
			var sk_eye := ML.get_mat("sk_eye", Color(0.98, 0.22, 0.20), 0.0, 0.2, Color(0.98, 0.22, 0.20), 1.8)
			var steel := ML.get_mat("sk_stl", Color(0.70, 0.74, 0.82), 0.8, 0.3)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("sk_l", 0.072, 0.40), bone, Vector3(0, -0.26, 0))
			_add_part(torso_pivot, ML.get_cyl("sk_rib", 0.20, 0.15, 0.46, 10), bone, Vector3(0, 0.18, 0))
			_add_part(head_pivot, ML.get_sphere("sk_hd", 0.185), bone, Vector3(0, 0.14, 0))
			_add_part(head_pivot, ML.get_sphere("sk_ey", 0.042), sk_eye, Vector3(-0.068, 0.14, 0.16))
			_add_part(head_pivot, ML.get_sphere("sk_ey", 0.042), sk_eye, Vector3(0.068, 0.14, 0.16))
			_add_part(arm_l_pivot, ML.get_capsule("sk_a", 0.062, 0.34), bone, Vector3(0, -0.16, 0))
			_add_part(arm_r_pivot, ML.get_capsule("sk_a", 0.062, 0.34), bone, Vector3(0, -0.16, 0))
			if etype == "skeleton_warrior":
				_add_part(arm_r_pivot, ML.get_cyl("sk_sw", 0.012, 0.055, 0.56, 6), steel, Vector3(0, -0.28, 0.30), Vector3(84, 0, 0))
				_add_part(arm_l_pivot, ML.get_cyl("sk_bck", 0.20, 0.20, 0.07, 12), steel, Vector3(-0.08, -0.24, 0.14), Vector3(90, 0, 0))
			else:
				_add_part(arm_r_pivot, ML.get_cyl("sk_sp_shaft", 0.03, 0.03, 1.05, 8), ML.get_mat("sp_wd", Color(0.52, 0.35, 0.18)), Vector3(0, -0.24, 0.36), Vector3(84, 0, 0))
				_add_part(arm_r_pivot, ML.get_cyl("sk_sp_tip", 0.008, 0.055, 0.22, 6), steel, Vector3(0, -0.18, 0.90), Vector3(84, 0, 0))

		"armored_knight", "armored_guard", "dark_knight":
			var is_b := etype == "dark_knight"
			var is_g := etype == "armored_guard"
			var plate := ML.get_mat("ak_pl_" + etype, Color(0.16, 0.14, 0.22) if is_b else (Color(0.36, 0.48, 0.58) if is_g else Color(0.52, 0.58, 0.66)), 0.85, 0.28)
			var trim := ML.get_mat("ak_tr_" + etype, Color(0.95, 0.28, 0.26) if is_b else (Color(0.40, 0.82, 0.96) if is_g else Color(0.90, 0.72, 0.28)), 0.85, 0.25, Color(0.95, 0.22, 0.22) if is_b else Color(0, 0, 0), 1.0 if is_b else 0.0)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("ak_lg", 0.10, 0.42), plate, Vector3(0, -0.26, 0))
			_add_part(torso_pivot, ML.get_cyl("ak_tr", 0.28, 0.21, 0.56, 12), plate, Vector3(0, 0.20, 0), Vector3.ZERO, Vector3(1.12, 1.0, 0.85))
			_add_part(torso_pivot, ML.get_sphere("ak_pa", 0.18), trim, Vector3(-0.34, 0.42, 0))
			_add_part(torso_pivot, ML.get_sphere("ak_pa", 0.18), trim, Vector3(0.34, 0.42, 0))
			_add_part(head_pivot, ML.get_sphere("ak_hm", 0.21), plate, Vector3(0, 0.16, 0))
			_add_part(arm_l_pivot, ML.get_capsule("ak_a", 0.09, 0.34), plate, Vector3(0, -0.16, 0))
			_add_part(arm_r_pivot, ML.get_capsule("ak_a", 0.09, 0.34), plate, Vector3(0, -0.16, 0))
			if is_b:
				_add_part(head_pivot, ML.get_cyl("dk_hr", 0.015, 0.06, 0.28, 6), trim, Vector3(-0.19, 0.32, 0), Vector3(0, 0, 28))
				_add_part(head_pivot, ML.get_cyl("dk_hr", 0.015, 0.06, 0.28, 6), trim, Vector3(0.19, 0.32, 0), Vector3(0, 0, -28))
				var de := ML.get_mat("dk_eye", Color(1.0, 0.20, 0.20), 0.0, 0.2, Color(1.0, 0.20, 0.20), 2.5)
				_add_part(head_pivot, ML.get_sphere("dk_ey", 0.042), de, Vector3(-0.075, 0.16, 0.19))
				_add_part(head_pivot, ML.get_sphere("dk_ey", 0.042), de, Vector3(0.075, 0.16, 0.19))
				_add_part(cape_pivot, ML.get_cyl("dk_cp", 0.24, 0.36, 0.78, 10), ML.get_mat("dk_cpm", Color(0.42, 0.06, 0.12), 0.0, 0.75), Vector3(0, -0.34, -0.05), Vector3(-12, 0, 0), Vector3(1.1, 1.0, 0.24))
				_add_part(arm_r_pivot, ML.get_cyl("dk_sw", 0.018, 0.08, 0.98, 8), ML.get_mat("dk_swm", Color(0.88, 0.84, 0.96), 0.9, 0.2, Color(0.88, 0.24, 0.36), 0.9), Vector3(0.06, -0.26, 0.56), Vector3(76, 0, 0))
			elif is_g:
				_add_part(torso_pivot, ML.get_box("ag_shield", Vector3(0.72, 0.66, 0.11)), trim, Vector3(0, 0.22, 0.32))
				var s_ring := ML.get_unshaded_mat("ag_sh_flash", Color(0.45, 0.92, 1.0, 0.8), 0.8)
				shield_aura_mesh = _add_part(torso_pivot, ML.get_box("ag_fl", Vector3(0.76, 0.70, 0.14)), s_ring, Vector3(0, 0.22, 0.34))
				shield_aura_mesh.visible = false
			else:
				_add_part(arm_r_pivot, ML.get_cyl("ak_sw", 0.015, 0.065, 0.68, 6), ML.get_mat("ak_bl", Color(0.86, 0.90, 0.96), 0.9, 0.2), Vector3(0.04, -0.28, 0.42), Vector3(78, 0, 0))

		"barbarian_berserker":
			var bsk := ML.get_mat("bb_sk", Color(0.78, 0.56, 0.44), 0.0, 0.72)
			var fur_b := ML.get_mat("bb_fr", Color(0.42, 0.22, 0.14), 0.0, 0.88)
			var axe_m := ML.get_mat("bb_ax", Color(0.82, 0.86, 0.92), 0.85, 0.28)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("bb_lg", 0.095, 0.38), fur_b, Vector3(0, -0.24, 0))
			_add_part(torso_pivot, ML.get_cyl("bb_tr", 0.26, 0.20, 0.52, 12), bsk, Vector3(0, 0.18, 0))
			_add_part(torso_pivot, ML.get_cyl("bb_fur", 0.30, 0.26, 0.16, 12), fur_b, Vector3(0, 0.38, 0))
			_add_part(head_pivot, ML.get_sphere("bb_hd", 0.19), bsk, Vector3(0, 0.14, 0))
			_add_face_features(head_pivot, 0.14, 0.0, Color(0.95, 0.35, 0.25), Color(0.32, 0.18, 0.12), true)
			_add_part(head_pivot, ML.get_cyl("bb_hr", 0.012, 0.045, 0.20, 6), ML.get_mat("horn", Color(0.92, 0.88, 0.78)), Vector3(-0.18, 0.26, 0), Vector3(0, 0, 32))
			_add_part(head_pivot, ML.get_cyl("bb_hr", 0.012, 0.045, 0.20, 6), ML.get_mat("horn", Color(0.92, 0.88, 0.78)), Vector3(0.18, 0.26, 0), Vector3(0, 0, -32))
			for ap in [arm_l_pivot, arm_r_pivot]:
				_add_part(ap, ML.get_capsule("bb_ar", 0.085, 0.34), bsk, Vector3(0, -0.16, 0))
				_add_part(ap, ML.get_box("bb_axh", Vector3(0.22, 0.16, 0.10)), axe_m, Vector3(0, -0.32, 0.28))

		"dark_mage", "necromancer", "flame_mage":
			var rc := Color(0.28, 0.15, 0.46) if etype == "dark_mage" else (Color(0.14, 0.34, 0.26) if etype == "necromancer" else Color(0.56, 0.16, 0.12))
			var oc := Color(0.76, 0.38, 1.0) if etype == "dark_mage" else (Color(0.32, 0.96, 0.62) if etype == "necromancer" else Color(1.0, 0.56, 0.16))
			var robe_m := ML.get_mat("mg_rb_" + etype, rc, 0.05, 0.78)
			var orb_m := ML.get_mat("mg_ob_" + etype, oc, 0.1, 0.2, oc, 2.2)
			_add_part(torso_pivot, ML.get_cyl("mg_robe", 0.20, 0.34, 0.84, 14), robe_m, Vector3(0, 0.02, 0))
			_add_part(head_pivot, ML.get_cyl("mg_hood", 0.04, 0.24, 0.36, 12), robe_m, Vector3(0, 0.20, 0))
			_add_part(head_pivot, ML.get_sphere("mg_ey", 0.04), orb_m, Vector3(-0.068, 0.14, 0.16))
			_add_part(head_pivot, ML.get_sphere("mg_ey", 0.04), orb_m, Vector3(0.068, 0.14, 0.16))
			_add_part(arm_r_pivot, ML.get_cyl("mg_st", 0.035, 0.035, 0.92, 8), ML.get_mat("st_wd", Color(0.35, 0.22, 0.14)), Vector3(0.05, -0.10, 0.26))
			_add_part(arm_r_pivot, ML.get_sphere("mg_orb", 0.13), orb_m, Vector3(0.05, 0.38, 0.26))

		"troll":
			var tr_m := ML.get_mat("troll_sk", Color(0.36, 0.46, 0.30), 0.0, 0.84)
			var club_m := ML.get_mat("tr_clb", Color(0.38, 0.24, 0.14), 0.0, 0.88)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("tr_lg", 0.13, 0.42), tr_m, Vector3(0, -0.24, 0))
			_add_part(torso_pivot, ML.get_cyl("tr_bd", 0.35, 0.28, 0.66, 12), tr_m, Vector3(0, 0.22, 0))
			_add_part(head_pivot, ML.get_sphere("tr_hd", 0.23), tr_m, Vector3(0, 0.14, 0.06))
			_add_face_features(head_pivot, 0.14, 0.06, Color(1.0, 0.40, 0.16), Color(0.22, 0.30, 0.18))
			_add_part(arm_l_pivot, ML.get_capsule("tr_ar", 0.115, 0.44), tr_m, Vector3(0, -0.20, 0))
			_add_part(arm_r_pivot, ML.get_capsule("tr_ar", 0.115, 0.44), tr_m, Vector3(0, -0.20, 0))
			_add_part(arm_r_pivot, ML.get_cyl("tr_club", 0.16, 0.07, 0.85, 10), club_m, Vector3(0.06, -0.34, 0.42), Vector3(75, 0, 0))

		"shadow_assassin":
			var cl_m := ML.get_mat("sa_cl", Color(0.14, 0.12, 0.24), 0.1, 0.72)
			var dg_m := ML.get_mat("sa_dg", Color(0.76, 0.40, 1.0), 0.5, 0.2, Color(0.76, 0.40, 1.0), 1.9)
			for lp in [leg_l_pivot, leg_r_pivot]:
				_add_part(lp, ML.get_capsule("sa_lg", 0.078, 0.36), cl_m, Vector3(0, -0.24, 0))
			_add_part(torso_pivot, ML.get_cyl("sa_tr", 0.21, 0.16, 0.48, 12), cl_m, Vector3(0, 0.18, 0))
			_add_part(head_pivot, ML.get_sphere("sa_hd", 0.185), cl_m, Vector3(0, 0.14, 0))
			_add_part(head_pivot, ML.get_sphere("sa_ey", 0.038), dg_m, Vector3(-0.068, 0.14, 0.165))
			_add_part(head_pivot, ML.get_sphere("sa_ey", 0.038), dg_m, Vector3(0.068, 0.14, 0.165))
			for ap in [arm_l_pivot, arm_r_pivot]:
				_add_part(ap, ML.get_capsule("sa_ar", 0.068, 0.30), cl_m, Vector3(0, -0.14, 0))
				_add_part(ap, ML.get_cyl("sa_dag", 0.01, 0.04, 0.42, 6), dg_m, Vector3(0, -0.28, 0.24), Vector3(84, 0, 0))


func set_anim(state_name: String, force_reset: bool = false) -> void:
	if anim_state != state_name or force_reset:
		anim_state = state_name
		state_timer = 0.0


func step(delta: float) -> void:
	anim_time += delta
	state_timer += delta
	hit_flash = maxf(0.0, hit_flash - delta * 5.0)
	frost_tint = maxf(0.0, frost_tint - delta * 3.0)
	burn_tint = maxf(0.0, burn_tint - delta * 3.0)
	poison_tint = maxf(0.0, poison_tint - delta * 3.0)
	shield_flash = maxf(0.0, shield_flash - delta * 3.5)

	if (anim_state == "attack" or anim_state == "special" or anim_state == "hit") and state_timer >= 0.32:
		anim_state = "idle"
		state_timer = 0.0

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

	var t := anim_time
	if anim_state == "death":
		var dr := clampf(state_timer * 2.8, 0.0, 1.48)
		torso_pivot.rotation.x = -dr
		body_pivot.position.y = -dr * 0.22
		return
	else:
		body_pivot.position.y = 0.0

	var walk_s := sin(t * 11.5)
	var idle_s := sin(t * 3.0)
	if anim_state == "walk":
		torso_pivot.position.y = 0.62 + absf(walk_s) * 0.06
		torso_pivot.rotation.x = 0.14
		leg_l_pivot.rotation.x = walk_s * 0.65
		leg_r_pivot.rotation.x = -walk_s * 0.65
		arm_l_pivot.rotation.x = -walk_s * 0.45
		arm_r_pivot.rotation.x = walk_s * 0.45
		cape_pivot.rotation.x = -0.35 - absf(walk_s) * 0.15
	elif anim_state == "attack" or anim_state == "special":
		var ap := sin(clampf(state_timer / 0.30, 0.0, 1.0) * PI)
		torso_pivot.position.y = 0.62
		torso_pivot.rotation.x = -0.08 * ap
		arm_l_pivot.rotation.x = -0.95 * ap
		arm_r_pivot.rotation.x = -0.45 * ap
		leg_l_pivot.rotation.x = 0.0
		leg_r_pivot.rotation.x = 0.0
		cape_pivot.rotation.x = -0.18
	elif anim_state == "victory":
		torso_pivot.position.y = 0.62 + absf(sin(t * 5.2)) * 0.14
		torso_pivot.rotation.x = 0.0
		arm_r_pivot.rotation.x = -2.4
		arm_l_pivot.rotation.x = -2.2
		leg_l_pivot.rotation.x = 0.0
		leg_r_pivot.rotation.x = 0.0
	else:
		torso_pivot.position.y = 0.62 + idle_s * 0.03
		torso_pivot.rotation.x = 0.03 * idle_s
		leg_l_pivot.rotation.x = 0.0
		leg_r_pivot.rotation.x = 0.0
		arm_l_pivot.rotation.x = -0.20 + idle_s * 0.05
		arm_r_pivot.rotation.x = -0.18 - idle_s * 0.05
		cape_pivot.rotation.x = -0.10 + idle_s * 0.06
