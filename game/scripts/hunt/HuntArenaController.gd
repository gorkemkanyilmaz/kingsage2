extends Node3D
## HuntArenaController — "Lord'un Avı" Gerçek 3D Archero savaş motoru.
## 60 FPS hareket, sadece durulduğunda otomatik hedefleme/atış, fiziksel mermi ve çarpışma,
## 14 benzersiz 3D düşman + 2 aşamalı Karanlık Şövalye Boss AI, 23 yetenek etkisi ve 5 oda akışı.

signal hud_updated(snapshot: Dictionary)
signal room_cleared(room_index: int, room_gems: int, skill_choices: Array)
signal gate_opened(room_index: int)
signal run_finished(outcome: String, rooms_cleared: int, pending_gems: int)
signal boss_phase_changed(phase: int)

const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const RigScript := preload("res://scripts/hunt/HuntRig3D.gd")
const RendererScript := preload("res://scripts/hunt/HuntArena3D.gd")
const VFXScript := preload("res://scripts/hunt/HuntVFX3D.gd")

var world_root: Node3D
var arena_renderer: Node3D
var vfx: Node3D
var lord_rig: Node3D

var _hud_accum: float = 0.0
var _hud_dirty: bool = true

var rng := RandomNumberGenerator.new()

var run_active: bool = false
var combat_paused: bool = false
var run_id: String = ""
var map_index: int = 1
var map_def: Dictionary = {}
var room_index: int = 1
var rooms_cleared: int = 0
var pending_gems: int = 0
var room_enemy_gems: int = 0
var current_wave_idx: int = 0
var room_clear_emitted: bool = false
var gate_is_open: bool = false
var _cached_pillars: Array = []
var _walk_rects: Array = []
var _proj_rects: Array = []
var _spike_traps: Array = []
var _spike_cycle_t: float = 0.0
var _spike_active: bool = false
var _spike_hurt_cd: float = 0.0

const NAV_CELL := 30.0
const NAV_COLS := 31
const NAV_ROWS := 41
var _nav_blocked: PackedByteArray = PackedByteArray()
var _flow_dist: PackedInt32Array = PackedInt32Array()
var _flow_goal_cell: Vector2i = Vector2i(-1, -1)
var _flow_accum: float = 0.0

const ARENA_WALL_PAD_X := 48.0
const ARENA_WALL_PAD_TOP := 52.0
const ARENA_WALL_PAD_BOT := 54.0

# Lord çalışma zamanı durumu
var base_stats: Dictionary = {}
var skills: Dictionary = {}
var lord_pos: Vector2 = Vector2(460.0, 1080.0)
var lord_facing: Vector2 = Vector2.UP
var input_move_vec: Vector2 = Vector2.ZERO
var lord_radius: float = 24.0
var lord_hp: float = 360.0
var lord_max_hp: float = 360.0
var lord_shield: float = 0.0
var lord_shield_max: float = 0.0
var lord_shield_cd: float = 0.0
var lord_invuln_t: float = 0.0
var lord_shot_timer: float = 0.0
var lord_regen_timer: float = 0.0
var lord_aura_timer: float = 0.0
var lord_spirit_timer: float = 0.0
var lord_spirit_angle: float = 0.0
var lord_shots_fired: int = 0
var lord_dead: bool = false
var extra_life_used: bool = false

var _multishot_delay_t: float = -1.0
var _multishot_pending_dir: Vector2 = Vector2.UP
var _circle_angle: float = 0.0
var _circle_hit_cds: Dictionary = {}
var _sword_timer: float = 0.0
var _strike_timer: float = 0.0
var _meteor_timer: float = 0.0
var _invuln_star_t: float = 0.0
var _lord_slow_t: float = 0.0

const DASH_CD_MAX: float = 3.5
const VOLLEY_CD_MAX: float = 7.0
var dash_cd: float = 0.0
var dash_active_t: float = 0.0
var dash_dir: Vector2 = Vector2.UP
var volley_cd: float = 0.0

var enemies: Array[Dictionary] = []
var total_kills: int = 0

var _finish_delay_t: float = -1.0
var _pending_outcome: String = ""


func _ready() -> void:
	rng.randomize()
	_ensure_children()


func _ensure_children() -> void:
	if world_root != null:
		return
	world_root = Node3D.new()
	world_root.name = "HuntWorld"
	add_child(world_root)

	arena_renderer = RendererScript.new()
	arena_renderer.name = "ArenaRenderer"
	world_root.add_child(arena_renderer)

	vfx = VFXScript.new()
	vfx.name = "HuntVFX"
	world_root.add_child(vfx)

	lord_rig = RigScript.new()
	lord_rig.name = "LordRig"
	world_root.add_child(lord_rig)


func start_run(p_run_id: String, combat_stats: Dictionary, seed_val: int = 0, p_map_index: int = 1) -> void:
	_ensure_children()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	run_id = p_run_id
	map_index = clampi(p_map_index, 1, LordHuntModelScript.TOTAL_MAPS)
	map_def = LordHuntModelScript.get_map_def(map_index)
	base_stats = combat_stats.duplicate(true)
	skills.clear()
	room_index = 1
	rooms_cleared = 0
	pending_gems = 0
	total_kills = 0
	lord_shots_fired = 0
	lord_dead = false
	extra_life_used = false
	_multishot_delay_t = -1.0
	_circle_angle = 0.0
	_circle_hit_cds.clear()
	_sword_timer = 0.0
	_strike_timer = 0.0
	_meteor_timer = 0.0
	_invuln_star_t = 0.0
	_lord_slow_t = 0.0
	lord_radius = 24.0
	lord_invuln_t = 0.0
	run_active = true
	combat_paused = false
	_finish_delay_t = -1.0
	_pending_outcome = ""

	lord_max_hp = float(base_stats.get("max_hp", 360))
	lord_hp = lord_max_hp
	lord_shield_max = 0.0
	lord_shield = 0.0
	lord_rig.scale = Vector3.ONE
	lord_rig.configure_lord(base_stats.get("visual_gear", {}) as Dictionary)
	lord_rig.visible = true
	_load_room(1)


func set_paused(p: bool) -> void:
	combat_paused = p
	_hud_dirty = true


func stop_run() -> void:
	run_active = false
	combat_paused = false
	_clear_enemies()
	if vfx != null:
		vfx.clear_all()


func set_input_vector(vec: Vector2) -> void:
	if vec.length() > 1.0:
		input_move_vec = vec.normalized()
	else:
		input_move_vec = vec


func _read_keyboard_vector() -> Vector2:
	if DisplayServer.get_name() == "headless":
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized() if v.length() > 1.0 else v


func _clear_enemies() -> void:
	for en in enemies:
		var r = en.get("rig")
		if r != null and is_instance_valid(r):
			(r as Node).queue_free()
	enemies.clear()


func _load_room(idx: int) -> void:
	room_index = clampi(idx, 1, LordHuntModelScript.TOTAL_ROOMS)
	_clear_enemies()
	vfx.clear_all()
	arena_renderer.configure_room(room_index, map_index)

	lord_pos = Vector2(LordHuntModelScript.ARENA_WIDTH * 0.5, LordHuntModelScript.ARENA_HEIGHT - 120.0)
	lord_facing = Vector2.UP
	var lw := RendererScript.arena_to_world(lord_pos)
	lord_rig.position = lw
	lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
	lord_rig.set_anim("idle", true)
	if arena_renderer.has_method("update_camera_follow"):
		arena_renderer.update_camera_follow(lw, 1.0, Vector2.ZERO)
	lord_shot_timer = 0.20
	lord_invuln_t = 0.0
	dash_cd = 0.0
	dash_active_t = 0.0
	volley_cd = 0.0
	room_enemy_gems = 0
	current_wave_idx = 0
	room_clear_emitted = false
	gate_is_open = false
	_spike_cycle_t = 0.0
	_spike_active = false
	_spike_hurt_cd = 0.0

	_cached_pillars = arena_renderer.get_pillars()
	_walk_rects.clear()
	_proj_rects.clear()
	_spike_traps.clear()
	var obs_arr: Array = arena_renderer.call("get_obstacles") as Array if arena_renderer.has_method("get_obstacles") else []
	if obs_arr.is_empty():
		for r in _cached_pillars:
			_walk_rects.append(r)
			_proj_rects.append(r)
	else:
		for ob_raw in obs_arr:
			if typeof(ob_raw) != TYPE_DICTIONARY:
				continue
			var ob: Dictionary = ob_raw as Dictionary
			var r: Rect2 = ob.get("rect", Rect2())
			if bool(ob.get("blocks_walk", true)):
				_walk_rects.append(r)
			if bool(ob.get("blocks_proj", true)):
				_proj_rects.append(r)
			if bool(ob.get("is_hazard", false)):
				_spike_traps.append(r)
	_rebuild_nav_grid()
	_update_flow_field(true)

	# Oda geçişinde koruyucu kalkan ve kolye iyileşmesini yenile
	var sh_lvl := int(skills.get("protective_shield", 0))
	if sh_lvl > 0:
		lord_shield_max = 55.0 + float(sh_lvl) * 35.0
		lord_shield = lord_shield_max
	var r_heal := float(base_stats.get("room_heal_bonus", 0.0))
	if r_heal > 0.0 and lord_hp < lord_max_hp:
		lord_hp = minf(lord_max_hp, lord_hp + r_heal)
		vfx.add_floating_text(lord_pos, "+%d" % int(round(r_heal)), Color(0.45, 0.96, 0.55), 0.95)

	_spawn_wave(0)
	_hud_dirty = false
	_hud_accum = 0.0
	_emit_hud()


func _spawn_wave(wave_idx: int) -> void:
	var rdef: Dictionary = arena_renderer.room_def if (arena_renderer != null and typeof(arena_renderer.get("room_def")) == TYPE_DICTIONARY and not (arena_renderer.get("room_def") as Dictionary).is_empty()) else LordHuntModelScript.build_room_layout(map_index, room_index)
	var waves: Array = rdef.get("waves", []) as Array
	if wave_idx < 0 or wave_idx >= waves.size():
		return
	current_wave_idx = wave_idx
	if wave_idx > 0:
		vfx.add_floating_text(lord_pos + Vector2(0, -64), tr("hunt.hud.wave") % [wave_idx + 1, waves.size()], Color(1.0, 0.82, 0.36), 1.15)
	var w_entries: Array = waves[wave_idx] as Array
	for item in w_entries:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var spos := item.get("pos", Vector2(460, 260)) as Vector2
		if wave_idx > 0:
			vfx.add_burst(spos, 64.0, Color(0.96, 0.44, 0.26), 0.36)
		spawn_enemy(str(item.get("type", "goblin_raider")), spos, false)
	_hud_dirty = true


func spawn_enemy(etype: String, pos: Vector2, is_summon: bool = false) -> Dictionary:
	var edef: Dictionary = LordHuntModelScript.ENEMY_DEFS.get(etype, LordHuntModelScript.ENEMY_DEFS["goblin_raider"])
	var is_flying := bool(edef.get("flying", false))
	var hp_m := float(map_def.get("hp_mult", 1.0))
	var dmg_m := float(map_def.get("dmg_mult", 1.0))
	var spd_m := float(map_def.get("speed_mult", 1.0))
	var scale_hp := (0.58 if is_summon else 1.0) * hp_m
	var max_hp := float(edef.get("hp", 120.0)) * scale_hp
	var rad := float(edef.get("radius", 24.0))
	var safe_pos := _resolve_enemy_pos(pos, rad, is_flying)
	var rig: Node3D = RigScript.new()
	rig.name = "EnemyRig_%s_%d" % [etype, enemies.size()]
	rig.configure_enemy(etype, bool(edef.get("is_elite", false)), bool(edef.get("is_boss", false)))
	rig.position = RendererScript.arena_to_world(safe_pos)
	world_root.add_child(rig)

	var en := {
		"id": rng.randi_range(1000, 999999),
		"type": etype,
		"def": edef,
		"rig": rig,
		"pos": safe_pos,
		"knock_vel": Vector2.ZERO,
		"flying": is_flying,
		"dmg_mult": dmg_m,
		"spd_mult": spd_m,
		"facing": (lord_pos - safe_pos).normalized() if (lord_pos - safe_pos).length() > 1.0 else Vector2.DOWN,
		"radius": rad,
		"hp": max_hp,
		"max_hp": max_hp,
		"state": "idle",  # idle | windup | dash | leap | dead
		"state_t": 0.0,
		"cooldown_t": rng.randf_range(0.35, 0.95),
		"summon_t": float(edef.get("summon_interval", 6.5)) * 0.65,
		"stealth_t": rng.randf_range(2.2, 4.0),
		"is_stealthed": false,
		"stealth_dur": 0.0,
		"flank_sign": 1.0 if (enemies.size() % 2 == 0) else -1.0,
		"dash_dir": Vector2.DOWN,
		"pending_action": "",
		"pending_target": safe_pos,
		"reposition_t": 0.0,
		"burn_t": 0.0,
		"burn_dps": 0.0,
		"poison_t": 0.0,
		"poison_dps": 0.0,
		"frost_t": 0.0,
		"phase": 1,
		"boss_pattern_idx": 0,
		"contact_cd": 0.0,
		"charges_left": 0,
		"spiral_left": 0,
		"spiral_t": 0.0,
		"spiral_angle": 0.0,
		"slide_sign": 0.0,
		"slide_t": 0.0,
		"is_summon": is_summon,
		"summoner_id": 0,
	}
	enemies.append(en)
	return en


func apply_skill_choice(skill_id: String) -> void:
	if not LordHuntModelScript.SKILL_DEFS.has(skill_id):
		return
	var cur := int(skills.get(skill_id, 0))
	var max_l := int((LordHuntModelScript.SKILL_DEFS[skill_id] as Dictionary).get("max_level", 5))
	if cur >= max_l:
		return
	skills[skill_id] = cur + 1

	if skill_id == "max_hp_up":
		var add_hp := roundf(lord_max_hp * 0.20)
		lord_max_hp += add_hp
		lord_hp = minf(lord_max_hp, lord_hp + add_hp + 35.0)
		vfx.add_floating_text(lord_pos, "+%d HP" % int(round(add_hp)), Color(0.45, 0.98, 0.56), 1.05)
	elif skill_id == "protective_shield":
		lord_shield_max = 55.0 + float(skills[skill_id]) * 35.0
		lord_shield = lord_shield_max
		vfx.add_floating_text(lord_pos, tr("hunt.vfx.shield_up"), Color(0.48, 0.86, 1.0), 1.05)
	elif skill_id == "hp_regen":
		var heal := 45.0
		lord_hp = minf(lord_max_hp, lord_hp + heal)
		vfx.add_floating_text(lord_pos, "+%d" % int(heal), Color(0.45, 0.98, 0.56), 1.05)
	elif skill_id == "giant":
		var add_g_hp := roundf(lord_max_hp * 0.15)
		lord_max_hp += add_g_hp
		lord_hp = minf(lord_max_hp, lord_hp + add_g_hp + 25.0)
		lord_rig.scale = Vector3(1.14, 1.14, 1.14) if int(skills.get("dwarf", 0)) == 0 else Vector3.ONE
		vfx.add_floating_text(lord_pos, "+%d HP" % int(round(add_g_hp)), Color(1.0, 0.72, 0.32), 1.08)
	elif skill_id == "dwarf":
		lord_radius = 18.0
		lord_rig.scale = Vector3.ONE if int(skills.get("giant", 0)) > 0 else Vector3(0.86, 0.86, 0.86)
		vfx.add_floating_text(lord_pos, "+18% CRIT", Color(0.56, 0.96, 0.84), 1.05)
	elif skill_id == "invincibility_star":
		_invuln_star_t = 9.0
		lord_invuln_t = maxf(lord_invuln_t, 2.5)
		vfx.add_burst(lord_pos, 64.0, Color(1.0, 0.94, 0.44), 0.32)

	combat_paused = false
	_open_north_gate()
	_hud_dirty = false
	_hud_accum = 0.0
	_emit_hud()


func _open_north_gate() -> void:
	if gate_is_open:
		return
	gate_is_open = true
	arena_renderer.set_gate_open(true)
	gate_opened.emit(room_index)


func force_clear_room_for_test() -> void:
	# Test yardımcısı yalnızca test senaryolarında kullanılmak üzere temizlik tetikler
	_clear_enemies()
	_on_all_enemies_defeated()


func trigger_gate_transition() -> bool:
	if not run_active or not gate_is_open:
		return false
	if room_index >= LordHuntModelScript.TOTAL_ROOMS:
		return false
	combat_paused = false
	_load_room(room_index + 1)
	return true


func _effective_move_speed() -> float:
	var spd := float(base_stats.get("move_speed", 295.0))
	var swift := int(skills.get("swift_step", 0))
	if swift > 0:
		spd *= (1.0 + 0.12 * float(swift))
	if _lord_slow_t > 0.0:
		spd *= 0.68
	return spd


func _effective_attack_speed() -> float:
	var spd := float(base_stats.get("attack_speed", 1.45))
	var rap := int(skills.get("rapid_shot", 0))
	if rap > 0:
		spd *= (1.0 + 0.16 * float(rap))
	return spd


func _effective_damage() -> float:
	var dmg := float(base_stats.get("damage", 38.0))
	var pwr := int(skills.get("power_shot", 0))
	if pwr > 0:
		dmg *= (1.0 + 0.20 * float(pwr))
	if int(skills.get("giant", 0)) > 0:
		dmg *= 1.35
	if int(skills.get("rage", 0)) > 0:
		var miss_ratio := clampf(1.0 - (lord_hp / maxf(1.0, lord_max_hp)), 0.0, 1.0)
		dmg *= (1.0 + miss_ratio * 0.45)
	return dmg


func _effective_dmg_reduction() -> float:
	var red := float(base_stats.get("damage_reduction", 0.0))
	var dr := int(skills.get("damage_reduction", 0))
	if dr > 0:
		red += 0.07 * float(dr)
	var armor := float(base_stats.get("armor", 4.0)) + float(int(skills.get("strong_armor", 0))) * 10.0
	var armor_red := armor / (armor + 100.0)
	return clampf(1.0 - (1.0 - red) * (1.0 - armor_red), 0.0, 0.78)


func _effective_crit_chance() -> float:
	var dw := 0.18 if int(skills.get("dwarf", 0)) > 0 else 0.0
	return clampf(float(base_stats.get("crit_chance", 0.08)) + float(int(skills.get("crit_strike", 0))) * 0.09 + dw, 0.05, 0.85)


func _effective_dodge_chance() -> float:
	return clampf(float(base_stats.get("dodge_chance", 0.0)) + float(int(skills.get("agile_lord", 0))) * 0.08 + float(int(skills.get("phantom_step", 0))) * 0.04, 0.0, 0.55)


func _process(delta: float) -> void:
	if not run_active:
		return
	var dt := minf(delta, 0.05)
	if _finish_delay_t > 0.0:
		_finish_delay_t -= dt
		lord_rig.step(dt)
		vfx.step(dt)
		arena_renderer.step(dt)
		if _finish_delay_t <= 0.0:
			_finish_delay_t = -1.0
			run_active = false
			run_finished.emit(_pending_outcome, rooms_cleared, pending_gems)
		return

	if combat_paused:
		lord_rig.step(dt)
		arena_renderer.step(dt)
		vfx.step(dt)
		return

	step_simulation(dt)


func step_simulation(delta: float) -> void:
	if not run_active or combat_paused or lord_dead:
		return

	arena_renderer.step(delta)
	vfx.telegraphs.clear()

	# Aktif yetenek bekleme süreleri
	dash_cd = maxf(0.0, dash_cd - delta)
	volley_cd = maxf(0.0, volley_cd - delta)

	# Hareket girdisi (joystick veya klavye)
	var kb_vec := _read_keyboard_vector()
	var move_vec := input_move_vec if input_move_vec.length() > 0.05 else kb_vec
	var is_moving := move_vec.length() > 0.05

	if dash_active_t > 0.0:
		dash_active_t = maxf(0.0, dash_active_t - delta)
		var dash_spd := _effective_move_speed() * 2.85
		lord_pos += dash_dir * dash_spd * delta
		lord_pos = _resolve_arena_and_pillars(lord_pos, lord_radius, true)
		lord_facing = dash_dir
		lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
		lord_rig.set_anim("walk")
		lord_invuln_t = maxf(lord_invuln_t, 0.08)
		lord_shot_timer = maxf(lord_shot_timer, 0.14)
	elif is_moving:
		var spd := _effective_move_speed()
		lord_pos += move_vec * spd * delta
		lord_pos = _resolve_arena_and_pillars(lord_pos, lord_radius, true)
		lord_facing = move_vec.normalized()
		lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
		lord_rig.set_anim("walk")
		# Hareket ederken otomatik saldırı KESİNLİKLE durur (Archero kuralı)
		lord_shot_timer = maxf(lord_shot_timer, 0.14)
	else:
		# Durulduğunda en uygun düşmanı otomatik hedefle ve ateş et!
		var target := _find_best_target()
		if not target.is_empty():
			var to_t: Vector2 = (target["pos"] as Vector2) - lord_pos
			if to_t.length() > 2.0:
				lord_facing = to_t.normalized()
				lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
			lord_shot_timer -= delta
			if lord_shot_timer <= 0.0:
				_fire_lord_volley(lord_facing)
				lord_shot_timer = 1.0 / maxf(0.5, _effective_attack_speed())
		else:
			if lord_rig.anim_state == "walk":
				lord_rig.set_anim("idle")

	var lw_cur := RendererScript.arena_to_world(lord_pos)
	lord_rig.position = lw_cur
	lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
	lord_rig.stealth_alpha = 0.55 if lord_invuln_t > 0.0 else 1.0
	lord_rig.step(delta)
	if arena_renderer.has_method("update_camera_follow"):
		var sv: float = float(vfx.get("shake_strength")) if vfx != null else 0.0
		var sh: Vector2 = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * sv
		arena_renderer.update_camera_follow(lw_cur, delta, sh)

	# Pasif yetenek zamanlayıcıları
	if lord_invuln_t > 0.0:
		lord_invuln_t = maxf(0.0, lord_invuln_t - delta)
	var reg_lvl := int(skills.get("hp_regen", 0))
	if reg_lvl > 0 and lord_hp < lord_max_hp:
		lord_regen_timer += delta
		if lord_regen_timer >= 2.0:
			lord_regen_timer = 0.0
			var h_amt := 6.0 + float(reg_lvl) * 5.0
			lord_hp = minf(lord_max_hp, lord_hp + h_amt)
			vfx.add_floating_text(lord_pos, "+%d" % int(round(h_amt)), Color(0.46, 0.98, 0.58), 0.85)
	if lord_shield_max > 0.0 and lord_shield < lord_shield_max:
		lord_shield_cd -= delta
		if lord_shield_cd <= 0.0:
			lord_shield_cd = 6.0
			lord_shield = lord_shield_max

	# Kutsal Aura
	var aura_lvl := int(skills.get("holy_aura", 0))
	if aura_lvl > 0:
		var a_rad := 125.0 + float(aura_lvl) * 14.0
		vfx.holy_aura_radius = a_rad
		vfx.holy_aura_center = lord_pos
		lord_aura_timer += delta
		if lord_aura_timer >= 0.55:
			lord_aura_timer = 0.0
			var admg := 14.0 + float(aura_lvl) * 11.0
			for en in enemies:
				if str(en["state"]) != "dead" and lord_pos.distance_to(en["pos"] as Vector2) <= a_rad + float(en["radius"]):
					_damage_enemy(en, admg, false, Color(1.0, 0.92, 0.48), Vector2.ZERO)
	else:
		vfx.holy_aura_radius = 0.0

	# Ruh Çağrısı + Kalkan Refakatçisi (Wingman)
	var sp_lvl := int(skills.get("spirit_summon", 0))
	var has_wingman := int(skills.get("wingman", 0)) > 0
	if sp_lvl > 0 or has_wingman:
		lord_spirit_angle += delta * 2.8
		var sp_pos := lord_pos + Vector2(cos(lord_spirit_angle), sin(lord_spirit_angle)) * 58.0
		vfx.spirit_active = true
		vfx.spirit_pos = sp_pos
		if sp_lvl > 0:
			lord_spirit_timer -= delta
			if lord_spirit_timer <= 0.0:
				var stgt := _find_best_target()
				if not stgt.is_empty():
					lord_spirit_timer = maxf(0.45, 1.15 - float(sp_lvl) * 0.22)
					var sdir: Vector2 = ((stgt["pos"] as Vector2) - sp_pos).normalized()
					vfx.projectiles.append({
						"pos": sp_pos,
						"vel": sdir * 580.0,
						"damage": _effective_damage() * (0.45 + float(sp_lvl) * 0.16),
						"enemy": false,
						"kind": "spirit_bolt",
						"pierce": 0,
						"bounce": 0,
						"ricochet": 0,
						"hit_ids": [],
						"fire": false,
						"poison": false,
						"frost": false,
						"ttl": 2.0,
					})
	else:
		vfx.spirit_active = false

	_step_archero_abilities(delta)
	_step_enemies(delta)
	_step_projectiles(delta)
	_step_bombs_and_zones(delta)
	_step_hazards(delta)
	_flow_accum += delta
	if _flow_accum >= 0.15:
		_flow_accum = 0.0
		_update_flow_field(false)
	vfx.step(delta)

	# Açık kapı geçiş kontrolü (0 enerji maliyeti!)
	if gate_is_open and room_index < LordHuntModelScript.TOTAL_ROOMS:
		var g_rect: Rect2 = arena_renderer.get_gate_rect()
		if g_rect.grow(14.0).has_point(lord_pos):
			trigger_gate_transition()
			return

	_hud_accum += delta
	if _hud_dirty or _hud_accum >= 0.08:
		_hud_accum = 0.0
		_hud_dirty = false
		_emit_hud()


func _find_best_target() -> Dictionary:
	var best := {}
	var best_score := INF
	for en in enemies:
		if str(en["state"]) == "dead" or bool(en.get("is_stealthed", false)):
			continue
		var ep: Vector2 = en["pos"]
		var d := lord_pos.distance_to(ep)
		var blocked := _segment_hits_pillar(lord_pos, ep)
		var score := d + (420.0 if blocked else 0.0)
		if score < best_score:
			best_score = score
			best = en
	return best


func _fire_lord_volley(dir: Vector2) -> void:
	lord_rig.set_anim("attack", true)
	lord_shots_fired += 1
	var mf_col := Color(1.0, 0.48, 0.18) if int(skills.get("fire_arrow", 0)) > 0 else (Color(0.42, 0.92, 1.0) if int(skills.get("frost_arrow", 0)) > 0 else Color(1.0, 0.88, 0.40))
	vfx.add_muzzle_flash(lord_pos + dir.normalized() * 24.0, mf_col)
	_fire_single_arrow_fan(dir, 1.0)
	if int(skills.get("multishot", 0)) > 0:
		_multishot_delay_t = 0.09
		_multishot_pending_dir = dir


func _fire_single_arrow_fan(dir: Vector2, mult_scale: float) -> void:
	var dmg := _effective_damage() * mult_scale
	var dbl := int(skills.get("double_arrow", 0))
	var trp := int(skills.get("triple_arrow", 0))
	var ext := int(skills.get("extra_projectile", 0))
	var sid_arr := int(skills.get("side_arrows", 0))
	var rear_arr := int(skills.get("rear_arrow", 0))
	var prc := int(skills.get("piercing_arrow", 0))
	var bnc := int(skills.get("bouncing_arrow", 0))
	var has_fire := int(skills.get("fire_arrow", 0)) > 0
	var has_pois := int(skills.get("poison_arrow", 0)) > 0
	var has_frost := int(skills.get("frost_arrow", 0)) > 0

	var perp := Vector2(-dir.y, dir.x)
	var front_count := 1 + dbl
	var spacing := 14.0
	for i in range(front_count):
		var offset_idx := float(i) - float(front_count - 1) * 0.5
		_spawn_player_projectile(lord_pos + dir * 24.0 + perp * (offset_idx * spacing), dir, dmg * (0.88 if dbl > 0 else 1.0), prc, bnc, has_fire, has_pois, has_frost)

	if trp > 0:
		for k in range(trp):
			var ang := deg_to_rad(18.0 + float(k) * 10.0)
			_spawn_player_projectile(lord_pos + dir * 20.0, dir.rotated(ang), dmg * 0.78, prc, bnc, has_fire, has_pois, has_frost)
			_spawn_player_projectile(lord_pos + dir * 20.0, dir.rotated(-ang), dmg * 0.78, prc, bnc, has_fire, has_pois, has_frost)

	if ext > 0:
		for k in range(ext):
			var sang := deg_to_rad(48.0 + float(k) * 16.0)
			_spawn_player_projectile(lord_pos + dir * 18.0, dir.rotated(sang), dmg * 0.72, prc, bnc, has_fire, has_pois, has_frost)
			_spawn_player_projectile(lord_pos + dir * 18.0, dir.rotated(-sang), dmg * 0.72, prc, bnc, has_fire, has_pois, has_frost)

	if sid_arr > 0:
		_spawn_player_projectile(lord_pos + perp * 18.0, perp, dmg * 0.75, prc, bnc, has_fire, has_pois, has_frost)
		_spawn_player_projectile(lord_pos - perp * 18.0, -perp, dmg * 0.75, prc, bnc, has_fire, has_pois, has_frost)

	if rear_arr > 0:
		_spawn_player_projectile(lord_pos - dir * 18.0, -dir, dmg * 0.80, prc, bnc, has_fire, has_pois, has_frost)


func _step_archero_abilities(delta: float) -> void:
	if _lord_slow_t > 0.0:
		_lord_slow_t = maxf(0.0, _lord_slow_t - delta)

	if _multishot_delay_t > 0.0:
		_multishot_delay_t -= delta
		if _multishot_delay_t <= 0.0:
			_multishot_delay_t = -1.0
			if not lord_dead and not combat_paused:
				_fire_single_arrow_fan(_multishot_pending_dir, 0.86)

	if int(skills.get("invincibility_star", 0)) > 0:
		_invuln_star_t += delta
		if _invuln_star_t >= 10.0:
			_invuln_star_t = 0.0
			lord_invuln_t = maxf(lord_invuln_t, 2.5)
			vfx.add_burst(lord_pos, 66.0, Color(1.0, 0.94, 0.42), 0.34)
			vfx.add_floating_text(lord_pos, tr("hunt.skill.invincibility_star.name"), Color(1.0, 0.94, 0.44), 0.95)

	# Yörünge Çemberleri + Uçan Kılıçlar
	vfx.orbit_nodes.clear()
	_circle_angle = fmod(_circle_angle + delta * 3.1, TAU)
	for ck in _circle_hit_cds.keys():
		var left_cd := float(_circle_hit_cds[ck]) - delta
		if left_cd <= 0.0:
			_circle_hit_cds.erase(ck)
		else:
			_circle_hit_cds[ck] = left_cd

	var active_circles: Array[Dictionary] = []
	if int(skills.get("fire_circle", 0)) > 0:
		active_circles.append({"id": "fire_circle", "col": Color(1.0, 0.46, 0.16), "kind": "fire"})
	if int(skills.get("ice_circle", 0)) > 0:
		active_circles.append({"id": "ice_circle", "col": Color(0.42, 0.92, 1.0), "kind": "frost"})
	if int(skills.get("bolt_circle", 0)) > 0:
		active_circles.append({"id": "bolt_circle", "col": Color(0.56, 0.84, 1.0), "kind": "bolt"})
	if int(skills.get("poison_circle", 0)) > 0:
		active_circles.append({"id": "poison_circle", "col": Color(0.42, 0.96, 0.42), "kind": "poison"})
	if int(skills.get("obsidian_circle", 0)) > 0:
		active_circles.append({"id": "obsidian_circle", "col": Color(0.76, 0.38, 1.0), "kind": "obsidian"})

	if not active_circles.is_empty():
		var total_orbs := active_circles.size() * 2
		var c_idx := 0
		var orb_dmg := _effective_damage() * 0.62
		for cd_def in active_circles:
			for pair_i in range(2):
				var ang := _circle_angle + float(c_idx) * (TAU / float(total_orbs))
				c_idx += 1
				var opos := lord_pos + Vector2(cos(ang), sin(ang)) * 84.0
				vfx.orbit_nodes.append({"pos": opos, "color": cd_def["col"], "kind": "orb", "yaw": ang})
				for en in enemies:
					if str(en["state"]) == "dead" or bool(en.get("is_stealthed", false)):
						continue
					var hkey := str(cd_def["id"]) + "_" + str(en["id"])
					if _circle_hit_cds.has(hkey):
						continue
					if opos.distance_to(en["pos"] as Vector2) <= float(en["radius"]) + 18.0:
						_circle_hit_cds[hkey] = 0.42
						var ekind := str(cd_def["kind"])
						if ekind == "fire":
							en["burn_t"] = 2.6; en["burn_dps"] = 14.0
						elif ekind == "frost":
							en["frost_t"] = 2.0
						elif ekind == "poison":
							en["poison_t"] = 3.2; en["poison_dps"] = 12.0
						elif ekind == "bolt":
							_trigger_chain_lightning(en, orb_dmg * 0.65, 2)
						_damage_enemy(en, orb_dmg * (1.28 if ekind == "obsidian" else 1.0), false, cd_def["col"] as Color, (en["pos"] as Vector2 - lord_pos).normalized())
				if str(cd_def["kind"]) == "obsidian":
					for pi in range(vfx.projectiles.size() - 1, -1, -1):
						var epr: Dictionary = vfx.projectiles[pi]
						if bool(epr.get("enemy", false)) and opos.distance_to(epr["pos"] as Vector2) <= 24.0:
							vfx.add_burst(epr["pos"] as Vector2, 20.0, Color(0.76, 0.42, 1.0), 0.16)
							vfx.projectiles.remove_at(pi)

	# Uçan Kılıçlar (Blaze, Frost, Bolt, Venom Swords)
	var sword_specs: Array[Dictionary] = []
	if int(skills.get("blaze_sword", 0)) > 0:
		sword_specs.append({"col": Color(1.0, 0.48, 0.18), "kind": "fire"})
	if int(skills.get("frost_sword", 0)) > 0:
		sword_specs.append({"col": Color(0.46, 0.92, 1.0), "kind": "frost"})
	if int(skills.get("bolt_sword", 0)) > 0:
		sword_specs.append({"col": Color(0.60, 0.86, 1.0), "kind": "bolt"})
	if int(skills.get("venom_sword", 0)) > 0:
		sword_specs.append({"col": Color(0.46, 0.94, 0.46), "kind": "poison"})
	if not sword_specs.is_empty():
		for si in range(sword_specs.size()):
			var sw_s: Dictionary = sword_specs[si]
			var side_ang := lord_facing.angle() + (PI * 0.45 if si % 2 == 0 else -PI * 0.45) + float(si / 2) * 0.35
			var sw_pos := lord_pos + Vector2.RIGHT.rotated(side_ang) * (54.0 + float(si / 2) * 14.0)
			vfx.orbit_nodes.append({"pos": sw_pos, "color": sw_s["col"], "kind": "sword", "yaw": atan2(lord_facing.x, lord_facing.y)})
		_sword_timer -= delta
		if _sword_timer <= 0.0:
			var stgt := _find_best_target()
			if not stgt.is_empty():
				_sword_timer = 1.40
				for si in range(sword_specs.size()):
					var sw_s: Dictionary = sword_specs[si]
					var side_ang := lord_facing.angle() + (PI * 0.45 if si % 2 == 0 else -PI * 0.45)
					var sw_pos := lord_pos + Vector2.RIGHT.rotated(side_ang) * 54.0
					var sdir := ((stgt["pos"] as Vector2) - sw_pos).normalized()
					var skind := str(sw_s["kind"])
					vfx.projectiles.append({
						"pos": sw_pos,
						"vel": sdir * 720.0,
						"damage": _effective_damage() * 0.92,
						"enemy": false,
						"kind": "sword_shot",
						"color": sw_s["col"],
						"pierce": 0,
						"bounce": 0,
						"ricochet": 0,
						"hit_ids": [],
						"fire": skind == "fire",
						"poison": skind == "poison",
						"frost": skind == "frost",
						"ttl": 1.6,
					})

	# Gök Darbeleri (Strikes)
	var strike_specs: Array[Dictionary] = []
	if int(skills.get("blaze_strike", 0)) > 0:
		strike_specs.append({"col": Color(1.0, 0.42, 0.16), "kind": "fire"})
	if int(skills.get("frost_strike", 0)) > 0:
		strike_specs.append({"col": Color(0.45, 0.92, 1.0), "kind": "frost"})
	if int(skills.get("bolt_strike", 0)) > 0:
		strike_specs.append({"col": Color(0.60, 0.86, 1.0), "kind": "bolt"})
	if int(skills.get("venom_strike", 0)) > 0:
		strike_specs.append({"col": Color(0.42, 0.95, 0.44), "kind": "poison"})
	if not strike_specs.is_empty():
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			var live_ens: Array[Dictionary] = []
			for en in enemies:
				if str(en["state"]) != "dead" and not bool(en.get("is_stealthed", false)):
					live_ens.append(en)
			if not live_ens.is_empty():
				_strike_timer = 2.15
				for sp_def in strike_specs:
					var ten := live_ens[rng.randi_range(0, live_ens.size() - 1)]
					var tp: Vector2 = ten["pos"]
					var sk_col: Color = sp_def["col"]
					vfx.add_beam(tp + Vector2(0, -180.0), tp, 24.0, sk_col)
					vfx.add_burst(tp, 76.0, sk_col, 0.30)
					var sk_kind := str(sp_def["kind"])
					if sk_kind == "fire":
						ten["burn_t"] = 3.0; ten["burn_dps"] = 18.0
					elif sk_kind == "frost":
						ten["frost_t"] = 2.4
					elif sk_kind == "poison":
						ten["poison_t"] = 3.4; ten["poison_dps"] = 16.0
					_damage_enemy(ten, _effective_damage() * 1.15, false, sk_col, Vector2.ZERO)

	# Meteor Yağmuru & Düşen Yıldız
	if int(skills.get("meteor_shower", 0)) > 0 or int(skills.get("star_fall", 0)) > 0:
		_meteor_timer -= delta
		if _meteor_timer <= 0.0:
			var live_m: Array[Dictionary] = []
			for en in enemies:
				if str(en["state"]) != "dead" and not bool(en.get("is_stealthed", false)):
					live_m.append(en)
			if not live_m.is_empty():
				_meteor_timer = 2.45
				if int(skills.get("meteor_shower", 0)) > 0:
					for _mi in range(2):
						var ten_m := live_m[rng.randi_range(0, live_m.size() - 1)]
						var mpos: Vector2 = ten_m["pos"]
						vfx.add_beam(mpos + Vector2(-45, -210.0), mpos, 30.0, Color(1.0, 0.48, 0.16))
						vfx.add_burst(mpos, 110.0, Color(1.0, 0.44, 0.14), 0.38)
						for other in live_m:
							if mpos.distance_to(other["pos"] as Vector2) <= 110.0:
								other["burn_t"] = 2.8; other["burn_dps"] = 16.0
								_damage_enemy(other, _effective_damage() * 1.35, false, Color(1.0, 0.56, 0.22), Vector2.ZERO)
				if int(skills.get("star_fall", 0)) > 0:
					for _si in range(2):
						var ten_s := live_m[rng.randi_range(0, live_m.size() - 1)]
						var spos: Vector2 = ten_s["pos"]
						vfx.add_beam(spos + Vector2(30, -210.0), spos, 24.0, Color(0.98, 0.90, 0.42))
						vfx.add_burst(spos, 96.0, Color(0.98, 0.92, 0.52), 0.34)
						for other in live_m:
							if spos.distance_to(other["pos"] as Vector2) <= 96.0:
								_damage_enemy(other, _effective_damage() * 1.18, true, Color(1.0, 0.92, 0.46), Vector2.ZERO)


func trigger_dash() -> bool:
	if not run_active or combat_paused or lord_dead or dash_cd > 0.0:
		return false
	var kb_vec := _read_keyboard_vector()
	var move_vec := input_move_vec if input_move_vec.length() > 0.05 else kb_vec
	dash_dir = move_vec.normalized() if move_vec.length() > 0.05 else lord_facing.normalized()
	if dash_dir.length_squared() < 0.01:
		dash_dir = Vector2.UP
	dash_active_t = 0.22
	var ag_lvl := int(skills.get("agile_lord", 0))
	dash_cd = DASH_CD_MAX * maxf(0.55, 1.0 - 0.14 * float(ag_lvl))
	lord_invuln_t = maxf(lord_invuln_t, 0.28)
	vfx.add_muzzle_flash(lord_pos, Color(0.42, 0.85, 1.0))
	vfx.add_burst(lord_pos, 46.0, Color(0.38, 0.82, 1.0), 0.28)
	_hud_dirty = true
	_emit_hud()
	return true


func trigger_volley() -> bool:
	if not run_active or combat_paused or lord_dead or volley_cd > 0.0:
		return false
	var aim := lord_facing.normalized()
	var target := _find_best_target()
	if not target.is_empty():
		var to_t: Vector2 = (target["pos"] as Vector2) - lord_pos
		if to_t.length() > 2.0:
			aim = to_t.normalized()
	if aim.length_squared() < 0.01:
		aim = Vector2.UP
	lord_facing = aim
	lord_rig.facing_angle = atan2(lord_facing.x, lord_facing.y)
	lord_rig.set_anim("attack", true)
	vfx.add_muzzle_flash(lord_pos + aim * 26.0, Color(1.0, 0.86, 0.34))
	var dmg := _effective_damage() * 0.88
	var prc := int(skills.get("piercing_arrow", 0))
	var bnc := int(skills.get("bouncing_arrow", 0))
	var has_fire := int(skills.get("fire_arrow", 0)) > 0
	var has_pois := int(skills.get("poison_arrow", 0)) > 0
	var has_frost := int(skills.get("frost_arrow", 0)) > 0
	for deg in [-28.0, -14.0, 0.0, 14.0, 28.0]:
		var d := aim.rotated(deg_to_rad(float(deg)))
		_spawn_player_projectile(lord_pos + d * 24.0, d, dmg, prc, bnc, has_fire, has_pois, has_frost)
	volley_cd = VOLLEY_CD_MAX
	_hud_dirty = true
	_emit_hud()
	return true


func _spawn_player_projectile(pos: Vector2, dir: Vector2, dmg: float, pierce: int, bounce: int, fire: bool, poison: bool, frost: bool) -> void:
	vfx.projectiles.append({
		"pos": pos,
		"vel": dir.normalized() * 760.0,
		"damage": dmg,
		"enemy": false,
		"kind": "arrow",
		"pierce": pierce,
		"bounce": bounce,
		"ricochet": 3 if int(skills.get("ricochet", 0)) > 0 else 0,
		"hit_ids": [],
		"fire": fire,
		"poison": poison,
		"frost": frost,
		"ttl": 2.4,
	})


func _spawn_enemy_projectile(pos: Vector2, dir: Vector2, speed: float, dmg: float, kind: String, homing: bool = false, bounces: int = 0) -> void:
	var eff_spd := speed * (0.70 if int(skills.get("slow_projectile", 0)) > 0 else 1.0)
	vfx.projectiles.append({
		"pos": pos,
		"vel": dir.normalized() * eff_spd,
		"speed": eff_spd,
		"damage": dmg,
		"enemy": true,
		"kind": kind,
		"homing": homing,
		"bounce": bounces,
		"ttl": 3.8 if bounces > 0 else 3.5,
	})


func _step_enemies(delta: float) -> void:
	var any_alive := false
	for en_idx in range(enemies.size()):
		var en: Dictionary = enemies[en_idx]
		if str(en["state"]) == "dead":
			continue
		any_alive = true
		var rig: Node3D = en["rig"]
		var edef: Dictionary = en["def"]
		var etype: String = str(en["type"])
		var beh: String = str(edef.get("behavior", "raider_chase"))
		var ep: Vector2 = en["pos"]
		var to_lord := lord_pos - ep
		var dist := to_lord.length()
		var dir_to_lord := to_lord.normalized() if dist > 1.0 else Vector2.DOWN

		# DOT & Frost etkileri
		if float(en["burn_t"]) > 0.0:
			en["burn_t"] = float(en["burn_t"]) - delta
			rig.burn_tint = 0.2
			en["hp"] = float(en["hp"]) - float(en["burn_dps"]) * delta
		if float(en["poison_t"]) > 0.0:
			en["poison_t"] = float(en["poison_t"]) - delta
			rig.poison_tint = 0.2
			en["hp"] = float(en["hp"]) - float(en["poison_dps"]) * delta
		if float(en.get("dark_mark_t", 0.0)) > 0.0:
			en["dark_mark_t"] = float(en["dark_mark_t"]) - delta
			if float(en["dark_mark_t"]) <= 0.0:
				var dmd := float(en.get("dark_mark_dmg", _effective_damage() * 0.85))
				vfx.add_burst(ep, 82.0, Color(0.76, 0.36, 1.0), 0.30)
				for other in enemies:
					if str(other["state"]) != "dead" and ep.distance_to(other["pos"] as Vector2) <= 82.0:
						_damage_enemy(other, dmd, false, Color(0.80, 0.44, 1.0), Vector2.ZERO)
		if float(en["hp"]) <= 0.0:
			_kill_enemy(en)
			continue

		var slow_mult := 1.0
		if float(en["frost_t"]) > 0.0:
			en["frost_t"] = float(en["frost_t"]) - delta
			rig.frost_tint = 0.2
			slow_mult = 0.56

		# Karanlık Şövalye %50 can altında 2. Aşama geçişi!
		if bool(edef.get("is_boss", false)) and int(en["phase"]) == 1 and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
			en["phase"] = 2
			rig.boss_phase2 = true
			vfx.add_burst(ep, 200.0, Color(1.0, 0.22, 0.24), 0.55)
			vfx.add_shake(14.0)
			vfx.add_floating_text(ep, tr("hunt.vfx.boss_phase2"), Color(1.0, 0.28, 0.24), 1.35)
			boss_phase_changed.emit(2)

		var spd := float(edef.get("move_speed", 120.0)) * float(en.get("spd_mult", 1.0)) * slow_mult
		if etype == "barbarian_berserker" and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
			spd *= 1.32
		if bool(edef.get("is_boss", false)) and int(en["phase"]) == 2:
			spd *= 1.25

		var is_fly := bool(en.get("flying", false))
		var kv: Vector2 = en.get("knock_vel", Vector2.ZERO) as Vector2
		if kv.length() > 1.0:
			if kv.length() > 35.0:
				spd *= 0.15
			ep = _resolve_enemy_pos(ep + kv * delta, float(en["radius"]), is_fly)
			en["pos"] = ep
			en["knock_vel"] = kv.move_toward(Vector2.ZERO, 1350.0 * delta)

		en["cooldown_t"] = maxf(0.0, float(en["cooldown_t"]) - delta)
		en["contact_cd"] = maxf(0.0, float(en.get("contact_cd", 0.0)) - delta)
		en["slide_t"] = maxf(0.0, float(en.get("slide_t", 0.0)) - delta)

		# Temas hasarı / yakın menzil reflekssel kılıç darbesi
		var e_dmg_scaled := float(edef.get("damage", 18.0)) * float(en.get("dmg_mult", 1.0))
		if str(edef.get("category", "melee")) in ["melee", "boss"] or beh == "shield_guard":
			if not bool(en.get("is_stealthed", false)) and dist <= float(en["radius"]) + lord_radius + 4.0 and float(en["contact_cd"]) <= 0.0:
				en["contact_cd"] = 0.90
				rig.set_anim("attack", true)
				vfx.add_slash_arc(ep, dir_to_lord.angle(), float(en["radius"]) + 38.0, Color(1.0, 0.34, 0.24))
				_damage_lord(e_dmg_scaled * 0.70)

		# Gölge Suikastçı görünmezlik sayacı
		if bool(en.get("is_stealthed", false)):
			en["stealth_dur"] = float(en["stealth_dur"]) - delta
			rig.stealth_alpha = 0.22
			if float(en["stealth_dur"]) <= 0.0:
				en["is_stealthed"] = false
				rig.stealth_alpha = 1.0
				var blink_pos := _resolve_arena_and_pillars(lord_pos - lord_facing * 62.0, float(en["radius"]))
				ep = blink_pos
				en["pos"] = ep
				vfx.add_burst(ep, 42.0, Color(0.68, 0.34, 1.0), 0.24)
				en["state"] = "windup"
				en["state_t"] = 0.0
				en["pending_action"] = "melee"
		else:
			rig.stealth_alpha = 1.0

		# Nekromant / Kuluçka Boss çağrı yeteneği
		if (beh == "necromancer_summon" or beh == "boss_bone_broodlord" or beh == "boss_dread_necromancer") and str(en["state"]) == "idle":
			en["summon_t"] = float(en["summon_t"]) - delta
			if float(en["summon_t"]) <= 0.0:
				en["summon_t"] = float(edef.get("summon_interval", 6.5))
				var cur_summons := 0
				for other in enemies:
					if str(other["state"]) != "dead" and bool(other.get("is_summon", false)):
						cur_summons += 1
				if cur_summons < int(edef.get("max_summons", 2)):
					var sp_off := Vector2(rng.randf_range(-80.0, 80.0), rng.randf_range(40.0, 90.0))
					var s_pos := _resolve_arena_and_pillars(ep + sp_off, 24.0)
					vfx.add_burst(s_pos, 52.0, Color(0.32, 0.96, 0.62), 0.45)
					var s_type := "mini_skeleton" if beh == "boss_bone_broodlord" else ("bone_splitter" if beh == "boss_dread_necromancer" else "skeleton_warrior")
					spawn_enemy(s_type, s_pos, true)
					vfx.add_floating_text(ep, tr("hunt.vfx.summon"), Color(0.34, 0.98, 0.64), 0.95)

		var st_name := str(en["state"])
		if st_name == "spiral":
			en["spiral_t"] = float(en["spiral_t"]) - delta
			if float(en["spiral_t"]) <= 0.0:
				en["spiral_t"] = 0.085
				var sa := float(en["spiral_angle"])
				en["spiral_angle"] = sa + deg_to_rad(32.0)
				var sd := Vector2.RIGHT.rotated(sa)
				_spawn_enemy_projectile(ep + sd * 28.0, sd, float(edef.get("proj_speed", 370.0)), e_dmg_scaled * 0.85, "fire_orb" if etype == "boss_inferno_lord" else "dark_orb", false, 0)
				_spawn_enemy_projectile(ep - sd * 28.0, -sd, float(edef.get("proj_speed", 370.0)), e_dmg_scaled * 0.85, "fire_orb" if etype == "boss_inferno_lord" else "dark_orb", false, 0)
				en["spiral_left"] = int(en["spiral_left"]) - 1
				if int(en["spiral_left"]) <= 0:
					en["state"] = "idle"
					en["cooldown_t"] = float(edef.get("cooldown", 1.5))

		elif st_name == "dash" or st_name == "leap":
			en["state_t"] = float(en["state_t"]) - delta
			var d_spd := float(edef.get("dash_speed", edef.get("leap_speed", 520.0)))
			ep += (en["dash_dir"] as Vector2) * d_spd * delta
			ep = _resolve_enemy_pos(ep, float(en["radius"]), is_fly)
			en["pos"] = ep
			rig.set_anim("walk")
			if ep.distance_to(lord_pos) <= float(en["radius"]) + lord_radius + 14.0:
				_damage_lord(e_dmg_scaled * (1.25 if bool(edef.get("is_boss", false)) else 1.0))
				vfx.add_slash_arc(ep, (en["dash_dir"] as Vector2).angle(), float(en["radius"]) + 42.0, Color(1.0, 0.36, 0.22))
				en["charges_left"] = 0
				en["state"] = "idle"
				en["cooldown_t"] = float(edef.get("cooldown", 1.8))
			elif float(en["state_t"]) <= 0.0:
				if int(en.get("charges_left", 0)) > 0:
					en["charges_left"] = int(en["charges_left"]) - 1
					vfx.add_burst(ep, 95.0, Color(1.0, 0.44, 0.22), 0.30)
					en["dash_dir"] = (lord_pos - ep).normalized() if (lord_pos - ep).length() > 1.0 else Vector2.DOWN
					en["facing"] = en["dash_dir"]
					en["state_t"] = float(edef.get("dash_duration", 0.28))
				else:
					en["state"] = "idle"
					if beh == "wolf_pounce":
						en["reposition_t"] = 0.75
					en["cooldown_t"] = float(edef.get("cooldown", 1.6))

		elif st_name == "windup":
			en["state_t"] = float(en["state_t"]) + delta
			var act := str(en["pending_action"])
			var wup := float(edef.get("windup", 0.55))
			if int(en["phase"]) == 2:
				wup *= 0.74
			elif etype == "barbarian_berserker" and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
				wup *= 0.78
			rig.windup_ratio = clampf(float(en["state_t"]) / maxf(0.1, wup), 0.0, 1.0)
			if act == "melee" and rig.windup_ratio < 0.65:
				en["dash_dir"] = dir_to_lord
				en["facing"] = dir_to_lord

			# Uyarı görselleri (Adil Kaçınma Sistemi!)
			if act == "slam":
				var aoe_r := float(edef.get("aoe_radius", 145.0))
				vfx.telegraphs.append({"kind": "circle", "pos": en["pending_target"], "radius": aoe_r, "progress": rig.windup_ratio})
			elif act == "melee":
				var mr := float(edef.get("melee_range", edef.get("attack_range", 78.0)))
				vfx.telegraphs.append({"kind": "melee_arc", "pos": ep + (en["dash_dir"] as Vector2) * 24.0, "radius": mr * 0.72, "progress": rig.windup_ratio})
			elif act == "dash" or act == "leap" or act == "triple_charge":
				var dlen := 290.0 if bool(edef.get("is_boss", false)) else 220.0
				vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + (en["dash_dir"] as Vector2) * dlen, "width": 38.0 if bool(edef.get("is_boss", false)) else 26.0, "progress": rig.windup_ratio})
			elif act == "shoot_aim" or act == "triple_arrow_fan":
				vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + (en["dash_dir"] as Vector2) * 520.0, "width": 5.0, "progress": rig.windup_ratio})
			elif act == "laser":
				vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + (en["dash_dir"] as Vector2) * 1050.0, "width": 20.0, "progress": rig.windup_ratio})
			elif act == "cross_laser":
				for ci in range(4):
					var cdir := Vector2.RIGHT.rotated(float(ci) * PI * 0.5)
					vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + cdir * 1050.0, "width": 18.0, "progress": rig.windup_ratio})
			elif act == "flame_zone" or act == "meteor_rain":
				vfx.telegraphs.append({"kind": "circle", "pos": en["pending_target"], "radius": float(edef.get("zone_radius", 105.0)), "progress": rig.windup_ratio})

			if float(en["state_t"]) >= wup:
				rig.windup_ratio = 0.0
				_execute_enemy_action(en, edef)

		else:
			rig.windup_ratio = 0.0
			var erad := float(en["radius"])
			# Hareket & Engel Etrafından Dolaşma (Flow-Field + Akıllı Duvar Kayması)
			if float(en["reposition_t"]) > 0.0:
				en["reposition_t"] = float(en["reposition_t"]) - delta
				_move_enemy_smart(en, -dir_to_lord, spd * 0.9, delta, is_fly)
				ep = en["pos"] as Vector2
				rig.set_anim("walk")
			else:
				en["facing"] = dir_to_lord
				var atk_r := float(edef.get("attack_range", 78.0))
				var min_d := float(edef.get("preferred_min_dist", 0.0))
				var blocked_los := (not is_fly) and _segment_hits_pillar(ep, lord_pos)
				var blocked_walk := (not is_fly) and _segment_hits_walk_rect(ep, lord_pos, erad + 6.0)
				if beh in ["kite_archer", "mage_homing", "spearman_throw", "necromancer_summon", "bomber_lob", "flame_zone", "flying_shooter", "laser_beam", "bouncing_scythe", "frost_split_bomb", "poison_fan", "drake_breath", "ice_web_shot", "void_spiral", "assassin_blink"]:
					var approach_dist := atk_r * 0.78 if beh == "assassin_blink" else (atk_r * 0.72 if (beh in ["kite_archer", "spearman_throw"] or min_d <= 0.0) else atk_r)
					var can_retreat := (min_d > 0.0 and dist < min_d and float(en["cooldown_t"]) > 0.45 and not blocked_los)
					if can_retreat and (is_fly or not _segment_hits_walk_rect(ep, ep - dir_to_lord * 64.0, erad + 4.0)):
						_move_enemy_smart(en, -dir_to_lord, spd, delta, is_fly)
						ep = en["pos"] as Vector2
						rig.set_anim("walk")
					elif dist > approach_dist or blocked_los:
						var nav_r := _get_nav_dir(ep, lord_pos, is_fly, erad)
						en["facing"] = nav_r
						_move_enemy_smart(en, nav_r, spd, delta, is_fly)
						ep = en["pos"] as Vector2
						rig.set_anim("walk")
					else:
						rig.set_anim("idle")
				elif beh == "boss_shadow_sovereign" and float(en["cooldown_t"]) <= 0.0 and dist > 110.0 and dist < 440.0 and not blocked_walk:
					en["stealth_t"] = float(en["stealth_t"]) - delta
					if float(en["stealth_t"]) <= 0.0:
						en["stealth_t"] = float(edef.get("stealth_cooldown", 5.0))
						en["is_stealthed"] = true
						en["stealth_dur"] = 0.68
						vfx.add_burst(ep, 38.0, Color(0.55, 0.25, 0.95), 0.25)
					else:
						var nav_a := _get_nav_dir(ep, lord_pos, is_fly, erad)
						en["facing"] = nav_a
						_move_enemy_smart(en, nav_a, spd, delta, is_fly)
						ep = en["pos"] as Vector2
						rig.set_anim("walk")
				elif dist > atk_r or (blocked_walk and not bool(edef.get("is_boss", false))):
					var move_dir := _get_nav_dir(ep, lord_pos, is_fly, erad)
					if not blocked_walk and dist > atk_r + 30.0 and (beh == "flank_melee" or beh == "wolf_pounce" or beh == "frost_pounce" or beh == "splitter_melee" or beh == "plague_splitter" or beh == "void_swoop"):
						var flank_p := Vector2(-dir_to_lord.y, dir_to_lord.x) * float(en["flank_sign"])
						var fl_dir := (move_dir + flank_p * 0.34).normalized()
						if not _segment_hits_walk_rect(ep, ep + fl_dir * 64.0, erad + 6.0):
							move_dir = fl_dir
					en["facing"] = move_dir
					_move_enemy_smart(en, move_dir, spd, delta, is_fly)
					ep = en["pos"] as Vector2
					rig.set_anim("walk")
				else:
					rig.set_anim("idle")

				# Hazırsa hazırlık (windup) başlat
				var shot_clear := (not blocked_los) if (beh in ["kite_archer", "mage_homing", "spearman_throw", "necromancer_summon", "bomber_lob", "flame_zone", "flying_shooter", "laser_beam", "bouncing_scythe", "frost_split_bomb", "poison_fan", "drake_breath", "ice_web_shot", "void_spiral", "assassin_blink"] or bool(edef.get("is_boss", false))) else (not blocked_walk)
				if float(en["cooldown_t"]) <= 0.0 and dist <= atk_r + 16.0 and shot_clear and not bool(en.get("is_stealthed", false)):
					_begin_enemy_windup(en, edef, dir_to_lord, dist)

		var clamped_ep := _resolve_enemy_pos(en["pos"] as Vector2, float(en["radius"]), is_fly)
		en["pos"] = clamped_ep
		var ep_sync := clamped_ep
		var ef_sync := en["facing"] as Vector2
		rig.position = RendererScript.arena_to_world(ep_sync)
		rig.facing_angle = atan2(ef_sync.x, ef_sync.y)
		rig.hp_ratio = clampf(float(en["hp"]) / maxf(1.0, float(en["max_hp"])), 0.0, 1.0)
		rig.step(delta)

	if not any_alive and run_active and not room_clear_emitted:
		_on_all_enemies_defeated()


func _begin_enemy_windup(en: Dictionary, edef: Dictionary, dir_to_lord: Vector2, dist: float) -> void:
	var beh := str(edef.get("behavior", "raider_chase"))
	en["state"] = "windup"
	en["state_t"] = 0.0
	en["dash_dir"] = dir_to_lord
	en["pending_target"] = lord_pos

	match beh:
		"troll_slam":
			en["pending_action"] = "slam"
			en["pending_target"] = en["pos"]
		"bomber_lob":
			en["pending_action"] = "bomb"
			en["pending_target"] = lord_pos
		"frost_split_bomb":
			en["pending_action"] = "frost_bomb"
			en["pending_target"] = lord_pos
		"flame_zone":
			en["pending_action"] = "flame_zone"
			en["pending_target"] = lord_pos
		"kite_archer", "spearman_throw":
			en["pending_action"] = "shoot_aim"
		"laser_beam":
			en["pending_action"] = "laser"
		"bouncing_scythe":
			en["pending_action"] = "scythe"
		"mage_homing", "necromancer_summon", "flying_shooter":
			en["pending_action"] = "cast_orb"
		"berserker_dash":
			en["pending_action"] = "dash" if dist > 95.0 else "melee"
		"assassin_blink":
			en["pending_action"] = "melee" if dist <= 88.0 else "triple_arrow_fan"
		"wolf_pounce":
			en["pending_action"] = "leap" if dist > 82.0 else "melee"
		"frost_pounce":
			en["pending_action"] = "frost_leap" if dist > 82.0 else "melee"
		"poison_fan":
			en["pending_action"] = "poison_fan"
		"crystal_slam":
			en["pending_action"] = "crystal_slam"
			en["pending_target"] = en["pos"]
		"void_swoop":
			en["pending_action"] = "void_swoop"
		"drake_breath":
			en["pending_action"] = "drake_breath"
		"ice_web_shot":
			en["pending_action"] = "ice_web_shot"
		"void_spiral":
			en["pending_action"] = "void_spiral"
		"boss_skeleton_commander":
			var p1 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p1 + 1
			en["pending_action"] = ["radial_nova", "dash", "slam", "boss_wave"][p1]
			if en["pending_action"] == "slam": en["pending_target"] = en["pos"]
		"boss_bone_broodlord":
			var p2 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p2 + 1
			en["pending_action"] = ["summon_pack", "radial_nova", "slam", "spiral_barrage"][p2]
			if en["pending_action"] == "slam": en["pending_target"] = en["pos"]
		"boss_crimson_warchief":
			var p3 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p3 + 1
			en["pending_action"] = ["triple_charge", "axe_fan", "slam", "radial_nova"][p3]
			if en["pending_action"] == "slam": en["pending_target"] = en["pos"]
		"boss_scythe_archmage":
			var p4 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p4 + 1
			en["pending_action"] = ["bouncing_ring", "cross_laser", "spiral_barrage", "laser"][p4]
		"boss_iron_bastion":
			var p5 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p5 + 1
			en["pending_action"] = ["triple_charge", "slam", "radial_nova", "boss_wave"][p5]
			if en["pending_action"] == "slam": en["pending_target"] = en["pos"]
		"boss_dread_necromancer":
			var p6 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p6 + 1
			en["pending_action"] = ["summon_pack", "cross_laser", "spiral_barrage", "bouncing_ring"][p6]
		"boss_shadow_sovereign":
			var p7 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p7 + 1
			en["pending_action"] = ["shadow_ambush", "triple_charge", "radial_nova", "scythe_fan"][p7]
		"boss_inferno_lord":
			var p8 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p8 + 1
			en["pending_action"] = ["meteor_rain", "flame_zone", "spiral_barrage", "cross_laser"][p8]
		"boss_frost_knight":
			var p9 := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = p9 + 1
			en["pending_action"] = ["frost_barrage", "triple_charge", "radial_nova", "slam"][p9]
			if en["pending_action"] == "slam": en["pending_target"] = en["pos"]
		"boss_dark_emperor", "boss_dark_knight":
			var p10 := int(en["boss_pattern_idx"]) % 5
			en["boss_pattern_idx"] = p10 + 1
			en["pending_action"] = ["cross_laser", "bouncing_ring", "meteor_rain", "spiral_barrage", "triple_charge"][p10]
		_:
			en["pending_action"] = "melee"


func _execute_enemy_action(en: Dictionary, edef: Dictionary) -> void:
	var rig: Node3D = en["rig"]
	var ep: Vector2 = en["pos"]
	var act: String = str(en["pending_action"])
	var dmg: float = float(edef.get("damage", 16.0)) * float(en.get("dmg_mult", 1.0))
	var cd: float = float(edef.get("cooldown", 1.5))
	var is_p2 := int(en["phase"]) == 2
	if is_p2:
		cd *= 0.68
	elif str(en["type"]) == "barbarian_berserker" and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
		cd *= 0.68
		dmg *= 1.15

	rig.set_anim("attack", true)

	match act:
		"melee":
			var lunge_dir := (en["dash_dir"] as Vector2).normalized()
			ep = _resolve_enemy_pos(ep + lunge_dir * 16.0, float(en["radius"]), bool(en.get("flying", false)))
			en["pos"] = ep
			var reach := float(edef.get("melee_range", edef.get("attack_range", 80.0))) + 28.0
			var d_vec := lord_pos - ep
			vfx.add_slash_arc(ep, lunge_dir.angle(), reach * 0.72, Color(1.0, 0.36, 0.24))
			if d_vec.length() <= reach:
				_damage_lord(dmg)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"dash", "leap":
			en["state"] = "dash" if act == "dash" else "leap"
			en["state_t"] = float(edef.get("dash_duration", edef.get("leap_duration", 0.28)))
			en["charges_left"] = 0
			rig.set_anim("special", true)

		"triple_charge":
			en["state"] = "dash"
			en["state_t"] = float(edef.get("dash_duration", 0.28))
			en["charges_left"] = 2 if is_p2 else 1
			rig.set_anim("special", true)

		"radial_nova":
			var n_cnt := 12 if is_p2 else 8
			for ni in range(n_cnt):
				var nd := Vector2.RIGHT.rotated(float(ni) * (TAU / float(n_cnt)))
				_spawn_enemy_projectile(ep + nd * 28.0, nd, float(edef.get("proj_speed", 360.0)), dmg * 0.85, "fire_orb" if etype_is_fire(en) else "dark_orb", false, 0)
			vfx.add_burst(ep, 90.0, Color(0.95, 0.42, 0.26), 0.32)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"spiral_barrage":
			en["state"] = "spiral"
			en["spiral_left"] = 7 if is_p2 else 5
			en["spiral_t"] = 0.0
			en["spiral_angle"] = (lord_pos - ep).angle()
			rig.set_anim("special", true)

		"meteor_rain":
			var m_cnt := 5 if is_p2 else 3
			for mi in range(m_cnt):
				var m_off := Vector2.ZERO if mi == 0 else Vector2(rng.randf_range(-165.0, 165.0), rng.randf_range(-165.0, 165.0))
				var m_tgt := _resolve_arena_and_pillars(lord_pos + m_off, 24.0)
				vfx.bombs.append({
					"start": ep,
					"target": m_tgt,
					"t": -float(mi) * 0.14,
					"fuse": 1.15,
					"radius": 108.0,
					"damage": dmg * 0.95,
					"split_frost": false,
				})
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"frost_barrage":
			var fb_cnt := 3 if is_p2 else 2
			for fi in range(fb_cnt):
				var f_off := Vector2.ZERO if fi == 0 else Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-150.0, 150.0))
				vfx.bombs.append({
					"start": ep,
					"target": _resolve_arena_and_pillars(lord_pos + f_off, 24.0),
					"t": -float(fi) * 0.16,
					"fuse": 1.15,
					"radius": 108.0,
					"damage": dmg * 0.90,
					"split_frost": true,
				})
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"cross_laser":
			var dirs := 8 if is_p2 else 4
			for ci in range(dirs):
				var ld := Vector2.RIGHT.rotated(float(ci) * (TAU / float(dirs)))
				var le := ep + ld * 1050.0
				vfx.add_beam(ep, le, 28.0, Color(1.0, 0.24, 0.44))
				if _point_segment_dist(lord_pos, ep, le) <= lord_radius + 14.0:
					_damage_lord(dmg * 1.05)
			vfx.add_shake(8.0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"bouncing_ring":
			var b_cnt := 6 if is_p2 else 4
			for bi in range(b_cnt):
				var bd := (lord_pos - ep).normalized().rotated(float(bi) * (TAU / float(b_cnt)))
				_spawn_enemy_projectile(ep + bd * 26.0, bd, float(edef.get("proj_speed", 385.0)), dmg * 0.85, "scythe", false, 2)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"axe_fan":
			var base_ax := (lord_pos - ep).normalized()
			var ac := 5 if is_p2 else 3
			var ah := (ac - 1) * 0.5
			for ai in range(ac):
				var ad := base_ax.rotated((float(ai) - ah) * deg_to_rad(18.0))
				_spawn_enemy_projectile(ep + ad * 28.0, ad, float(edef.get("proj_speed", 400.0)), dmg * 0.88, "axe", false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"shadow_ambush":
			var behind := _resolve_arena_and_pillars(lord_pos - lord_facing * 72.0, float(en["radius"]))
			en["pos"] = behind
			ep = behind
			vfx.add_burst(ep, 64.0, Color(0.68, 0.32, 1.0), 0.28)
			vfx.add_slash_arc(ep, (lord_pos - ep).angle(), 90.0, Color(0.76, 0.36, 1.0))
			for di in range(8 if is_p2 else 6):
				var dd := Vector2.RIGHT.rotated(float(di) * (TAU / float(8 if is_p2 else 6)))
				_spawn_enemy_projectile(ep + dd * 24.0, dd, 430.0, dmg * 0.82, "dagger", false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"summon_pack":
			var s_kind := "mini_skeleton" if str(en["type"]) == "boss_bone_broodlord" else "skeleton_warrior"
			for si in range(2):
				var sp_p := _resolve_arena_and_pillars(ep + Vector2(-75.0 + float(si) * 150.0, 55.0), 24.0)
				spawn_enemy(s_kind, sp_p, true)
			var base_ob := (lord_pos - ep).normalized()
			for oi in [-0.28, 0.0, 0.28]:
				_spawn_enemy_projectile(ep + base_ob * 26.0, base_ob.rotated(oi), 330.0, dmg * 0.85, "necro_bolt", true, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"slam":
			var aoe_r := float(edef.get("aoe_radius", 145.0))
			var tpos: Vector2 = en["pending_target"]
			vfx.add_burst(tpos, aoe_r, Color(0.98, 0.36, 0.20), 0.42)
			vfx.add_shake(10.0)
			if tpos.distance_to(lord_pos) <= aoe_r + lord_radius * 0.6:
				_damage_lord(dmg * 1.15)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"shoot_aim":
			var pdir: Vector2 = (en["dash_dir"] as Vector2).normalized()
			vfx.add_muzzle_flash(ep + pdir * 22.0, Color(1.0, 0.36, 0.28))
			_spawn_enemy_projectile(ep + pdir * 20.0, pdir, float(edef.get("proj_speed", 420.0)), dmg, str(edef.get("proj_kind", "arrow")), false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"triple_arrow_fan":
			var base_d := (lord_pos - ep).normalized()
			vfx.add_muzzle_flash(ep + base_d * 22.0, Color(0.86, 0.44, 1.0))
			for deg_a in [-16.0, 0.0, 16.0]:
				var adir := base_d.rotated(deg_to_rad(float(deg_a)))
				_spawn_enemy_projectile(ep + adir * 22.0, adir, float(edef.get("proj_speed", 420.0)), dmg * 0.78, str(edef.get("proj_kind", "arrow")), false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"scythe":
			var sdir: Vector2 = (lord_pos - ep).normalized()
			_spawn_enemy_projectile(ep + sdir * 22.0, sdir, float(edef.get("proj_speed", 380.0)), dmg, "scythe", false, int(edef.get("proj_bounces", 2)))
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"scythe_fan":
			var base_sdir := (lord_pos - ep).normalized()
			var cnt := 3 if int(en["phase"]) == 1 else 5
			var hf := (cnt - 1) * 0.5
			for si in range(cnt):
				var sang := (float(si) - hf) * deg_to_rad(22.0)
				_spawn_enemy_projectile(ep + base_sdir * 26.0, base_sdir.rotated(sang), float(edef.get("proj_speed", 390.0)), dmg * 0.88, "scythe", false, 1)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"laser":
			var ldir: Vector2 = (en["dash_dir"] as Vector2).normalized()
			var l_end := ep + ldir * 1050.0
			vfx.add_beam(ep, l_end, 30.0, Color(1.0, 0.24, 0.44))
			vfx.add_shake(6.0)
			if _point_segment_dist(lord_pos, ep, l_end) <= lord_radius + 14.0:
				_damage_lord(dmg * 1.10)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"cast_orb":
			var odir: Vector2 = (lord_pos - ep).normalized()
			var homing := str(en["type"]) == "dark_mage" or str(en["type"]) == "boss_dread_necromancer"
			_spawn_enemy_projectile(ep + odir * 20.0, odir, float(edef.get("proj_speed", 320.0)), dmg, str(edef.get("proj_kind", "dark_orb")), homing, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"bomb", "frost_bomb":
			vfx.bombs.append({
				"start": ep,
				"target": en["pending_target"] as Vector2,
				"t": 0.0,
				"fuse": float(edef.get("bomb_fuse", 1.25)),
				"radius": float(edef.get("aoe_radius", 115.0)),
				"damage": dmg,
				"split_frost": act == "frost_bomb",
			})
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"flame_zone":
			vfx.zones.append({
				"pos": en["pending_target"] as Vector2,
				"radius": float(edef.get("zone_radius", 98.0)),
				"dps": float(edef.get("zone_dps", 18.0)) * float(en.get("dmg_mult", 1.0)),
				"ttl": float(edef.get("zone_duration", 4.2)),
				"tick_t": 0.0,
				"color": Color(1.0, 0.42, 0.14),
			})
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"boss_wave":
			var base_dir := (lord_pos - ep).normalized()
			var fan_cnt := 5 if int(en["phase"]) == 2 else 3
			var half := (fan_cnt - 1) * 0.5
			for wi in range(fan_cnt):
				var ang := (float(wi) - half) * deg_to_rad(20.0)
				_spawn_enemy_projectile(ep + base_dir * 32.0, base_dir.rotated(ang), float(edef.get("proj_speed", 370.0)), dmg * 0.92, "boss_wave", false, 0)
			vfx.add_shake(7.0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"poison_fan":
			var pf_dir := (lord_pos - ep).normalized()
			for pi_f in [-0.26, 0.0, 0.26]:
				_spawn_enemy_projectile(ep + pf_dir * 22.0, pf_dir.rotated(pi_f), float(edef.get("proj_speed", 370.0)), dmg * 0.85, "poison_bolt", false, 0)
			vfx.add_muzzle_flash(ep + pf_dir * 22.0, Color(0.36, 0.96, 0.42))
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"crystal_slam":
			var cs_r := float(edef.get("aoe_radius", 136.0))
			vfx.add_burst(ep, cs_r, Color(0.36, 0.90, 1.0), 0.38)
			vfx.add_shake(8.0)
			if ep.distance_to(lord_pos) <= cs_r + lord_radius * 0.5:
				_damage_lord(dmg * 1.10)
			for ci_f in range(4):
				var c_dir := Vector2.RIGHT.rotated(float(ci_f) * PI * 0.5 + PI * 0.25)
				_spawn_enemy_projectile(ep + c_dir * 28.0, c_dir, float(edef.get("proj_speed", 320.0)), dmg * 0.82, "ice_shard", false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"void_swoop":
			var vd_dir := (lord_pos - ep).normalized()
			_spawn_enemy_projectile(ep + vd_dir * 22.0, vd_dir.rotated(-0.18), float(edef.get("proj_speed", 380.0)), dmg * 0.82, "dark_orb", false, 0)
			_spawn_enemy_projectile(ep + vd_dir * 22.0, vd_dir.rotated(0.18), float(edef.get("proj_speed", 380.0)), dmg * 0.82, "dark_orb", false, 0)
			en["dash_dir"] = vd_dir
			en["state"] = "dash"
			en["state_t"] = float(edef.get("dash_duration", 0.24))
			en["charges_left"] = 0
			rig.set_anim("special", true)

		"drake_breath":
			var db_dir := (lord_pos - ep).normalized()
			vfx.add_muzzle_flash(ep + db_dir * 26.0, Color(1.0, 0.44, 0.16))
			for di_b in range(-2, 3):
				_spawn_enemy_projectile(ep + db_dir * 26.0, db_dir.rotated(float(di_b) * deg_to_rad(13.0)), float(edef.get("proj_speed", 395.0)), dmg * 0.86, "fireball", false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"frost_leap":
			var fl_dir := (lord_pos - ep).normalized()
			for fi_s in [-0.30, 0.0, 0.30]:
				_spawn_enemy_projectile(ep + fl_dir * 22.0, fl_dir.rotated(fi_s), float(edef.get("proj_speed", 370.0)), dmg * 0.78, "ice_shard", false, 0)
			en["dash_dir"] = fl_dir
			en["state"] = "leap"
			en["state_t"] = float(edef.get("dash_duration", 0.25))
			en["charges_left"] = 0
			rig.set_anim("special", true)

		"ice_web_shot":
			var iw_dir := (lord_pos - ep).normalized()
			_spawn_enemy_projectile(ep + iw_dir * 22.0, iw_dir.rotated(-0.14), float(edef.get("proj_speed", 375.0)), dmg * 0.86, "ice_shard", false, 0)
			_spawn_enemy_projectile(ep + iw_dir * 22.0, iw_dir.rotated(0.14), float(edef.get("proj_speed", 375.0)), dmg * 0.86, "ice_shard", false, 0)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"void_spiral":
			var vs_base := (lord_pos - ep).angle() + float(en.get("boss_pattern_idx", 0)) * 0.45
			en["boss_pattern_idx"] = int(en.get("boss_pattern_idx", 0)) + 1
			for si_v in range(6):
				var vdir := Vector2.RIGHT.rotated(vs_base + float(si_v) * (TAU / 6.0))
				_spawn_enemy_projectile(ep + vdir * 26.0, vdir, float(edef.get("proj_speed", 345.0)), dmg * 0.84, "dark_orb", false, 0)
			vfx.add_burst(ep, 64.0, Color(0.76, 0.34, 1.0), 0.28)
			en["state"] = "idle"
			en["cooldown_t"] = cd


func _step_projectiles(delta: float) -> void:
	for i in range(vfx.projectiles.size() - 1, -1, -1):
		var pr: Dictionary = vfx.projectiles[i]
		pr["ttl"] = float(pr["ttl"]) - delta
		if float(pr["ttl"]) <= 0.0:
			vfx.projectiles.remove_at(i)
			continue

		if bool(pr.get("enemy", false)) and bool(pr.get("homing", false)):
			var to_l := (lord_pos - (pr["pos"] as Vector2)).normalized()
			var spd := float(pr.get("speed", 310.0))
			var cur_d := (pr["vel"] as Vector2).normalized()
			pr["vel"] = cur_d.lerp(to_l, clampf(delta * 2.1, 0.0, 0.2)).normalized() * spd

		var next_pos := (pr["pos"] as Vector2) + (pr["vel"] as Vector2) * delta
		pr["pos"] = next_pos

		# Duvar / Katı Sütun çarpışması (hem oyuncu oku hem düşman bumerang tırpanı sekebilir!)
		var hit_wall := _is_out_of_bounds_or_pillar(next_pos, 4.0)
		if hit_wall != Vector2.ZERO:
			var bnc := int(pr.get("bounce", 0))
			if bnc > 0:
				pr["bounce"] = bnc - 1
				pr["vel"] = (pr["vel"] as Vector2).bounce(hit_wall)
				pr["pos"] = (pr["pos"] as Vector2) + (pr["vel"] as Vector2).normalized() * 10.0
				vfx.add_burst(next_pos, 16.0, Color(0.84, 0.56, 1.0) if bool(pr.get("enemy", false)) else Color(1.0, 0.88, 0.45), 0.14)
				continue
			vfx.add_burst(next_pos, 18.0, Color(0.75, 0.72, 0.68), 0.16)
			vfx.projectiles.remove_at(i)
			continue

		if bool(pr.get("enemy", false)):
			if int(skills.get("wingman", 0)) > 0 and vfx.spirit_active and next_pos.distance_to(vfx.spirit_pos) <= 34.0:
				vfx.add_burst(next_pos, 22.0, Color(0.62, 0.90, 1.0), 0.16)
				vfx.projectiles.remove_at(i)
				continue
			if next_pos.distance_to(lord_pos) <= lord_radius + 7.0:
				if str(pr.get("kind", "")) == "ice_shard":
					_lord_slow_t = 1.6
				_damage_lord(float(pr.get("damage", 16.0)))
				vfx.projectiles.remove_at(i)
			continue

		# Oyuncu mermisi -> Düşman çarpışması
		var hit_ids: Array = pr.get("hit_ids", []) as Array
		var consumed := false
		for en in enemies:
			if str(en["state"]) == "dead" or bool(en.get("is_stealthed", false)):
				continue
			var eid := int(en["id"])
			if eid in hit_ids:
				continue
			if next_pos.distance_to(en["pos"] as Vector2) <= float(en["radius"]) + 10.0:
				hit_ids.append(eid)
				pr["hit_ids"] = hit_ids
				_on_player_projectile_hit_enemy(pr, en)
				if int(pr.get("ricochet", 0)) > 0:
					var r_next := {}
					var r_best_d := 310.0
					for ren in enemies:
						if str(ren["state"]) == "dead" or bool(ren.get("is_stealthed", false)):
							continue
						if int(ren["id"]) in hit_ids:
							continue
						var rd := next_pos.distance_to(ren["pos"] as Vector2)
						if rd < r_best_d:
							r_best_d = rd
							r_next = ren
					if not r_next.is_empty():
						pr["ricochet"] = int(pr["ricochet"]) - 1
						var r_spd := maxf(460.0, (pr["vel"] as Vector2).length())
						pr["vel"] = ((r_next["pos"] as Vector2) - next_pos).normalized() * r_spd
						pr["damage"] = float(pr["damage"]) * 0.82
						vfx.add_burst(next_pos, 20.0, Color(0.74, 0.96, 1.0), 0.15)
						break
				if int(pr.get("pierce", 0)) > 0:
					pr["pierce"] = int(pr["pierce"]) - 1
				else:
					consumed = true
				break
		if consumed:
			vfx.projectiles.remove_at(i)


func _on_player_projectile_hit_enemy(pr: Dictionary, en: Dictionary) -> void:
	var dmg := float(pr.get("damage", 38.0))
	var edef: Dictionary = en["def"]
	var rig: Node3D = en["rig"]
	var vel_dir := (pr["vel"] as Vector2).normalized()

	# Zırhlı Muhafız yönlü ön kalkan bloğu!
	if str(edef.get("behavior", "")) == "shield_guard":
		var en_front := (en["facing"] as Vector2).normalized()
		if (-vel_dir).dot(en_front) >= float(edef.get("front_block_dot", 0.35)):
			rig.shield_flash = 1.0
			vfx.add_burst((en["pos"] as Vector2) + en_front * 18.0, 26.0, Color(0.58, 0.92, 1.0), 0.22)
			vfx.add_floating_text(en["pos"] as Vector2, tr("hunt.vfx.blocked"), Color(0.58, 0.92, 1.0), 0.90)
			dmg *= 0.12

	var armor_red := float(edef.get("armor", 0.0))
	dmg *= (1.0 - clampf(armor_red, 0.0, 0.65))

	var is_crit := rng.randf() < _effective_crit_chance()
	if is_crit:
		dmg *= float(base_stats.get("crit_mult", 1.65))

	# Element etkileri
	var fire_lvl := int(skills.get("fire_arrow", 0))
	if fire_lvl > 0:
		en["burn_t"] = 3.2
		en["burn_dps"] = 12.0 + float(fire_lvl) * 8.0
	var pois_lvl := int(skills.get("poison_arrow", 0))
	if pois_lvl > 0:
		en["poison_t"] = 4.0
		en["poison_dps"] = 10.0 + float(pois_lvl) * 7.5
	var frost_lvl := int(skills.get("frost_arrow", 0))
	if frost_lvl > 0:
		en["frost_t"] = 2.2 + float(frost_lvl) * 0.4

	# Kafadan Vuruş (Headshot — normal düşmanlarda %12 tek vuruş ihtimali)
	if not bool(edef.get("is_boss", false)) and int(skills.get("headshot", 0)) > 0 and rng.randf() < 0.12:
		vfx.add_floating_text(en["pos"] as Vector2, "HEADSHOT!", Color(1.0, 0.24, 0.42), 1.32)
		_damage_enemy(en, float(en["hp"]) + 100.0, true, Color(1.0, 0.24, 0.42), vel_dir)
		return

	_damage_enemy(en, dmg, is_crit, Color(1.0, 0.34, 0.34) if is_crit else Color(1.0, 0.94, 0.72), vel_dir)

	# Kutsal Dokunuş (Holy Touch — sağa ve sola kutsal enerji küreleri fırlatır)
	if int(skills.get("holy_touch", 0)) > 0 and str(pr.get("kind", "arrow")) == "arrow":
		var ep_h: Vector2 = en["pos"]
		var eid_h := int(en["id"])
		for sgn_h in [-1.0, 1.0]:
			var hdir := vel_dir.rotated(sgn_h * PI * 0.5)
			vfx.projectiles.append({
				"pos": ep_h + hdir * 16.0,
				"vel": hdir * 620.0,
				"damage": dmg * 0.46,
				"enemy": false,
				"kind": "holy_orb",
				"pierce": 0,
				"bounce": 0,
				"ricochet": 0,
				"hit_ids": [eid_h],
				"fire": false,
				"poison": false,
				"frost": false,
				"ttl": 1.1,
			})

	# Karanlık Dokunuş (Dark Touch — 1.5 sn sonra alan patlaması)
	if int(skills.get("dark_touch", 0)) > 0 and str(en["state"]) != "dead" and float(en.get("dark_mark_t", 0.0)) <= 0.0:
		en["dark_mark_t"] = 1.5
		en["dark_mark_dmg"] = dmg * 0.85

	# Yıldırım Zinciri
	var lt_lvl := int(skills.get("chain_lightning", 0))
	if lt_lvl > 0:
		_trigger_chain_lightning(en, dmg * (0.42 + float(lt_lvl) * 0.10), 1 + lt_lvl)


func _trigger_chain_lightning(source_en: Dictionary, chain_dmg: float, max_jumps: int) -> void:
	var pts := PackedVector2Array([source_en["pos"] as Vector2])
	var used_ids := {int(source_en["id"]): true}
	var cur_p: Vector2 = source_en["pos"]
	for _j in range(max_jumps):
		var next_en := {}
		var best_d := 260.0
		for en in enemies:
			if str(en["state"]) == "dead" or used_ids.has(int(en["id"])):
				continue
			var d := cur_p.distance_to(en["pos"] as Vector2)
			if d < best_d:
				best_d = d
				next_en = en
		if next_en.is_empty():
			break
		used_ids[int(next_en["id"])] = true
		var np: Vector2 = next_en["pos"]
		pts.append(cur_p.lerp(np, 0.5) + Vector2(rng.randf_range(-16, 16), rng.randf_range(-16, 16)))
		pts.append(np)
		_damage_enemy(next_en, chain_dmg, false, Color(0.58, 0.88, 1.0), Vector2.ZERO)
		cur_p = np
	if pts.size() >= 2:
		vfx.add_lightning(pts, Color(0.58, 0.88, 1.0))


func _damage_enemy(en: Dictionary, dmg: float, is_crit: bool, text_col: Color, knock_dir: Vector2) -> void:
	if str(en["state"]) == "dead":
		return
	var rig: Node3D = en["rig"]
	var edef: Dictionary = en["def"] as Dictionary
	en["hp"] = float(en["hp"]) - dmg
	if rig.has_method("trigger_hit_flash"):
		rig.call("trigger_hit_flash", is_crit)
	else:
		rig.hit_flash = 0.85
	vfx.add_hit_spark(en["pos"] as Vector2, knock_dir, text_col, 7 if is_crit else 4)
	if knock_dir.length() > 0.1:
		var is_b := bool(edef.get("is_boss", false))
		var is_e := bool(edef.get("is_elite", false))
		var impulse := 55.0 if is_b else (140.0 if is_e else 265.0)
		en["knock_vel"] = knock_dir.normalized() * impulse
	var lbl := "%s!" % str(int(round(dmg))) if is_crit else str(int(round(dmg)))
	vfx.add_floating_text(en["pos"] as Vector2, lbl, text_col, 1.28 if is_crit else 0.95)
	if float(en["hp"]) <= 0.0:
		_kill_enemy(en)


func _kill_enemy(en: Dictionary) -> void:
	if str(en["state"]) == "dead":
		return
	en["state"] = "dead"
	var rig: Node3D = en["rig"]
	var edef: Dictionary = en["def"] as Dictionary
	var ep: Vector2 = en["pos"]
	var etype: String = str(en["type"])
	rig.visible = false
	total_kills += 1

	vfx.add_burst(ep, 48.0 if not bool(edef.get("is_boss", false)) else 140.0, Color(0.98, 0.72, 0.28), 0.36)

	# Bölünen Archero düşmanları (Kemik Bölücü -> 2 Mini İskelet!)
	var split_into := str(edef.get("split_into", ""))
	if not split_into.is_empty() and not bool(en.get("is_summon", false)):
		var s_cnt := maxi(2, int(edef.get("split_count", 2)))
		vfx.add_burst(ep, 64.0, Color(1.0, 0.72, 0.24), 0.32)
		for si in range(s_cnt):
			var off := Vector2(-28.0 + float(si) * 56.0, rng.randf_range(-16.0, 16.0))
			spawn_enemy(split_into, ep + off, true)

	# Düşman taş düşme oranı (Normal %10, Elit %50, Boss kesin 2-4 taş)
	var drop := LordHuntModelScript.roll_enemy_gem_drop(etype, rng)
	if drop > 0:
		pending_gems += drop
		room_enemy_gems += drop
		vfx.add_floating_text(ep + Vector2(0, -14), "+%d 💎" % drop, Color(1.0, 0.44, 0.56), 1.15)

	# Ölümcül Patlama yeteneği
	var exp_lvl := int(skills.get("deadly_explosion", 0))
	if exp_lvl > 0:
		var er := 115.0 + float(exp_lvl) * 16.0
		var edmg := _effective_damage() * (0.95 + float(exp_lvl) * 0.35)
		vfx.add_burst(ep, er, Color(1.0, 0.45, 0.18), 0.35)
		for other in enemies:
			if str(other["state"]) != "dead" and ep.distance_to(other["pos"] as Vector2) <= er:
				_damage_enemy(other, edmg, false, Color(1.0, 0.56, 0.22), Vector2.ZERO)

	# Ölüm Halkası (Death Nova — ölen düşman etrafa 6 enerji oku saçar)
	if int(skills.get("death_nova", 0)) > 0:
		var nv_dmg := _effective_damage() * 0.68
		for ni in range(6):
			var nd := Vector2.RIGHT.rotated(float(ni) * (TAU / 6.0))
			vfx.projectiles.append({
				"pos": ep + nd * 16.0,
				"vel": nd * 600.0,
				"damage": nv_dmg,
				"enemy": false,
				"kind": "dark_bolt",
				"pierce": 0,
				"bounce": 0,
				"ricochet": 0,
				"hit_ids": [int(en["id"])],
				"fire": false,
				"poison": false,
				"frost": false,
				"ttl": 1.4,
			})

	# Kan Susamışlığı (Bloodthirst — öldürmede %3 Maks Can iyileştirir)
	if int(skills.get("bloodthirst", 0)) > 0 and not lord_dead:
		var b_heal := maxf(5.0, lord_max_hp * 0.03)
		lord_hp = minf(lord_max_hp, lord_hp + b_heal)
		vfx.add_floating_text(lord_pos, "+%d" % int(round(b_heal)), Color(0.96, 0.38, 0.48), 0.90)

	_check_room_progression()


func _check_room_progression() -> void:
	for en in enemies:
		if str(en["state"]) != "dead":
			return
	var rdef: Dictionary = arena_renderer.room_def if (arena_renderer != null and typeof(arena_renderer.get("room_def")) == TYPE_DICTIONARY and not (arena_renderer.get("room_def") as Dictionary).is_empty()) else LordHuntModelScript.build_room_layout(map_index, room_index)
	var waves: Array = rdef.get("waves", []) as Array
	if current_wave_idx + 1 < waves.size():
		_spawn_wave(current_wave_idx + 1)
		return
	if not room_clear_emitted:
		_on_all_enemies_defeated()


func _on_all_enemies_defeated() -> void:
	if room_clear_emitted:
		return
	room_clear_emitted = true
	rooms_cleared = maxi(rooms_cleared, room_index)
	var r_gems := LordHuntModelScript.roll_room_gems(room_index, rng, map_index)
	pending_gems += r_gems
	vfx.add_floating_text(lord_pos + Vector2(0, -24), "+%d" % r_gems, Color(1.0, 0.78, 0.34), 1.25)

	if room_index >= LordHuntModelScript.TOTAL_ROOMS:
		lord_rig.set_anim("victory", true)
		_pending_outcome = "victory"
		_finish_delay_t = 1.05
		_hud_dirty = false
		_hud_accum = 0.0
		_emit_hud()
		return

	combat_paused = true
	var choices := LordHuntModelScript.roll_skill_choices(skills, rng, 3)
	room_cleared.emit(room_index, r_gems + room_enemy_gems, choices)
	_hud_dirty = false
	_hud_accum = 0.0
	_emit_hud()


func _damage_lord(raw_dmg: float) -> void:
	if lord_dead or lord_invuln_t > 0.0:
		return
	if rng.randf() < _effective_dodge_chance():
		vfx.add_floating_text(lord_pos, tr("hunt.vfx.dodged"), Color(0.60, 0.94, 1.0), 0.95)
		return
	var block_ch := float(base_stats.get("block_chance", 0.0))
	var dmg := raw_dmg * (1.0 - _effective_dmg_reduction())
	if block_ch > 0.0 and rng.randf() < block_ch:
		dmg *= 0.35
		lord_rig.shield_flash = 1.0
		vfx.add_floating_text(lord_pos, tr("hunt.vfx.blocked"), Color(0.58, 0.88, 1.0), 0.98)

	if lord_shield > 0.0:
		var absorbed := minf(lord_shield, dmg)
		lord_shield -= absorbed
		dmg -= absorbed
		lord_rig.shield_flash = 0.9

	dmg = maxf(1.0, dmg)
	lord_hp = maxf(0.0, lord_hp - dmg)
	lord_rig.hit_flash = 0.85
	lord_rig.set_anim("hit", true)
	vfx.add_shake(8.0)
	vfx.add_floating_text(lord_pos, "-%d" % int(round(dmg)), Color(1.0, 0.30, 0.28), 1.05)

	if int(skills.get("phantom_step", 0)) > 0:
		lord_invuln_t = 0.65

	if lord_hp <= 0.0:
		if int(skills.get("extra_life", 0)) > 0 and not extra_life_used:
			extra_life_used = true
			lord_hp = maxf(20.0, lord_max_hp * 0.50)
			lord_invuln_t = 2.2
			vfx.add_burst(lord_pos, 140.0, Color(0.48, 1.0, 0.72), 0.45)
			vfx.add_floating_text(lord_pos, tr("hunt.skill.extra_life.name"), Color(0.48, 1.0, 0.72), 1.35)
			for other in enemies:
				if str(other["state"]) != "dead" and lord_pos.distance_to(other["pos"] as Vector2) <= 180.0:
					other["knock_vel"] = ((other["pos"] as Vector2) - lord_pos).normalized() * 480.0
		else:
			lord_dead = true
			lord_rig.set_anim("death", true)
			_pending_outcome = "death"
			_finish_delay_t = 0.95
	_hud_dirty = false
	_hud_accum = 0.0
	_emit_hud()


func revive_lord() -> void:
	lord_dead = false
	lord_hp = lord_max_hp
	lord_invuln_t = 2.6
	combat_paused = false
	_pending_outcome = ""
	_finish_delay_t = 0.0
	if vfx != null:
		vfx.projectiles.clear()
		vfx.bombs.clear()
		vfx.zones.clear()
		vfx.add_burst(lord_pos, 175.0, Color(0.46, 0.96, 1.0), 0.55)
		vfx.add_floating_text(lord_pos, tr("hunt.revive.vfx"), Color(0.46, 1.0, 0.72), 1.35)
	for other in enemies:
		if str(other.get("state", "")) != "dead" and lord_pos.distance_to(other.get("pos", Vector2.ZERO) as Vector2) <= 210.0:
			var push_dir := ((other.get("pos", Vector2.ZERO) as Vector2) - lord_pos).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = Vector2.UP
			other["knock_vel"] = push_dir * 520.0
	if lord_rig != null:
		lord_rig.set_anim("idle", true)
	_hud_dirty = false
	_hud_accum = 0.0
	_emit_hud()


func _step_bombs_and_zones(delta: float) -> void:
	for i in range(vfx.bombs.size() - 1, -1, -1):
		var bm: Dictionary = vfx.bombs[i]
		bm["t"] = float(bm["t"]) + delta
		if float(bm["t"]) >= float(bm["fuse"]):
			var tp: Vector2 = bm["target"]
			var rad: float = float(bm["radius"])
			var is_frost := bool(bm.get("split_frost", false))
			vfx.add_burst(tp, rad, Color(0.42, 0.90, 1.0) if is_frost else Color(1.0, 0.42, 0.16), 0.42)
			vfx.add_shake(9.0)
			if tp.distance_to(lord_pos) <= rad + lord_radius * 0.5:
				_damage_lord(float(bm["damage"]))
			if is_frost:
				for dir4 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					_spawn_enemy_projectile(tp, dir4, 390.0, float(bm["damage"]) * 0.72, "frost_shard", false, 0)
			vfx.bombs.remove_at(i)

	for i in range(vfx.zones.size() - 1, -1, -1):
		var z: Dictionary = vfx.zones[i]
		z["ttl"] = float(z["ttl"]) - delta
		z["tick_t"] = float(z["tick_t"]) + delta
		if float(z["tick_t"]) >= 0.5:
			z["tick_t"] = 0.0
			if (z["pos"] as Vector2).distance_to(lord_pos) <= float(z["radius"]):
				_damage_lord(float(z["dps"]) * 0.5)
		if float(z["ttl"]) <= 0.0:
			vfx.zones.remove_at(i)


func _step_hazards(delta: float) -> void:
	if _spike_hurt_cd > 0.0:
		_spike_hurt_cd = maxf(0.0, _spike_hurt_cd - delta)
	if _spike_traps.is_empty():
		return
	_spike_cycle_t = fmod(_spike_cycle_t + delta, 3.6)
	var phase_name := "safe"
	var prog := 0.0
	if _spike_cycle_t >= 2.4:
		phase_name = "active"
		prog = (_spike_cycle_t - 2.4) / 1.2
		_spike_active = true
	elif _spike_cycle_t >= 1.75:
		phase_name = "warn"
		prog = (_spike_cycle_t - 1.75) / 0.65
		_spike_active = false
	else:
		_spike_active = false
	if arena_renderer != null and arena_renderer.has_method("set_spike_state"):
		arena_renderer.call("set_spike_state", phase_name, prog)
	if _spike_active and _spike_hurt_cd <= 0.0 and not lord_dead:
		for tr_raw in _spike_traps:
			if tr_raw is Rect2 and (tr_raw as Rect2).grow(-10.0).has_point(lord_pos):
				_spike_hurt_cd = 0.78
				_damage_lord(18.0 * float(map_def.get("dmg_mult", 1.0)))
				break


func etype_is_fire(en: Dictionary) -> bool:
	var t := str(en.get("type", ""))
	return t == "boss_inferno_lord" or t == "flame_mage"


func _fill_nav_grid(pad: float) -> int:
	var blk_cnt := 0
	for r in range(NAV_ROWS):
		for c in range(NAV_COLS):
			var idx := r * NAV_COLS + c
			var center := Vector2((float(c) + 0.5) * NAV_CELL, (float(r) + 0.5) * NAV_CELL)
			var blk := 0
			for wr_raw in _walk_rects:
				if wr_raw is Rect2 and (wr_raw as Rect2).grow(pad).has_point(center):
					blk = 1
					break
			_nav_blocked[idx] = blk
			blk_cnt += blk
	return blk_cnt


func _rebuild_nav_grid() -> void:
	_nav_blocked.resize(NAV_COLS * NAV_ROWS)
	_flow_dist.resize(NAV_COLS * NAV_ROWS)
	_flow_goal_cell = Vector2i(-1, -1)
	var blk_cnt := _fill_nav_grid(26.0)
	if blk_cnt > int(float(NAV_COLS * NAV_ROWS) * 0.90):
		_fill_nav_grid(18.0)


func _pos_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(p.x / NAV_CELL), 0, NAV_COLS - 1),
		clampi(int(p.y / NAV_CELL), 0, NAV_ROWS - 1)
	)


func _update_flow_field(force: bool = false) -> void:
	if _nav_blocked.size() != NAV_COLS * NAV_ROWS:
		_rebuild_nav_grid()
	var g := _pos_to_cell(lord_pos)
	if not force and g == _flow_goal_cell:
		return
	_flow_goal_cell = g
	var tot := NAV_COLS * NAV_ROWS
	for i in range(tot):
		_flow_dist[i] = 999999

	# Eğer Lord bir duvar kenarı hücresindeyse en yakın açık hücreyi hedef al (1..4 halka taraması)
	var start_idx := g.y * NAV_COLS + g.x
	if _nav_blocked[start_idx] == 1:
		var found_g := false
		for ring in range(1, 5):
			var best_d2 := INF
			var best_g := g
			for dy in range(-ring, ring + 1):
				for dx in range(-ring, ring + 1):
					if absi(dx) != ring and absi(dy) != ring:
						continue
					var nc := Vector2i(g.x + dx, g.y + dy)
					if nc.x < 0 or nc.x >= NAV_COLS or nc.y < 0 or nc.y >= NAV_ROWS:
						continue
					if _nav_blocked[nc.y * NAV_COLS + nc.x] == 0:
						var cc := Vector2((float(nc.x) + 0.5) * NAV_CELL, (float(nc.y) + 0.5) * NAV_CELL)
						var d2 := cc.distance_squared_to(lord_pos)
						if d2 < best_d2:
							best_d2 = d2
							best_g = nc
							found_g = true
			if found_g:
				g = best_g
				start_idx = g.y * NAV_COLS + g.x
				break

	var queue: Array[int] = [start_idx]
	_flow_dist[start_idx] = 0
	var head := 0
	var nbrs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cx := cur % NAV_COLS
		var cy := int(cur / NAV_COLS)
		var ndist := _flow_dist[cur] + 1
		for off in nbrs:
			var nx: int = cx + off.x
			var ny: int = cy + off.y
			if nx < 0 or nx >= NAV_COLS or ny < 0 or ny >= NAV_ROWS:
				continue
			var nidx := ny * NAV_COLS + nx
			if _nav_blocked[nidx] == 1 or _flow_dist[nidx] <= ndist:
				continue
			_flow_dist[nidx] = ndist
			queue.append(nidx)


func _segment_intersects_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var tmin := 0.0
	var tmax := 1.0
	if absf(d.x) < 0.0001:
		if a.x < r.position.x or a.x > r.end.x:
			return false
	else:
		var inv_x := 1.0 / d.x
		var tx1 := (r.position.x - a.x) * inv_x
		var tx2 := (r.end.x - a.x) * inv_x
		if tx1 > tx2:
			var tmp_x := tx1; tx1 = tx2; tx2 = tmp_x
		tmin = maxf(tmin, tx1)
		tmax = minf(tmax, tx2)
		if tmin > tmax:
			return false
	if absf(d.y) < 0.0001:
		if a.y < r.position.y or a.y > r.end.y:
			return false
	else:
		var inv_y := 1.0 / d.y
		var ty1 := (r.position.y - a.y) * inv_y
		var ty2 := (r.end.y - a.y) * inv_y
		if ty1 > ty2:
			var tmp_y := ty1; ty1 = ty2; ty2 = tmp_y
		tmin = maxf(tmin, ty1)
		tmax = minf(tmax, ty2)
		if tmin > tmax:
			return false
	return tmin <= tmax


func _segment_hits_walk_rect(a: Vector2, b: Vector2, pad: float = 26.0) -> bool:
	var rects := _walk_rects if not _walk_rects.is_empty() else _cached_pillars
	for pr_raw in rects:
		if not (pr_raw is Rect2):
			continue
		var r: Rect2 = (pr_raw as Rect2).grow(pad)
		if _segment_intersects_rect(a, b, r):
			return true
	return false


func _best_flow_neighbor(cell: Vector2i, scan_radius: int = 1) -> Vector2i:
	var cur_idx := cell.y * NAV_COLS + cell.x
	var cur_d := _flow_dist[cur_idx] if cur_idx >= 0 and cur_idx < _flow_dist.size() else 999999
	var best_cell := cell
	var best_d := 999999 if scan_radius > 1 else cur_d
	var best_d2 := INF
	for dy in range(-scan_radius, scan_radius + 1):
		for dx in range(-scan_radius, scan_radius + 1):
			if dx == 0 and dy == 0:
				continue
			var nx: int = cell.x + dx
			var ny: int = cell.y + dy
			if nx < 0 or nx >= NAV_COLS or ny < 0 or ny >= NAV_ROWS:
				continue
			if _nav_blocked[ny * NAV_COLS + nx] == 1:
				continue
			# Köşelere çapraz takılmayı önle
			if scan_radius == 1 and dx != 0 and dy != 0:
				if _nav_blocked[cell.y * NAV_COLS + nx] == 1 or _nav_blocked[ny * NAV_COLS + cell.x] == 1:
					continue
			var nd := _flow_dist[ny * NAV_COLS + nx]
			if nd >= 999999:
				continue
			var d2 := float(dx * dx + dy * dy)
			if nd < best_d or (nd == best_d and d2 < best_d2):
				best_d = nd
				best_d2 = d2
				best_cell = Vector2i(nx, ny)
	return best_cell


func _get_nav_dir(from_pos: Vector2, target_pos: Vector2, is_flying: bool, rad: float = 24.0) -> Vector2:
	var raw := target_pos - from_pos
	if raw.length() <= 1.0:
		return Vector2.DOWN
	if is_flying:
		if not _segment_hits_pillar(from_pos, target_pos):
			return raw.normalized()
	elif not _segment_hits_walk_rect(from_pos, target_pos, rad + 8.0):
		return raw.normalized()

	var cell := _pos_to_cell(from_pos)
	var cidx := cell.y * NAV_COLS + cell.x
	var best_cell := cell
	if cidx < 0 or cidx >= _nav_blocked.size() or _nav_blocked[cidx] == 1 or _flow_dist[cidx] >= 999999:
		best_cell = _best_flow_neighbor(cell, 2)
	else:
		best_cell = _best_flow_neighbor(cell, 1)
		if best_cell == cell:
			best_cell = _best_flow_neighbor(cell, 2)

	if best_cell == cell:
		return raw.normalized()

	# Köşeleri yumuşak dönmek için 1 adım ileri hücresi açık görüşteyse doğrudan ona yönel
	var next_cell := _best_flow_neighbor(best_cell, 1)
	var target_cell := best_cell
	if next_cell != best_cell:
		var wp2 := Vector2((float(next_cell.x) + 0.5) * NAV_CELL, (float(next_cell.y) + 0.5) * NAV_CELL)
		var next_clear := (not _segment_hits_pillar(from_pos, wp2)) if is_flying else (not _segment_hits_walk_rect(from_pos, wp2, rad + 4.0))
		if next_clear:
			target_cell = next_cell

	var wp := Vector2((float(target_cell.x) + 0.5) * NAV_CELL, (float(target_cell.y) + 0.5) * NAV_CELL)
	var dir := wp - from_pos
	return dir.normalized() if dir.length() > 1.0 else raw.normalized()


func _move_enemy_smart(en: Dictionary, move_dir: Vector2, spd: float, delta: float, is_fly: bool) -> void:
	var ep := en["pos"] as Vector2
	var rad := float(en.get("radius", 24.0))
	var want_step := spd * delta
	if want_step <= 0.01:
		return
	var dir_n := move_dir.normalized() if move_dir.length() > 0.01 else Vector2.DOWN

	var cand := _resolve_enemy_pos(ep + dir_n * want_step, rad, is_fly)
	var moved := (cand - ep).length()
	if moved >= want_step * 0.62:
		en["pos"] = cand
		return

	# Engel yüzeyi veya köşesine sürtünme varsa sol/sağ akış kanadından kayarak kurtul
	var perp_l := Vector2(-dir_n.y, dir_n.x)
	var perp_r := -perp_l
	var c_cell := _pos_to_cell(ep)
	var cur_fd := _flow_dist[c_cell.y * NAV_COLS + c_cell.x] if c_cell.y * NAV_COLS + c_cell.x < _flow_dist.size() else 999999
	var prev_sign := float(en.get("slide_sign", 0.0))
	var slide_active := float(en.get("slide_t", 0.0)) > 0.0
	var to_lord_n := (lord_pos - ep).normalized() if (lord_pos - ep).length() > 1.0 else Vector2.DOWN
	var use_flow_bonus := (dir_n.dot(to_lord_n) > -0.1)

	var probes := [
		[1.0, (perp_l * 0.88 + dir_n * 0.25).normalized()],
		[1.0, perp_l],
		[-1.0, (perp_r * 0.88 + dir_n * 0.25).normalized()],
		[-1.0, perp_r],
		[1.0, (perp_l * 0.90 - dir_n * 0.25).normalized()],
		[-1.0, (perp_r * 0.90 - dir_n * 0.25).normalized()],
	]
	var best_pos := cand
	var best_score := -INF
	var best_sign := prev_sign
	var found_slide := false
	for pr in probes:
		var sgn := float(pr[0])
		var tdir := pr[1] as Vector2
		var p2 := _resolve_enemy_pos(ep + tdir * want_step, rad, is_fly)
		var sl := (p2 - ep).length()
		if sl < want_step * 0.30:
			continue
		var score := sl
		if use_flow_bonus:
			var nc := _pos_to_cell(p2 + tdir * 18.0)
			var nidx := nc.y * NAV_COLS + nc.x
			var nfd := _flow_dist[nidx] if nidx >= 0 and nidx < _flow_dist.size() else 999999
			score += float(cur_fd - nfd) * 14.0
		if slide_active and absf(prev_sign) > 0.5 and sgn == prev_sign:
			score += 9.0
		if score > best_score:
			best_score = score
			best_pos = p2
			best_sign = sgn
			found_slide = true

	en["pos"] = best_pos
	if found_slide:
		en["slide_sign"] = best_sign
		en["slide_t"] = 0.45
		var sdir := (best_pos - ep)
		if sdir.length() > 0.4:
			en["facing"] = sdir.normalized()


func _point_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _clamp_arena_walls(pos: Vector2, rad: float, allow_north_gate: bool = false) -> Vector2:
	var min_x := rad + ARENA_WALL_PAD_X
	var max_x := LordHuntModelScript.ARENA_WIDTH - rad - ARENA_WALL_PAD_X
	var min_y := rad + ARENA_WALL_PAD_TOP
	var max_y := LordHuntModelScript.ARENA_HEIGHT - rad - ARENA_WALL_PAD_BOT
	var cx := clampf(pos.x, min_x, max_x)
	if allow_north_gate and gate_is_open and arena_renderer != null:
		var g_rect: Rect2 = arena_renderer.get_gate_rect()
		if cx >= g_rect.position.x + rad * 0.35 and cx <= g_rect.end.x - rad * 0.35:
			min_y = rad + 10.0
	return Vector2(cx, clampf(pos.y, min_y, max_y))


func _clamp_to_arena(pos: Vector2, rad: float, allow_north_gate: bool = false) -> Vector2:
	var res := _clamp_arena_walls(pos, rad, allow_north_gate)
	if arena_renderer != null and arena_renderer.has_method("clamp_arena_pos_to_screen"):
		var sc: Vector2 = arena_renderer.call("clamp_arena_pos_to_screen", res, allow_north_gate) as Vector2
		res = _clamp_arena_walls(sc, rad, allow_north_gate)
	return res


func _push_out_of_rects(pos: Vector2, rad: float, rects: Array) -> Vector2:
	var p := pos
	var eff_rad := rad + 4.0
	for _pass in range(3):
		for pr_raw in rects:
			if not (pr_raw is Rect2):
				continue
			var r: Rect2 = pr_raw
			var closest := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
			var diff := p - closest
			var d := diff.length()
			if d < eff_rad:
				if d > 0.001:
					p = closest + (diff / d) * eff_rad
				else:
					# Nokta dikdörtgenin içindeyse en yakın kenardan dışarı it
					var dl := p.x - r.position.x
					var dr := r.end.x - p.x
					var dt := p.y - r.position.y
					var db := r.end.y - p.y
					var m_edge := minf(minf(dl, dr), minf(dt, db))
					if m_edge == dl:
						p.x = r.position.x - eff_rad
					elif m_edge == dr:
						p.x = r.end.x + eff_rad
					elif m_edge == dt:
						p.y = r.position.y - eff_rad
					else:
						p.y = r.end.y + eff_rad
	return p


func _resolve_enemy_pos(pos: Vector2, rad: float, is_flying: bool) -> Vector2:
	if not is_flying:
		return _resolve_arena_and_pillars(pos, rad, false)
	var p := _clamp_to_arena(pos, rad, false)
	var f_rects := _proj_rects if not _proj_rects.is_empty() else _cached_pillars
	for _it in range(3):
		p = _push_out_of_rects(p, rad, f_rects)
		p = _clamp_arena_walls(p, rad, false)
	return p


func _resolve_arena_and_pillars(pos: Vector2, rad: float, allow_north_gate: bool = false) -> Vector2:
	var p := _clamp_to_arena(pos, rad, allow_north_gate)
	var rects := _walk_rects if not _walk_rects.is_empty() else _cached_pillars
	for _it in range(3):
		p = _push_out_of_rects(p, rad, rects)
		p = _clamp_arena_walls(p, rad, allow_north_gate)
	return p


func _is_out_of_bounds_or_pillar(pos: Vector2, rad: float) -> Vector2:
	if pos.x <= rad or pos.x >= LordHuntModelScript.ARENA_WIDTH - rad:
		return Vector2.LEFT if pos.x >= LordHuntModelScript.ARENA_WIDTH - rad else Vector2.RIGHT
	if pos.y <= rad or pos.y >= LordHuntModelScript.ARENA_HEIGHT - rad:
		return Vector2.UP if pos.y >= LordHuntModelScript.ARENA_HEIGHT - rad else Vector2.DOWN
	var rects := _proj_rects if not _proj_rects.is_empty() else _cached_pillars
	for pr_raw in rects:
		if not (pr_raw is Rect2):
			continue
		var r: Rect2 = pr_raw
		if r.grow(rad).has_point(pos):
			var c := r.get_center()
			var d := pos - c
			if absf(d.x / r.size.x) > absf(d.y / r.size.y):
				return Vector2.RIGHT if d.x > 0 else Vector2.LEFT
			return Vector2.DOWN if d.y > 0 else Vector2.UP
	return Vector2.ZERO


func _segment_hits_pillar(a: Vector2, b: Vector2) -> bool:
	var rects := _proj_rects if not _proj_rects.is_empty() else _cached_pillars
	for pr_raw in rects:
		if not (pr_raw is Rect2):
			continue
		var r: Rect2 = pr_raw
		# Doğrultu boyunca 8 örnek nokta ile hızlı sütun kesişim testi
		for si in range(1, 8):
			var t := float(si) / 8.0
			if r.has_point(a.lerp(b, t)):
				return true
	return false


func _emit_hud() -> void:
	var boss_hp := 0.0
	var boss_max := 0.0
	var boss_phase := 1
	var boss_name_key := str((LordHuntModelScript.ENEMY_DEFS.get(str(map_def.get("boss_type", "dark_knight")), {}) as Dictionary).get("name_key", "hunt.enemy.dark_knight"))
	var alive_cnt := 0
	for en in enemies:
		if str(en["state"]) != "dead":
			alive_cnt += 1
			if bool((en["def"] as Dictionary).get("is_boss", false)):
				boss_hp = float(en["hp"])
				boss_max = float(en["max_hp"])
				boss_phase = int(en["phase"])
				boss_name_key = str((en["def"] as Dictionary).get("name_key", boss_name_key))
	var rdef_h: Dictionary = arena_renderer.room_def if (arena_renderer != null and typeof(arena_renderer.get("room_def")) == TYPE_DICTIONARY and not (arena_renderer.get("room_def") as Dictionary).is_empty()) else LordHuntModelScript.build_room_layout(map_index, room_index)
	var waves_h: Array = rdef_h.get("waves", []) as Array
	var remaining_total := alive_cnt
	for wi in range(current_wave_idx + 1, waves_h.size()):
		if typeof(waves_h[wi]) == TYPE_ARRAY:
			remaining_total += (waves_h[wi] as Array).size()
	hud_updated.emit({
		"map_index": map_index,
		"map_name_key": str(map_def.get("name_key", "hunt.map.1.name")),
		"room_index": room_index,
		"rooms_cleared": rooms_cleared,
		"total_rooms": LordHuntModelScript.TOTAL_ROOMS,
		"wave_index": current_wave_idx + 1,
		"total_waves": maxi(1, waves_h.size()),
		"hp": int(round(lord_hp)),
		"max_hp": int(round(lord_max_hp)),
		"shield": int(round(lord_shield)),
		"pending_gems": pending_gems,
		"enemies_left": alive_cnt,
		"enemies_remaining": remaining_total,
		"dash_cd": dash_cd,
		"dash_cd_max": DASH_CD_MAX,
		"volley_cd": volley_cd,
		"volley_cd_max": VOLLEY_CD_MAX,
		"gate_open": gate_is_open,
		"skills": skills.duplicate(true),
		"boss_hp": int(round(boss_hp)),
		"boss_max_hp": int(round(boss_max)),
		"boss_phase": boss_phase,
		"boss_name_key": boss_name_key,
		"shake_offset": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * (vfx.shake_strength if vfx != null else 0.0),
	})


func get_floating_popups_2d() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if vfx == null or arena_renderer == null:
		return out
	var cam: Camera3D = arena_renderer.get("camera") as Camera3D
	if cam == null:
		return out
	for ft in vfx.floating_texts:
		var p2 := ft.get("pos", Vector2.ZERO) as Vector2
		var wp := RendererScript.arena_to_world(p2) + Vector3(0, 1.75, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var prog := clampf(float(ft.get("t", 0.0)) / maxf(0.05, float(ft.get("dur", 0.72))), 0.0, 1.0)
		var col: Color = ft.get("color", Color.WHITE)
		col.a = 1.0 - prog * prog
		out.append({
			"screen_pos": sp + Vector2(0, -prog * 36.0),
			"text": str(ft.get("text", "")),
			"color": col,
			"scale": float(ft.get("scale", 1.0)),
		})
	return out


func get_hp_bar_anchors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if arena_renderer == null:
		return out
	var cam: Camera3D = arena_renderer.get("camera") as Camera3D
	if cam == null:
		return out
	var lw := RendererScript.arena_to_world(lord_pos) + Vector3(0.0, 2.25, 0.0)
	if not cam.is_position_behind(lw):
		out.append({
			"screen_pos": cam.unproject_position(lw),
			"hp": lord_hp,
			"max_hp": maxf(1.0, lord_max_hp),
			"shield": lord_shield,
			"is_lord": true,
			"is_boss": false,
		})
	for en in enemies:
		if str(en.get("state", "dead")) == "dead" or bool(en.get("is_stealthed", false)):
			continue
		var etype := str(en.get("type", ""))
		var edef := en.get("def", {}) as Dictionary
		var is_boss := bool(edef.get("is_boss", false))
		var y_off := 2.65 if is_boss else (2.35 if (etype.contains("orc") or etype.contains("demon") or etype.contains("troll")) else 2.05)
		var ep := RendererScript.arena_to_world(en.get("pos", Vector2.ZERO) as Vector2) + Vector3(0.0, y_off, 0.0)
		if cam.is_position_behind(ep):
			continue
		out.append({
			"screen_pos": cam.unproject_position(ep),
			"hp": float(en.get("hp", 0.0)),
			"max_hp": maxf(1.0, float(en.get("max_hp", 1.0))),
			"shield": 0.0,
			"is_lord": false,
			"is_boss": is_boss,
		})
	return out
