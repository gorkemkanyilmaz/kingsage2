class_name LordHuntModel
extends RefCounted
## LordHuntModel — "Lord'un Avı" Archero tarzı aksiyon mini oyunu için saf veri modeli,
## gerçek zamanlı enerji yenilemesi, Lord ekipmanlarından savaş istatistiği türetme,
## 14 düşman + 1 boss tanımları, 5 oda düzeni, 23 yetenek ve ödül/taş işleme kuralları.

const LordModelScript := preload("res://scripts/model/LordModel.gd")

const MAX_ENERGY := 100
const ENTRY_COST := 20
const ENERGY_REFILL_DIAMOND_COST := 25
const ROOM_TRANSITION_COST := 0
const REGEN_AMOUNT := 20
const REGEN_INTERVAL_SEC := 3600
const TOTAL_ROOMS := 5

const CRAFT_GEM_COST := 10
const CRAFT_SUCCESS_RATE := 50

const ROOM_REWARD_DEFS := {
	1: {"guaranteed": 2, "extra_min": 0, "extra_max": 1},
	2: {"guaranteed": 3, "extra_min": 0, "extra_max": 1},
	3: {"guaranteed": 4, "extra_min": 0, "extra_max": 2},
	4: {"guaranteed": 5, "extra_min": 0, "extra_max": 2},
	5: {"guaranteed": 8, "extra_min": 0, "extra_max": 4},
}

const ENEMY_GEM_DROP := {
	"normal": {"chance": 0.10, "min": 1, "max": 1},
	"elite": {"chance": 0.50, "min": 1, "max": 1},
	"boss": {"chance": 1.00, "min": 2, "max": 4},
}

const ARENA_WIDTH := 920.0
const ARENA_HEIGHT := 1240.0
const GATE_WIDTH := 156.0
const GATE_HEIGHT := 64.0

const ENEMY_DEFS := {
	"goblin_raider": {
		"name_key": "hunt.enemy.goblin_raider",
		"category": "melee",
		"behavior": "raider_chase",
		"hp": 135.0,
		"damage": 17.0,
		"move_speed": 208.0,
		"detect_range": 950.0,
		"attack_range": 62.0,
		"windup": 0.34,
		"cooldown": 0.85,
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 10,
	},
	"skeleton_warrior": {
		"name_key": "hunt.enemy.skeleton_warrior",
		"category": "melee",
		"behavior": "flank_melee",
		"hp": 165.0,
		"damage": 20.0,
		"move_speed": 172.0,
		"detect_range": 950.0,
		"attack_range": 66.0,
		"windup": 0.42,
		"cooldown": 1.00,
		"radius": 25.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 12,
	},
	"armored_knight": {
		"name_key": "hunt.enemy.armored_knight",
		"category": "melee",
		"behavior": "knight_cleave",
		"hp": 310.0,
		"damage": 28.0,
		"move_speed": 96.0,
		"detect_range": 950.0,
		"attack_range": 78.0,
		"windup": 0.65,
		"cooldown": 1.55,
		"armor": 0.25,
		"radius": 31.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 20,
	},
	"barbarian_berserker": {
		"name_key": "hunt.enemy.barbarian_berserker",
		"category": "melee",
		"behavior": "berserker_dash",
		"hp": 265.0,
		"damage": 28.0,
		"move_speed": 196.0,
		"detect_range": 950.0,
		"attack_range": 240.0,
		"melee_range": 72.0,
		"windup": 0.50,
		"cooldown": 1.50,
		"dash_speed": 560.0,
		"dash_duration": 0.28,
		"radius": 29.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 22,
	},
	"wolf": {
		"name_key": "hunt.enemy.wolf",
		"category": "melee",
		"behavior": "wolf_pounce",
		"hp": 145.0,
		"damage": 21.0,
		"move_speed": 235.0,
		"detect_range": 950.0,
		"attack_range": 215.0,
		"windup": 0.42,
		"cooldown": 1.35,
		"leap_speed": 600.0,
		"leap_duration": 0.26,
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 14,
	},
	"goblin_archer": {
		"name_key": "hunt.enemy.goblin_archer",
		"category": "ranged",
		"behavior": "kite_archer",
		"hp": 110.0,
		"damage": 16.0,
		"move_speed": 122.0,
		"detect_range": 980.0,
		"attack_range": 540.0,
		"preferred_min_dist": 230.0,
		"windup": 0.55,
		"cooldown": 1.75,
		"proj_speed": 390.0,
		"proj_kind": "arrow",
		"radius": 23.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 14,
	},
	"dark_mage": {
		"name_key": "hunt.enemy.dark_mage",
		"category": "ranged",
		"behavior": "mage_homing",
		"hp": 125.0,
		"damage": 22.0,
		"move_speed": 102.0,
		"detect_range": 980.0,
		"attack_range": 620.0,
		"preferred_min_dist": 280.0,
		"windup": 0.62,
		"cooldown": 2.05,
		"proj_speed": 310.0,
		"proj_kind": "dark_orb",
		"radius": 25.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 18,
	},
	"skeleton_spearman": {
		"name_key": "hunt.enemy.skeleton_spearman",
		"category": "ranged",
		"behavior": "spearman_throw",
		"hp": 145.0,
		"damage": 20.0,
		"move_speed": 126.0,
		"detect_range": 980.0,
		"attack_range": 480.0,
		"preferred_min_dist": 210.0,
		"windup": 0.60,
		"cooldown": 1.90,
		"proj_speed": 470.0,
		"proj_kind": "spear",
		"radius": 25.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 16,
	},
	"necromancer": {
		"name_key": "hunt.enemy.necromancer",
		"category": "ranged",
		"behavior": "necromancer_summon",
		"hp": 195.0,
		"damage": 20.0,
		"move_speed": 98.0,
		"detect_range": 980.0,
		"attack_range": 600.0,
		"preferred_min_dist": 310.0,
		"windup": 0.72,
		"cooldown": 2.30,
		"summon_interval": 6.5,
		"max_summons": 2,
		"proj_speed": 330.0,
		"proj_kind": "necro_bolt",
		"radius": 27.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 25,
	},
	"troll": {
		"name_key": "hunt.enemy.troll",
		"category": "special",
		"behavior": "troll_slam",
		"hp": 440.0,
		"damage": 36.0,
		"move_speed": 84.0,
		"detect_range": 960.0,
		"attack_range": 145.0,
		"aoe_radius": 145.0,
		"windup": 0.90,
		"cooldown": 2.35,
		"radius": 38.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 32,
	},
	"bomber_goblin": {
		"name_key": "hunt.enemy.bomber_goblin",
		"category": "special",
		"behavior": "bomber_lob",
		"hp": 135.0,
		"damage": 30.0,
		"move_speed": 130.0,
		"detect_range": 980.0,
		"attack_range": 520.0,
		"preferred_min_dist": 240.0,
		"aoe_radius": 115.0,
		"windup": 0.55,
		"bomb_fuse": 1.25,
		"cooldown": 2.45,
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 20,
	},
	"flame_mage": {
		"name_key": "hunt.enemy.flame_mage",
		"category": "special",
		"behavior": "flame_zone",
		"hp": 155.0,
		"damage": 18.0,
		"zone_dps": 19.0,
		"zone_radius": 98.0,
		"zone_duration": 4.2,
		"move_speed": 106.0,
		"detect_range": 980.0,
		"attack_range": 560.0,
		"preferred_min_dist": 270.0,
		"windup": 0.72,
		"cooldown": 2.65,
		"radius": 26.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 22,
	},
	"shadow_assassin": {
		"name_key": "hunt.enemy.shadow_assassin",
		"category": "special",
		"behavior": "assassin_blink",
		"hp": 185.0,
		"damage": 28.0,
		"move_speed": 224.0,
		"detect_range": 980.0,
		"attack_range": 330.0,
		"melee_range": 68.0,
		"windup": 0.58,
		"cooldown": 1.95,
		"stealth_cooldown": 5.0,
		"radius": 24.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 28,
	},
	"armored_guard": {
		"name_key": "hunt.enemy.armored_guard",
		"category": "special",
		"behavior": "shield_guard",
		"hp": 340.0,
		"damage": 24.0,
		"move_speed": 90.0,
		"detect_range": 950.0,
		"attack_range": 74.0,
		"windup": 0.58,
		"cooldown": 1.45,
		"front_block_dot": 0.35,
		"radius": 31.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 28,
	},
	"dark_knight": {
		"name_key": "hunt.enemy.dark_knight",
		"category": "boss",
		"behavior": "boss_dark_knight",
		"hp": 2550.0,
		"damage": 44.0,
		"move_speed": 142.0,
		"detect_range": 1200.0,
		"attack_range": 480.0,
		"melee_range": 105.0,
		"aoe_radius": 185.0,
		"windup": 0.72,
		"cooldown": 1.65,
		"dash_speed": 610.0,
		"proj_speed": 370.0,
		"radius": 48.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 200,
	},
}

const ROOM_DEFS := {
	1: {
		"room": 1,
		"name_key": "hunt.room.1.name",
		"theme": "courtyard",
		"floor_a": Color(0.18, 0.16, 0.15),
		"floor_b": Color(0.15, 0.13, 0.13),
		"accent": Color(0.58, 0.45, 0.24),
		"pillars": [
			Rect2(205, 470, 92, 92),
			Rect2(623, 470, 92, 92),
		],
		"waves": [
			[
				{"type": "goblin_raider", "pos": Vector2(200, 250)},
				{"type": "goblin_raider", "pos": Vector2(460, 210)},
				{"type": "goblin_raider", "pos": Vector2(720, 250)},
				{"type": "wolf", "pos": Vector2(310, 320)},
				{"type": "goblin_archer", "pos": Vector2(610, 290)},
			],
			[
				{"type": "wolf", "pos": Vector2(180, 220)},
				{"type": "wolf", "pos": Vector2(740, 220)},
				{"type": "skeleton_warrior", "pos": Vector2(340, 270)},
				{"type": "skeleton_warrior", "pos": Vector2(580, 270)},
				{"type": "goblin_archer", "pos": Vector2(460, 170)},
			],
			[
				{"type": "goblin_raider", "pos": Vector2(200, 280)},
				{"type": "goblin_raider", "pos": Vector2(720, 280)},
				{"type": "wolf", "pos": Vector2(300, 200)},
				{"type": "wolf", "pos": Vector2(620, 200)},
				{"type": "barbarian_berserker", "pos": Vector2(460, 240)},
				{"type": "skeleton_spearman", "pos": Vector2(460, 150)},
			],
		],
	},
	2: {
		"room": 2,
		"name_key": "hunt.room.2.name",
		"theme": "crypt",
		"floor_a": Color(0.13, 0.17, 0.16),
		"floor_b": Color(0.10, 0.14, 0.13),
		"accent": Color(0.32, 0.56, 0.42),
		"pillars": [
			Rect2(190, 410, 88, 88),
			Rect2(642, 410, 88, 88),
			Rect2(416, 650, 88, 88),
		],
		"waves": [
			[
				{"type": "wolf", "pos": Vector2(170, 230)},
				{"type": "wolf", "pos": Vector2(460, 210)},
				{"type": "wolf", "pos": Vector2(750, 230)},
				{"type": "skeleton_warrior", "pos": Vector2(280, 310)},
				{"type": "skeleton_warrior", "pos": Vector2(640, 310)},
				{"type": "goblin_archer", "pos": Vector2(460, 150)},
			],
			[
				{"type": "barbarian_berserker", "pos": Vector2(240, 230)},
				{"type": "barbarian_berserker", "pos": Vector2(680, 230)},
				{"type": "goblin_raider", "pos": Vector2(360, 290)},
				{"type": "goblin_raider", "pos": Vector2(560, 290)},
				{"type": "bomber_goblin", "pos": Vector2(180, 170)},
				{"type": "skeleton_spearman", "pos": Vector2(740, 170)},
			],
			[
				{"type": "armored_knight", "pos": Vector2(460, 230)},
				{"type": "wolf", "pos": Vector2(180, 260)},
				{"type": "wolf", "pos": Vector2(740, 260)},
				{"type": "barbarian_berserker", "pos": Vector2(300, 180)},
				{"type": "bomber_goblin", "pos": Vector2(620, 180)},
				{"type": "dark_mage", "pos": Vector2(460, 130)},
			],
		],
	},
	3: {
		"room": 3,
		"name_key": "hunt.room.3.name",
		"theme": "dungeon",
		"floor_a": Color(0.16, 0.14, 0.21),
		"floor_b": Color(0.12, 0.11, 0.17),
		"accent": Color(0.55, 0.40, 0.72),
		"pillars": [
			Rect2(240, 360, 90, 120),
			Rect2(590, 360, 90, 120),
			Rect2(240, 740, 90, 90),
			Rect2(590, 740, 90, 90),
		],
		"waves": [
			[
				{"type": "barbarian_berserker", "pos": Vector2(190, 240)},
				{"type": "barbarian_berserker", "pos": Vector2(730, 240)},
				{"type": "wolf", "pos": Vector2(330, 280)},
				{"type": "wolf", "pos": Vector2(590, 280)},
				{"type": "armored_knight", "pos": Vector2(460, 230)},
				{"type": "dark_mage", "pos": Vector2(460, 140)},
			],
			[
				{"type": "skeleton_warrior", "pos": Vector2(210, 260)},
				{"type": "skeleton_warrior", "pos": Vector2(710, 260)},
				{"type": "shadow_assassin", "pos": Vector2(460, 240)},
				{"type": "necromancer", "pos": Vector2(220, 150)},
				{"type": "flame_mage", "pos": Vector2(700, 150)},
				{"type": "goblin_archer", "pos": Vector2(460, 130)},
			],
			[
				{"type": "barbarian_berserker", "pos": Vector2(180, 240)},
				{"type": "barbarian_berserker", "pos": Vector2(740, 240)},
				{"type": "armored_guard", "pos": Vector2(460, 240)},
				{"type": "shadow_assassin", "pos": Vector2(310, 190)},
				{"type": "wolf", "pos": Vector2(610, 190)},
				{"type": "wolf", "pos": Vector2(320, 310)},
				{"type": "flame_mage", "pos": Vector2(600, 140)},
			],
		],
	},
	4: {
		"room": 4,
		"name_key": "hunt.room.4.name",
		"theme": "bastion",
		"floor_a": Color(0.21, 0.12, 0.13),
		"floor_b": Color(0.16, 0.09, 0.10),
		"accent": Color(0.84, 0.34, 0.26),
		"pillars": [
			Rect2(175, 460, 92, 92),
			Rect2(653, 460, 92, 92),
			Rect2(414, 620, 92, 92),
		],
		"waves": [
			[
				{"type": "troll", "pos": Vector2(350, 230)},
				{"type": "armored_guard", "pos": Vector2(570, 250)},
				{"type": "barbarian_berserker", "pos": Vector2(180, 270)},
				{"type": "barbarian_berserker", "pos": Vector2(740, 270)},
				{"type": "shadow_assassin", "pos": Vector2(460, 190)},
				{"type": "flame_mage", "pos": Vector2(200, 150)},
			],
			[
				{"type": "wolf", "pos": Vector2(160, 240)},
				{"type": "wolf", "pos": Vector2(760, 240)},
				{"type": "shadow_assassin", "pos": Vector2(310, 260)},
				{"type": "shadow_assassin", "pos": Vector2(610, 260)},
				{"type": "armored_knight", "pos": Vector2(460, 220)},
				{"type": "bomber_goblin", "pos": Vector2(240, 160)},
				{"type": "dark_mage", "pos": Vector2(680, 160)},
			],
			[
				{"type": "troll", "pos": Vector2(460, 230)},
				{"type": "barbarian_berserker", "pos": Vector2(200, 260)},
				{"type": "barbarian_berserker", "pos": Vector2(720, 260)},
				{"type": "armored_guard", "pos": Vector2(340, 310)},
				{"type": "shadow_assassin", "pos": Vector2(580, 310)},
				{"type": "necromancer", "pos": Vector2(220, 150)},
				{"type": "flame_mage", "pos": Vector2(700, 150)},
			],
		],
	},
	5: {
		"room": 5,
		"name_key": "hunt.room.5.name",
		"theme": "throne",
		"floor_a": Color(0.14, 0.11, 0.16),
		"floor_b": Color(0.10, 0.08, 0.12),
		"accent": Color(0.95, 0.72, 0.28),
		"pillars": [
			Rect2(175, 420, 84, 84),
			Rect2(661, 420, 84, 84),
			Rect2(175, 790, 84, 84),
			Rect2(661, 790, 84, 84),
		],
		"waves": [
			[
				{"type": "barbarian_berserker", "pos": Vector2(210, 250)},
				{"type": "barbarian_berserker", "pos": Vector2(710, 250)},
				{"type": "wolf", "pos": Vector2(340, 310)},
				{"type": "wolf", "pos": Vector2(580, 310)},
				{"type": "armored_guard", "pos": Vector2(460, 240)},
				{"type": "dark_mage", "pos": Vector2(460, 150)},
			],
			[
				{"type": "troll", "pos": Vector2(460, 230)},
				{"type": "shadow_assassin", "pos": Vector2(190, 240)},
				{"type": "shadow_assassin", "pos": Vector2(730, 240)},
				{"type": "armored_knight", "pos": Vector2(330, 290)},
				{"type": "flame_mage", "pos": Vector2(220, 150)},
				{"type": "necromancer", "pos": Vector2(700, 150)},
			],
			[
				{"type": "dark_knight", "pos": Vector2(460, 240)},
				{"type": "wolf", "pos": Vector2(230, 280)},
				{"type": "wolf", "pos": Vector2(690, 280)},
			],
		],
	},
}

const SKILL_DEFS := {
	# Saldırı
	"double_arrow": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.double_arrow.name", "desc_key": "hunt.skill.double_arrow.desc", "color": Color(0.98, 0.78, 0.32)},
	"triple_arrow": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.triple_arrow.name", "desc_key": "hunt.skill.triple_arrow.desc", "color": Color(1.0, 0.68, 0.28)},
	"piercing_arrow": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.piercing_arrow.name", "desc_key": "hunt.skill.piercing_arrow.desc", "color": Color(0.84, 0.94, 1.0)},
	"bouncing_arrow": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.bouncing_arrow.name", "desc_key": "hunt.skill.bouncing_arrow.desc", "color": Color(0.65, 0.92, 0.98)},
	"fire_arrow": {"category": "attack", "max_level": 5, "icon": "sk_fire", "name_key": "hunt.skill.fire_arrow.name", "desc_key": "hunt.skill.fire_arrow.desc", "color": Color(1.0, 0.44, 0.20)},
	"poison_arrow": {"category": "attack", "max_level": 5, "icon": "sk_poison", "name_key": "hunt.skill.poison_arrow.name", "desc_key": "hunt.skill.poison_arrow.desc", "color": Color(0.46, 0.94, 0.42)},
	"power_shot": {"category": "attack", "max_level": 5, "icon": "sk_fire", "name_key": "hunt.skill.power_shot.name", "desc_key": "hunt.skill.power_shot.desc", "color": Color(0.98, 0.42, 0.36)},
	"rapid_shot": {"category": "attack", "max_level": 5, "icon": "sk_multishot", "name_key": "hunt.skill.rapid_shot.name", "desc_key": "hunt.skill.rapid_shot.desc", "color": Color(0.98, 0.88, 0.42)},
	"crit_strike": {"category": "attack", "max_level": 5, "icon": "sk_fire", "name_key": "hunt.skill.crit_strike.name", "desc_key": "hunt.skill.crit_strike.desc", "color": Color(1.0, 0.34, 0.44)},
	"extra_projectile": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.extra_projectile.name", "desc_key": "hunt.skill.extra_projectile.desc", "color": Color(0.96, 0.72, 0.46)},
	# Savunma
	"strong_armor": {"category": "defense", "max_level": 5, "icon": "sk_shield", "name_key": "hunt.skill.strong_armor.name", "desc_key": "hunt.skill.strong_armor.desc", "color": Color(0.62, 0.76, 0.94)},
	"max_hp_up": {"category": "defense", "max_level": 5, "icon": "sk_heart", "name_key": "hunt.skill.max_hp_up.name", "desc_key": "hunt.skill.max_hp_up.desc", "color": Color(0.38, 0.92, 0.56)},
	"hp_regen": {"category": "defense", "max_level": 5, "icon": "sk_heart", "name_key": "hunt.skill.hp_regen.name", "desc_key": "hunt.skill.hp_regen.desc", "color": Color(0.44, 0.98, 0.68)},
	"protective_shield": {"category": "defense", "max_level": 3, "icon": "sk_shield", "name_key": "hunt.skill.protective_shield.name", "desc_key": "hunt.skill.protective_shield.desc", "color": Color(0.48, 0.82, 1.0)},
	"damage_reduction": {"category": "defense", "max_level": 5, "icon": "sk_shield", "name_key": "hunt.skill.damage_reduction.name", "desc_key": "hunt.skill.damage_reduction.desc", "color": Color(0.76, 0.84, 0.96)},
	# Hareket
	"swift_step": {"category": "movement", "max_level": 5, "icon": "sk_boots", "name_key": "hunt.skill.swift_step.name", "desc_key": "hunt.skill.swift_step.desc", "color": Color(0.54, 0.95, 0.92)},
	"agile_lord": {"category": "movement", "max_level": 4, "icon": "sk_boots", "name_key": "hunt.skill.agile_lord.name", "desc_key": "hunt.skill.agile_lord.desc", "color": Color(0.64, 0.88, 1.0)},
	"phantom_step": {"category": "movement", "max_level": 3, "icon": "sk_boots", "name_key": "hunt.skill.phantom_step.name", "desc_key": "hunt.skill.phantom_step.desc", "color": Color(0.78, 0.66, 1.0)},
	# Özel yetenekler
	"deadly_explosion": {"category": "special", "max_level": 5, "icon": "sk_fire", "name_key": "hunt.skill.deadly_explosion.name", "desc_key": "hunt.skill.deadly_explosion.desc", "color": Color(1.0, 0.52, 0.24)},
	"chain_lightning": {"category": "special", "max_level": 5, "icon": "sk_lightning", "name_key": "hunt.skill.chain_lightning.name", "desc_key": "hunt.skill.chain_lightning.desc", "color": Color(0.58, 0.84, 1.0)},
	"frost_arrow": {"category": "special", "max_level": 5, "icon": "sk_frost", "name_key": "hunt.skill.frost_arrow.name", "desc_key": "hunt.skill.frost_arrow.desc", "color": Color(0.58, 0.94, 1.0)},
	"holy_aura": {"category": "special", "max_level": 5, "icon": "sk_shield", "name_key": "hunt.skill.holy_aura.name", "desc_key": "hunt.skill.holy_aura.desc", "color": Color(1.0, 0.90, 0.44)},
	"spirit_summon": {"category": "special", "max_level": 3, "icon": "sk_lightning", "name_key": "hunt.skill.spirit_summon.name", "desc_key": "hunt.skill.spirit_summon.desc", "color": Color(0.84, 0.68, 1.0)},
}


static func sync_energy(lord_state: Dictionary, now_unix: int) -> Dictionary:
	var now := maxi(1, now_unix)
	var energy := clampi(int(lord_state.get("hunt_energy", MAX_ENERGY)), 0, MAX_ENERGY)
	var updated := maxi(0, int(lord_state.get("hunt_energy_updated_unix", 0)))
	if updated <= 0:
		updated = now
		lord_state["hunt_energy_updated_unix"] = updated
	if energy >= MAX_ENERGY:
		lord_state["hunt_energy"] = MAX_ENERGY
		lord_state["hunt_energy_updated_unix"] = now
		return {
			"energy": MAX_ENERGY,
			"max_energy": MAX_ENERGY,
			"next_regen_secs": 0,
			"regen_amount": REGEN_AMOUNT,
			"regen_interval_sec": REGEN_INTERVAL_SEC,
			"can_enter": true,
		}
	var elapsed := maxi(0, now - updated)
	var ticks := int(elapsed / REGEN_INTERVAL_SEC)
	if ticks > 0:
		energy = mini(MAX_ENERGY, energy + ticks * REGEN_AMOUNT)
		if energy >= MAX_ENERGY:
			updated = now
		else:
			updated += ticks * REGEN_INTERVAL_SEC
		lord_state["hunt_energy"] = energy
		lord_state["hunt_energy_updated_unix"] = updated
	var rem := 0 if energy >= MAX_ENERGY else maxi(1, REGEN_INTERVAL_SEC - maxi(0, now - updated))
	return {
		"energy": energy,
		"max_energy": MAX_ENERGY,
		"next_regen_secs": rem,
		"regen_amount": REGEN_AMOUNT,
		"regen_interval_sec": REGEN_INTERVAL_SEC,
		"can_enter": energy >= ENTRY_COST,
	}


static func compute_hunt_combat_stats(lord_state: Dictionary) -> Dictionary:
	var inv: Array = lord_state.get("inventory", []) as Array if typeof(lord_state.get("inventory")) == TYPE_ARRAY else []
	var eq: Dictionary = lord_state.get("equipped", {}) as Dictionary if typeof(lord_state.get("equipped")) == TYPE_DICTIONARY else {}

	var base_hp := 360.0
	var base_dmg := 36.0
	var base_armor := 4.0
	var base_atk_spd := 1.45
	var base_move_spd := 295.0
	var dmg_reduction := 0.0
	var block_chance := 0.0
	var crit_chance := 0.08
	var crit_mult := 1.65
	var dodge_chance := 0.0
	var room_heal_bonus := 0.0

	var visual_gear := {
		"sword": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"shield": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"helmet": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"chest": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"pants": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"gloves": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"boots": {"equipped": false, "rarity": "common", "plus": 0, "name": ""},
		"accessories_count": 0,
		"accessories": [],
	}

	var equipped_count := 0
	for slot_def in LordModelScript.SLOTS:
		var sk := str(slot_def["key"])
		var iid := str(eq.get(sk, ""))
		if iid.is_empty():
			continue
		var item := LordModelScript.find_item_in_list(inv, iid)
		if item.is_empty():
			continue
		equipped_count += 1
		var st := LordModelScript.compute_item_stats(item)
		var slot_type := str(item.get("slot_type", ""))
		var rarity := str(item.get("rarity", "common"))
		var plus := clampi(int(item.get("plus", 0)), 0, LordModelScript.MAX_PLUS)
		var r_mult := float((LordModelScript.RARITY_DEFS.get(rarity, LordModelScript.RARITY_DEFS["common"]) as Dictionary).get("mult", 1.0))

		var f_atk := float(st.get("attack", 0))
		var f_def := float(st.get("defense", 0))
		var f_hp := float(st.get("hp", 0))
		var pct_atk := float(st.get("attack_pct", 0.0))
		var pct_def := float(st.get("defense_pct", 0.0))

		if visual_gear.has(slot_type):
			visual_gear[slot_type] = {
				"equipped": true,
				"rarity": rarity,
				"plus": plus,
				"name": str(item.get("name", "")),
			}

		match slot_type:
			"sword":
				base_dmg += f_atk * 1.45 + pct_atk * 2.2
				base_hp += f_hp * 0.65
			"shield":
				dmg_reduction += clampf(pct_def * 0.011 + f_def * 0.0028, 0.02, 0.36)
				block_chance += clampf(0.08 + float(plus) * 0.015 + (r_mult - 1.0) * 0.03, 0.08, 0.28)
				base_armor += f_def * 0.45
				base_hp += f_hp * 0.85
			"helmet":
				base_hp += f_hp * 1.75
				base_armor += f_def * 0.45
			"chest":
				base_armor += f_def * 0.80 + pct_def * 0.65
				base_hp += f_hp * 1.10
			"pants":
				base_armor += f_def * 0.60 + pct_def * 0.50
				base_hp += f_hp * 0.90
			"gloves":
				base_atk_spd *= (1.0 + clampf((pct_def * 0.018) + (float(plus) * 0.035) + (r_mult - 1.0) * 0.05, 0.04, 0.72))
				base_dmg += f_atk * 0.95
				crit_chance += 0.02 + float(plus) * 0.005
			"boots":
				base_move_spd *= (1.0 + clampf((pct_def * 0.013) + (float(plus) * 0.028) + (r_mult - 1.0) * 0.04, 0.04, 0.46))
				dodge_chance += 0.02 + float(plus) * 0.004
			"earring", "ring", "necklace", "belt":
				visual_gear["accessories_count"] = int(visual_gear["accessories_count"]) + 1
				(visual_gear["accessories"] as Array).append({
					"slot_type": slot_type,
					"rarity": rarity,
					"plus": plus,
					"army_bonus_type": str(st.get("army_bonus_type", "")),
				})
				base_dmg += f_atk * 0.95 + pct_atk * 1.35
				base_armor += f_def * 0.45 + pct_def * 0.40
				base_hp += f_hp * 0.95
				if slot_type == "earring":
					crit_chance += clampf(0.03 + float(plus) * 0.008 + (r_mult - 1.0) * 0.02, 0.02, 0.14)
				elif slot_type == "ring":
					crit_mult += clampf(0.10 + float(plus) * 0.03 + (r_mult - 1.0) * 0.06, 0.08, 0.38)
				elif slot_type == "necklace":
					room_heal_bonus += 15.0 + float(plus) * 5.0 * r_mult
				elif slot_type == "belt":
					dmg_reduction += clampf(0.02 + float(plus) * 0.007 * r_mult, 0.02, 0.10)

	return {
		"max_hp": int(round(base_hp)),
		"damage": roundf(base_dmg * 10.0) / 10.0,
		"armor": roundf(base_armor * 10.0) / 10.0,
		"damage_reduction": clampf(dmg_reduction, 0.0, 0.55),
		"block_chance": clampf(block_chance, 0.0, 0.30),
		"attack_speed": roundf(clampf(base_atk_spd, 1.0, 4.5) * 100.0) / 100.0,
		"move_speed": roundf(clampf(base_move_spd, 260.0, 520.0)),
		"crit_chance": clampf(crit_chance, 0.05, 0.65),
		"crit_mult": clampf(crit_mult, 1.5, 3.0),
		"dodge_chance": clampf(dodge_chance, 0.0, 0.35),
		"room_heal_bonus": roundf(room_heal_bonus),
		"equipped_count": equipped_count,
		"visual_gear": visual_gear,
	}


static func roll_room_gems(room_num: int, rng: RandomNumberGenerator) -> int:
	var cfg: Dictionary = ROOM_REWARD_DEFS.get(clampi(room_num, 1, TOTAL_ROOMS), {"guaranteed": 2, "extra_min": 0, "extra_max": 1})
	var guar := int(cfg.get("guaranteed", 2))
	var emin := int(cfg.get("extra_min", 0))
	var emax := int(cfg.get("extra_max", 0))
	var extra := rng.randi_range(emin, emax) if emax > emin else emin
	return guar + extra


static func roll_enemy_gem_drop(enemy_type: String, rng: RandomNumberGenerator) -> int:
	var edef: Dictionary = ENEMY_DEFS.get(enemy_type, {})
	if bool(edef.get("is_boss", false)):
		return rng.randi_range(2, 4)
	if bool(edef.get("is_elite", false)):
		return 1 if rng.randf() < 0.50 else 0
	return 1 if rng.randf() < 0.10 else 0


static func max_possible_gems_for_rooms(rooms_cleared: int, extra_safety: int = 30) -> int:
	var r := clampi(rooms_cleared, 0, TOTAL_ROOMS)
	var total := 0
	for i in range(1, r + 1):
		var cfg: Dictionary = ROOM_REWARD_DEFS.get(i, {})
		total += int(cfg.get("guaranteed", 2)) + int(cfg.get("extra_max", 2))
	return total + extra_safety


static func calculate_claim_award(outcome: String, pending_gems: int, rooms_cleared: int) -> int:
	var capped := clampi(pending_gems, 0, max_possible_gems_for_rooms(rooms_cleared))
	if outcome == "victory" or outcome == "early_exit":
		return capped
	if outcome == "death":
		return int(floor(float(capped) * 0.5))
	return 0


static func roll_skill_choices(current_skills: Dictionary, rng: RandomNumberGenerator, count: int = 3) -> Array[Dictionary]:
	var pool: Array[String] = []
	for sid in SKILL_DEFS.keys():
		var sdef: Dictionary = SKILL_DEFS[sid]
		var cur_lvl := int(current_skills.get(sid, 0))
		if cur_lvl < int(sdef.get("max_level", 5)):
			pool.append(str(sid))
	if pool.is_empty():
		return []
	# Deterministik/karışık seçim
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var picked: Array[Dictionary] = []
	for k in range(mini(count, pool.size())):
		var sid := pool[k]
		var sdef: Dictionary = SKILL_DEFS[sid]
		var cur_lvl := int(current_skills.get(sid, 0))
		picked.append({
			"id": sid,
			"category": str(sdef.get("category", "attack")),
			"icon": str(sdef.get("icon", "sk_multishot")),
			"name_key": str(sdef.get("name_key", sid)),
			"desc_key": str(sdef.get("desc_key", "")),
			"color": sdef.get("color", Color.WHITE),
			"current_level": cur_lvl,
			"next_level": cur_lvl + 1,
			"max_level": int(sdef.get("max_level", 5)),
		})
	return picked
