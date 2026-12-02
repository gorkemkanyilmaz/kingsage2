extends Node2D
## HuntCharacterRig — Lord ve 14 düşman + Karanlık Şövalye Boss için katmanlı,
## ekipman yansımalı ve çoklu animasyonlu (idle, walk, attack, special, hit, death, victory)
## Orta Çağ karakter çizim sistemi.

const RARITY_GLOW := {
	"common": Color(0.74, 0.80, 0.86, 0.45),
	"uncommon": Color(0.32, 0.88, 0.46, 0.82),
	"rare": Color(0.78, 0.46, 1.0, 0.95),
}

var is_lord: bool = true
var enemy_type: String = ""
var is_elite: bool = false
var is_boss: bool = false
var boss_phase2: bool = false
var visual_gear: Dictionary = {}

var anim_state: String = "idle"  # idle | walk | attack | special | hit | death | victory
var anim_time: float = 0.0
var state_timer: float = 0.0
var facing: Vector2 = Vector2.UP
var rig_scale: float = 1.0

var hit_flash: float = 0.0
var frost_tint: float = 0.0
var burn_tint: float = 0.0
var poison_tint: float = 0.0
var stealth_alpha: float = 1.0
var shield_flash: float = 0.0
var hp_ratio: float = 1.0
var windup_ratio: float = 0.0


func configure_lord(gear: Dictionary, p_scale: float = 1.0) -> void:
	is_lord = true
	enemy_type = ""
	is_elite = false
	is_boss = false
	visual_gear = gear.duplicate(true)
	rig_scale = p_scale
	queue_redraw()


func configure_enemy(etype: String, elite: bool = false, boss: bool = false) -> void:
	is_lord = false
	enemy_type = etype
	is_elite = elite
	is_boss = boss
	rig_scale = 1.0
	queue_redraw()


func set_anim(state_name: String, force_reset: bool = false) -> void:
	if anim_state != state_name or force_reset:
		anim_state = state_name
		state_timer = 0.0


func step(delta: float) -> void:
	anim_time += delta
	state_timer += delta
	hit_flash = maxf(0.0, hit_flash - delta * 5.2)
	frost_tint = maxf(0.0, frost_tint - delta)
	burn_tint = maxf(0.0, burn_tint - delta)
	poison_tint = maxf(0.0, poison_tint - delta)
	shield_flash = maxf(0.0, shield_flash - delta * 4.0)
	if (anim_state == "attack" or anim_state == "special" or anim_state == "hit") and state_timer >= 0.34:
		anim_state = "idle"
		state_timer = 0.0
	queue_redraw()


func _tint(col: Color) -> Color:
	var c := col
	if frost_tint > 0.0:
		c = c.lerp(Color(0.55, 0.88, 1.0, c.a), 0.42)
	if poison_tint > 0.0:
		c = c.lerp(Color(0.38, 0.92, 0.36, c.a), 0.35)
	if burn_tint > 0.0:
		c = c.lerp(Color(1.0, 0.45, 0.16, c.a), 0.38)
	if hit_flash > 0.0:
		c = c.lerp(Color(1.0, 0.96, 0.92, c.a), clampf(hit_flash, 0.0, 0.85))
	c.a *= stealth_alpha
	return c


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(rig_scale, rig_scale))
	if is_lord:
		_draw_lord()
	else:
		_draw_enemy()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _gear_info(slot_type: String) -> Dictionary:
	var raw = visual_gear.get(slot_type, {})
	return raw as Dictionary if typeof(raw) == TYPE_DICTIONARY else {}


func _draw_lord() -> void:
	var t := anim_time
	var bob := sin(t * (10.5 if anim_state == "walk" else 2.8)) * (2.6 if anim_state == "walk" else 1.8)
	var death_rot := clampf(state_timer * 2.6, 0.0, 1.48) if anim_state == "death" else 0.0
	var atk_swing := 0.0
	if anim_state == "attack":
		atk_swing = sin(clampf(state_timer / 0.28, 0.0, 1.0) * PI)
	var vict_lift := absf(sin(t * 5.0)) * 5.0 if anim_state == "victory" else 0.0

	var rot := facing.angle() + PI * 0.5
	var foot_l := sin(t * 11.0) * (7.5 if anim_state == "walk" else 0.0)
	var foot_r := -foot_l

	# Zemin gölgesi
	draw_circle(Vector2(0, 6), 24.0, Color(0.0, 0.0, 0.0, 0.42 * stealth_alpha))
	draw_circle(Vector2(0, 6), 19.0, Color(0.0, 0.0, 0.0, 0.28 * stealth_alpha))

	draw_set_transform(Vector2(0, -bob - vict_lift), rot + death_rot, Vector2(rig_scale, rig_scale))

	var boots_inf := _gear_info("boots")
	var has_boots := bool(boots_inf.get("equipped", false))
	var boot_col := Color(0.42, 0.46, 0.54) if has_boots else Color(0.32, 0.22, 0.14)
	if has_boots and str(boots_inf.get("rarity", "")) == "rare":
		boot_col = Color(0.66, 0.56, 0.36)
	# Çizmeler
	draw_rect(Rect2(-12, 8 + foot_l, 9, 11), _tint(boot_col), true)
	draw_rect(Rect2(3, 8 + foot_r, 9, 11), _tint(boot_col), true)

	# Sırt pelerini (hareket ve idle rüzgarı)
	var cape_sway := sin(t * 3.6) * 3.5 + (4.0 if anim_state == "walk" else 0.0)
	var cape_pts := PackedVector2Array([
		Vector2(-15, 2), Vector2(15, 2),
		Vector2(19 + cape_sway * 0.4, 24 + absf(cape_sway) * 0.3),
		Vector2(-19 + cape_sway * 0.4, 24 + absf(cape_sway) * 0.3),
	])
	draw_colored_polygon(cape_pts, _tint(Color(0.54, 0.12, 0.14)))

	# Zırh / Gövde
	var chest_inf := _gear_info("chest")
	var has_chest := bool(chest_inf.get("equipped", false))
	var chest_col := Color(0.58, 0.62, 0.70) if has_chest else Color(0.34, 0.24, 0.20)
	if has_chest and str(chest_inf.get("rarity", "")) == "rare":
		chest_col = Color(0.76, 0.64, 0.32)
	elif has_chest and str(chest_inf.get("rarity", "")) == "uncommon":
		chest_col = Color(0.46, 0.56, 0.64)
	draw_rect(Rect2(-16, -12, 32, 24), _tint(chest_col), true)
	draw_rect(Rect2(-16, -12, 32, 24), _tint(Color(0.95, 0.80, 0.38, 0.78 if has_chest else 0.30)), false, 2.0)

	# Kemer / Takı parıltısı
	var acc_cnt := int(visual_gear.get("accessories_count", 0))
	draw_rect(Rect2(-16, 6, 32, 5), _tint(Color(0.30, 0.18, 0.10)), true)
	if acc_cnt > 0:
		draw_circle(Vector2(0, 8.5), 3.4, _tint(Color(0.38, 0.92, 1.0)))

	# Omuzluklar & Eldivenler
	var gloves_inf := _gear_info("gloves")
	var has_gloves := bool(gloves_inf.get("equipped", false))
	var glove_col := Color(0.72, 0.60, 0.34) if has_gloves else Color(0.84, 0.68, 0.54)
	draw_circle(Vector2(-18, -5), 7.5, _tint(chest_col.lightened(0.1)))
	draw_circle(Vector2(18, -5), 7.5, _tint(chest_col.lightened(0.1)))
	draw_circle(Vector2(-20, 3 - atk_swing * 6.0), 5.5, _tint(glove_col))
	draw_circle(Vector2(20, 2 - atk_swing * 9.0), 5.5, _tint(glove_col))

	# Kalkan (sol el — gerçek ekipman)
	var shield_inf := _gear_info("shield")
	var has_shield := bool(shield_inf.get("equipped", false))
	if has_shield:
		var s_rar := str(shield_inf.get("rarity", "common"))
		var s_col := Color(0.50, 0.56, 0.64)
		if s_rar == "rare":
			s_col = Color(0.82, 0.66, 0.28)
		elif s_rar == "uncommon":
			s_col = Color(0.26, 0.48, 0.72)
		var sh_pts := PackedVector2Array([
			Vector2(-28, -11), Vector2(-17, -14), Vector2(-15, 2), Vector2(-23, 10), Vector2(-29, 0)
		])
		draw_colored_polygon(sh_pts, _tint(s_col))
		draw_polyline(sh_pts + PackedVector2Array([sh_pts[0]]), _tint(Color(0.96, 0.84, 0.42)), 2.2)
		if shield_flash > 0.0:
			draw_arc(Vector2(-22, -2), 16.0, 0.0, TAU, 20, Color(0.65, 0.90, 1.0, shield_flash), 3.0)

	# Kılıç & Arbalet/Okçu silahı (sağ el — gerçek ekipman)
	var sword_inf := _gear_info("sword")
	var has_sword := bool(sword_inf.get("equipped", false))
	var sw_rar := str(sword_inf.get("rarity", "common"))
	var sw_plus := int(sword_inf.get("plus", 0))
	var blade_col := Color(0.85, 0.90, 0.96) if has_sword else Color(0.66, 0.70, 0.76)
	if has_sword and sw_rar == "rare":
		blade_col = Color(1.0, 0.90, 0.56)
	elif has_sword and sw_rar == "uncommon":
		blade_col = Color(0.64, 0.96, 0.78)
	var thrust := atk_swing * 12.0
	if has_sword:
		var aura_c: Color = RARITY_GLOW.get(sw_rar, Color(0.8, 0.8, 0.9, 0.35))
		if sw_plus >= 3:
			draw_line(Vector2(21, -8 - thrust), Vector2(21, -36 - thrust), _tint(aura_c), 7.5)
		draw_line(Vector2(21, -6 - thrust), Vector2(21, -34 - thrust), _tint(blade_col), 4.2)
		draw_line(Vector2(15, -7 - thrust), Vector2(27, -7 - thrust), _tint(Color(0.96, 0.78, 0.30)), 3.2)
	else:
		# Basit hançer/kısa kılıç
		draw_line(Vector2(20, -4 - thrust), Vector2(20, -24 - thrust), _tint(blade_col), 3.2)

	# Savaş yayı (otomatik menzilli atış için Lord'un ön kolunda)
	var bow_pull := atk_swing * 5.0
	draw_arc(Vector2(0, -14 - bow_pull * 0.4), 22.0, -PI * 0.85, -PI * 0.15, 16, _tint(Color(0.76, 0.54, 0.24)), 3.6)
	draw_line(Vector2(-19, -24), Vector2(0, -14 + bow_pull), _tint(Color(0.92, 0.88, 0.78, 0.85)), 1.4)
	draw_line(Vector2(19, -24), Vector2(0, -14 + bow_pull), _tint(Color(0.92, 0.88, 0.78, 0.85)), 1.4)

	# Kafa & Miğfer
	var helm_inf := _gear_info("helmet")
	var has_helm := bool(helm_inf.get("equipped", false))
	draw_circle(Vector2(0, -10), 11.5, _tint(Color(0.88, 0.72, 0.58)))
	if has_helm:
		var h_rar := str(helm_inf.get("rarity", "common"))
		var h_col := Color(0.68, 0.74, 0.82)
		if h_rar == "rare":
			h_col = Color(0.90, 0.74, 0.34)
		elif h_rar == "uncommon":
			h_col = Color(0.54, 0.66, 0.76)
		draw_circle(Vector2(0, -10), 12.2, _tint(h_col))
		draw_rect(Rect2(-8, -19, 16, 4), _tint(Color(0.14, 0.12, 0.16)), true)
		# Miğfer sorgucu
		draw_colored_polygon(PackedVector2Array([Vector2(-3, -6), Vector2(3, -6), Vector2(5, 4), Vector2(-5, 4)]), _tint(Color(0.85, 0.18, 0.20)))
	else:
		# Kısa koyu saç + altın taç çemberi
		draw_arc(Vector2(0, -10), 10.5, -0.3, PI + 0.3, 14, _tint(Color(0.24, 0.17, 0.12)), 4.5)
		draw_arc(Vector2(0, -12), 10.0, -PI * 0.85, -PI * 0.15, 12, _tint(Color(0.96, 0.80, 0.34)), 2.5)


func _draw_enemy() -> void:
	var t := anim_time
	var is_moving := anim_state == "walk"
	var bob := sin(t * (9.5 if is_moving else 3.2)) * (2.5 if is_moving else 1.5)
	var atk_p := sin(clampf(state_timer / 0.30, 0.0, 1.0) * PI) if (anim_state == "attack" or anim_state == "special") else 0.0
	var rot := facing.angle() + PI * 0.5
	var rad := 46.0 if is_boss else (35.0 if enemy_type == "troll" else 24.0)

	# Zemin gölgesi & Elit/Boss halkası
	draw_circle(Vector2(0, 6), rad * 0.95, Color(0.0, 0.0, 0.0, 0.42 * stealth_alpha))
	if is_boss:
		var pulse := 0.55 + 0.35 * sin(t * 5.0)
		var ring_c := Color(1.0, 0.22, 0.24, pulse) if boss_phase2 else Color(0.86, 0.28, 0.95, pulse * 0.75)
		draw_arc(Vector2(0, 2), rad + 8.0, 0.0, TAU, 32, ring_c, 3.2)
	elif is_elite:
		draw_arc(Vector2(0, 2), rad + 5.0, 0.0, TAU, 24, Color(1.0, 0.76, 0.24, 0.70 * stealth_alpha), 2.2)

	if windup_ratio > 0.01:
		draw_arc(Vector2(0, 0), rad + 6.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(windup_ratio, 0.0, 1.0), 20, Color(1.0, 0.32, 0.20, 0.85), 3.0)

	draw_set_transform(Vector2(0, -bob), rot, Vector2(rig_scale, rig_scale))

	match enemy_type:
		"goblin_raider", "bomber_goblin", "goblin_archer":
			var skin := Color(0.38, 0.64, 0.28) if enemy_type != "bomber_goblin" else Color(0.46, 0.58, 0.24)
			var cloak := Color(0.46, 0.26, 0.16) if enemy_type == "goblin_raider" else (Color(0.22, 0.42, 0.22) if enemy_type == "goblin_archer" else Color(0.58, 0.22, 0.16))
			# Sivri kulaklar
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -8), Vector2(-21, -4), Vector2(-11, -1)]), _tint(skin))
			draw_colored_polygon(PackedVector2Array([Vector2(10, -8), Vector2(21, -4), Vector2(11, -1)]), _tint(skin))
			draw_rect(Rect2(-12, -6, 24, 18), _tint(cloak), true)
			draw_circle(Vector2(0, -9), 10.5, _tint(skin))
			draw_circle(Vector2(-4, -14), 2.2, _tint(Color(1.0, 0.90, 0.25)))
			draw_circle(Vector2(4, -14), 2.2, _tint(Color(1.0, 0.90, 0.25)))
			if enemy_type == "goblin_raider":
				draw_line(Vector2(15, -4 - atk_p * 10), Vector2(18, -26 - atk_p * 10), _tint(Color(0.80, 0.84, 0.88)), 3.6)
			elif enemy_type == "goblin_archer":
				draw_arc(Vector2(0, -14), 17.0, -PI * 0.85, -PI * 0.15, 14, _tint(Color(0.62, 0.40, 0.18)), 3.2)
			else:
				draw_circle(Vector2(14, -10 - atk_p * 6), 8.0, _tint(Color(0.18, 0.18, 0.22)))
				draw_circle(Vector2(17, -17 - atk_p * 6), 3.4, _tint(Color(1.0, 0.58, 0.18)))

		"skeleton_warrior", "skeleton_spearman":
			var bone := Color(0.88, 0.86, 0.78)
			draw_rect(Rect2(-11, -6, 22, 16), _tint(Color(0.28, 0.24, 0.24)), true)
			draw_line(Vector2(-8, -2), Vector2(8, -2), _tint(bone), 2.2)
			draw_line(Vector2(-7, 3), Vector2(7, 3), _tint(bone), 2.2)
			draw_circle(Vector2(0, -10), 10.0, _tint(bone))
			draw_circle(Vector2(-3.5, -14), 2.4, _tint(Color(0.95, 0.32, 0.24)))
			draw_circle(Vector2(3.5, -14), 2.4, _tint(Color(0.95, 0.32, 0.24)))
			if enemy_type == "skeleton_warrior":
				draw_line(Vector2(15, -4 - atk_p * 10), Vector2(15, -26 - atk_p * 10), _tint(Color(0.76, 0.80, 0.86)), 3.5)
				draw_circle(Vector2(-15, -5), 8.0, _tint(Color(0.45, 0.36, 0.24)))
			else:
				draw_line(Vector2(14, 12 - atk_p * 14), Vector2(14, -36 - atk_p * 14), _tint(Color(0.55, 0.38, 0.22)), 2.8)
				draw_colored_polygon(PackedVector2Array([Vector2(14, -44 - atk_p * 14), Vector2(9, -33 - atk_p * 14), Vector2(19, -33 - atk_p * 14)]), _tint(Color(0.88, 0.92, 0.98)))

		"armored_knight", "armored_guard":
			var steel := Color(0.52, 0.58, 0.66) if enemy_type == "armored_knight" else Color(0.38, 0.48, 0.58)
			var trim := Color(0.90, 0.72, 0.30) if enemy_type == "armored_knight" else Color(0.42, 0.82, 0.96)
			draw_rect(Rect2(-18, -12, 36, 26), _tint(steel), true)
			draw_rect(Rect2(-18, -12, 36, 26), _tint(trim), false, 2.2)
			draw_circle(Vector2(-19, -4), 8.5, _tint(steel.lightened(0.12)))
			draw_circle(Vector2(19, -4), 8.5, _tint(steel.lightened(0.12)))
			draw_circle(Vector2(0, -10), 12.0, _tint(steel))
			draw_rect(Rect2(-7, -18, 14, 3.5), _tint(Color(0.1, 0.1, 0.14)), true)
			if enemy_type == "armored_guard":
				# Geniş ön kalkan (yönlü blok görseli)
				draw_rect(Rect2(-24, -24, 48, 10), _tint(Color(0.28, 0.52, 0.76)), true)
				draw_rect(Rect2(-24, -24, 48, 10), _tint(trim), false, 2.5)
				if shield_flash > 0.0:
					draw_arc(Vector2(0, -19), 26.0, -PI * 0.9, -PI * 0.1, 18, Color(0.60, 0.94, 1.0, shield_flash), 4.0)
			else:
				draw_line(Vector2(20, -6 - atk_p * 12), Vector2(20, -38 - atk_p * 12), _tint(Color(0.86, 0.90, 0.96)), 5.0)

		"barbarian_berserker":
			var skin := Color(0.76, 0.56, 0.44)
			draw_rect(Rect2(-16, -11, 32, 24), _tint(skin), true)
			draw_rect(Rect2(-14, -4, 28, 14), _tint(Color(0.46, 0.24, 0.14)), true)
			draw_circle(Vector2(0, -10), 11.5, _tint(skin))
			# Boynuzlu miğfer
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -11), Vector2(-22, -20), Vector2(-8, -16)]), _tint(Color(0.92, 0.88, 0.78)))
			draw_colored_polygon(PackedVector2Array([Vector2(10, -11), Vector2(22, -20), Vector2(8, -16)]), _tint(Color(0.92, 0.88, 0.78)))
			# Çift balta
			draw_line(Vector2(-19, -4 - atk_p * 10), Vector2(-19, -28 - atk_p * 10), _tint(Color(0.45, 0.28, 0.14)), 3.2)
			draw_circle(Vector2(-23, -24 - atk_p * 10), 7.5, _tint(Color(0.82, 0.86, 0.92)))
			draw_line(Vector2(19, -4 - atk_p * 10), Vector2(19, -28 - atk_p * 10), _tint(Color(0.45, 0.28, 0.14)), 3.2)
			draw_circle(Vector2(23, -24 - atk_p * 10), 7.5, _tint(Color(0.82, 0.86, 0.92)))

		"wolf":
			var fur := Color(0.46, 0.48, 0.54)
			draw_colored_polygon(PackedVector2Array([Vector2(-9, 18), Vector2(9, 18), Vector2(12, -10), Vector2(0, -24), Vector2(-12, -10)]), _tint(fur))
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -12), Vector2(-15, -24), Vector2(-4, -17)]), _tint(fur.darkened(0.2)))
			draw_colored_polygon(PackedVector2Array([Vector2(9, -12), Vector2(15, -24), Vector2(4, -17)]), _tint(fur.darkened(0.2)))
			draw_circle(Vector2(-4, -14), 2.2, _tint(Color(1.0, 0.65, 0.16)))
			draw_circle(Vector2(4, -14), 2.2, _tint(Color(1.0, 0.65, 0.16)))

		"dark_mage", "necromancer", "flame_mage":
			var robe := Color(0.28, 0.16, 0.44) if enemy_type == "dark_mage" else (Color(0.16, 0.34, 0.28) if enemy_type == "necromancer" else Color(0.56, 0.16, 0.12))
			var orb_c := Color(0.76, 0.40, 1.0) if enemy_type == "dark_mage" else (Color(0.34, 0.98, 0.64) if enemy_type == "necromancer" else Color(1.0, 0.56, 0.16))
			draw_circle(Vector2(0, 0), 15.0, _tint(robe))
			draw_circle(Vector2(0, -10), 11.0, _tint(robe.darkened(0.25)))
			draw_circle(Vector2(-3.5, -13), 2.0, _tint(orb_c))
			draw_circle(Vector2(3.5, -13), 2.0, _tint(orb_c))
			# Asa & küre
			draw_line(Vector2(17, 10), Vector2(17, -26 - atk_p * 6), _tint(Color(0.40, 0.24, 0.14)), 3.2)
			draw_circle(Vector2(17, -28 - atk_p * 6), 6.2 + sin(t * 6.0) * 1.1, _tint(orb_c))

		"troll":
			var hide := Color(0.36, 0.44, 0.32)
			draw_rect(Rect2(-26, -18, 52, 36), _tint(hide), true)
			draw_circle(Vector2(-26, -4), 12.0, _tint(hide.darkened(0.12)))
			draw_circle(Vector2(26, -4), 12.0, _tint(hide.darkened(0.12)))
			draw_circle(Vector2(0, -14), 14.5, _tint(hide.lightened(0.08)))
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -20), Vector2(-13, -30), Vector2(-5, -22)]), _tint(Color(0.95, 0.92, 0.80)))
			draw_colored_polygon(PackedVector2Array([Vector2(9, -20), Vector2(13, -30), Vector2(5, -22)]), _tint(Color(0.95, 0.92, 0.80)))
			# Devasa gürz
			draw_line(Vector2(24, -2), Vector2(30, -36 - atk_p * 12), _tint(Color(0.42, 0.26, 0.14)), 7.0)
			draw_circle(Vector2(31, -38 - atk_p * 12), 11.0, _tint(Color(0.32, 0.24, 0.20)))

		"shadow_assassin":
			var cloak := Color(0.14, 0.12, 0.22)
			draw_colored_polygon(PackedVector2Array([Vector2(-13, 14), Vector2(13, 14), Vector2(14, -8), Vector2(0, -20), Vector2(-14, -8)]), _tint(cloak))
			draw_circle(Vector2(0, -10), 10.0, _tint(Color(0.20, 0.16, 0.30)))
			draw_circle(Vector2(-3.5, -14), 2.0, _tint(Color(0.85, 0.28, 1.0)))
			draw_circle(Vector2(3.5, -14), 2.0, _tint(Color(0.85, 0.28, 1.0)))
			draw_line(Vector2(-15, -6), Vector2(-21, -24 - atk_p * 10), _tint(Color(0.75, 0.42, 1.0)), 3.0)
			draw_line(Vector2(15, -6), Vector2(21, -24 - atk_p * 10), _tint(Color(0.75, 0.42, 1.0)), 3.0)

		"dark_knight":
			# Dev Karanlık Şövalye Boss
			var obsidian := Color(0.16, 0.14, 0.22) if not boss_phase2 else Color(0.28, 0.10, 0.14)
			var gold_trim := Color(0.92, 0.68, 0.24) if not boss_phase2 else Color(1.0, 0.30, 0.22)
			# Dalgalanan dev karanlık pelerin
			var c_sway := sin(t * 4.2) * 6.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(-28, 4), Vector2(28, 4), Vector2(36 + c_sway, 42), Vector2(-36 + c_sway, 42)
			]), _tint(Color(0.34, 0.06, 0.10) if boss_phase2 else Color(0.22, 0.08, 0.26)))
			# Gövde & Omuz zırhları
			draw_rect(Rect2(-28, -20, 56, 38), _tint(obsidian), true)
			draw_rect(Rect2(-28, -20, 56, 38), _tint(gold_trim), false, 3.0)
			draw_circle(Vector2(-30, -6), 14.0, _tint(obsidian.lightened(0.1)))
			draw_circle(Vector2(30, -6), 14.0, _tint(obsidian.lightened(0.1)))
			# Büyük Karanlık Kılıç
			draw_line(Vector2(30, -6 - atk_p * 16), Vector2(30, -68 - atk_p * 16), _tint(gold_trim if boss_phase2 else Color(0.72, 0.56, 0.96)), 9.0)
			draw_line(Vector2(30, -6 - atk_p * 16), Vector2(30, -66 - atk_p * 16), _tint(Color(0.95, 0.94, 0.98)), 4.5)
			draw_line(Vector2(18, -8 - atk_p * 16), Vector2(42, -8 - atk_p * 16), _tint(gold_trim), 5.0)
			# Boynuzlu Miğfer & Parlayan Gözler
			draw_circle(Vector2(0, -16), 17.5, _tint(obsidian.lightened(0.08)))
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -18), Vector2(-32, -36), Vector2(-10, -25)]), _tint(gold_trim))
			draw_colored_polygon(PackedVector2Array([Vector2(14, -18), Vector2(32, -36), Vector2(10, -25)]), _tint(gold_trim))
			draw_circle(Vector2(-5.5, -21), 3.0, _tint(Color(1.0, 0.22, 0.20)))
			draw_circle(Vector2(5.5, -21), 3.0, _tint(Color(1.0, 0.22, 0.20)))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Minik üst can barı (düşmanlar için, boss üst HUD'dan ayrıca gösterilir)
	if not is_boss and hp_ratio < 0.999 and hp_ratio > 0.0:
		var bw := 48.0 if not is_elite else 60.0
		var by := -rad - 18.0
		draw_rect(Rect2(-bw * 0.5, by, bw, 6.0), Color(0.06, 0.05, 0.08, 0.88), true)
		var fill_c := Color(0.92, 0.26, 0.24) if not is_elite else Color(1.0, 0.68, 0.18)
		draw_rect(Rect2(-bw * 0.5 + 1.0, by + 1.0, (bw - 2.0) * clampf(hp_ratio, 0.0, 1.0), 4.0), fill_c, true)
