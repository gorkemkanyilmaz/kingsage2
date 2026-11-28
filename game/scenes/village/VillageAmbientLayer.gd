extends Node2D
## VillageAmbientLayer — Tek statik 1080×1920 köy peyzajı üzerinde sıfır stutter,
## eklemli (30 FPS akıcı) GPU dostu 2D yaşayan köy animasyon katmanı.
##
## Build 46 güncellemeleri:
##   • Yel değirmeni ve Oduncu / Kuyumcu baca dumanları akıcı korundu
##   • Maden vagonları büyütülüp 3 açılı yumuşak çapraz geçiş (UL -> Turn -> UR) ile
##     virajı atlamadan döner ve tünel kemeri arkasından tünele girer
##   • Kışla avlusunda yürüyen askerler kaldırıldı; birbirine dönük 3v3 toplam 6 adet
##     kılıç talimi yapan eklemli asker eklendi (pürüzsüz kol/gövde eğrileri)
##   • Katır çiftliğinde otlaktaki yerlerinde dönmeden, doğal eklemli boyun ve kuyrukla
##     otlayan/bekleyen köy renklerine uyumlu 3 at eklendi

const TexWindmillBlades := preload("res://assets/sprites/village/windmill_blades.png")
const TexSmokePuff := preload("res://assets/sprites/village/smoke_puff.png")
const TexWaterGlint := preload("res://assets/sprites/village/water_glint.png")
const TexMineCartUL := preload("res://assets/sprites/village/mine_cart_ul.png")
const TexMineCartTurn := preload("res://assets/sprites/village/mine_cart_turn.png")
const TexMineCartUR := preload("res://assets/sprites/village/mine_cart_ur.png")
const TexMineTunnelArch := preload("res://assets/sprites/village/mine_tunnel_arch.png")
const TexSoldierMailBody := preload("res://assets/sprites/village/soldier_mail_body.png")
const TexSoldierMailArm := preload("res://assets/sprites/village/soldier_mail_arm.png")
const TexSoldierTanBody := preload("res://assets/sprites/village/soldier_tan_body.png")
const TexSoldierTanArm := preload("res://assets/sprites/village/soldier_tan_arm.png")
const TexHorseBody := preload("res://assets/sprites/village/horse_body.png")
const TexHorseNeck := preload("res://assets/sprites/village/horse_neck_head.png")
const TexHorseTail := preload("res://assets/sprites/village/horse_tail.png")
const TexUnitShadow := preload("res://assets/sprites/village/unit_shadow.png")
const TexMonumentOccluder := preload("res://assets/sprites/village/monument_statue_occluder.png")
const TexWoodcutterLegs := preload("res://assets/sprites/village/woodcutter_legs.png")
const TexWoodcutterTorso := preload("res://assets/sprites/village/woodcutter_torso.png")
const TexWoodcutterAxeArm := preload("res://assets/sprites/village/woodcutter_axe_arm.png")
const TexWoodChip := preload("res://assets/sprites/village/wood_chip.png")
const TexVillagerM1Torso := preload("res://assets/sprites/village/villager_m1_torso.png")
const TexVillagerM1Leg := preload("res://assets/sprites/village/villager_m1_leg.png")
const TexVillagerM1Arm := preload("res://assets/sprites/village/villager_m1_arm.png")
const TexVillagerPorterTorso := preload("res://assets/sprites/village/villager_porter_torso.png")
const TexVillagerPorterLeg := preload("res://assets/sprites/village/villager_porter_leg.png")
const TexVillagerPorterArm := preload("res://assets/sprites/village/villager_porter_arm.png")
const TexVillagerFRedTorso := preload("res://assets/sprites/village/villager_f_red_torso.png")
const TexVillagerFRedLeg := preload("res://assets/sprites/village/villager_f_red_leg.png")
const TexVillagerFRedArm := preload("res://assets/sprites/village/villager_f_red_arm.png")
const TexVillagerFBlueTorso := preload("res://assets/sprites/village/villager_f_blue_torso.png")
const TexVillagerFBlueLeg := preload("res://assets/sprites/village/villager_f_blue_leg.png")
const TexVillagerFBlueArm := preload("res://assets/sprites/village/villager_f_blue_arm.png")

## Yel değirmeni mil merkezi (1080×1920 yerel köy koordinatları)
const WINDMILL_HUB_POS := Vector2(213.0, 472.0)
const WINDMILL_SHADOW_OFFSET := Vector2(5.0, 9.0)
const WINDMILL_BLADE_SCALE := Vector2(1.0, 0.92)
const WINDMILL_RAD_PER_SEC: float = 0.52

## Baca ağız koordinatları (1080×1920 yerel koordinatlar)
const LUMBER_CHIMNEY_POS := Vector2(275.0, 732.0)
const BLACKSMITH_CHIMNEY_POS := Vector2(965.0, 988.0)

## Maden rayı yolu ve tünel kemeri (1080×1920 yerel koordinatlar)
const MINE_TUNNEL_ARCH_POS := Vector2(1002.0, 670.0)
const MINE_CART_WAYPOINTS := [
	Vector2(1094.0, 888.0),
	Vector2(1048.0, 865.0),
	Vector2(1002.0, 839.0),
	Vector2(962.0, 807.0),
	Vector2(939.0, 770.0),
	Vector2(952.0, 738.0),
	Vector2(982.0, 706.0),
	Vector2(999.0, 686.0),
	Vector2(1022.0, 663.0),
]
const MINE_CART_PERIOD: float = 14.0

## Kışla avlusu: 3v3 birbirine bakan 6 kılıç talimi askeri
## Sol-alt 3'lü (zırhlı muhafızlar, sağ-yukarı bakar), sağ-üst 3'lü (deri talimciler, sol-aşağı bakar)
const SPARRING_SPECS := [
	{"pos": Vector2(318.0, 1344.0), "dir": 1.0, "type": "mail", "phase": 0.00},
	{"pos": Vector2(356.0, 1362.0), "dir": 1.0, "type": "mail", "phase": 0.34},
	{"pos": Vector2(394.0, 1378.0), "dir": 1.0, "type": "mail", "phase": 0.68},
	{"pos": Vector2(378.0, 1298.0), "dir": -1.0, "type": "tan", "phase": 0.50},
	{"pos": Vector2(416.0, 1316.0), "dir": -1.0, "type": "tan", "phase": 0.84},
	{"pos": Vector2(454.0, 1334.0), "dir": -1.0, "type": "tan", "phase": 0.18},
]
const SPARRING_PERIOD: float = 3.0

## Katır çiftliği otlağındaki 3 sabit konumlu eklemli at (kesinlikle ters dönme/atlama yok)
const HORSE_SPECS := [
	{"pos": Vector2(756.0, 1326.0), "dir": 1.0, "period": 10.0, "phase": 0.05},
	{"pos": Vector2(842.0, 1368.0), "dir": -1.0, "period": 11.5, "phase": 0.42},
	{"pos": Vector2(912.0, 1344.0), "dir": -1.0, "period": 9.5, "phase": 0.72},
]

## Çeşme & nehir su parıltısı noktaları (1080×1920 yerel koordinatlar)
const WATER_GLINT_SPECS := [
	{"pos": Vector2(562.0, 1108.0), "scale": Vector2(0.55, 0.45), "phase": 0.0, "speed": 1.6},
	{"pos": Vector2(165.0, 1664.0), "scale": Vector2(1.35, 0.85), "phase": 1.7, "speed": 1.15},
	{"pos": Vector2(676.0, 1842.0), "scale": Vector2(1.50, 0.90), "phase": 3.4, "speed": 1.05},
]

## Oduncu Kampı balta vuran oduncu (1080×1920 yerel koordinatlar)
const WOODCUTTER_POS := Vector2(196.0, 935.0)
const WOODCUTTER_PERIOD: float = 2.15
const MONUMENT_OCCLUDER_POS := Vector2(591.0, 1042.0)

## Anıt çevresi + Market & Depo giriş-çıkışlı 6 köylü yürüyüş rotası
## Her rota kapalı halkadır; dwell_u noktasında Market veya Depo kapısında içeri girip çıkma duraklaması yapılır.
const VILLAGER_SPECS := [
	{
		"kind": "m1", "tint": Color(1.0, 1.0, 1.0, 1.0), "period": 34.0, "phase": 0.06,
		"waypoints": [
			Vector2(545.0, 1022.0), Vector2(604.0, 1018.0), Vector2(636.0, 998.0),
			Vector2(648.0, 976.0), Vector2(638.0, 1004.0), Vector2(656.0, 1054.0),
			Vector2(656.0, 1138.0), Vector2(592.0, 1172.0), Vector2(516.0, 1144.0),
			Vector2(502.0, 1072.0),
		],
		"door_wp_idx": 3, "door_pause": 0.08,
	},
	{
		"kind": "porter", "tint": Color(1.0, 1.0, 1.0, 1.0), "period": 38.0, "phase": 0.28,
		"waypoints": [
			Vector2(474.0, 1026.0), Vector2(506.0, 1038.0), Vector2(552.0, 1024.0),
			Vector2(624.0, 1020.0), Vector2(666.0, 1012.0), Vector2(686.0, 1002.0),
			Vector2(666.0, 1024.0), Vector2(648.0, 1046.0), Vector2(558.0, 1044.0),
			Vector2(504.0, 1040.0),
		],
		"door_wp_idx": 0, "door_pause": 0.09,
		"door2_wp_idx": 5, "door2_pause": 0.07,
	},
	{
		"kind": "f_red", "tint": Color(1.0, 1.0, 1.0, 1.0), "period": 30.0, "phase": 0.45,
		"waypoints": [
			Vector2(592.0, 1022.0), Vector2(654.0, 1034.0), Vector2(684.0, 1088.0),
			Vector2(666.0, 1146.0), Vector2(604.0, 1172.0), Vector2(534.0, 1160.0),
			Vector2(496.0, 1110.0), Vector2(506.0, 1052.0), Vector2(546.0, 1024.0),
		],
		"door_wp_idx": -1, "door_pause": 0.0,
	},
	{
		"kind": "f_blue", "tint": Color(1.0, 1.0, 1.0, 1.0), "period": 40.0, "phase": 0.63,
		"waypoints": [
			Vector2(394.0, 1064.0), Vector2(426.0, 1082.0), Vector2(492.0, 1134.0),
			Vector2(564.0, 1178.0), Vector2(652.0, 1152.0), Vector2(692.0, 1084.0),
			Vector2(674.0, 1022.0), Vector2(686.0, 1002.0), Vector2(662.0, 1028.0),
			Vector2(608.0, 1030.0), Vector2(520.0, 1038.0), Vector2(456.0, 1074.0),
		],
		"door_wp_idx": 0, "door_pause": 0.08,
		"door2_wp_idx": 7, "door2_pause": 0.07,
	},
	{
		"kind": "m1", "tint": Color(0.95, 0.80, 0.78, 1.0), "period": 36.0, "phase": 0.81,
		"waypoints": [
			Vector2(474.0, 1026.0), Vector2(504.0, 1050.0), Vector2(502.0, 1126.0),
			Vector2(546.0, 1196.0), Vector2(598.0, 1204.0), Vector2(666.0, 1148.0),
			Vector2(702.0, 1084.0), Vector2(662.0, 1036.0), Vector2(582.0, 1024.0),
			Vector2(512.0, 1034.0),
		],
		"door_wp_idx": 0, "door_pause": 0.08,
	},
	{
		"kind": "porter", "tint": Color(0.84, 0.96, 0.82, 1.0), "period": 32.0, "phase": 0.92,
		"waypoints": [
			Vector2(648.0, 976.0), Vector2(632.0, 1004.0), Vector2(566.0, 1020.0),
			Vector2(510.0, 1054.0), Vector2(504.0, 1124.0), Vector2(560.0, 1168.0),
			Vector2(636.0, 1158.0), Vector2(678.0, 1102.0), Vector2(668.0, 1034.0),
		],
		"door_wp_idx": 0, "door_pause": 0.07,
	},
]

var _windmill_angle: float = 0.65
var _windmill_shadow: Sprite2D = null
var _windmill_blades: Sprite2D = null
var _ambient_paused: bool = false
var _elapsed_time: float = 0.0
var _last_ticks_usec: int = 0

## Düz tiplenmiş duman dizileri (sıfır kare-içi sözlük ayırması)
var _smoke_nodes: Array[Sprite2D] = []
var _smoke_origins: PackedVector2Array = PackedVector2Array()
var _smoke_ages: PackedFloat32Array = PackedFloat32Array()
var _smoke_lives: PackedFloat32Array = PackedFloat32Array()
var _smoke_rises: PackedFloat32Array = PackedFloat32Array()
var _smoke_scales: PackedFloat32Array = PackedFloat32Array()
var _smoke_alphas: PackedFloat32Array = PackedFloat32Array()
var _smoke_drifts: PackedFloat32Array = PackedFloat32Array()
var _smoke_phases: PackedFloat32Array = PackedFloat32Array()
var _smoke_colors: Array[Color] = []

## Su parıltısı düz dizileri
var _glint_nodes: Array[Sprite2D] = []
var _glint_bases: PackedVector2Array = PackedVector2Array()
var _glint_phases: PackedFloat32Array = PackedFloat32Array()
var _glint_speeds: PackedFloat32Array = PackedFloat32Array()

## Maden vagonları & eğri veri yapısı
var _mine_path_pts: PackedVector2Array = PackedVector2Array()
var _mine_path_cum: PackedFloat32Array = PackedFloat32Array()
var _mine_path_total: float = 1.0
var _mine_cart_roots: Array[Node2D] = []
var _mine_cart_a: Array[Sprite2D] = []
var _mine_cart_b: Array[Sprite2D] = []
var _mine_cart_shadows: Array[Sprite2D] = []
var _mine_cart_phases: PackedFloat32Array = PackedFloat32Array([0.12, 0.62])
var _mine_arch: Sprite2D = null

## Kışla 6 eklemli talim askeri (3v3 karşılıklı)
var _spar_roots: Array[Node2D] = []
var _spar_bodies: Array[Sprite2D] = []
var _spar_arms: Array[Sprite2D] = []
var _spar_shadows: Array[Sprite2D] = []
var _spar_base_pos: PackedVector2Array = PackedVector2Array()
var _spar_dirs: PackedFloat32Array = PackedFloat32Array()
var _spar_phases: PackedFloat32Array = PackedFloat32Array()
var _spar_is_mail: PackedByteArray = PackedByteArray()

## Katır çiftliği 3 eklemli at (vücut + boyun/baş + kuyruk)
var _horse_roots: Array[Node2D] = []
var _horse_bodies: Array[Sprite2D] = []
var _horse_necks: Array[Sprite2D] = []
var _horse_tails: Array[Sprite2D] = []
var _horse_base_pos: PackedVector2Array = PackedVector2Array()
var _horse_dirs: PackedFloat32Array = PackedFloat32Array()
var _horse_periods: PackedFloat32Array = PackedFloat32Array()
var _horse_phases: PackedFloat32Array = PackedFloat32Array()

## Oduncu Kampı odun kesen adam + uçuşan talaşlar + anıt heykeli maskesi
var _woodcutter_shadow: Sprite2D = null
var _woodcutter_root: Node2D = null
var _woodcutter_legs: Sprite2D = null
var _woodcutter_torso: Sprite2D = null
var _woodcutter_axe: Sprite2D = null
var _wood_chips: Array[Sprite2D] = []
var _monument_occluder: Sprite2D = null

## Meydan çevresi yürüyen 6 eklemli köylü
var _villager_paths_pts: Array[PackedVector2Array] = []
var _villager_paths_cum: Array[PackedFloat32Array] = []
var _villager_paths_total: PackedFloat32Array = PackedFloat32Array()
var _villager_door_us: Array = []
var _villager_door_pauses: Array = []
var _villager_roots: Array[Node2D] = []
var _villager_shadows: Array[Sprite2D] = []
var _villager_torsos: Array[Sprite2D] = []
var _villager_legs_f: Array[Sprite2D] = []
var _villager_legs_b: Array[Sprite2D] = []
var _villager_arms_f: Array[Sprite2D] = []
var _villager_arms_b: Array[Sprite2D] = []
var _villager_dirs: PackedFloat32Array = PackedFloat32Array()
var _villager_periods: PackedFloat32Array = PackedFloat32Array()
var _villager_phases: PackedFloat32Array = PackedFloat32Array()
var _villager_stride_phase: PackedFloat32Array = PackedFloat32Array()
var _villager_prev_pos: PackedVector2Array = PackedVector2Array()
var _villager_tints: Array[Color] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_last_ticks_usec = Time.get_ticks_usec()
	_build_paths()
	_build_sprites()
	_update_all_visuals(0.0)


func _build_paths() -> void:
	var mine_raw: Array[Vector2] = []
	for p in MINE_CART_WAYPOINTS:
		mine_raw.append(p)
	var mine_curve := _subdivide_catmull(mine_raw, false, 8)
	_mine_path_pts = mine_curve["pts"]
	_mine_path_cum = mine_curve["cum"]
	_mine_path_total = float(mine_curve["total"])

	_villager_paths_pts.clear()
	_villager_paths_cum.clear()
	_villager_paths_total.clear()
	_villager_door_us.clear()
	_villager_door_pauses.clear()
	for spec_raw in VILLAGER_SPECS:
		var spec: Dictionary = spec_raw
		var wps_raw: Array = spec["waypoints"]
		var wps: Array[Vector2] = []
		for wp in wps_raw:
			wps.append(wp as Vector2)
		var curve := _subdivide_catmull(wps, true, 12)
		var pts: PackedVector2Array = curve["pts"]
		var cum: PackedFloat32Array = curve["cum"]
		var tot := float(curve["total"])
		_villager_paths_pts.append(pts)
		_villager_paths_cum.append(cum)
		_villager_paths_total.append(tot)

		# Yol üzerindeki kapı duraklama u değerlerini (0..1) arc-length üzerinden hesapla
		var dus: Array[float] = []
		var dpauses: Array[float] = []
		var idx1 := int(spec.get("door_wp_idx", -1))
		if idx1 >= 0 and idx1 < wps.size():
			var pt_idx1 := mini(idx1 * 12, cum.size() - 1)
			dus.append(cum[pt_idx1] / maxf(1.0, tot))
			dpauses.append(float(spec.get("door_pause", 0.07)))
		var idx2 := int(spec.get("door2_wp_idx", -1))
		if idx2 >= 0 and idx2 < wps.size():
			var pt_idx2 := mini(idx2 * 12, cum.size() - 1)
			dus.append(cum[pt_idx2] / maxf(1.0, tot))
			dpauses.append(float(spec.get("door2_pause", 0.07)))
		_villager_door_us.append(dus)
		_villager_door_pauses.append(dpauses)


static func _subdivide_catmull(ctrl: Array[Vector2], closed: bool, subdivs: int) -> Dictionary:
	var pts := PackedVector2Array()
	var n := ctrl.size()
	if n < 2:
		return {"pts": pts, "cum": PackedFloat32Array([0.0]), "total": 1.0}
	var seg_count := n if closed else (n - 1)
	for i in range(seg_count):
		var p0 := ctrl[posmod(i - 1, n)] if closed else ctrl[maxi(0, i - 1)]
		var p1 := ctrl[i % n]
		var p2 := ctrl[(i + 1) % n]
		var p3 := ctrl[posmod(i + 2, n)] if closed else ctrl[mini(n - 1, i + 2)]
		for s in range(subdivs):
			var t := float(s) / float(subdivs)
			pts.append(_catmull_point(p0, p1, p2, p3, t))
	if closed:
		pts.append(pts[0])
	else:
		pts.append(ctrl[n - 1])

	var cum := PackedFloat32Array()
	cum.resize(pts.size())
	cum[0] = 0.0
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
		cum[i] = total
	return {"pts": pts, "cum": cum, "total": maxf(1.0, total)}


static func _catmull_point(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func _sample_path(pts: PackedVector2Array, cum: PackedFloat32Array, total: float, u_raw: float, closed: bool) -> Dictionary:
	var u := fposmod(u_raw, 1.0) if closed else clampf(u_raw, 0.0, 1.0)
	var target_d := u * total
	var count := pts.size()
	if count < 2:
		return {"pos": Vector2.ZERO, "dir": Vector2.RIGHT}
	var lo := 0
	var hi := count - 2
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if cum[mid] <= target_d:
			lo = mid
		else:
			hi = mid - 1
	var d0 := cum[lo]
	var d1 := cum[lo + 1]
	var seg_len := maxf(0.001, d1 - d0)
	var frac := clampf((target_d - d0) / seg_len, 0.0, 1.0)
	var a := pts[lo]
	var b := pts[lo + 1]
	return {
		"pos": a.lerp(b, frac),
		"dir": (b - a).normalized(),
	}


static func _smooth01(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_sprites() -> void:
	if _windmill_blades != null:
		return

	# 1. Yel değirmeni gölge + kanat (dokunulmadı)
	_windmill_shadow = Sprite2D.new()
	_windmill_shadow.name = "WindmillBladesShadow"
	_windmill_shadow.texture = TexWindmillBlades
	_windmill_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_windmill_shadow.position = WINDMILL_HUB_POS + WINDMILL_SHADOW_OFFSET
	_windmill_shadow.scale = WINDMILL_BLADE_SCALE
	_windmill_shadow.rotation = _windmill_angle
	_windmill_shadow.z_index = 20
	_windmill_shadow.modulate = Color(0.08, 0.06, 0.04, 0.28)
	add_child(_windmill_shadow)

	_windmill_blades = Sprite2D.new()
	_windmill_blades.name = "WindmillBlades"
	_windmill_blades.texture = TexWindmillBlades
	_windmill_blades.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_windmill_blades.position = WINDMILL_HUB_POS
	_windmill_blades.scale = WINDMILL_BLADE_SCALE
	_windmill_blades.rotation = _windmill_angle
	_windmill_blades.z_index = 21
	add_child(_windmill_blades)

	# 2. Maden vagonları (büyük + 3 açılı yumuşak viraj geçişi) + tünel kemer maskesi
	for ci in range(_mine_cart_phases.size()):
		var sh := _make_shadow_sprite("MineCartShadow_%d" % ci, Vector2(0.95, 0.68))
		sh.z_index = 3
		add_child(sh)
		_mine_cart_shadows.append(sh)

		var root_c := Node2D.new()
		root_c.name = "MineCart_%d" % ci
		root_c.z_index = 4
		add_child(root_c)
		_mine_cart_roots.append(root_c)

		var sp_a := Sprite2D.new()
		sp_a.name = "SpriteA"
		sp_a.texture = TexMineCartUL
		sp_a.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root_c.add_child(sp_a)
		_mine_cart_a.append(sp_a)

		var sp_b := Sprite2D.new()
		sp_b.name = "SpriteB"
		sp_b.texture = TexMineCartTurn
		sp_b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sp_b.visible = false
		root_c.add_child(sp_b)
		_mine_cart_b.append(sp_b)

	_mine_arch = Sprite2D.new()
	_mine_arch.name = "MineTunnelArch"
	_mine_arch.texture = TexMineTunnelArch
	_mine_arch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mine_arch.position = MINE_TUNNEL_ARCH_POS
	_mine_arch.z_index = 6
	add_child(_mine_arch)

	# 3. Kışla 3v3 birbirine dönük 6 kılıç talimi askeri
	for si in range(SPARRING_SPECS.size()):
		var spec: Dictionary = SPARRING_SPECS[si]
		var spos: Vector2 = spec["pos"]
		var sdir := float(spec["dir"])
		var is_mail := str(spec["type"]) == "mail"

		var sh := _make_shadow_sprite("SparSoldierShadow_%d" % si, Vector2(0.46, 0.34))
		sh.position = spos + Vector2(0.0, 1.0)
		sh.z_index = 2
		add_child(sh)
		_spar_shadows.append(sh)

		var sroot := Node2D.new()
		sroot.name = "SparSoldier_%d" % si
		sroot.position = spos
		sroot.scale = Vector2(0.88 * sdir, 0.88)
		sroot.z_index = 10 + int(spos.y * 0.01)
		add_child(sroot)
		_spar_roots.append(sroot)

		var body := Sprite2D.new()
		body.name = "Body"
		body.texture = TexSoldierMailBody if is_mail else TexSoldierTanBody
		body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		body.offset = Vector2(0.0, -25.0) if is_mail else Vector2(0.0, -28.0)
		sroot.add_child(body)
		_spar_bodies.append(body)

		var arm := Sprite2D.new()
		arm.name = "SwordArm"
		arm.texture = TexSoldierMailArm if is_mail else TexSoldierTanArm
		arm.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		arm.position = Vector2(-8.5, -31.5) if is_mail else Vector2(-4.0, -32.5)
		arm.z_index = 1
		sroot.add_child(arm)
		_spar_arms.append(arm)

		_spar_base_pos.append(spos)
		_spar_dirs.append(sdir)
		_spar_phases.append(float(spec["phase"]))
		_spar_is_mail.append(1 if is_mail else 0)

	# 4. Katır çiftliği otlağında sabit konumlu 3 eklemli at
	for hi in range(HORSE_SPECS.size()):
		var hspec: Dictionary = HORSE_SPECS[hi]
		var hpos: Vector2 = hspec["pos"]
		var hdir := float(hspec["dir"])

		var hsh := _make_shadow_sprite("StableHorseShadow_%d" % hi, Vector2(0.82, 0.52))
		hsh.position = hpos + Vector2(0.0, -1.0)
		hsh.z_index = 2
		add_child(hsh)

		var hroot := Node2D.new()
		hroot.name = "StableHorse_%d" % hi
		hroot.position = hpos
		hroot.scale = Vector2(0.84 * hdir, 0.84)
		hroot.z_index = 10 + int(hpos.y * 0.01)
		add_child(hroot)
		_horse_roots.append(hroot)

		var htail := Sprite2D.new()
		htail.name = "Tail"
		htail.texture = TexHorseTail
		htail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		htail.position = Vector2(-21.5, -42.5)
		htail.z_index = -1
		hroot.add_child(htail)
		_horse_tails.append(htail)

		var hbody := Sprite2D.new()
		hbody.name = "Body"
		hbody.texture = TexHorseBody
		hbody.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hbody.offset = Vector2(0.0, -30.0)
		hroot.add_child(hbody)
		_horse_bodies.append(hbody)

		var hneck := Sprite2D.new()
		hneck.name = "NeckHead"
		hneck.texture = TexHorseNeck
		hneck.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hneck.position = Vector2(6.5, -33.5)
		hneck.z_index = 1
		hroot.add_child(hneck)
		_horse_necks.append(hneck)

		_horse_base_pos.append(hpos)
		_horse_dirs.append(hdir)
		_horse_periods.append(float(hspec["period"]))
		_horse_phases.append(float(hspec["phase"]))

	# 5. Oduncu ve Kuyumcu baca dumanları (dokunulmadı)
	_add_chimney_plume(LUMBER_CHIMNEY_POS, "LumberSmoke", 7, 4.6, 28.0, 0.18, 0.78, Color(0.98, 0.96, 0.92, 1.0))
	_add_chimney_plume(BLACKSMITH_CHIMNEY_POS, "BlacksmithSmoke", 7, 4.9, 32.0, 0.22, 0.84, Color(0.92, 0.93, 0.96, 1.0))

	# 6. Meydan çeşmesi & nehir su parıltıları (dokunulmadı)
	for i in range(WATER_GLINT_SPECS.size()):
		var spec: Dictionary = WATER_GLINT_SPECS[i]
		var sp := Sprite2D.new()
		sp.name = "WaterGlint_%d" % i
		sp.texture = TexWaterGlint
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var bpos: Vector2 = spec["pos"]
		sp.position = bpos
		sp.scale = spec["scale"]
		sp.z_index = 5
		sp.modulate = Color(1.0, 1.0, 1.0, 0.22)
		add_child(sp)
		_glint_nodes.append(sp)
		_glint_bases.append(bpos)
		_glint_phases.append(float(spec["phase"]))
		_glint_speeds.append(float(spec["speed"]))

	# 7. Oduncu Kampı odun kesen eklemli oduncu & uçuşan talaşlar
	_woodcutter_shadow = _make_shadow_sprite("WoodcutterShadow", Vector2(0.56, 0.38))
	_woodcutter_shadow.position = WOODCUTTER_POS + Vector2(2.0, 2.0)
	_woodcutter_shadow.z_index = 12
	add_child(_woodcutter_shadow)

	_woodcutter_root = Node2D.new()
	_woodcutter_root.name = "LumberWoodcutter"
	_woodcutter_root.position = WOODCUTTER_POS
	_woodcutter_root.scale = Vector2(0.76, 0.76)
	_woodcutter_root.z_index = 14
	add_child(_woodcutter_root)

	_woodcutter_legs = Sprite2D.new()
	_woodcutter_legs.name = "Legs"
	_woodcutter_legs.texture = TexWoodcutterLegs
	_woodcutter_legs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_woodcutter_legs.offset = Vector2(0.0, -30.0)
	_woodcutter_root.add_child(_woodcutter_legs)

	_woodcutter_torso = Sprite2D.new()
	_woodcutter_torso.name = "Torso"
	_woodcutter_torso.texture = TexWoodcutterTorso
	_woodcutter_torso.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_woodcutter_torso.position = Vector2(0.0, -20.0)
	_woodcutter_torso.offset = Vector2(0.0, -9.0)
	_woodcutter_root.add_child(_woodcutter_torso)

	_woodcutter_axe = Sprite2D.new()
	_woodcutter_axe.name = "AxeArm"
	_woodcutter_axe.texture = TexWoodcutterAxeArm
	_woodcutter_axe.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_woodcutter_axe.position = Vector2(1.0, -11.0)
	_woodcutter_axe.z_index = 1
	_woodcutter_torso.add_child(_woodcutter_axe)

	for ci in range(3):
		var ch := Sprite2D.new()
		ch.name = "WoodChip_%d" % ci
		ch.texture = TexWoodChip
		ch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ch.z_index = 15
		ch.visible = false
		add_child(ch)
		_wood_chips.append(ch)

	# 8. Anıt heykeli ön-arka derinlik maskesi (z_index = 15)
	_monument_occluder = Sprite2D.new()
	_monument_occluder.name = "MonumentStatueOccluder"
	_monument_occluder.texture = TexMonumentOccluder
	_monument_occluder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_monument_occluder.position = MONUMENT_OCCLUDER_POS
	_monument_occluder.z_index = 15
	add_child(_monument_occluder)

	# 9. Anıt meydanı + Market + Depo çevresi 6 eklemli yürüyen köylü
	for vi in range(VILLAGER_SPECS.size()):
		var vspec: Dictionary = VILLAGER_SPECS[vi]
		var kind := str(vspec["kind"])
		var tint: Color = vspec["tint"]
		var tex_t: Texture2D = TexVillagerM1Torso
		var tex_l: Texture2D = TexVillagerM1Leg
		var tex_a: Texture2D = TexVillagerM1Arm
		if kind == "porter":
			tex_t = TexVillagerPorterTorso
			tex_l = TexVillagerPorterLeg
			tex_a = TexVillagerPorterArm
		elif kind == "f_red":
			tex_t = TexVillagerFRedTorso
			tex_l = TexVillagerFRedLeg
			tex_a = TexVillagerFRedArm
		elif kind == "f_blue":
			tex_t = TexVillagerFBlueTorso
			tex_l = TexVillagerFBlueLeg
			tex_a = TexVillagerFBlueArm

		var vsh := _make_shadow_sprite("PlazaVillagerShadow_%d" % vi, Vector2(0.36, 0.26))
		vsh.z_index = 11
		add_child(vsh)
		_villager_shadows.append(vsh)

		var vroot := Node2D.new()
		vroot.name = "PlazaVillager_%d" % vi
		vroot.scale = Vector2(0.78, 0.78)
		vroot.z_index = 16
		add_child(vroot)
		_villager_roots.append(vroot)

		var leg_b := Sprite2D.new()
		leg_b.name = "LegBack"
		leg_b.texture = tex_l
		leg_b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		leg_b.position = Vector2(-1.5, -18.0)
		leg_b.modulate = Color(0.76, 0.72, 0.70, 1.0)
		leg_b.z_index = -2
		vroot.add_child(leg_b)
		_villager_legs_b.append(leg_b)

		var arm_b := Sprite2D.new()
		arm_b.name = "ArmBack"
		arm_b.texture = tex_a if kind != "f_blue" else TexVillagerM1Arm
		arm_b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		arm_b.position = Vector2(1.0, -28.5)
		arm_b.modulate = Color(0.76, 0.72, 0.70, 1.0)
		arm_b.z_index = -1
		vroot.add_child(arm_b)
		_villager_arms_b.append(arm_b)

		var leg_f := Sprite2D.new()
		leg_f.name = "LegFront"
		leg_f.texture = tex_l
		leg_f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		leg_f.position = Vector2(1.0, -18.0)
		leg_f.z_index = 0
		vroot.add_child(leg_f)
		_villager_legs_f.append(leg_f)

		var vtorso := Sprite2D.new()
		vtorso.name = "Torso"
		vtorso.texture = tex_t
		vtorso.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		vtorso.offset = Vector2(0.0, -10.0)
		vtorso.position = Vector2(0.0, -19.0)
		vtorso.modulate = tint
		vtorso.z_index = 1
		vroot.add_child(vtorso)
		_villager_torsos.append(vtorso)

		var arm_f := Sprite2D.new()
		arm_f.name = "ArmFront"
		arm_f.texture = tex_a
		arm_f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		arm_f.position = Vector2(-0.5, -28.0)
		arm_f.modulate = tint
		arm_f.z_index = 2
		vroot.add_child(arm_f)
		_villager_arms_f.append(arm_f)

		_villager_dirs.append(1.0)
		_villager_periods.append(float(vspec["period"]))
		_villager_phases.append(float(vspec["phase"]))
		_villager_stride_phase.append(float(vi) * 1.1)
		var start_samp := _sample_path(_villager_paths_pts[vi], _villager_paths_cum[vi], _villager_paths_total[vi], float(vspec["phase"]), true)
		_villager_prev_pos.append(start_samp["pos"] as Vector2)
		_villager_tints.append(tint)


func _make_shadow_sprite(s_name: String, s_scale: Vector2) -> Sprite2D:
	var sh := Sprite2D.new()
	sh.name = s_name
	sh.texture = TexUnitShadow
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.scale = s_scale
	sh.modulate = Color(1.0, 1.0, 1.0, 0.65)
	return sh


func _add_chimney_plume(
	origin: Vector2,
	prefix: String,
	count: int,
	life_sec: float,
	rise_speed: float,
	start_scale: float,
	base_alpha: float,
	tint: Color
) -> void:
	for i in range(count):
		var sp := Sprite2D.new()
		sp.name = "%s_%d" % [prefix, i]
		sp.texture = TexSmokePuff
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sp.position = origin
		sp.z_index = 28
		add_child(sp)
		_smoke_nodes.append(sp)
		_smoke_origins.append(origin)
		_smoke_ages.append((float(i) / float(count)) * life_sec)
		_smoke_lives.append(life_sec)
		_smoke_rises.append(rise_speed)
		_smoke_scales.append(start_scale)
		_smoke_alphas.append(base_alpha)
		_smoke_drifts.append(28.0 + float(i % 3) * 3.5)
		_smoke_phases.append(float(i) * 1.17)
		_smoke_colors.append(tint)


func _process(delta: float) -> void:
	if _ambient_paused:
		set_process(false)
		return
	var dt := clampf(delta, 0.0, 0.12)
	if DisplayServer.get_name() != "headless":
		var now_u := Time.get_ticks_usec()
		if _last_ticks_usec > 0:
			var real_dt := float(now_u - _last_ticks_usec) / 1000000.0
			if real_dt > 0.0005 and real_dt < 0.25:
				dt = real_dt
		_last_ticks_usec = now_u
	if dt <= 0.0:
		return
	_update_all_visuals(dt)


func _update_all_visuals(dt: float) -> void:
	_elapsed_time += dt

	# 1. Yel değirmeni kanatları
	_windmill_angle = fposmod(_windmill_angle + WINDMILL_RAD_PER_SEC * dt, TAU)
	if _windmill_shadow != null:
		_windmill_shadow.rotation = _windmill_angle
	if _windmill_blades != null:
		_windmill_blades.rotation = _windmill_angle

	# 2. Baca dumanları
	var smoke_n := _smoke_nodes.size()
	for i in range(smoke_n):
		var sp := _smoke_nodes[i]
		var life := _smoke_lives[i]
		var age := fmod(_smoke_ages[i] + dt, life)
		_smoke_ages[i] = age
		var t := age / life
		var origin := _smoke_origins[i]
		var rise := age * _smoke_rises[i]
		var sway := sin(_elapsed_time * 1.35 + _smoke_phases[i]) * 5.0 * t
		var drift := pow(t, 1.2) * _smoke_drifts[i] + sway
		sp.position = origin + Vector2(drift, -rise)
		var sc := _smoke_scales[i] + t * 0.44
		sp.scale = Vector2(sc, sc)
		sp.rotation = sway * 0.04
		var fade_in := clampf(t / 0.08, 0.0, 1.0)
		var fade_out := clampf(1.0 - maxf(0.0, t - 0.32) / 0.68, 0.0, 1.0)
		var col := _smoke_colors[i]
		sp.modulate = Color(col.r, col.g, col.b, _smoke_alphas[i] * fade_in * fade_out)

	# 3. Maden rayında büyük vagonlar & pürüzsüz viraj çapraz geçişi (UL -> Turn -> UR)
	for ci in range(_mine_cart_roots.size()):
		var root_c := _mine_cart_roots[ci]
		var sp_a := _mine_cart_a[ci]
		var sp_b := _mine_cart_b[ci]
		var sh := _mine_cart_shadows[ci]

		var u := fposmod(_elapsed_time / MINE_CART_PERIOD + _mine_cart_phases[ci], 1.0)
		var samp := _sample_path(_mine_path_pts, _mine_path_cum, _mine_path_total, u, false)
		var cpos: Vector2 = samp["pos"]
		var rattle := sin(u * 90.0) * 0.40
		root_c.position = cpos + Vector2(2.0, -7.0 + rattle)

		var persp_s := lerpf(0.84, 0.60, u)
		root_c.scale = Vector2(persp_s, persp_s)

		var dir_v: Vector2 = samp["dir"]
		root_c.rotation = clampf(dir_v.x * 0.06, -0.06, 0.06)

		var edge_fade := clampf(u / 0.06, 0.0, 1.0)
		var tunnel_fade := clampf(1.0 - maxf(0.0, u - 0.85) / 0.15, 0.0, 1.0)
		var dark := lerpf(1.0, 0.36, clampf(maxf(0.0, u - 0.72) / 0.28, 0.0, 1.0))
		var base_a := edge_fade * tunnel_fade

		if u < 0.32:
			sp_a.texture = TexMineCartUL
			sp_a.modulate = Color(dark, dark, dark, base_a)
			sp_b.visible = false
		elif u < 0.50:
			var w1 := _smooth01(0.32, 0.50, u)
			sp_a.texture = TexMineCartUL
			sp_a.modulate = Color(dark, dark, dark, base_a * (1.0 - w1))
			sp_b.texture = TexMineCartTurn
			sp_b.modulate = Color(dark, dark, dark, base_a * w1)
			sp_b.visible = true
		elif u < 0.66:
			var w2 := _smooth01(0.50, 0.66, u)
			sp_a.texture = TexMineCartTurn
			sp_a.modulate = Color(dark, dark, dark, base_a * (1.0 - w2))
			sp_b.texture = TexMineCartUR
			sp_b.modulate = Color(dark, dark, dark, base_a * w2)
			sp_b.visible = true
		else:
			sp_a.texture = TexMineCartUR
			sp_a.modulate = Color(dark, dark, dark, base_a)
			sp_b.visible = false

		sh.position = cpos + Vector2(2.0, 4.0)
		sh.scale = Vector2(0.92 * persp_s / 0.84, 0.64 * persp_s / 0.84)
		sh.modulate = Color(1.0, 1.0, 1.0, 0.60 * base_a)

	# 4. Kışla 3v3 birbirine bakan 6 kılıç talimi askeri (30 FPS akıcı kılıç savurma & blok)
	for si in range(_spar_roots.size()):
		var sroot := _spar_roots[si]
		var body := _spar_bodies[si]
		var arm := _spar_arms[si]
		var sh := _spar_shadows[si]
		var sdir := _spar_dirs[si]
		var is_mail := _spar_is_mail[si] == 1

		var sp := fposmod(_elapsed_time / SPARRING_PERIOD + _spar_phases[si], 1.0)
		# Yumuşak sürekli eğri: hazır bekleme -> yukarı çekiş -> keskin hamle -> dönüş
		var swing := 0.0
		var lunge := 0.0
		if sp < 0.28:
			# Hazır savunma salınımı
			var ph := sp / 0.28
			swing = -0.22 - 0.14 * sin(ph * PI)
			lunge = -0.5 * sin(ph * PI)
		elif sp < 0.48:
			# Kılıcı yukarı kaldır (windup)
			var w := _smooth01(0.28, 0.48, sp)
			swing = lerpf(-0.22, -0.95, w)
			lunge = lerpf(0.0, -1.5, w)
		elif sp < 0.64:
			# İleri seri kesme hamlesi (strike)
			var st := _smooth01(0.48, 0.64, sp)
			swing = lerpf(-0.95, 0.36, st)
			lunge = lerpf(-1.5, 2.5, st)
		elif sp < 0.78:
			# Kısa hamle vurgusu
			var hold := (sp - 0.64) / 0.14
			swing = 0.36 - 0.05 * hold
			lunge = lerpf(2.5, 1.8, hold)
		else:
			# Pürüzsüz dönüş (recover)
			var rec := _smooth01(0.78, 1.0, sp)
			swing = lerpf(0.31, -0.22, rec)
			lunge = lerpf(1.8, 0.0, rec)

		if is_mail:
			arm.rotation = -0.35 + swing * 0.92
		else:
			arm.rotation = 0.05 + swing * 0.92

		var b_pos := _spar_base_pos[si] + Vector2(lunge * sdir, -0.55 * lunge * sdir)
		sroot.position = b_pos
		body.rotation = lunge * 0.020
		var breath := 1.0 + 0.014 * sin(sp * TAU)
		sroot.scale = Vector2(0.88 * sdir, 0.88 * breath)
		sh.position = b_pos + Vector2(0.0, 1.0)

	# 5. Katır çiftliği 3 sabit konumlu eklemli at (dönmeden yumuşak boyun & kuyruk hareketi)
	for hi in range(_horse_roots.size()):
		var hroot := _horse_roots[hi]
		var hneck := _horse_necks[hi]
		var htail := _horse_tails[hi]
		var hdir := _horse_dirs[hi]

		var p := fposmod(_elapsed_time / _horse_periods[hi] + _horse_phases[hi], 1.0)
		var neck_rot := 0.02
		if p < 0.30:
			neck_rot = 0.02 + 0.03 * sin(p / 0.30 * TAU)
		elif p < 0.44:
			neck_rot = lerpf(0.02, 0.56, _smooth01(0.30, 0.44, p))
		elif p < 0.80:
			var g_ph := (p - 0.44) / 0.36
			neck_rot = 0.56 + 0.05 * sin(g_ph * PI * 4.0)
		elif p < 0.94:
			neck_rot = lerpf(0.56, 0.02, _smooth01(0.80, 0.94, p))
		else:
			neck_rot = 0.02

		hneck.rotation = neck_rot
		var tail_wave := 0.05 * sin(_elapsed_time * 2.1 + float(hi) * 1.7)
		var swish_env := pow(maxf(0.0, sin(_elapsed_time * 0.85 + float(hi) * 2.3)), 8.0)
		htail.rotation = tail_wave + 0.16 * swish_env * sin(_elapsed_time * 11.0)
		var h_breath := 1.0 + 0.008 * sin(_elapsed_time * 1.6 + float(hi))
		hroot.scale = Vector2(0.84 * hdir, 0.84 * h_breath)

	# 6. Su parıltıları
	for gi in range(_glint_nodes.size()):
		var gsp := _glint_nodes[gi]
		var phase := _glint_phases[gi]
		var wave := 0.5 + 0.5 * sin(_elapsed_time * _glint_speeds[gi] + phase)
		gsp.position = _glint_bases[gi] + Vector2(sin(_elapsed_time * 0.8 + phase) * 4.0, 0.0)
		gsp.modulate = Color(1.0, 1.0, 1.0, 0.12 + 0.36 * wave)

	# 7. Oduncu Kampı odun kesen adam (30 FPS kesintisiz balta darbesi + uçuşan talaşlar)
	if _woodcutter_root != null:
		var wp := fposmod(_elapsed_time / WOODCUTTER_PERIOD, 1.0)
		var axe_rot := -0.50
		var torso_rot := -0.04
		var bend_y := 0.0
		if wp < 0.36:
			var w := _smooth01(0.0, 0.36, wp)
			axe_rot = lerpf(-0.50, -1.96, w)
			torso_rot = lerpf(-0.04, -0.22, w)
			bend_y = lerpf(0.0, -1.6, w)
		elif wp < 0.44:
			var h := (wp - 0.36) / 0.08
			axe_rot = -1.96 - 0.04 * sin(h * PI)
			torso_rot = -0.22
			bend_y = -1.6
		elif wp < 0.57:
			var s := clampf((wp - 0.44) / 0.13, 0.0, 1.0)
			var accel := s * s * (1.35 - 0.35 * s)
			axe_rot = lerpf(-1.96, 0.58, accel)
			torso_rot = lerpf(-0.22, 0.25, accel)
			bend_y = lerpf(-1.6, 2.2, accel)
		elif wp < 0.68:
			var imp := (wp - 0.57) / 0.11
			var recoil := sin(imp * PI) * 0.06
			axe_rot = 0.58 - recoil
			torso_rot = 0.25 - recoil * 0.5
			bend_y = 2.2 - sin(imp * PI) * 0.5
		else:
			var rec := _smooth01(0.68, 1.0, wp)
			axe_rot = lerpf(0.58, -0.50, rec)
			torso_rot = lerpf(0.25, -0.04, rec)
			bend_y = lerpf(2.2, 0.0, rec)

		_woodcutter_torso.rotation = torso_rot
		_woodcutter_torso.position = Vector2(0.0, -20.0 + bend_y)
		_woodcutter_axe.rotation = axe_rot

		var chip_hit_origin := WOODCUTTER_POS + Vector2(15.0, 5.0)
		if wp >= 0.56 and wp <= 0.94:
			var ct := (wp - 0.56) / 0.38
			for ci in range(_wood_chips.size()):
				var ch := _wood_chips[ci]
				ch.visible = true
				var vx := (14.0 + float(ci) * 11.0) * (1.0 if ci != 1 else -0.65)
				var vy0 := -28.0 - float(ci) * 7.0
				var cx := chip_hit_origin.x + vx * ct
				var cy := chip_hit_origin.y + vy0 * ct + 46.0 * ct * ct
				ch.position = Vector2(cx, cy)
				ch.rotation = ct * (6.5 if ci != 1 else -5.5) + float(ci)
				var sc := lerpf(0.62, 0.42, ct)
				ch.scale = Vector2(sc, sc)
				var ca := clampf(1.0 - maxf(0.0, ct - 0.55) / 0.45, 0.0, 1.0)
				ch.modulate = Color(1.0, 1.0, 1.0, ca)
		else:
			for ch in _wood_chips:
				ch.visible = false

	# 8. Anıt çevresi, Market & Depo 6 yürüyen köylü (video akıcılığında 30 FPS adım döngüsü)
	for vi in range(_villager_roots.size()):
		var vroot := _villager_roots[vi]
		var vsh := _villager_shadows[vi]
		var vtorso := _villager_torsos[vi]
		var leg_f := _villager_legs_f[vi]
		var leg_b := _villager_legs_b[vi]
		var arm_f := _villager_arms_f[vi]
		var arm_b := _villager_arms_b[vi]

		var cyc := fposmod(_elapsed_time / _villager_periods[vi] + _villager_phases[vi], 1.0)
		var path_u_info := _map_cycle_to_path_u(cyc, _villager_door_us[vi], _villager_door_pauses[vi])
		var path_u := float(path_u_info["u"])
		var door_vis := float(path_u_info["door_vis"])
		var move_blend := float(path_u_info["move_blend"])

		var samp := _sample_path(_villager_paths_pts[vi], _villager_paths_cum[vi], _villager_paths_total[vi], path_u, true)
		var vpos: Vector2 = samp["pos"]
		var tang: Vector2 = samp["dir"]

		var prev_p := _villager_prev_pos[vi]
		var step_d := vpos.distance_to(prev_p)
		_villager_prev_pos[vi] = vpos
		# Büyük dönem/teleport durumunda zıplamayı önle
		if step_d > 40.0:
			step_d = 0.0
		_villager_stride_phase[vi] = fposmod(_villager_stride_phase[vi] + step_d * 0.30, TAU * 64.0)

		var target_dir := _villager_dirs[vi]
		if tang.x > 0.16:
			target_dir = 1.0
		elif tang.x < -0.16:
			target_dir = -1.0
		_villager_dirs[vi] = move_toward(_villager_dirs[vi], target_dir, maxf(dt, 0.0) * 6.0)
		var signed_sx := _villager_dirs[vi]
		if absf(signed_sx) < 0.25:
			signed_sx = 0.25 if target_dir >= 0.0 else -0.25

		var ph := _villager_stride_phase[vi]
		var sw := sin(ph) * move_blend
		var lift_f := maxf(0.0, cos(ph)) * 2.2 * move_blend
		var lift_b := maxf(0.0, -cos(ph)) * 2.2 * move_blend
		var bob := absf(sin(ph)) * 1.7 * move_blend

		vroot.position = vpos + Vector2(0.0, -bob)
		vroot.scale = Vector2(0.78 * signed_sx, 0.78)
		vroot.z_index = 13 if vpos.y < 1094.0 else (16 + clampi(int((vpos.y - 1094.0) * 0.04), 0, 8))

		leg_f.rotation = sw * 0.46
		leg_f.position = Vector2(1.0, -18.0 - lift_f)
		leg_b.rotation = -sw * 0.46
		leg_b.position = Vector2(-1.5, -18.0 - lift_b)
		arm_f.rotation = -sw * 0.38
		arm_b.rotation = sw * 0.34
		vtorso.rotation = move_blend * 0.04

		# Market / Depo kapı eşiğinde pürüzsüz içeri girip çıkma solması
		vroot.modulate = Color(1.0, 1.0, 1.0, door_vis)
		vsh.position = vpos + Vector2(0.0, 1.0)
		vsh.scale = Vector2(0.36 * (1.0 - 0.12 * move_blend), 0.26)
		vsh.modulate = Color(1.0, 1.0, 1.0, 0.62 * door_vis)


## Kapalı döngü t (0..1) değerini Market/Depo kapı duraklamalarıyla birlikte pürüzsüz rota u'suna ve görünürlüğe eşler.
static func _map_cycle_to_path_u(cyc: float, door_us: Array, door_pauses: Array) -> Dictionary:
	var total_pause := 0.0
	for p in door_pauses:
		total_pause += float(p)
	if total_pause <= 0.001 or door_us.is_empty():
		return {"u": cyc, "door_vis": 1.0, "move_blend": 1.0}

	var move_budget := maxf(0.1, 1.0 - total_pause)
	# Rotayı kapı u'larına göre parçalara böl ve pürüzsüz giriş/çıkış uygulayarak eşle
	var pairs: Array = []
	for i in range(door_us.size()):
		pairs.append({"u": float(door_us[i]), "p": float(door_pauses[i])})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["u"]) < float(b["u"]))

	var cur_c := 0.0
	var prev_u := 0.0
	for item in pairs:
		var du := float(item["u"])
		var dp := float(item["p"])
		var seg_c := maxf(0.0, (du - prev_u) * move_budget)
		if cyc < cur_c + seg_c:
			var local_t := (cyc - cur_c) / maxf(0.0001, seg_c)
			var u_val := lerpf(prev_u, du, local_t)
			var dist_to_door := absf(u_val - du)
			var vis := _smooth01(0.004, 0.032, dist_to_door)
			var mb := _smooth01(0.002, 0.025, minf(du - u_val, 1.0) if u_val > prev_u else 1.0)
			return {"u": u_val, "door_vis": clampf(vis, 0.0, 1.0), "move_blend": clampf(mb, 0.0, 1.0)}
		cur_c += seg_c
		if cyc < cur_c + dp:
			var pt := (cyc - cur_c) / maxf(0.0001, dp)
			# Kapı içinde pürüzsüz görünmez kal, sadece çok başında/sonunda belir
			var edge := minf(pt, 1.0 - pt)
			return {"u": du, "door_vis": clampf(_smooth01(0.0, 0.14, edge) * 0.25, 0.0, 1.0), "move_blend": 0.0}
		cur_c += dp
		prev_u = du

	var rem_c := maxf(0.0001, 1.0 - cur_c)
	var final_t := clampf((cyc - cur_c) / rem_c, 0.0, 1.0)
	var final_u := lerpf(prev_u, 1.0, final_t)
	var min_d := 1.0
	for item in pairs:
		var du := float(item["u"])
		min_d = minf(min_d, minf(absf(final_u - du), absf(final_u - 1.0 - du)))
	return {"u": final_u, "door_vis": _smooth01(0.004, 0.032, min_d), "move_blend": 1.0}


func set_ambient_paused(paused: bool) -> void:
	if _ambient_paused == paused and is_processing() == (not paused):
		return
	_ambient_paused = paused
	if not paused:
		_last_ticks_usec = Time.get_ticks_usec()
	set_process(not paused)


func is_ambient_paused() -> bool:
	return _ambient_paused


func get_windmill_angle() -> float:
	return _windmill_angle


func get_ambient_stats() -> Dictionary:
	return {
		"smoke_count": _smoke_nodes.size(),
		"mine_cart_count": _mine_cart_roots.size(),
		"sparring_count": _spar_roots.size(),
		"horse_count": _horse_roots.size(),
		"arch_ok": _mine_arch != null,
		"woodcutter_ok": _woodcutter_root != null,
		"villager_count": _villager_roots.size(),
		"monument_occluder_ok": _monument_occluder != null,
		"elapsed_time": _elapsed_time,
	}
