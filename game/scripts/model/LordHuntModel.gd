class_name LordHuntModel
extends RefCounted
## LordHuntModel — "Lord'un Avı" Archero tarzı aksiyon mini oyunu için saf veri modeli,
## gerçek zamanlı enerji yenilemesi, Lord ekipmanlarından savaş istatistiği türetme,
## 14 düşman + 1 boss tanımları, 5 oda düzeni, 23 yetenek ve ödül/taş işleme kuralları.

const LordModelScript := preload("res://scripts/model/LordModel.gd")

const MAX_ENERGY := 100
const ENTRY_COST := 20
const ENERGY_REFILL_DIAMOND_COST := 25
const REVIVE_DIAMOND_COST := 20
const ROOM_TRANSITION_COST := 0
const REGEN_AMOUNT := 20
const REGEN_INTERVAL_SEC := 3600
const TOTAL_ROOMS := 5
const TOTAL_MAPS := 10

const CRAFT_GEM_COST := 10
const CRAFT_SUCCESS_RATE := 50

const ROOM_REWARD_DEFS := {
	1: {"guaranteed": 1, "extra_min": 0, "extra_max": 0},
	2: {"guaranteed": 1, "extra_min": 0, "extra_max": 1},
	3: {"guaranteed": 2, "extra_min": 0, "extra_max": 1},
	4: {"guaranteed": 2, "extra_min": 0, "extra_max": 1},
	5: {"guaranteed": 4, "extra_min": 0, "extra_max": 2},
}

const ENEMY_GEM_DROP := {
	"normal": {"chance": 0.05, "min": 1, "max": 1},
	"elite": {"chance": 0.25, "min": 1, "max": 1},
	"boss": {"chance": 1.00, "min": 1, "max": 2},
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
		"attack_range": 78.0,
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
		"attack_range": 82.0,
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
		"attack_range": 88.0,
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
		"move_speed": 148.0,
		"detect_range": 980.0,
		"attack_range": 460.0,
		"preferred_min_dist": 0.0,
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
		"move_speed": 146.0,
		"detect_range": 980.0,
		"attack_range": 430.0,
		"preferred_min_dist": 0.0,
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
		"attack_range": 520.0,
		"melee_range": 68.0,
		"windup": 0.58,
		"cooldown": 1.95,
		"stealth_cooldown": 5.0,
		"proj_speed": 420.0,
		"proj_kind": "arrow",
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
		"attack_range": 86.0,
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
	# --- Archero Stilinde Yeni Düşman Sınıfları (Bölücü, Uçan, Lazer, Bumerang Tırpan, Buz Bombacısı) ---
	"bone_splitter": {
		"name_key": "hunt.enemy.bone_splitter",
		"category": "melee",
		"behavior": "splitter_melee",
		"split_into": "mini_skeleton",
		"split_count": 2,
		"hp": 195.0,
		"damage": 21.0,
		"move_speed": 168.0,
		"detect_range": 960.0,
		"attack_range": 82.0,
		"windup": 0.44,
		"cooldown": 1.10,
		"radius": 27.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 18,
	},
	"mini_skeleton": {
		"name_key": "hunt.enemy.mini_skeleton",
		"category": "melee",
		"behavior": "raider_chase",
		"hp": 72.0,
		"damage": 13.0,
		"move_speed": 238.0,
		"detect_range": 960.0,
		"attack_range": 72.0,
		"windup": 0.30,
		"cooldown": 0.85,
		"radius": 18.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 6,
	},
	"crypt_wraith": {
		"name_key": "hunt.enemy.crypt_wraith",
		"category": "ranged",
		"behavior": "flying_shooter",
		"flying": true,
		"hp": 140.0,
		"damage": 19.0,
		"move_speed": 152.0,
		"detect_range": 980.0,
		"attack_range": 540.0,
		"preferred_min_dist": 210.0,
		"windup": 0.56,
		"cooldown": 1.85,
		"proj_speed": 365.0,
		"proj_kind": "dark_orb",
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 20,
	},
	"laser_wraith": {
		"name_key": "hunt.enemy.laser_wraith",
		"category": "special",
		"behavior": "laser_beam",
		"flying": true,
		"hp": 170.0,
		"damage": 26.0,
		"move_speed": 116.0,
		"detect_range": 1000.0,
		"attack_range": 740.0,
		"preferred_min_dist": 290.0,
		"windup": 0.88,
		"cooldown": 2.45,
		"radius": 25.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 26,
	},
	"scythe_mage": {
		"name_key": "hunt.enemy.scythe_mage",
		"category": "ranged",
		"behavior": "bouncing_scythe",
		"hp": 150.0,
		"damage": 23.0,
		"move_speed": 112.0,
		"detect_range": 980.0,
		"attack_range": 620.0,
		"preferred_min_dist": 260.0,
		"windup": 0.64,
		"cooldown": 2.15,
		"proj_speed": 380.0,
		"proj_bounces": 2,
		"proj_kind": "scythe",
		"radius": 25.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 22,
	},
	"frost_bomber": {
		"name_key": "hunt.enemy.frost_bomber",
		"category": "special",
		"behavior": "frost_split_bomb",
		"hp": 160.0,
		"damage": 24.0,
		"move_speed": 124.0,
		"detect_range": 980.0,
		"attack_range": 540.0,
		"preferred_min_dist": 240.0,
		"aoe_radius": 108.0,
		"windup": 0.62,
		"bomb_fuse": 1.25,
		"cooldown": 2.55,
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 24,
	},
	# --- Bölümlere Özel 8 Yeni Düşman Sınıfı ---
	"venom_viper": {
		"name_key": "hunt.enemy.venom_viper",
		"category": "ranged",
		"behavior": "poison_fan",
		"hp": 145.0,
		"damage": 20.0,
		"move_speed": 184.0,
		"detect_range": 980.0,
		"attack_range": 520.0,
		"preferred_min_dist": 210.0,
		"windup": 0.54,
		"cooldown": 1.80,
		"proj_speed": 370.0,
		"proj_kind": "poison_bolt",
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 20,
	},
	"plague_spider": {
		"name_key": "hunt.enemy.plague_spider",
		"category": "melee",
		"behavior": "plague_splitter",
		"split_into": "mini_skeleton",
		"split_count": 2,
		"hp": 185.0,
		"damage": 22.0,
		"move_speed": 212.0,
		"detect_range": 980.0,
		"attack_range": 84.0,
		"windup": 0.36,
		"cooldown": 0.96,
		"radius": 25.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 22,
	},
	"crystal_golem": {
		"name_key": "hunt.enemy.crystal_golem",
		"category": "special",
		"behavior": "crystal_slam",
		"hp": 380.0,
		"damage": 30.0,
		"move_speed": 88.0,
		"detect_range": 980.0,
		"attack_range": 380.0,
		"melee_range": 100.0,
		"aoe_radius": 136.0,
		"windup": 0.78,
		"cooldown": 2.10,
		"armor": 0.28,
		"proj_speed": 320.0,
		"radius": 36.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 32,
	},
	"void_bat": {
		"name_key": "hunt.enemy.void_bat",
		"category": "melee",
		"behavior": "void_swoop",
		"flying": true,
		"hp": 135.0,
		"damage": 20.0,
		"move_speed": 228.0,
		"detect_range": 1000.0,
		"attack_range": 420.0,
		"melee_range": 74.0,
		"windup": 0.42,
		"cooldown": 1.35,
		"dash_speed": 580.0,
		"dash_duration": 0.24,
		"proj_speed": 380.0,
		"radius": 23.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 21,
	},
	"crimson_drake": {
		"name_key": "hunt.enemy.crimson_drake",
		"category": "ranged",
		"behavior": "drake_breath",
		"flying": true,
		"hp": 265.0,
		"damage": 27.0,
		"move_speed": 146.0,
		"detect_range": 1020.0,
		"attack_range": 560.0,
		"preferred_min_dist": 230.0,
		"windup": 0.66,
		"cooldown": 2.15,
		"proj_speed": 395.0,
		"proj_kind": "fireball",
		"radius": 30.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 30,
	},
	"frost_wolf": {
		"name_key": "hunt.enemy.frost_wolf",
		"category": "melee",
		"behavior": "frost_pounce",
		"hp": 215.0,
		"damage": 25.0,
		"move_speed": 238.0,
		"detect_range": 1000.0,
		"attack_range": 270.0,
		"melee_range": 76.0,
		"windup": 0.42,
		"cooldown": 1.30,
		"dash_speed": 610.0,
		"dash_duration": 0.25,
		"proj_speed": 370.0,
		"radius": 26.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 24,
	},
	"ice_spider": {
		"name_key": "hunt.enemy.ice_spider",
		"category": "ranged",
		"behavior": "ice_web_shot",
		"hp": 165.0,
		"damage": 22.0,
		"move_speed": 182.0,
		"detect_range": 980.0,
		"attack_range": 540.0,
		"preferred_min_dist": 235.0,
		"windup": 0.56,
		"cooldown": 1.85,
		"proj_speed": 375.0,
		"proj_kind": "ice_shard",
		"radius": 24.0,
		"is_elite": false,
		"is_boss": false,
		"xp_score": 22,
	},
	"void_drake": {
		"name_key": "hunt.enemy.void_drake",
		"category": "special",
		"behavior": "void_spiral",
		"flying": true,
		"hp": 295.0,
		"damage": 28.0,
		"move_speed": 134.0,
		"detect_range": 1040.0,
		"attack_range": 620.0,
		"preferred_min_dist": 250.0,
		"windup": 0.72,
		"cooldown": 2.35,
		"proj_speed": 345.0,
		"proj_kind": "dark_orb",
		"radius": 31.0,
		"is_elite": true,
		"is_boss": false,
		"xp_score": 34,
	},
	# --- 10 Bölüm Sonu Benzersiz Boss'ları ---
	"boss_skeleton_commander": {
		"name_key": "hunt.enemy.boss_skeleton_commander",
		"category": "boss",
		"behavior": "boss_skeleton_commander",
		"hp": 1650.0,
		"damage": 30.0,
		"move_speed": 132.0,
		"detect_range": 1200.0,
		"attack_range": 460.0,
		"melee_range": 96.0,
		"aoe_radius": 165.0,
		"windup": 0.72,
		"cooldown": 1.75,
		"dash_speed": 560.0,
		"dash_duration": 0.30,
		"proj_speed": 350.0,
		"radius": 44.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 180,
	},
	"boss_bone_broodlord": {
		"name_key": "hunt.enemy.boss_bone_broodlord",
		"category": "boss",
		"behavior": "boss_bone_broodlord",
		"hp": 1950.0,
		"damage": 34.0,
		"move_speed": 128.0,
		"detect_range": 1200.0,
		"attack_range": 500.0,
		"melee_range": 96.0,
		"aoe_radius": 170.0,
		"windup": 0.70,
		"cooldown": 1.70,
		"proj_speed": 355.0,
		"radius": 45.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 210,
	},
	"boss_crimson_warchief": {
		"name_key": "hunt.enemy.boss_crimson_warchief",
		"category": "boss",
		"behavior": "boss_crimson_warchief",
		"hp": 2250.0,
		"damage": 38.0,
		"move_speed": 152.0,
		"detect_range": 1200.0,
		"attack_range": 480.0,
		"melee_range": 106.0,
		"aoe_radius": 190.0,
		"windup": 0.66,
		"cooldown": 1.55,
		"dash_speed": 630.0,
		"dash_duration": 0.32,
		"proj_speed": 370.0,
		"radius": 47.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 240,
	},
	"boss_scythe_archmage": {
		"name_key": "hunt.enemy.boss_scythe_archmage",
		"category": "boss",
		"behavior": "boss_scythe_archmage",
		"hp": 2450.0,
		"damage": 40.0,
		"move_speed": 124.0,
		"detect_range": 1200.0,
		"attack_range": 620.0,
		"melee_range": 92.0,
		"aoe_radius": 165.0,
		"windup": 0.72,
		"cooldown": 1.65,
		"proj_speed": 395.0,
		"radius": 45.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 260,
	},
	"boss_iron_bastion": {
		"name_key": "hunt.enemy.boss_iron_bastion",
		"category": "boss",
		"behavior": "boss_iron_bastion",
		"hp": 2850.0,
		"damage": 42.0,
		"move_speed": 126.0,
		"detect_range": 1200.0,
		"attack_range": 450.0,
		"melee_range": 108.0,
		"aoe_radius": 195.0,
		"armor": 0.18,
		"windup": 0.74,
		"cooldown": 1.60,
		"dash_speed": 590.0,
		"dash_duration": 0.32,
		"proj_speed": 370.0,
		"radius": 49.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 290,
	},
	"boss_dread_necromancer": {
		"name_key": "hunt.enemy.boss_dread_necromancer",
		"category": "boss",
		"behavior": "boss_dread_necromancer",
		"hp": 3100.0,
		"damage": 44.0,
		"move_speed": 122.0,
		"detect_range": 1200.0,
		"attack_range": 620.0,
		"melee_range": 94.0,
		"aoe_radius": 175.0,
		"windup": 0.68,
		"cooldown": 1.60,
		"proj_speed": 385.0,
		"radius": 46.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 320,
	},
	"boss_shadow_sovereign": {
		"name_key": "hunt.enemy.boss_shadow_sovereign",
		"category": "boss",
		"behavior": "boss_shadow_sovereign",
		"hp": 3350.0,
		"damage": 47.0,
		"move_speed": 168.0,
		"detect_range": 1200.0,
		"attack_range": 520.0,
		"melee_range": 98.0,
		"aoe_radius": 160.0,
		"windup": 0.60,
		"cooldown": 1.45,
		"dash_speed": 650.0,
		"dash_duration": 0.28,
		"proj_speed": 430.0,
		"radius": 45.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 350,
	},
	"boss_inferno_lord": {
		"name_key": "hunt.enemy.boss_inferno_lord",
		"category": "boss",
		"behavior": "boss_inferno_lord",
		"hp": 3700.0,
		"damage": 50.0,
		"move_speed": 134.0,
		"detect_range": 1200.0,
		"attack_range": 580.0,
		"melee_range": 100.0,
		"aoe_radius": 185.0,
		"zone_dps": 28.0,
		"zone_radius": 112.0,
		"zone_duration": 4.8,
		"windup": 0.66,
		"cooldown": 1.50,
		"proj_speed": 400.0,
		"radius": 47.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 380,
	},
	"boss_frost_knight": {
		"name_key": "hunt.enemy.boss_frost_knight",
		"category": "boss",
		"behavior": "boss_frost_knight",
		"hp": 4100.0,
		"damage": 52.0,
		"move_speed": 144.0,
		"detect_range": 1200.0,
		"attack_range": 540.0,
		"melee_range": 106.0,
		"aoe_radius": 180.0,
		"armor": 0.16,
		"windup": 0.64,
		"cooldown": 1.48,
		"dash_speed": 620.0,
		"dash_duration": 0.30,
		"proj_speed": 405.0,
		"radius": 48.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 420,
	},
	"boss_dark_emperor": {
		"name_key": "hunt.enemy.boss_dark_emperor",
		"category": "boss",
		"behavior": "boss_dark_emperor",
		"hp": 4650.0,
		"damage": 56.0,
		"move_speed": 152.0,
		"detect_range": 1200.0,
		"attack_range": 620.0,
		"melee_range": 110.0,
		"aoe_radius": 200.0,
		"armor": 0.15,
		"windup": 0.62,
		"cooldown": 1.40,
		"dash_speed": 640.0,
		"dash_duration": 0.30,
		"proj_speed": 420.0,
		"radius": 50.0,
		"is_elite": true,
		"is_boss": true,
		"xp_score": 500,
	},
}

const MAP_DEFS := {
	1: {
		"map": 1,
		"name_key": "hunt.map.1.name",
		"theme": "courtyard",
		"floor_a": Color(0.24, 0.21, 0.19),
		"floor_b": Color(0.18, 0.16, 0.15),
		"accent": Color(0.84, 0.64, 0.26),
		"ambient": Color(0.68, 0.65, 0.72),
		"bg_color": Color(0.05, 0.04, 0.06),
		"banner_color": "red",
		"hp_mult": 1.00,
		"dmg_mult": 1.00,
		"speed_mult": 1.00,
		"gem_mult": 1.00,
		"boss_type": "boss_skeleton_commander",
		"pool_basic": ["goblin_raider", "skeleton_warrior", "wolf"],
		"pool_ranged": ["goblin_archer", "skeleton_spearman"],
		"pool_special": ["barbarian_berserker", "armored_knight"],
	},
	2: {
		"map": 2,
		"name_key": "hunt.map.2.name",
		"theme": "crypt",
		"floor_a": Color(0.16, 0.22, 0.19),
		"floor_b": Color(0.12, 0.16, 0.14),
		"accent": Color(0.34, 0.74, 0.48),
		"ambient": Color(0.54, 0.68, 0.62),
		"bg_color": Color(0.03, 0.06, 0.05),
		"banner_color": "green",
		"hp_mult": 1.24,
		"dmg_mult": 1.12,
		"speed_mult": 1.03,
		"gem_mult": 1.20,
		"boss_type": "boss_bone_broodlord",
		"pool_basic": ["bone_splitter", "plague_spider"],
		"pool_ranged": ["venom_viper", "crypt_wraith"],
		"pool_special": ["bomber_goblin", "plague_spider"],
	},
	3: {
		"map": 3,
		"name_key": "hunt.map.3.name",
		"theme": "dungeon",
		"floor_a": Color(0.20, 0.17, 0.26),
		"floor_b": Color(0.14, 0.12, 0.20),
		"accent": Color(0.72, 0.46, 0.92),
		"ambient": Color(0.58, 0.56, 0.74),
		"bg_color": Color(0.04, 0.03, 0.07),
		"banner_color": "blue",
		"hp_mult": 1.50,
		"dmg_mult": 1.25,
		"speed_mult": 1.05,
		"gem_mult": 1.35,
		"boss_type": "boss_crimson_warchief",
		"pool_basic": ["void_bat", "barbarian_berserker"],
		"pool_ranged": ["dark_mage", "crypt_wraith"],
		"pool_special": ["armored_guard", "void_bat"],
	},
	4: {
		"map": 4,
		"name_key": "hunt.map.4.name",
		"theme": "crystal",
		"floor_a": Color(0.15, 0.22, 0.28),
		"floor_b": Color(0.11, 0.16, 0.22),
		"accent": Color(0.32, 0.84, 0.96),
		"ambient": Color(0.55, 0.70, 0.82),
		"bg_color": Color(0.03, 0.05, 0.09),
		"banner_color": "blue",
		"hp_mult": 1.78,
		"dmg_mult": 1.38,
		"speed_mult": 1.07,
		"gem_mult": 1.55,
		"boss_type": "boss_scythe_archmage",
		"pool_basic": ["ice_spider", "bone_splitter"],
		"pool_ranged": ["scythe_mage", "crystal_golem"],
		"pool_special": ["laser_wraith", "crystal_golem"],
	},
	5: {
		"map": 5,
		"name_key": "hunt.map.5.name",
		"theme": "castle",
		"floor_a": Color(0.24, 0.19, 0.17),
		"floor_b": Color(0.18, 0.14, 0.13),
		"accent": Color(0.95, 0.76, 0.30),
		"ambient": Color(0.68, 0.62, 0.58),
		"bg_color": Color(0.05, 0.04, 0.05),
		"banner_color": "yellow",
		"hp_mult": 2.08,
		"dmg_mult": 1.52,
		"speed_mult": 1.10,
		"gem_mult": 1.75,
		"boss_type": "boss_iron_bastion",
		"pool_basic": ["armored_knight", "barbarian_berserker"],
		"pool_ranged": ["scythe_mage", "crystal_golem"],
		"pool_special": ["armored_guard", "troll"],
	},
	6: {
		"map": 6,
		"name_key": "hunt.map.6.name",
		"theme": "bone_cave",
		"floor_a": Color(0.20, 0.21, 0.18),
		"floor_b": Color(0.15, 0.15, 0.13),
		"accent": Color(0.42, 0.92, 0.58),
		"ambient": Color(0.58, 0.66, 0.58),
		"bg_color": Color(0.03, 0.05, 0.04),
		"banner_color": "green",
		"hp_mult": 2.38,
		"dmg_mult": 1.66,
		"speed_mult": 1.12,
		"gem_mult": 1.95,
		"boss_type": "boss_dread_necromancer",
		"pool_basic": ["bone_splitter", "plague_spider"],
		"pool_ranged": ["necromancer", "venom_viper"],
		"pool_special": ["laser_wraith", "plague_spider", "troll"],
	},
	7: {
		"map": 7,
		"name_key": "hunt.map.7.name",
		"theme": "shadow_ruins",
		"floor_a": Color(0.15, 0.12, 0.22),
		"floor_b": Color(0.11, 0.09, 0.17),
		"accent": Color(0.74, 0.44, 1.00),
		"ambient": Color(0.54, 0.48, 0.72),
		"bg_color": Color(0.03, 0.02, 0.06),
		"banner_color": "blue",
		"hp_mult": 2.68,
		"dmg_mult": 1.82,
		"speed_mult": 1.15,
		"gem_mult": 2.15,
		"boss_type": "boss_shadow_sovereign",
		"pool_basic": ["shadow_assassin", "void_bat"],
		"pool_ranged": ["void_drake", "scythe_mage"],
		"pool_special": ["laser_wraith", "void_drake", "shadow_assassin"],
	},
	8: {
		"map": 8,
		"name_key": "hunt.map.8.name",
		"theme": "inferno_bastion",
		"floor_a": Color(0.25, 0.13, 0.13),
		"floor_b": Color(0.18, 0.09, 0.10),
		"accent": Color(1.00, 0.46, 0.22),
		"ambient": Color(0.72, 0.54, 0.50),
		"bg_color": Color(0.07, 0.02, 0.02),
		"banner_color": "red",
		"hp_mult": 3.00,
		"dmg_mult": 1.98,
		"speed_mult": 1.17,
		"gem_mult": 2.35,
		"boss_type": "boss_inferno_lord",
		"pool_basic": ["barbarian_berserker", "crimson_drake"],
		"pool_ranged": ["flame_mage", "crimson_drake"],
		"pool_special": ["bomber_goblin", "troll", "crimson_drake"],
	},
	9: {
		"map": 9,
		"name_key": "hunt.map.9.name",
		"theme": "frozen_peak",
		"floor_a": Color(0.17, 0.24, 0.30),
		"floor_b": Color(0.13, 0.18, 0.24),
		"accent": Color(0.46, 0.90, 1.00),
		"ambient": Color(0.60, 0.72, 0.86),
		"bg_color": Color(0.03, 0.06, 0.10),
		"banner_color": "blue",
		"hp_mult": 3.35,
		"dmg_mult": 2.16,
		"speed_mult": 1.19,
		"gem_mult": 2.55,
		"boss_type": "boss_frost_knight",
		"pool_basic": ["frost_wolf", "ice_spider"],
		"pool_ranged": ["frost_bomber", "ice_spider"],
		"pool_special": ["laser_wraith", "frost_wolf", "frost_bomber"],
	},
	10: {
		"map": 10,
		"name_key": "hunt.map.10.name",
		"theme": "throne_doom",
		"floor_a": Color(0.16, 0.11, 0.17),
		"floor_b": Color(0.11, 0.08, 0.12),
		"accent": Color(0.98, 0.74, 0.26),
		"ambient": Color(0.64, 0.52, 0.66),
		"bg_color": Color(0.04, 0.02, 0.05),
		"banner_color": "red",
		"hp_mult": 3.70,
		"dmg_mult": 2.35,
		"speed_mult": 1.22,
		"gem_mult": 2.80,
		"boss_type": "boss_dark_emperor",
		"pool_basic": ["armored_guard", "crimson_drake", "frost_wolf"],
		"pool_ranged": ["void_drake", "scythe_mage", "necromancer"],
		"pool_special": ["laser_wraith", "shadow_assassin", "crystal_golem", "crimson_drake"],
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
	# Archero Ok Kabiliyetleri (Tek Seferlik Kilitli / Seçildikten Sonra Aynı Oyunda Çıkmaz)
	"double_arrow": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.double_arrow.name", "desc_key": "hunt.skill.double_arrow.desc", "color": Color(0.98, 0.78, 0.32)},
	"triple_arrow": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.triple_arrow.name", "desc_key": "hunt.skill.triple_arrow.desc", "color": Color(1.0, 0.68, 0.28)},
	"multishot": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.multishot.name", "desc_key": "hunt.skill.multishot.desc", "color": Color(1.0, 0.84, 0.26)},
	"side_arrows": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.side_arrows.name", "desc_key": "hunt.skill.side_arrows.desc", "color": Color(0.94, 0.74, 0.42)},
	"rear_arrow": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.rear_arrow.name", "desc_key": "hunt.skill.rear_arrow.desc", "color": Color(0.90, 0.68, 0.36)},
	"piercing_arrow": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.piercing_arrow.name", "desc_key": "hunt.skill.piercing_arrow.desc", "color": Color(0.84, 0.94, 1.0)},
	"bouncing_arrow": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.bouncing_arrow.name", "desc_key": "hunt.skill.bouncing_arrow.desc", "color": Color(0.65, 0.92, 0.98)},
	"ricochet": {"category": "arrow", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.ricochet.name", "desc_key": "hunt.skill.ricochet.desc", "color": Color(0.72, 0.96, 0.86)},
	"extra_projectile": {"category": "arrow", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.extra_projectile.name", "desc_key": "hunt.skill.extra_projectile.desc", "color": Color(0.96, 0.72, 0.46)},
	"slow_projectile": {"category": "defense", "max_level": 1, "icon": "sk_frost", "name_key": "hunt.skill.slow_projectile.name", "desc_key": "hunt.skill.slow_projectile.desc", "color": Color(0.56, 0.84, 1.0)},
	# Elemental & Dokunuş Kabiliyetleri
	"fire_arrow": {"category": "elemental", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.fire_arrow.name", "desc_key": "hunt.skill.fire_arrow.desc", "color": Color(1.0, 0.44, 0.20)},
	"poison_arrow": {"category": "elemental", "max_level": 1, "icon": "sk_poison", "name_key": "hunt.skill.poison_arrow.name", "desc_key": "hunt.skill.poison_arrow.desc", "color": Color(0.46, 0.94, 0.42)},
	"frost_arrow": {"category": "elemental", "max_level": 1, "icon": "sk_frost", "name_key": "hunt.skill.frost_arrow.name", "desc_key": "hunt.skill.frost_arrow.desc", "color": Color(0.58, 0.94, 1.0)},
	"chain_lightning": {"category": "elemental", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.chain_lightning.name", "desc_key": "hunt.skill.chain_lightning.desc", "color": Color(0.58, 0.84, 1.0)},
	"holy_touch": {"category": "elemental", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.holy_touch.name", "desc_key": "hunt.skill.holy_touch.desc", "color": Color(1.0, 0.94, 0.56)},
	"dark_touch": {"category": "elemental", "max_level": 1, "icon": "sk_poison", "name_key": "hunt.skill.dark_touch.name", "desc_key": "hunt.skill.dark_touch.desc", "color": Color(0.76, 0.44, 1.0)},
	"deadly_explosion": {"category": "elemental", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.deadly_explosion.name", "desc_key": "hunt.skill.deadly_explosion.desc", "color": Color(1.0, 0.52, 0.24)},
	"death_nova": {"category": "elemental", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.death_nova.name", "desc_key": "hunt.skill.death_nova.desc", "color": Color(1.0, 0.36, 0.58)},
	# Yörünge Çemberleri (Orbiting Circles)
	"fire_circle": {"category": "circle", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.fire_circle.name", "desc_key": "hunt.skill.fire_circle.desc", "color": Color(1.0, 0.46, 0.18)},
	"ice_circle": {"category": "circle", "max_level": 1, "icon": "sk_frost", "name_key": "hunt.skill.ice_circle.name", "desc_key": "hunt.skill.ice_circle.desc", "color": Color(0.48, 0.92, 1.0)},
	"bolt_circle": {"category": "circle", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.bolt_circle.name", "desc_key": "hunt.skill.bolt_circle.desc", "color": Color(0.56, 0.80, 1.0)},
	"poison_circle": {"category": "circle", "max_level": 1, "icon": "sk_poison", "name_key": "hunt.skill.poison_circle.name", "desc_key": "hunt.skill.poison_circle.desc", "color": Color(0.42, 0.92, 0.44)},
	"obsidian_circle": {"category": "circle", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.obsidian_circle.name", "desc_key": "hunt.skill.obsidian_circle.desc", "color": Color(0.72, 0.46, 0.96)},
	# Uçan Kılıçlar (Flying Swords)
	"blaze_sword": {"category": "swords", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.blaze_sword.name", "desc_key": "hunt.skill.blaze_sword.desc", "color": Color(1.0, 0.48, 0.24)},
	"frost_sword": {"category": "swords", "max_level": 1, "icon": "sk_frost", "name_key": "hunt.skill.frost_sword.name", "desc_key": "hunt.skill.frost_sword.desc", "color": Color(0.54, 0.92, 1.0)},
	"bolt_sword": {"category": "swords", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.bolt_sword.name", "desc_key": "hunt.skill.bolt_sword.desc", "color": Color(0.62, 0.86, 1.0)},
	"venom_sword": {"category": "swords", "max_level": 1, "icon": "sk_poison", "name_key": "hunt.skill.venom_sword.name", "desc_key": "hunt.skill.venom_sword.desc", "color": Color(0.46, 0.92, 0.48)},
	# Gök Darbeleri, Meteor & Yıldızlar (Strikes, Meteors, Stars)
	"blaze_strike": {"category": "strike", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.blaze_strike.name", "desc_key": "hunt.skill.blaze_strike.desc", "color": Color(1.0, 0.42, 0.18)},
	"frost_strike": {"category": "strike", "max_level": 1, "icon": "sk_frost", "name_key": "hunt.skill.frost_strike.name", "desc_key": "hunt.skill.frost_strike.desc", "color": Color(0.50, 0.90, 1.0)},
	"bolt_strike": {"category": "strike", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.bolt_strike.name", "desc_key": "hunt.skill.bolt_strike.desc", "color": Color(0.60, 0.84, 1.0)},
	"venom_strike": {"category": "strike", "max_level": 1, "icon": "sk_poison", "name_key": "hunt.skill.venom_strike.name", "desc_key": "hunt.skill.venom_strike.desc", "color": Color(0.44, 0.90, 0.44)},
	"meteor_shower": {"category": "strike", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.meteor_shower.name", "desc_key": "hunt.skill.meteor_shower.desc", "color": Color(1.0, 0.56, 0.16)},
	"star_fall": {"category": "strike", "max_level": 1, "icon": "sk_lightning", "name_key": "hunt.skill.star_fall.name", "desc_key": "hunt.skill.star_fall.desc", "color": Color(0.96, 0.88, 0.46)},
	# Güçlendirme & Saldırı Artışları (Sınırlı Seviye)
	"power_shot": {"category": "attack", "max_level": 3, "icon": "sk_fire", "name_key": "hunt.skill.power_shot.name", "desc_key": "hunt.skill.power_shot.desc", "color": Color(0.98, 0.42, 0.36)},
	"rapid_shot": {"category": "attack", "max_level": 3, "icon": "sk_multishot", "name_key": "hunt.skill.rapid_shot.name", "desc_key": "hunt.skill.rapid_shot.desc", "color": Color(0.98, 0.88, 0.42)},
	"crit_strike": {"category": "attack", "max_level": 3, "icon": "sk_fire", "name_key": "hunt.skill.crit_strike.name", "desc_key": "hunt.skill.crit_strike.desc", "color": Color(1.0, 0.34, 0.44)},
	"rage": {"category": "special", "max_level": 1, "icon": "sk_fire", "name_key": "hunt.skill.rage.name", "desc_key": "hunt.skill.rage.desc", "color": Color(1.0, 0.28, 0.28)},
	"headshot": {"category": "special", "max_level": 1, "icon": "sk_multishot", "name_key": "hunt.skill.headshot.name", "desc_key": "hunt.skill.headshot.desc", "color": Color(1.0, 0.24, 0.42)},
	"giant": {"category": "special", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.giant.name", "desc_key": "hunt.skill.giant.desc", "color": Color(0.98, 0.62, 0.26)},
	"dwarf": {"category": "special", "max_level": 1, "icon": "sk_boots", "name_key": "hunt.skill.dwarf.name", "desc_key": "hunt.skill.dwarf.desc", "color": Color(0.56, 0.96, 0.84)},
	# Savunma & Hayatta Kalma
	"strong_armor": {"category": "defense", "max_level": 3, "icon": "sk_shield", "name_key": "hunt.skill.strong_armor.name", "desc_key": "hunt.skill.strong_armor.desc", "color": Color(0.62, 0.76, 0.94)},
	"max_hp_up": {"category": "defense", "max_level": 3, "icon": "sk_heart", "name_key": "hunt.skill.max_hp_up.name", "desc_key": "hunt.skill.max_hp_up.desc", "color": Color(0.38, 0.92, 0.56)},
	"hp_regen": {"category": "defense", "max_level": 3, "icon": "sk_heart", "name_key": "hunt.skill.hp_regen.name", "desc_key": "hunt.skill.hp_regen.desc", "color": Color(0.44, 0.98, 0.68)},
	"bloodthirst": {"category": "defense", "max_level": 1, "icon": "sk_heart", "name_key": "hunt.skill.bloodthirst.name", "desc_key": "hunt.skill.bloodthirst.desc", "color": Color(0.96, 0.30, 0.44)},
	"protective_shield": {"category": "defense", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.protective_shield.name", "desc_key": "hunt.skill.protective_shield.desc", "color": Color(0.48, 0.82, 1.0)},
	"invincibility_star": {"category": "defense", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.invincibility_star.name", "desc_key": "hunt.skill.invincibility_star.desc", "color": Color(1.0, 0.94, 0.42)},
	"damage_reduction": {"category": "defense", "max_level": 3, "icon": "sk_shield", "name_key": "hunt.skill.damage_reduction.name", "desc_key": "hunt.skill.damage_reduction.desc", "color": Color(0.76, 0.84, 0.96)},
	"extra_life": {"category": "defense", "max_level": 1, "icon": "sk_heart", "name_key": "hunt.skill.extra_life.name", "desc_key": "hunt.skill.extra_life.desc", "color": Color(0.48, 1.0, 0.72)},
	# Hareket & Refakatçi
	"swift_step": {"category": "movement", "max_level": 3, "icon": "sk_boots", "name_key": "hunt.skill.swift_step.name", "desc_key": "hunt.skill.swift_step.desc", "color": Color(0.54, 0.95, 0.92)},
	"agile_lord": {"category": "movement", "max_level": 2, "icon": "sk_boots", "name_key": "hunt.skill.agile_lord.name", "desc_key": "hunt.skill.agile_lord.desc", "color": Color(0.64, 0.88, 1.0)},
	"phantom_step": {"category": "movement", "max_level": 1, "icon": "sk_boots", "name_key": "hunt.skill.phantom_step.name", "desc_key": "hunt.skill.phantom_step.desc", "color": Color(0.78, 0.66, 1.0)},
	"holy_aura": {"category": "special", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.holy_aura.name", "desc_key": "hunt.skill.holy_aura.desc", "color": Color(1.0, 0.90, 0.44)},
	"spirit_summon": {"category": "special", "max_level": 2, "icon": "sk_lightning", "name_key": "hunt.skill.spirit_summon.name", "desc_key": "hunt.skill.spirit_summon.desc", "color": Color(0.84, 0.68, 1.0)},
	"wingman": {"category": "defense", "max_level": 1, "icon": "sk_shield", "name_key": "hunt.skill.wingman.name", "desc_key": "hunt.skill.wingman.desc", "color": Color(0.68, 0.88, 1.0)},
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


static func get_map_def(map_index: int) -> Dictionary:
	var idx := clampi(map_index, 1, TOTAL_MAPS)
	return (MAP_DEFS.get(idx, MAP_DEFS[1]) as Dictionary)


static func _make_obs(rect: Rect2, kind: String) -> Dictionary:
	var is_hazard := kind == "spike_trap"
	var blocks_walk := not is_hazard
	var blocks_proj := (kind != "barrier" and kind != "pit" and not is_hazard)
	return {
		"rect": rect,
		"kind": kind,
		"blocks_walk": blocks_walk,
		"blocks_proj": blocks_proj,
		"is_hazard": is_hazard,
	}


static func _obstacle_layout_for(map_index: int, room_index: int) -> Array[Dictionary]:
	# Archero tarzı 10 farklı engel/tuzak şablonu (Katı sütun/sandık/fıçı + ok geçiren alçak siper/hendek + dikenli tuzaklar)
	var preset := ((map_index - 1) * 3 + (room_index - 1)) % 10
	if room_index == TOTAL_ROOMS:
		# Oda 5 (Boss Arenası): kenarlarda siper sütunları ve fıçılar, merkez boss savaşı için açık alan
		var boss_obs: Array[Dictionary] = [
			_make_obs(Rect2(148, 410, 86, 86), "pillar"),
			_make_obs(Rect2(686, 410, 86, 86), "pillar"),
			_make_obs(Rect2(148, 800, 86, 86), "pillar"),
			_make_obs(Rect2(686, 800, 86, 86), "pillar"),
			_make_obs(Rect2(118, 600, 74, 74), "barrels"),
			_make_obs(Rect2(728, 600, 74, 74), "crates"),
		]
		if map_index >= 3:
			boss_obs.append(_make_obs(Rect2(415, 625, 90, 90), "spike_trap"))
		return boss_obs

	match preset:
		0:
			return [
				_make_obs(Rect2(195, 455, 90, 90), "pillar"),
				_make_obs(Rect2(635, 455, 90, 90), "pillar"),
				_make_obs(Rect2(140, 760, 82, 82), "crates"),
				_make_obs(Rect2(698, 760, 82, 82), "barrels"),
			]
		1:
			return [
				_make_obs(Rect2(180, 390, 88, 88), "pillar"),
				_make_obs(Rect2(652, 390, 88, 88), "pillar"),
				_make_obs(Rect2(416, 610, 88, 88), "crates"),
				_make_obs(Rect2(240, 790, 120, 62), "barrier"),
				_make_obs(Rect2(560, 790, 120, 62), "barrier"),
			]
		2:
			return [
				_make_obs(Rect2(235, 380, 92, 92), "pillar"),
				_make_obs(Rect2(593, 380, 92, 92), "pillar"),
				_make_obs(Rect2(235, 740, 92, 92), "barrels"),
				_make_obs(Rect2(593, 740, 92, 92), "crates"),
				_make_obs(Rect2(415, 555, 90, 90), "spike_trap"),
			]
		3:
			return [
				_make_obs(Rect2(150, 520, 130, 66), "rubble"),
				_make_obs(Rect2(640, 520, 130, 66), "rubble"),
				_make_obs(Rect2(395, 410, 130, 64), "pit"),
				_make_obs(Rect2(415, 735, 90, 90), "pillar"),
			]
		4:
			return [
				_make_obs(Rect2(170, 360, 86, 86), "crates"),
				_make_obs(Rect2(664, 360, 86, 86), "crates"),
				_make_obs(Rect2(395, 580, 130, 66), "barrier"),
				_make_obs(Rect2(205, 760, 90, 90), "spike_trap"),
				_make_obs(Rect2(625, 760, 90, 90), "spike_trap"),
			]
		5:
			return [
				_make_obs(Rect2(265, 450, 92, 92), "pillar"),
				_make_obs(Rect2(563, 450, 92, 92), "pillar"),
				_make_obs(Rect2(125, 620, 86, 86), "barrels"),
				_make_obs(Rect2(709, 620, 86, 86), "barrels"),
				_make_obs(Rect2(415, 780, 90, 90), "crates"),
			]
		6:
			return [
				_make_obs(Rect2(150, 405, 130, 64), "pit"),
				_make_obs(Rect2(640, 405, 130, 64), "pit"),
				_make_obs(Rect2(415, 535, 90, 90), "pillar"),
				_make_obs(Rect2(220, 745, 90, 90), "spike_trap"),
				_make_obs(Rect2(610, 745, 90, 90), "spike_trap"),
			]
		7:
			return [
				_make_obs(Rect2(185, 355, 88, 88), "pillar"),
				_make_obs(Rect2(647, 355, 88, 88), "pillar"),
				_make_obs(Rect2(395, 540, 130, 64), "rubble"),
				_make_obs(Rect2(185, 770, 88, 88), "barrels"),
				_make_obs(Rect2(647, 770, 88, 88), "crates"),
			]
		8:
			return [
				_make_obs(Rect2(130, 495, 86, 86), "barrels"),
				_make_obs(Rect2(704, 495, 86, 86), "barrels"),
				_make_obs(Rect2(315, 415, 90, 90), "spike_trap"),
				_make_obs(Rect2(515, 415, 90, 90), "spike_trap"),
				_make_obs(Rect2(395, 700, 130, 64), "barrier"),
			]
		_:
			return [
				_make_obs(Rect2(205, 420, 90, 90), "pillar"),
				_make_obs(Rect2(625, 420, 90, 90), "pillar"),
				_make_obs(Rect2(140, 725, 120, 64), "pit"),
				_make_obs(Rect2(660, 725, 120, 64), "pit"),
				_make_obs(Rect2(415, 575, 90, 90), "spike_trap"),
			]


static func build_room_layout(map_index: int, room_index: int) -> Dictionary:
	var m_idx := clampi(map_index, 1, TOTAL_MAPS)
	var r_idx := clampi(room_index, 1, TOTAL_ROOMS)
	var mdef := get_map_def(m_idx)
	var obstacles: Array[Dictionary] = _obstacle_layout_for(m_idx, r_idx)
	var pillars: Array = []
	for ob in obstacles:
		if bool(ob.get("blocks_walk", true)):
			pillars.append(ob["rect"])

	var basic: Array = mdef.get("pool_basic", ["goblin_raider"]) as Array
	var ranged: Array = mdef.get("pool_ranged", ["goblin_archer"]) as Array
	var special: Array = mdef.get("pool_special", ["barbarian_berserker"]) as Array
	var boss_type := str(mdef.get("boss_type", "boss_skeleton_commander"))

	var spawn_xs_5 := [175.0, 320.0, 460.0, 600.0, 745.0]
	var waves: Array = []
	var wave_count := 3
	for wi in range(wave_count):
		var w_list: Array = []
		if r_idx == TOTAL_ROOMS and wi == wave_count - 1:
			# Bölüm Sonu Boss Dalgası!
			w_list.append({"type": boss_type, "pos": Vector2(460.0, 240.0)})
			var esc_a := str(basic[(m_idx + 0) % basic.size()])
			var esc_b := str(ranged[(m_idx + 1) % ranged.size()])
			w_list.append({"type": esc_a, "pos": Vector2(210.0, 290.0)})
			w_list.append({"type": esc_b, "pos": Vector2(710.0, 290.0)})
		else:
			var count := mini(7, 4 + int((r_idx + wi) / 2) + (1 if m_idx >= 5 and wi >= 1 else 0))
			for ei in range(count):
				var etype := ""
				if ei == count - 1 and (wi >= 1 or r_idx >= 3 or m_idx >= 4):
					etype = str(special[(m_idx + r_idx + wi + ei) % special.size()])
				elif ei % 3 == 2:
					etype = str(ranged[(m_idx + r_idx + wi + ei) % ranged.size()])
				else:
					etype = str(basic[(m_idx + r_idx + wi + ei) % basic.size()])
				var sx: float = float(spawn_xs_5[ei % spawn_xs_5.size()])
				if ei >= spawn_xs_5.size():
					sx += -55.0 if ei % 2 == 0 else 55.0
				sx = clampf(sx, 120.0, ARENA_WIDTH - 120.0)
				var sy: float = 155.0 + float((ei % 3)) * 62.0 + float(wi % 2) * 24.0
				w_list.append({"type": etype, "pos": Vector2(sx, sy)})
		waves.append(w_list)

	return {
		"map_index": m_idx,
		"room": r_idx,
		"name_key": "hunt.room.%d.name" % r_idx,
		"map_name_key": str(mdef.get("name_key", "hunt.map.1.name")),
		"theme": str(mdef.get("theme", "courtyard")),
		"floor_a": mdef.get("floor_a", Color(0.20, 0.18, 0.16)),
		"floor_b": mdef.get("floor_b", Color(0.15, 0.13, 0.12)),
		"accent": mdef.get("accent", Color(0.84, 0.64, 0.26)),
		"ambient": mdef.get("ambient", Color(0.66, 0.64, 0.70)),
		"bg_color": mdef.get("bg_color", Color(0.04, 0.035, 0.06)),
		"banner_color": str(mdef.get("banner_color", "red")),
		"hp_mult": float(mdef.get("hp_mult", 1.0)),
		"dmg_mult": float(mdef.get("dmg_mult", 1.0)),
		"speed_mult": float(mdef.get("speed_mult", 1.0)),
		"gem_mult": float(mdef.get("gem_mult", 1.0)),
		"boss_type": boss_type,
		"obstacles": obstacles,
		"pillars": pillars,
		"waves": waves,
	}


static func roll_room_gems(room_num: int, rng: RandomNumberGenerator, map_index: int = 1) -> int:
	var cfg: Dictionary = ROOM_REWARD_DEFS.get(clampi(room_num, 1, TOTAL_ROOMS), {"guaranteed": 2, "extra_min": 0, "extra_max": 1})
	var guar := int(cfg.get("guaranteed", 2))
	var emin := int(cfg.get("extra_min", 0))
	var emax := int(cfg.get("extra_max", 0))
	var extra := rng.randi_range(emin, emax) if emax > emin else emin
	var raw := guar + extra
	var m_mult := float(get_map_def(map_index).get("gem_mult", 1.0))
	return maxi(raw, int(round(float(raw) * m_mult)))


static func roll_enemy_gem_drop(enemy_type: String, rng: RandomNumberGenerator) -> int:
	var edef: Dictionary = ENEMY_DEFS.get(enemy_type, {})
	if bool(edef.get("is_boss", false)):
		var bcfg: Dictionary = ENEMY_GEM_DROP["boss"] as Dictionary
		return rng.randi_range(int(bcfg.get("min", 1)), int(bcfg.get("max", 2)))
	if bool(edef.get("is_elite", false)):
		var ecfg: Dictionary = ENEMY_GEM_DROP["elite"] as Dictionary
		return int(ecfg.get("min", 1)) if rng.randf() < float(ecfg.get("chance", 0.25)) else 0
	var ncfg: Dictionary = ENEMY_GEM_DROP["normal"] as Dictionary
	return int(ncfg.get("min", 1)) if rng.randf() < float(ncfg.get("chance", 0.05)) else 0


static func max_possible_gems_for_rooms(rooms_cleared: int, extra_safety: int = 30, map_index: int = 1) -> int:
	var r := clampi(rooms_cleared, 0, TOTAL_ROOMS)
	var m_mult := float(get_map_def(map_index).get("gem_mult", 1.0))
	var total := 0
	for i in range(1, r + 1):
		var cfg: Dictionary = ROOM_REWARD_DEFS.get(i, {})
		var rmax := int(cfg.get("guaranteed", 2)) + int(cfg.get("extra_max", 2))
		total += maxi(rmax, int(ceil(float(rmax) * m_mult)))
	return total + extra_safety


static func calculate_claim_award(outcome: String, pending_gems: int, rooms_cleared: int, map_index: int = 1) -> int:
	var capped := clampi(pending_gems, 0, max_possible_gems_for_rooms(rooms_cleared, 30, map_index))
	if outcome == "victory" or outcome == "early_exit":
		return capped
	if outcome == "death":
		return int(floor(float(capped) * 0.5))
	return 0


static func roll_skill_choices(current_skills: Dictionary, rng: RandomNumberGenerator, count: int = 3) -> Array[Dictionary]:
	# Aynı oynanışta alınmış tek-kilit (max_level=1) veya maksimum seviyeye ulaşmış yetenekler bir daha gelmez;
	# öncelik henüz hiç alınmamış (cur_lvl == 0) yeni kabiliyetlere ve farklı kategorilere verilir.
	var fresh_pool: Array[String] = []
	var upgrade_pool: Array[String] = []
	for sid_raw in SKILL_DEFS.keys():
		var sid := str(sid_raw)
		var sdef: Dictionary = SKILL_DEFS[sid]
		var cur_lvl := int(current_skills.get(sid, 0))
		var max_lvl := int(sdef.get("max_level", 1))
		if cur_lvl >= max_lvl:
			continue
		if cur_lvl <= 0:
			fresh_pool.append(sid)
		else:
			upgrade_pool.append(sid)
	if fresh_pool.is_empty() and upgrade_pool.is_empty():
		return []
	for arr_idx in range(2):
		var arr: Array[String] = fresh_pool if arr_idx == 0 else upgrade_pool
		for i in range(arr.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: String = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
	var combined: Array[String] = []
	combined.append_array(fresh_pool)
	combined.append_array(upgrade_pool)

	var chosen_ids: Array[String] = []
	var used_cats := {}
	# Önce farklı kategorilerden çeşitlilik seç (hep aynı kartlar çıkmasın)
	for sid in combined:
		if chosen_ids.size() >= count:
			break
		var cat := str((SKILL_DEFS[sid] as Dictionary).get("category", "attack"))
		if not used_cats.has(cat):
			used_cats[cat] = true
			chosen_ids.append(sid)
	# Gerekirse kalan slotları doldur
	for sid in combined:
		if chosen_ids.size() >= count:
			break
		if not chosen_ids.has(sid):
			chosen_ids.append(sid)

	var picked: Array[Dictionary] = []
	for sid in chosen_ids:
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
			"max_level": int(sdef.get("max_level", 1)),
		})
	return picked
