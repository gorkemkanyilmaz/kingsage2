extends SceneTree
## test_queue_fixes.gd — Regresyon testleri:
## 1) Çakışan ID'li bot kuyrukları / cloud sync sonrası kendi kendine iptal olmama (inşaat 4+, eğitim, araştırma)
## 2) Alttaki bina sırasına hızlandırma parşömeni uygulandığında ilk sıradaki inşaatın hızlanması (00:01 donması olmamalı)
## 3) Kaldırılan 3 görevin (q_spy_mission, q_raid_mission, q_train_axe_bow) artık tanımlı olmaması

const VM := preload("res://scripts/model/VillageModel.gd")
const EconomyAPI := preload("res://scripts/sim/economy/EconomyAPI.gd")
const EconomySimulator := preload("res://scripts/sim/economy/EconomySimulator.gd")
const ArmyAPI := preload("res://scripts/sim/army/ArmyAPI.gd")
const ArmySimulator := preload("res://scripts/sim/army/ArmySimulator.gd")

var _passed: int = 0
var _failed: int = 0
var _fail_labels: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		_fail_labels.append(label)
		printerr("FAIL: ", label)


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await process_frame


func _initialize() -> void:
	await _run_tests()
	print("")
	print("==================== QUEUE FIXES ÖZET ====================")
	print("PASS: %d   FAIL: %d" % [_passed, _failed])
	if _failed > 0:
		for lbl in _fail_labels:
			print("  - ", lbl)
	print("==========================================================")
	quit(1 if _failed > 0 else 0)


func _run_tests() -> void:
	var gd := root.get_node_or_null("GameData")
	var gs := root.get_node_or_null("GameState")
	var wm := root.get_node_or_null("WorldManager")
	var sm := root.get_node_or_null("StoreManager")
	var tm := root.get_node_or_null("TutorialManager")
	var qm := root.get_node_or_null("QuestManager")
	var gc := root.get_node_or_null("GameConfig")

	_check(gd != null and gs != null and wm != null and sm != null and qm != null, "Autoloadlar yüklü")
	if gd == null or gs == null or wm == null or sm == null or qm == null:
		return

	gd.call("load_all", true)
	if tm != null:
		tm.set("tutorial_enabled_in_headless", false)
	if gc != null:
		gc.set("speed", 1.0)
		gc.set("unit_speed", 1.0)

	# ------------------------------------------------------------------
	# 1. Çakışan ID'li bot kuyrukları + cloud sync -> kendi kendine iptal OLMAMALI
	# ------------------------------------------------------------------
	gs.call("reset")
	var now := int(Time.get_unix_time_from_system())
	var pv := VM.create(51, "Başkent", 100, 100, "Lord Kuyruk", false)
	pv["buildings"] = {
		"main": 10, "wood": 10, "stone": 10, "iron": 10,
		"farm": 8, "storage": 25, "hide": 1,
		"barracks": 10, "wall": 1, "market": 1,
		"stable": 2, "garage": 0, "smith": 1, "snob": 0, "statue": 0
	}
	pv["resources"] = {"wood": 500000, "stone": 500000, "iron": 500000}
	pv["researched"] = {"spear": true, "sword": false}
	pv["units"] = {"spear": 0}

	var bot_v := VM.create(4, "Bot Kalesi", 105, 105, "Bot Kral", true)
	bot_v["buildings"] = {"main": 5, "stable": 8, "farm": 10, "storage": 10}

	gs.villages = [bot_v, pv]
	gs.active_village_id = 51
	gs.queues = []
	gs.movements = []
	gs.reports = []
	gs.player["name"] = "Lord Kuyruk"
	gs.player["tutorial_completed"] = true
	gs.world["world_id"] = 1
	gs.world["sim_now_unix"] = now

	# Senaryo A: 1 araştırma (sword) + 15 silahtar eğitimi başlat, sonra sunucudan id=1..6 çakışan süresi dolmuş bot kuyruğu gelsin
	var st_a: Dictionary = gs.to_dict()
	var p_v_a: Dictionary = st_a["villages"][1]
	var r_res: Dictionary = ArmyAPI.start_research(p_v_a, "sword", st_a, now)
	var t_res: Dictionary = ArmyAPI.start_training(p_v_a, "spear", 15, st_a, now)
	_check(bool(r_res.get("ok", false)) and bool(t_res.get("ok", false)), "Araştırma + 15 Silahtar eğitimi başlatıldı")
	_check((st_a["queues"] as Array).size() == 2, "Kuyrukta 2 iş (araştırma + eğitim) var")

	# Sur Lv.2, Lv.3, Lv.4, Lv.5 -> Değirmen Lv.9, 10, 11, 12 -> Simyager (garage) Lv.1
	for _i in range(4):
		var b_wall := EconomyAPI.start_build(p_v_a, "wall", st_a)
		_check(bool(b_wall.get("ok", false)), "Sur %d sıraya eklendi" % int(b_wall.get("target_level", -1)))
	for _j in range(4):
		var b_farm := EconomyAPI.start_build(p_v_a, "farm", st_a)
		_check(bool(b_farm.get("ok", false)), "Değirmen %d sıraya eklendi" % int(b_farm.get("target_level", -1)))
	var b_gar := EconomyAPI.start_build(p_v_a, "garage", st_a)
	_check(bool(b_gar.get("ok", false)), "Simyager (garage) sıraya eklendi")
	gs.from_dict(st_a)

	var expected_player_count: int = gs.queues.size()
	_check(expected_player_count == 11, "Toplam 11 oyuncu kuyruk işi (1 araştırma + 1 eğitim + 9 inşaat) oluşturuldu")

	# Sunucudan aynı ID'leri (1..11) kullanan süresi dolmuş bot kuyrukları geldiğini simüle et
	var fake_remote_bot_queues: Array = []
	for cid in range(1, 12):
		fake_remote_bot_queues.append({
			"id": cid,
			"village_id": 4,
			"type": "build",
			"key": "stable",
			"target_level": 9,
			"start_unix": now - 1000,
			"finish_unix": now - 100,
		})
	# İlk olarak bir aktif bot kuyruğu da ekleyelim (id=2 çakışsın, finish_unix gelecekte -> drop edilmese bile id çakışmamalı, hatta now-10 ile bitsin!)
	fake_remote_bot_queues.append({
		"id": 2,
		"village_id": 4,
		"type": "build",
		"key": "wall",
		"target_level": 2,
		"start_unix": now - 40,
		"finish_unix": now - 5,
	})
	var cloud_w := {
		"world_id": 1,
		"last_saved_unix": now,
		"state": {
			"villages": gs.villages.duplicate(true),
			"queues": fake_remote_bot_queues,
			"movements": [],
			"reports": [],
			"messages": [],
			"alliances": [],
			"player": gs.player.duplicate(true),
			"world": gs.world.duplicate(true),
		}
	}
	wm.call("_live_sync_game_state_from_world", cloud_w, "Lord Kuyruk")

	# ID'ler benzersiz olmalı ve simülasyon tick'i sonrası hiçbir oyuncu işi silinmemeli!
	var seen_ids: Dictionary = {}
	var dup_id_found := false
	for q in gs.queues:
		var qid := int((q as Dictionary).get("id", -1))
		if seen_ids.has(qid):
			dup_id_found = true
		seen_ids[qid] = true
	_check(not dup_id_found, "World sync sonrası tüm kuyruk ID'leri benzersiz (çakışma yok)")

	var tick_st: Dictionary = gs.to_dict()
	EconomySimulator.process_tick(tick_st, now, 1.0)
	ArmySimulator.process_tick(tick_st, now, 1.0)
	gs.from_dict(tick_st)

	var p_builds := 0
	var p_train := 0
	var p_res := 0
	for q in gs.queues:
		var qd := q as Dictionary
		if int(qd.get("village_id", -1)) == 51:
			match str(qd.get("type", "")):
				"build": p_builds += 1
				"train": p_train += 1
				"research": p_res += 1
	_check(p_builds == 9 and p_train == 1 and p_res == 1, "Bot kuyrukları tamamlansa bile oyuncunun 9 inşaat, 1 eğitim ve 1 araştırma işi eksiksiz korundu")

	# BuildQueue.cancel_build yanlışlıkla train/research öğesini silememeli
	var train_item_id := -1
	for q in gs.queues:
		var qd := q as Dictionary
		if int(qd.get("village_id", -1)) == 51 and str(qd.get("type", "")) == "train":
			train_item_id = int(qd.get("id", -1))
			break
	var bad_cancel := EconomyAPI.cancel_build(pv, train_item_id, gs.as_live_dict())
	_check(not bool(bad_cancel.get("ok", true)), "EconomyAPI.cancel_build yanlışlıkla 'train' türündeki kuyruğu iptal edemedi")

	# ------------------------------------------------------------------
	# 2. Alttaki bina sırasına hızlandırma -> ilk inşaat hızlanmalı, 00:01 donması olmamalı
	# ------------------------------------------------------------------
	gs.queues = [
		{"id": 901, "village_id": 51, "type": "build", "key": "wall", "target_level": 2, "start_unix": now - 10, "finish_unix": now + 600},
		{"id": 902, "village_id": 51, "type": "build", "key": "wall", "target_level": 3, "start_unix": now + 600, "finish_unix": now + 1500},
		{"id": 903, "village_id": 51, "type": "build", "key": "wall", "target_level": 4, "start_unix": now + 1500, "finish_unix": now + 2700},
	]
	gs.player["scrolls"] = {"build_10m": 3}

	# SpeedupModal 3. sıradaki bina ile açılsa bile baş sıradaki (901) hedeflenmeli
	var modal_script = load("res://ui/SpeedupModal.gd")
	var modal := modal_script.new() as CanvasLayer
	root.add_child(modal)
	modal.call("configure", "build", 903, "Sur (Sv. 4)")
	await _tick(1)
	var modal_tgt: Dictionary = modal.call("_find_target_item")
	_check(int(modal_tgt.get("id", -1)) == 901, "SpeedupModal 3. bina için açılsa da 1. inşaatı (id=901) hedefledi")
	modal.queue_free()
	await _tick(1)

	# 3. binanın target_id'si (903) gönderilerek 10 dk parşömeni kullan -> 1. bina (901) tamamlanmalı, 2. bina (902) tam 900 sn kalmalı (ASLA 00:01 değil!)
	var sp_res: Dictionary = sm.call("apply_scroll_to_queue", "build_10m", "build", 903)
	var after_now := int(sm.call("_current_sim_now"))
	_check(bool(sp_res.get("ok", false)) and bool(sp_res.get("completed", false)), "Alt sıradaki (903) butondan parşömen kullanılınca 1. inşaat hızlandırılıp tamamlandı")

	var rem_b: Array = []
	for q in gs.queues:
		if typeof(q) == TYPE_DICTIONARY and int((q as Dictionary).get("village_id", -1)) == 51 and str((q as Dictionary).get("type", "")) == "build":
			rem_b.append(q)
	_check(rem_b.size() == 2, "Geriye 2 inşaat kaldı (id=902 ve id=903)")
	if rem_b.size() == 2:
		var q2: Dictionary = rem_b[0]
		var q3: Dictionary = rem_b[1]
		var q2_rem := int(q2.get("finish_unix", 0)) - after_now
		var q3_dur := int(q3.get("finish_unix", 0)) - int(q3.get("start_unix", 0))
		_check(int(q2.get("id", -1)) == 902 and q2_rem >= 880 and q2_rem <= 910, "Başa geçen 2. bina (id=902) tam süresi (~900sn) ile akıyor, 00:01 donmadı (kalan=%d)" % q2_rem)
		_check(int(q3.get("id", -1)) == 903 and q3_dur >= 1190 and q3_dur <= 1210, "3. bina (id=903) süresi korundu (~1200sn) ve 00:01 olmadı (süre=%d)" % q3_dur)

	# Şimdi kısmi kısaltma testi: baş inşaat 900sn -> 3. sıra id'siyle 10 dk uygula -> baş inşaat ~300sn kalmalı
	var sp_res2: Dictionary = sm.call("apply_scroll_to_queue", "build_10m", "build", 903)
	var after_now2 := int(sm.call("_current_sim_now"))
	_check(bool(sp_res2.get("ok", false)) and not bool(sp_res2.get("completed", true)), "Kısmi hızlandırmada da 1. sıradaki bina (id=902) kısaltıldı")
	for q in gs.queues:
		var qd := q as Dictionary
		if int(qd.get("id", -1)) == 902:
			var r2 := int(qd.get("finish_unix", 0)) - after_now2
			_check(r2 >= 285 and r2 <= 315, "Baş inşaat ~900sn'den ~300sn'ye indi (kalan=%d)" % r2)
		elif int(qd.get("id", -1)) == 903:
			var d3 := int(qd.get("finish_unix", 0)) - int(qd.get("start_unix", 0))
			_check(d3 >= 1190 and d3 <= 1210, "Sıradaki 3. bina (id=903) kendi süresini korudu ve sadece öne çekildi (süre=%d)" % d3)

	# ------------------------------------------------------------------
	# 3. Kaldırılan 3 görev kontrolü
	# ------------------------------------------------------------------
	var all_q: Array = qm.call("get_all_quest_defs")
	var bad_quests := {"q_spy_mission": false, "q_raid_mission": false, "q_train_axe_bow": false}
	for qd in all_q:
		var qid := str((qd as Dictionary).get("id", ""))
		if bad_quests.has(qid):
			bad_quests[qid] = true
	_check(not bad_quests["q_spy_mission"] and not bad_quests["q_raid_mission"] and not bad_quests["q_train_axe_bow"], "3 görev (q_spy_mission, q_raid_mission, q_train_axe_bow) QuestManager'dan kaldırıldı")
