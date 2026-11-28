extends SceneTree
## test_build46_living_village_and_bandits.gd — Build 46 Kapsamlı Doğrulama Paketi:
## 1) Haydut köylerinde sıfır hammadde artışı, sıfır inşaat, sıfır asker eğitimi,
##    sabit savunma/ordu/kaynak + aktif Bot altyapısının (BotEconomy/BotArmy) korunması
## 2) Yaşayan köy katmanı: değirmen, Oduncu & Kuyumcu dumanı, maden vagonu & tünel maskesi,
##    kışla devriye & talim askerleri, katır çiftliği yürüyen & otlayan atlar, kesintisiz döngüler
## 3) Kışla ilk tıklamada dev/sağ-üst flaşının tamamen önlenmesi (1080×1920 dikey ekran)

const LordModelScript := preload("res://scripts/model/LordModel.gd")
const BotSimulatorScript := preload("res://scripts/bot/BotSimulator.gd")
const BotProfileScript := preload("res://scripts/bot/BotProfile.gd")
const EconomySimScript := preload("res://scripts/sim/economy/EconomySimulator.gd")
const ArmySimScript := preload("res://scripts/sim/army/ArmySimulator.gd")
const ProductionScript := preload("res://scripts/sim/economy/Production.gd")
const BuildQueueScript := preload("res://scripts/sim/economy/BuildQueue.gd")
const ArrivalScript := preload("res://scripts/sim/actions/Arrival.gd")
const VillageModelScript := preload("res://scripts/model/VillageModel.gd")

var _passes: int = 0
var _fails: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] " + msg)
	else:
		_fails += 1
		printerr("  [FAIL] " + msg)


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await process_frame


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await _tick(2)
	print("=== BUILD 46 LIVING VILLAGE & STATIC BANDIT VERIFICATION ===")

	var gd: Node = root.get_node_or_null("GameData")
	var gs: Node = root.get_node_or_null("GameState")
	var sm: Node = root.get_node_or_null("SaveManager")
	var tm: Node = root.get_node_or_null("TutorialManager")
	var qm: Node = root.get_node_or_null("QuestManager")
	_assert(gd != null and gs != null and sm != null, "Temel autoload'lar yüklü")
	if gd != null and gd.has_method("load_all"):
		gd.call("load_all", true)
	if tm != null:
		tm.set("tutorial_enabled_in_headless", false)
	if qm != null:
		qm.set("quest_enabled_in_headless", false)

	# ------------------------------------------------------------------
	# 1. Haydut köyleri %100 statik + aktif Bot AI altyapısı hazır
	# ------------------------------------------------------------------
	var bt4 := LordModelScript.bandit_template(4)
	_assert((bt4.get("resources", {}) as Dictionary).has("wood") and int((bt4["resources"] as Dictionary)["wood"]) > 0, "LordModel.bandit_template(lvl) sabit hammadde içeriyor")

	var bandit := VillageModelScript.create(501, "Haydut Köyü Sv.4", 110, 110, "Haydutlar", true)
	bandit["is_bandit"] = true
	bandit["bandit_level"] = 4
	BotSimulatorScript.ensure_bandit_village(bandit)
	var b_wood0 := int((bandit["resources"] as Dictionary)["wood"])
	var b_spear0 := int((bandit["units"] as Dictionary)["spear"])
	var b_wall0 := int((bandit["buildings"] as Dictionary)["wall"])

	# Aktif gelecek bot köyü (is_bandit = false + bot_profile mevcut)
	var future_bot := VillageModelScript.create(502, "Gelecek Bot Köyü", 115, 115, "LordBot", true)
	future_bot["is_bandit"] = false
	future_bot["resources"] = {"wood": 50000, "stone": 50000, "iron": 50000}
	future_bot["buildings"]["farm"] = 10
	future_bot["buildings"]["barracks"] = 3
	future_bot["researched"] = {"spear": true, "sword": true}
	future_bot["bot_profile"] = BotProfileScript.create_custom_profile(BotProfileScript.PERSONALITY_WARLORD, BotProfileScript.DIFFICULTY_HARD)
	_assert(not BotSimulatorScript.is_active_bot_village(bandit) and BotSimulatorScript.is_active_bot_village(future_bot), "Haydut köyü statik, profilli bot köyü ise aktif bot olarak ayırt ediliyor")

	var attacker := VillageModelScript.create(100, "Saldıran Başkent", 100, 100, "Lord46", false)
	attacker["buildings"] = {"main": 10, "wood": 10, "stone": 10, "iron": 10, "storage": 15, "farm": 15, "barracks": 10}
	attacker["resources"] = {"wood": 1000, "stone": 1000, "iron": 1000}
	attacker["units"] = {"axe": 250, "light": 80}

	var b_sim_state := {
		"world": {"seed": 4646, "sim_now_unix": 2000000},
		"villages": [attacker, bandit, future_bot],
		"queues": [
			{"id": 991, "village_id": 501, "type": "build", "key": "wall", "target_level": 20, "start_unix": 1999000, "finish_unix": 1999500},
			{"id": 992, "village_id": 501, "type": "train", "key": "spear", "count": 99, "start_unix": 1999000, "finish_unix": 1999500},
		],
		"movements": [],
		"reports": [],
	}
	var prod_res := ProductionScript.produce(bandit, 3600.0)
	_assert(int((prod_res["gained"] as Dictionary).get("wood", 0)) == 0, "Production.produce() haydut köyünü atlıyor")
	var bq_chk := BuildQueueScript.can_start(b_sim_state, bandit, "main")
	_assert(not bool(bq_chk.get("ok", false)) and str(bq_chk.get("reason", "")) == "bandit_static", "BuildQueue.can_start() haydut köyünde bina başlatmayı reddediyor")

	EconomySimScript.process_tick(b_sim_state, 2000100, 3600.0)
	ArmySimScript.process_tick(b_sim_state, 2000100, 0.0)
	var bot_evs := BotSimulatorScript.process_tick(b_sim_state, 2000100, 3600.0)

	_assert(int((bandit["resources"] as Dictionary)["wood"]) == b_wood0, "Haydut köyünde 1 saat tick sonrası hammadde değişmedi")
	_assert(int((bandit["units"] as Dictionary)["spear"]) == b_spear0, "Haydut köyünde eğitim kuyruğu sonrası asker adedi değişmedi")
	_assert(int((bandit["buildings"] as Dictionary)["wall"]) == b_wall0, "Haydut köyünde inşaat kuyruğu sonrası sur seviyesi değişmedi")
	_assert(not bot_evs.is_empty(), "Aktif profilli gelecek bot köyü arka planda çalışmaya devam ediyor (%d olay)" % bot_evs.size())

	# Savaş yağması sonrası haydut köyü kaynakları/askerleri sabit kalmalı, saldıran ganimet almalı
	var mv_res := ArrivalScript.resolve(b_sim_state, {
		"id": 777, "village_id": 100, "from_village_id": 100, "to_village_id": 501,
		"type": "raid", "units": {"axe": 250, "light": 80}, "depart_unix": 2000000,
		"arrive_unix": 2000200, "battle_seed": 46001, "target_points": int(bandit["points"]),
	}, 2000200)
	var ret_mv: Dictionary = mv_res.get("return", {})
	var carry_w := int((ret_mv.get("carry", {}) as Dictionary).get("wood", 0))
	_assert(carry_w > 0 and int((bandit["resources"] as Dictionary)["wood"]) == b_wood0 and int((bandit["units"] as Dictionary)["spear"]) == b_spear0, "Saldırı sonrası saldıran ganimet aldı, haydut köyü kaynak ve ordusu sabit kaldı")

	# Offline catchup haydut köyünü büyütmemeli
	var bandit_off := bandit.duplicate(true)
	bandit_off["last_resource_unix"] = 1900000
	gs.call("reset")
	gs.set("villages", [attacker.duplicate(true), bandit_off])
	gs.set("active_village_id", 100)
	gs.set("player", {"id": 1, "name": "Lord46", "tutorial_completed": true, "lord": LordModelScript.default_lord_state()})
	sm.call("_apply_offline_catchup", gs, 1900000)
	var after_off_bandit: Dictionary = gs.get("villages")[1]
	_assert(int((after_off_bandit["resources"] as Dictionary)["wood"]) == b_wood0, "SaveManager offline catchup haydut köyünde hammadde artırmıyor")

	# Pure-bandit world fast-path check
	var pure_bandit_state := {"world": {"seed": 1}, "villages": [bandit.duplicate(true)]}
	BotSimulatorScript.process_tick(pure_bandit_state, 2000300, 60.0)
	_assert(not bool((pure_bandit_state["world"] as Dictionary).get("_has_active_bots", true)) and BotSimulatorScript.process_tick(pure_bandit_state, 2000360, 60.0).is_empty(), "Sadece haydut içeren dünyada BotSimulator O(1) erken çıkış yapıyor")

	# ------------------------------------------------------------------
	# 2. Yaşayan Köy Varlıkları ve Kesintisiz Döngüler
	# ------------------------------------------------------------------
	for tex_path in [
		"res://assets/sprites/village/village_landscape_clean.jpg",
		"res://assets/sprites/village/windmill_blades.png",
		"res://assets/sprites/village/smoke_puff.png",
		"res://assets/sprites/village/mine_cart_ul.png",
		"res://assets/sprites/village/mine_cart_turn.png",
		"res://assets/sprites/village/mine_cart_ur.png",
		"res://assets/sprites/village/mine_tunnel_arch.png",
		"res://assets/sprites/village/soldier_mail_body.png",
		"res://assets/sprites/village/soldier_mail_arm.png",
		"res://assets/sprites/village/soldier_tan_body.png",
		"res://assets/sprites/village/soldier_tan_arm.png",
		"res://assets/sprites/village/horse_body.png",
		"res://assets/sprites/village/horse_neck_head.png",
		"res://assets/sprites/village/horse_tail.png",
		"res://assets/sprites/village/unit_shadow.png",
	]:
		_assert(ResourceLoader.exists(tex_path), "Yaşayan köy dokusu mevcut: %s" % tex_path.get_file())

	root.size = Vector2i(1080, 1920)
	gs.call("reset")
	var pv := VillageModelScript.create(100, "Başkent", 100, 100, "Lord46", false)
	pv["buildings"] = {"main": 5, "barracks": 3, "farm": 5, "storage": 5, "wood": 5, "stone": 5, "iron": 5}
	pv["resources"] = {"wood": 5000, "stone": 5000, "iron": 5000}
	pv["units"] = {"spear": 20, "sword": 10, "bow": 15, "light": 5}
	pv["researched"] = {"spear": true, "sword": true}
	gs.set("villages", [pv])
	gs.set("active_village_id", 100)
	gs.set("player", {"id": 1, "name": "Lord46", "tutorial_completed": true, "lord": LordModelScript.default_lord_state()})

	var v_scene := load("res://scenes/Village.tscn") as PackedScene
	var v_node := v_scene.instantiate() as Control
	root.add_child(v_node)
	var prev_scene := current_scene
	current_scene = v_node
	await _tick(3)

	var amb := v_node.get("ambient_layer") as Node2D
	var stats: Dictionary = amb.call("get_ambient_stats") if amb != null else {}
	_assert(
		int(stats.get("smoke_count", 0)) == 14
		and int(stats.get("mine_cart_count", 0)) == 2
		and int(stats.get("sparring_count", 0)) == 6
		and int(stats.get("horse_count", 0)) == 3
		and bool(stats.get("arch_ok", false))
		and amb.get_node_or_null("SoldierPatrol_0") == null,
		"VillageAmbientLayer 6 eklemli asker, 3 eklemli at, 2 büyük vagon ve dumanları kurdu (%s)" % str(stats)
	)

	amb.call("set_ambient_paused", false)
	# 6 askerin 3'ü sağa, 3'ü sola dönük; yumuşak kılıç savurma sürekliliği & tam döngü
	var right_facing := 0
	var left_facing := 0
	for si in range(6):
		var sr := amb.get_node("SparSoldier_%d" % si) as Node2D
		if sr.scale.x > 0.0:
			right_facing += 1
		else:
			left_facing += 1
	_assert(right_facing == 3 and left_facing == 3, "Kışlada 3v3 birbirine dönük asker dizilimi hazır (%d vs %d)" % [right_facing, left_facing])

	var arm0 := amb.get_node("SparSoldier_0/SwordArm") as Sprite2D
	var arm0_start := arm0.rotation
	var max_arm_step := 0.0
	var prev_arm := arm0_start
	for _s in range(90): # 3.0 sn (1/30s adımlarla)
		amb.call("_process", 1.0 / 30.0)
		max_arm_step = maxf(max_arm_step, absf(arm0.rotation - prev_arm))
		prev_arm = arm0.rotation
	_assert(absf(arm0.rotation - arm0_start) <= 0.03 and max_arm_step < 0.35, "Talim askeri kılıç savurması 30FPS akıcı ve döngü kapanışı kusursuz (max_step=%.3f, diff=%.3f)" % [max_arm_step, absf(arm0.rotation - arm0_start)])

	# 3 atın yönü sabit kalmalı ve baş/kuyruk hareketi pürüzsüz kapanmalı
	var h0 := amb.get_node("StableHorse_0") as Node2D
	var h0_neck := amb.get_node("StableHorse_0/NeckHead") as Sprite2D
	var h0_dir0 := signf(h0.scale.x)
	var h0_n0 := h0_neck.rotation
	var flipped := false
	var max_neck_step := 0.0
	var prev_neck := h0_n0
	for _s in range(300): # 10.0 sn tam döngü (1/30s)
		amb.call("_process", 1.0 / 30.0)
		if signf(h0.scale.x) != h0_dir0:
			flipped = true
		max_neck_step = maxf(max_neck_step, absf(h0_neck.rotation - prev_neck))
		prev_neck = h0_neck.rotation
	_assert(not flipped and absf(h0_neck.rotation - h0_n0) <= 0.03 and max_neck_step < 0.05, "Çiftlik atı yön değiştirmeden 30FPS pürüzsüz otlayıp geri kalktı (max_step=%.3f, diff=%.3f)" % [max_neck_step, absf(h0_neck.rotation - h0_n0)])

	var mc0 := amb.get_node("MineCart_0") as Node2D
	_assert(mc0 != null and mc0.scale.x >= 0.58 and mc0.get_node_or_null("SpriteA") != null and mc0.get_node_or_null("SpriteB") != null, "Maden vagonu büyütülmüş ve 3 açılı yumuşak çapraz geçiş katmanlı (scale=%.2f)" % (mc0.scale.x if mc0 != null else 0.0))

	# ------------------------------------------------------------------
	# 3. Kışla İlk Tıklama: input/physics fazında tetiklense bile yanlış konumda açılmamalı
	# ------------------------------------------------------------------
	var bp := v_node.get("building_panel") as Control
	_assert(bp != null, "BuildingPanel mevcut")
	await physics_frame
	bp.call("show_building", pv, "barracks")

	var bad_visible_frame := false
	var visible_rects: Array = []
	for _f in range(6):
		if bp.visible and bp.modulate.a > 0.01:
			visible_rects.append({"pos": bp.position, "size": bp.size, "off_b": bp.offset_bottom})
			if bp.position.x > 40.0 or bp.position.y < 140.0 or absf(bp.offset_bottom - (-256.0)) > 2.0 or bp.size.x > 1060.0 or bp.size.y > 1600.0:
				bad_visible_frame = true
		await process_frame

	var settled_h := bp.size.y
	var settled_pos := bp.position
	var stable_sizes := not visible_rects.is_empty()
	for vr in visible_rects:
		if absf((vr["size"] as Vector2).y - settled_h) > 4.0 or (vr["pos"] as Vector2).distance_to(settled_pos) > 4.0:
			stable_sizes = false
	_assert(not bad_visible_frame and stable_sizes, "Kışla ilk tıklamada (physics/input fazından) sıfır sıçrama ile doğrudan doğru konuma açılıyor (görünür kare=%d, h=%.0f, pos=%s)" % [visible_rects.size(), settled_h, str(settled_pos)])

	current_scene = prev_scene
	v_node.queue_free()
	await _tick(2)

	print("=== BUILD 46 VERIFICATION: %d PASS, %d FAIL ===" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)
