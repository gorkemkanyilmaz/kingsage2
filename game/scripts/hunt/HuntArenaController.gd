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
var room_index: int = 1
var rooms_cleared: int = 0
var pending_gems: int = 0
var room_enemy_gems: int = 0
var current_wave_idx: int = 0
var room_clear_emitted: bool = false
var gate_is_open: bool = false
var _cached_pillars: Array = []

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


func start_run(p_run_id: String, combat_stats: Dictionary, seed_val: int = 0) -> void:
	_ensure_children()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	run_id = p_run_id
	base_stats = combat_stats.duplicate(true)
	skills.clear()
	room_index = 1
	rooms_cleared = 0
	pending_gems = 0
	total_kills = 0
	lord_shots_fired = 0
	lord_dead = false
	run_active = true
	combat_paused = false
	_finish_delay_t = -1.0
	_pending_outcome = ""

	lord_max_hp = float(base_stats.get("max_hp", 360))
	lord_hp = lord_max_hp
	lord_shield_max = 0.0
	lord_shield = 0.0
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
	arena_renderer.configure_room(room_index)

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
	room_enemy_gems = 0
	current_wave_idx = 0
	room_clear_emitted = false
	gate_is_open = false
	_cached_pillars = arena_renderer.get_pillars()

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
	var rdef: Dictionary = LordHuntModelScript.ROOM_DEFS.get(room_index, {})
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
	var scale_hp := 0.58 if is_summon else 1.0
	var max_hp := float(edef.get("hp", 120.0)) * scale_hp
	var rig: Node3D = RigScript.new()
	rig.name = "EnemyRig_%s_%d" % [etype, enemies.size()]
	rig.configure_enemy(etype, bool(edef.get("is_elite", false)), bool(edef.get("is_boss", false)))
	rig.position = RendererScript.arena_to_world(pos)
	world_root.add_child(rig)

	var en := {
		"id": rng.randi_range(1000, 999999),
		"type": etype,
		"def": edef,
		"rig": rig,
		"pos": pos,
		"facing": (lord_pos - pos).normalized() if (lord_pos - pos).length() > 1.0 else Vector2.DOWN,
		"radius": float(edef.get("radius", 24.0)),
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
		"pending_target": pos,
		"reposition_t": 0.0,
		"burn_t": 0.0,
		"burn_dps": 0.0,
		"poison_t": 0.0,
		"poison_dps": 0.0,
		"frost_t": 0.0,
		"phase": 1,
		"boss_pattern_idx": 0,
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
	return clampf(float(base_stats.get("crit_chance", 0.08)) + float(int(skills.get("crit_strike", 0))) * 0.09, 0.05, 0.85)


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

	# Hareket girdisi (joystick veya klavye)
	var kb_vec := _read_keyboard_vector()
	var move_vec := input_move_vec if input_move_vec.length() > 0.05 else kb_vec
	var is_moving := move_vec.length() > 0.05

	if is_moving:
		var spd := _effective_move_speed()
		lord_pos += move_vec * spd * delta
		lord_pos = _resolve_arena_and_pillars(lord_pos, lord_radius)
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

	# Ruh Çağrısı
	var sp_lvl := int(skills.get("spirit_summon", 0))
	if sp_lvl > 0:
		lord_spirit_angle += delta * 2.8
		var sp_pos := lord_pos + Vector2(cos(lord_spirit_angle), sin(lord_spirit_angle)) * 58.0
		vfx.spirit_active = true
		vfx.spirit_pos = sp_pos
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
					"hit_ids": [],
					"fire": false,
					"poison": false,
					"frost": false,
					"ttl": 2.0,
				})
	else:
		vfx.spirit_active = false

	_step_enemies(delta)
	_step_projectiles(delta)
	_step_bombs_and_zones(delta)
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

	var dmg := _effective_damage()
	var dbl := int(skills.get("double_arrow", 0))
	var trp := int(skills.get("triple_arrow", 0))
	var ext := int(skills.get("extra_projectile", 0))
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


func _spawn_player_projectile(pos: Vector2, dir: Vector2, dmg: float, pierce: int, bounce: int, fire: bool, poison: bool, frost: bool) -> void:
	vfx.projectiles.append({
		"pos": pos,
		"vel": dir.normalized() * 760.0,
		"damage": dmg,
		"enemy": false,
		"kind": "arrow",
		"pierce": pierce,
		"bounce": bounce,
		"hit_ids": [],
		"fire": fire,
		"poison": poison,
		"frost": frost,
		"ttl": 2.4,
	})


func _spawn_enemy_projectile(pos: Vector2, dir: Vector2, speed: float, dmg: float, kind: String, homing: bool = false) -> void:
	vfx.projectiles.append({
		"pos": pos,
		"vel": dir.normalized() * speed,
		"speed": speed,
		"damage": dmg,
		"enemy": true,
		"kind": kind,
		"homing": homing,
		"ttl": 3.5,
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

		var spd := float(edef.get("move_speed", 120.0)) * slow_mult
		if etype == "barbarian_berserker" and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
			spd *= 1.32
		if bool(edef.get("is_boss", false)) and int(en["phase"]) == 2:
			spd *= 1.25

		en["cooldown_t"] = maxf(0.0, float(en["cooldown_t"]) - delta)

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

		# Nekromant çağrı yeteneği
		if beh == "necromancer_summon" and str(en["state"]) == "idle":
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
					spawn_enemy("skeleton_warrior", s_pos, true)
					vfx.add_floating_text(ep, tr("hunt.vfx.summon"), Color(0.34, 0.98, 0.64), 0.95)

		var st_name := str(en["state"])
		if st_name == "dash" or st_name == "leap":
			en["state_t"] = float(en["state_t"]) - delta
			var d_spd := float(edef.get("dash_speed", edef.get("leap_speed", 520.0)))
			ep += (en["dash_dir"] as Vector2) * d_spd * delta
			ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
			en["pos"] = ep
			rig.set_anim("walk")
			if ep.distance_to(lord_pos) <= float(en["radius"]) + lord_radius + 10.0:
				_damage_lord(float(edef.get("damage", 22.0)) * (1.25 if bool(edef.get("is_boss", false)) else 1.0))
				en["state"] = "idle"
				en["cooldown_t"] = float(edef.get("cooldown", 1.8))
			elif float(en["state_t"]) <= 0.0:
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

			# Uyarı görselleri (Adil Kaçınma Sistemi!)
			if act == "slam":
				var aoe_r := float(edef.get("aoe_radius", 145.0))
				vfx.telegraphs.append({"kind": "circle", "pos": en["pending_target"], "radius": aoe_r, "progress": rig.windup_ratio})
			elif act == "dash" or act == "leap":
				var dlen := 290.0 if bool(edef.get("is_boss", false)) else 220.0
				vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + (en["dash_dir"] as Vector2) * dlen, "width": 38.0 if bool(edef.get("is_boss", false)) else 26.0, "progress": rig.windup_ratio})
			elif act == "shoot_aim":
				vfx.telegraphs.append({"kind": "line", "from": ep, "to": ep + (en["dash_dir"] as Vector2) * 520.0, "width": 5.0, "progress": rig.windup_ratio})
			elif act == "flame_zone":
				vfx.telegraphs.append({"kind": "circle", "pos": en["pending_target"], "radius": float(edef.get("zone_radius", 98.0)), "progress": rig.windup_ratio})

			if float(en["state_t"]) >= wup:
				rig.windup_ratio = 0.0
				_execute_enemy_action(en, edef)

		else:
			rig.windup_ratio = 0.0
			# Hareket & Saldırı kararı
			if float(en["reposition_t"]) > 0.0:
				en["reposition_t"] = float(en["reposition_t"]) - delta
				ep -= dir_to_lord * spd * 0.9 * delta
				ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
				en["pos"] = ep
				rig.set_anim("walk")
			else:
				en["facing"] = dir_to_lord
				var atk_r := float(edef.get("attack_range", 70.0))
				var min_d := float(edef.get("preferred_min_dist", 0.0))
				if beh in ["kite_archer", "mage_homing", "spearman_throw", "necromancer_summon", "bomber_goblin", "flame_mage"]:
					if dist < min_d:
						ep -= dir_to_lord * spd * delta
						ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
						en["pos"] = ep
						rig.set_anim("walk")
					elif dist > atk_r:
						ep += dir_to_lord * spd * delta
						ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
						en["pos"] = ep
						rig.set_anim("walk")
					else:
						rig.set_anim("idle")
				elif beh == "assassin_blink" and float(en["cooldown_t"]) <= 0.0 and dist > 110.0 and dist < 380.0:
					en["stealth_t"] = float(en["stealth_t"]) - delta
					if float(en["stealth_t"]) <= 0.0:
						en["stealth_t"] = float(edef.get("stealth_cooldown", 5.0))
						en["is_stealthed"] = true
						en["stealth_dur"] = 0.72
						vfx.add_burst(ep, 38.0, Color(0.55, 0.25, 0.95), 0.25)
					else:
						ep += dir_to_lord * spd * delta
						ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
						en["pos"] = ep
						rig.set_anim("walk")
				elif dist > atk_r:
					var move_dir := dir_to_lord
					if beh == "flank_melee" or beh == "wolf_pounce":
						var flank_p := Vector2(-dir_to_lord.y, dir_to_lord.x) * float(en["flank_sign"])
						move_dir = (dir_to_lord + flank_p * 0.42).normalized()
					ep += move_dir * spd * delta
					ep = _resolve_arena_and_pillars(ep, float(en["radius"]))
					en["pos"] = ep
					rig.set_anim("walk")
				else:
					rig.set_anim("idle")

				# Hazırsa hazırlık (windup) başlat
				if float(en["cooldown_t"]) <= 0.0 and dist <= atk_r + 12.0 and not bool(en.get("is_stealthed", false)):
					_begin_enemy_windup(en, edef, dir_to_lord, dist)

		var ep_sync := en["pos"] as Vector2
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
		"flame_zone":
			en["pending_action"] = "flame_zone"
			en["pending_target"] = lord_pos
		"kite_archer", "spearman_throw":
			en["pending_action"] = "shoot_aim"
		"mage_homing", "necromancer_summon":
			en["pending_action"] = "cast_orb"
		"barbarian_berserker":
			en["pending_action"] = "dash" if dist > 95.0 else "melee"
		"wolf_pounce":
			en["pending_action"] = "leap" if dist > 82.0 else "melee"
		"boss_dark_knight":
			var pat := int(en["boss_pattern_idx"]) % 4
			en["boss_pattern_idx"] = pat + 1
			if dist <= float(edef.get("melee_range", 105.0)) and pat == 0:
				en["pending_action"] = "slam"
				en["pending_target"] = en["pos"]
			elif pat == 1:
				en["pending_action"] = "dash"
			elif pat == 2:
				en["pending_action"] = "boss_wave"
			else:
				en["pending_action"] = "slam" if dist < 210.0 else "boss_wave"
				en["pending_target"] = en["pos"]
		_:
			en["pending_action"] = "melee"


func _execute_enemy_action(en: Dictionary, edef: Dictionary) -> void:
	var rig: Node3D = en["rig"]
	var ep: Vector2 = en["pos"]
	var act: String = str(en["pending_action"])
	var dmg: float = float(edef.get("damage", 16.0))
	var cd: float = float(edef.get("cooldown", 1.5))
	if int(en["phase"]) == 2:
		cd *= 0.68
	elif str(en["type"]) == "barbarian_berserker" and float(en["hp"]) <= float(en["max_hp"]) * 0.50:
		cd *= 0.68
		dmg *= 1.15

	rig.set_anim("attack", true)

	match act:
		"melee":
			var reach := float(edef.get("melee_range", edef.get("attack_range", 74.0))) + 22.0
			var d_vec := lord_pos - ep
			vfx.add_slash_arc(ep, (en["facing"] as Vector2).angle(), reach * 0.72, Color(0.98, 0.42, 0.32))
			if d_vec.length() <= reach:
				_damage_lord(dmg)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"dash", "leap":
			en["state"] = "dash" if act == "dash" else "leap"
			en["state_t"] = float(edef.get("dash_duration", edef.get("leap_duration", 0.28)))
			rig.set_anim("special", true)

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
			_spawn_enemy_projectile(ep + pdir * 20.0, pdir, float(edef.get("proj_speed", 420.0)), dmg, str(edef.get("proj_kind", "arrow")), false)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"cast_orb":
			var odir: Vector2 = (lord_pos - ep).normalized()
			var homing := str(en["type"]) == "dark_mage"
			_spawn_enemy_projectile(ep + odir * 20.0, odir, float(edef.get("proj_speed", 320.0)), dmg, str(edef.get("proj_kind", "dark_orb")), homing)
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"bomb":
			vfx.bombs.append({
				"start": ep,
				"target": en["pending_target"] as Vector2,
				"t": 0.0,
				"fuse": float(edef.get("bomb_fuse", 1.25)),
				"radius": float(edef.get("aoe_radius", 115.0)),
				"damage": dmg,
			})
			en["state"] = "idle"
			en["cooldown_t"] = cd

		"flame_zone":
			vfx.zones.append({
				"pos": en["pending_target"] as Vector2,
				"radius": float(edef.get("zone_radius", 98.0)),
				"dps": float(edef.get("zone_dps", 18.0)),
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
				_spawn_enemy_projectile(ep + base_dir * 32.0, base_dir.rotated(ang), float(edef.get("proj_speed", 370.0)), dmg * 0.92, "boss_wave", false)
			vfx.add_shake(7.0)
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

		# Duvar / Sütun çarpışması
		var hit_wall := _is_out_of_bounds_or_pillar(next_pos, 4.0)
		if hit_wall != Vector2.ZERO:
			var bnc := int(pr.get("bounce", 0))
			if not bool(pr.get("enemy", false)) and bnc > 0:
				pr["bounce"] = bnc - 1
				pr["vel"] = (pr["vel"] as Vector2).bounce(hit_wall)
				pr["pos"] = (pr["pos"] as Vector2) + (pr["vel"] as Vector2).normalized() * 10.0
				continue
			vfx.add_burst(next_pos, 18.0, Color(0.75, 0.72, 0.68), 0.16)
			vfx.projectiles.remove_at(i)
			continue

		if bool(pr.get("enemy", false)):
			if next_pos.distance_to(lord_pos) <= lord_radius + 7.0:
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

	_damage_enemy(en, dmg, is_crit, Color(1.0, 0.34, 0.34) if is_crit else Color(1.0, 0.94, 0.72), vel_dir)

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
	en["hp"] = float(en["hp"]) - dmg
	rig.hit_flash = 0.85
	if knock_dir.length() > 0.1 and not bool((en["def"] as Dictionary).get("is_boss", false)):
		en["pos"] = _resolve_arena_and_pillars((en["pos"] as Vector2) + knock_dir * 8.0, float(en["radius"]))
	var lbl := "%s!" % str(int(round(dmg))) if is_crit else str(int(round(dmg)))
	vfx.add_floating_text(en["pos"] as Vector2, lbl, text_col, 1.28 if is_crit else 0.95)
	if float(en["hp"]) <= 0.0:
		_kill_enemy(en)


func _kill_enemy(en: Dictionary) -> void:
	if str(en["state"]) == "dead":
		return
	en["state"] = "dead"
	var rig: Node3D = en["rig"]
	var ep: Vector2 = en["pos"]
	var etype: String = str(en["type"])
	rig.visible = false
	total_kills += 1

	vfx.add_burst(ep, 48.0 if not bool((en["def"] as Dictionary).get("is_boss", false)) else 140.0, Color(0.98, 0.72, 0.28), 0.36)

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

	_check_room_progression()


func _check_room_progression() -> void:
	for en in enemies:
		if str(en["state"]) != "dead":
			return
	var rdef: Dictionary = LordHuntModelScript.ROOM_DEFS.get(room_index, {})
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
	var r_gems := LordHuntModelScript.roll_room_gems(room_index, rng)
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
		lord_dead = true
		lord_rig.set_anim("death", true)
		_pending_outcome = "death"
		_finish_delay_t = 0.95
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
			vfx.add_burst(tp, rad, Color(1.0, 0.42, 0.16), 0.42)
			vfx.add_shake(9.0)
			if tp.distance_to(lord_pos) <= rad + lord_radius * 0.5:
				_damage_lord(float(bm["damage"]))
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


func _resolve_arena_and_pillars(pos: Vector2, rad: float) -> Vector2:
	var p := Vector2(
		clampf(pos.x, rad + 6.0, LordHuntModelScript.ARENA_WIDTH - rad - 6.0),
		clampf(pos.y, rad + 6.0, LordHuntModelScript.ARENA_HEIGHT - rad - 6.0)
	)
	for pr_raw in _cached_pillars:
		if not (pr_raw is Rect2):
			continue
		var r: Rect2 = pr_raw
		var closest := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		var diff := p - closest
		var d := diff.length()
		if d < rad:
			if d > 0.001:
				p = closest + (diff / d) * rad
			else:
				p.y = r.position.y - rad
	return p


func _is_out_of_bounds_or_pillar(pos: Vector2, rad: float) -> Vector2:
	if pos.x <= rad or pos.x >= LordHuntModelScript.ARENA_WIDTH - rad:
		return Vector2.LEFT if pos.x >= LordHuntModelScript.ARENA_WIDTH - rad else Vector2.RIGHT
	if pos.y <= rad or pos.y >= LordHuntModelScript.ARENA_HEIGHT - rad:
		return Vector2.UP if pos.y >= LordHuntModelScript.ARENA_HEIGHT - rad else Vector2.DOWN
	for pr_raw in _cached_pillars:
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
	for pr_raw in _cached_pillars:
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
	var alive_cnt := 0
	for en in enemies:
		if str(en["state"]) != "dead":
			alive_cnt += 1
			if bool((en["def"] as Dictionary).get("is_boss", false)):
				boss_hp = float(en["hp"])
				boss_max = float(en["max_hp"])
				boss_phase = int(en["phase"])
	var rdef_h: Dictionary = LordHuntModelScript.ROOM_DEFS.get(room_index, {})
	var waves_h: Array = rdef_h.get("waves", []) as Array
	hud_updated.emit({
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
		"gate_open": gate_is_open,
		"skills": skills.duplicate(true),
		"boss_hp": int(round(boss_hp)),
		"boss_max_hp": int(round(boss_max)),
		"boss_phase": boss_phase,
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
