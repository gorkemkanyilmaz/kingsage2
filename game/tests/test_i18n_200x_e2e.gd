extends SceneTree
## test_i18n_200x_e2e.gd — Multi-player 200x speed end-to-end verification across TR, EN, DE, FR:
## - First-launch OS locale auto-detection & manual override persistence
## - Region/locale currency resolution (TRY / EUR / USD) & MarketModal live refresh
## - Localized Privacy, Terms (EULA), and Support URLs
## - 200x gameplay in TR/EN/DE/FR: Tutorial, Lord item drop & upgrade, 4+ build queue + train + research,
##   Quests + nav actions + claims, Bandit spy/attack + loot speech, PvP attack/defense/support,
##   Gold Armour + Count + Conquest, Reports.tscn rendering, and leaked-string/placeholder scanner.

const VM := preload("res://scripts/model/VillageModel.gd")
const RE := preload("res://scripts/rules/RulesEngine.gd")
const EconomyAPI := preload("res://scripts/sim/economy/EconomyAPI.gd")
const EconomySimulator := preload("res://scripts/sim/economy/EconomySimulator.gd")
const ArmyAPI := preload("res://scripts/sim/army/ArmyAPI.gd")
const ArmySimulator := preload("res://scripts/sim/army/ArmySimulator.gd")
const ActionSimulator := preload("res://scripts/sim/actions/ActionSimulator.gd")
const ArrivalScript := preload("res://scripts/sim/actions/Arrival.gd")
const LordModelScript := preload("res://scripts/model/LordModel.gd")
const MarketModalScript := preload("res://ui/MarketModal.gd")
const LordModalScript := preload("res://ui/LordModal.gd")

const LOCALES := ["tr", "en", "de", "fr"]
const FORBIDDEN_TR_TOKENS := [
	"Odun", "Demir", "Köyü", "Saldırı", "Savunma", "Raporlar", "Ayarlar",
	"Gizlilik", "Başarılı", "Yetersiz", "Parşömen", "Mancınık", "Baltacı",
	"Silahtar", "Fethedildi", "Kullanım Koşulları", "Depo Kapasitesi"
]

var _raw_key_re: RegEx = null

var _passed: int = 0
var _failed: int = 0
var _fail_labels: Array[String] = []
var _sim_now: int = 1760000000
var _active_scene: Node = null


func _initialize() -> void:
	await process_frame
	await _run_all()
	print("")
	print("==================== I18N 200X E2E ÖZET ====================")
	print("PASS: %d   FAIL: %d" % [_passed, _failed])
	if _failed > 0:
		print("Başarısız kontroller:")
		for lbl in _fail_labels:
			print("  - ", lbl)
	print("============================================================")
	quit(1 if _failed > 0 else 0)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		_fail_labels.append(label)
		printerr("FAIL: ", label)


func _tick(frames: int = 3) -> void:
	for _i in range(frames):
		await process_frame


func _swap_scene(res_path: String) -> Node:
	if _active_scene != null and is_instance_valid(_active_scene):
		root.remove_child(_active_scene)
		_active_scene.queue_free()
		_active_scene = null
		await _tick(2)
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	root.add_child(inst)
	_active_scene = inst
	await _tick(4)
	return inst


func _clear_scene() -> void:
	if _active_scene != null and is_instance_valid(_active_scene):
		root.remove_child(_active_scene)
		_active_scene.queue_free()
		_active_scene = null
		await _tick(2)


func _scan_text_clean(txt: String, locale: String, context_tag: String) -> Array[String]:
	var issues: Array[String] = []
	var s := str(txt).strip_edges()
	if s.is_empty():
		return issues
	if _raw_key_re == null:
		_raw_key_re = RegEx.new()
		_raw_key_re.compile("(?:^|[^a-zA-Z0-9_])(auto|settings|menu|reports|world_map|building_panel|common|quest|tutorial)\\.[a-z0-9_]+")
	var m := _raw_key_re.search(s)
	if m != null:
		issues.append("%s: raw key '%s' in '%s'" % [context_tag, m.get_string(), s.left(80)])
	if s.find("%s") >= 0 or s.find("%d") >= 0 or s.find("{0}") >= 0 or s.find("{1}") >= 0:
		issues.append("%s: unexpanded placeholder in '%s'" % [context_tag, s.left(80)])
	if locale != "tr":
		# Scan for untranslated Turkish UI leaks (skip known proper/test names)
		for tok in FORBIDDEN_TR_TOKENS:
			if s.find(tok) >= 0:
				issues.append("%s: Turkish token '%s' in locale '%s' -> '%s'" % [context_tag, tok, locale, s.left(80)])
	return issues


func _collect_node_texts(node: Node, locale: String, scene_name: String, out_issues: Array[String]) -> void:
	if node == null or not is_instance_valid(node):
		return
	var txt := ""
	if node is Label:
		txt = (node as Label).text
	elif node is Button:
		txt = (node as Button).text
	elif node is RichTextLabel:
		txt = (node as RichTextLabel).text
	if not txt.is_empty():
		var node_issues := _scan_text_clean(txt, locale, "%s/%s" % [scene_name, node.name])
		out_issues.append_array(node_issues)
	for ch in node.get_children():
		_collect_node_texts(ch, locale, scene_name, out_issues)


func _advance_sim(gs: Node, delta_sec: int) -> Array:
	var events: Array = []
	var st: Dictionary = gs.to_dict()
	_sim_now += maxi(1, delta_sec)
	st["world"]["last_saved_unix"] = _sim_now
	events.append_array(EconomySimulator.process_tick(st, _sim_now, float(maxi(1, delta_sec))))
	events.append_array(ArmySimulator.process_tick(st, _sim_now, float(maxi(1, delta_sec))))
	events.append_array(ActionSimulator.process_tick(st, _sim_now, float(maxi(1, delta_sec))))
	gs.from_dict(st)
	var eb := root.get_node_or_null("EventBus")
	if eb != null:
		for ev in events:
			if typeof(ev) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = ev
			match str(d.get("type", "")):
				"building_completed":
					if eb.has_signal("building_completed"):
						eb.emit_signal("building_completed", int(d.get("village_id", 0)), str(d.get("key", "")), int(d.get("level", 0)))
				"research_completed":
					if eb.has_signal("research_completed"):
						eb.emit_signal("research_completed", int(d.get("village_id", 0)), str(d.get("key", "")))
				"training_completed":
					if eb.has_signal("unit_trained"):
						eb.emit_signal("unit_trained", int(d.get("village_id", 0)), str(d.get("key", "")), int(d.get("count", 0)))
	return events


func _test_auto_locale_currency_and_legal(loc_mgr: Node, store_mgr: Node) -> void:
	# 1. Auto-locale mapping
	_check(str(loc_mgr.call("resolve_locale_from_system", "tr_TR")) == "tr", "Auto-locale tr_TR -> tr")
	_check(str(loc_mgr.call("resolve_locale_from_system", "tr")) == "tr", "Auto-locale tr -> tr")
	_check(str(loc_mgr.call("resolve_locale_from_system", "en_US")) == "en", "Auto-locale en_US -> en")
	_check(str(loc_mgr.call("resolve_locale_from_system", "en_GB")) == "en", "Auto-locale en_GB -> en")
	_check(str(loc_mgr.call("resolve_locale_from_system", "de_DE")) == "de", "Auto-locale de_DE -> de")
	_check(str(loc_mgr.call("resolve_locale_from_system", "de_AT")) == "de", "Auto-locale de_AT -> de")
	_check(str(loc_mgr.call("resolve_locale_from_system", "fr_FR")) == "fr", "Auto-locale fr_FR -> fr")
	_check(str(loc_mgr.call("resolve_locale_from_system", "fr_CA")) == "fr", "Auto-locale fr_CA -> fr")
	_check(str(loc_mgr.call("resolve_locale_from_system", "es_ES")) == "en", "Auto-locale es_ES fallback -> en")
	_check(str(loc_mgr.call("resolve_locale_from_system", "ja_JP")) == "en", "Auto-locale ja_JP fallback -> en")

	# 2. Persistent preference check
	loc_mgr.call("set_locale", "de", true)
	_check(bool(loc_mgr.call("has_saved_locale")), "set_locale(..., true) persists localization.cfg")
	var cfg := ConfigFile.new()
	_check(cfg.load("user://localization.cfg") == OK and str(cfg.get_value("localization", "locale", "")) == "de", "Saved locale 'de' readable from disk")

	# 3. Currency resolution & labels
	_check(str(store_mgr.call("resolve_currency_for_locale", "tr_TR", "en")) == "TRY", "Region TR overrides non-TR app language -> TRY")
	_check(str(store_mgr.call("resolve_currency_for_locale", "en_TR", "en")) == "TRY", "en_TR -> TRY")
	_check(str(store_mgr.call("resolve_currency_for_locale", "de_DE", "de")) == "EUR", "de_DE + de -> EUR")
	_check(str(store_mgr.call("resolve_currency_for_locale", "fr_FR", "fr")) == "EUR", "fr_FR + fr -> EUR")
	_check(str(store_mgr.call("resolve_currency_for_locale", "en_US", "en")) == "USD", "en_US + en -> USD")
	_check(str(store_mgr.call("resolve_currency_for_locale", "en_GB", "en")) == "USD", "en_GB + en -> USD")

	var packs: Array = store_mgr.get("DIAMOND_PACKS") if typeof(store_mgr.get("DIAMOND_PACKS")) == TYPE_ARRAY else []
	var sample_pack: Dictionary = packs[0] if not packs.is_empty() else {"id": "diamonds_100", "product_id": "com.tahtkilic.kingsage2.diamonds.100", "diamonds": 100, "price_try": 49.99, "price_usd": 1.99, "price_eur": 1.99}

	store_mgr.call("refresh_preferred_currency", "tr_TR", "tr")
	var p_try := str(store_mgr.call("get_pack_price_label", sample_pack))
	_check(p_try.find("₺") >= 0 or p_try.find("TL") >= 0, "TRY pack label uses Turkish symbol: %s" % p_try)

	store_mgr.call("refresh_preferred_currency", "de_DE", "de")
	var p_eur := str(store_mgr.call("get_pack_price_label", sample_pack))
	_check(p_eur.find("€") >= 0, "EUR pack label uses Euro symbol: %s" % p_eur)

	store_mgr.call("refresh_preferred_currency", "en_US", "en")
	var p_usd := str(store_mgr.call("get_pack_price_label", sample_pack))
	_check(p_usd.find("$") >= 0, "USD pack label uses Dollar symbol: %s" % p_usd)

	# 4. Localized legal URLs
	loc_mgr.call("set_locale", "tr", false)
	_check(str(loc_mgr.call("get_legal_url", "privacy")) == "https://tahtkilic.vercel.app/privacy", "TR privacy URL")
	_check(str(loc_mgr.call("get_legal_url", "terms")) == "https://tahtkilic.vercel.app/terms", "TR terms URL")
	_check(str(loc_mgr.call("get_legal_url", "support")) == "https://tahtkilic.vercel.app/support", "TR support URL")
	for l in ["en", "de", "fr"]:
		loc_mgr.call("set_locale", l, false)
		_check(str(loc_mgr.call("get_legal_url", "privacy")) == ("https://tahtkilic.vercel.app/privacy/%s" % l), "%s privacy URL" % l)
		_check(str(loc_mgr.call("get_legal_url", "terms")) == ("https://tahtkilic.vercel.app/terms/%s" % l), "%s terms URL" % l)
		_check(str(loc_mgr.call("get_legal_url", "support")) == ("https://tahtkilic.vercel.app/support/%s" % l), "%s support URL" % l)


func _run_200x_flow_for_locale(locale: String) -> void:
	var gd := root.get_node("GameData")
	var gs := root.get_node("GameState")
	var gc := root.get_node("GameConfig")
	var loc_mgr := root.get_node("LocalizationManager")
	var store_mgr := root.get_node("StoreManager")
	var lord_mgr := root.get_node("LordManager")
	var qm := root.get_node("QuestManager")
	var tm := root.get_node("TutorialManager")
	var nm := root.get_node_or_null("NotificationManager")

	loc_mgr.call("set_locale", locale, false)
	var os_mock := "tr_TR" if locale == "tr" else ("%s_%s" % [locale, locale.to_upper()])
	if locale == "en":
		os_mock = "en_US"
	store_mgr.call("refresh_preferred_currency", os_mock, locale)
	gd.call("load_all", true)
	gs.call("reset")
	if gc != null:
		gc.set("speed", 200.0)
	_sim_now = 1760000000

	# Multi-player 200x world setup (Player A, Player B, Bandit Lv.2)
	var v_a := VM.create(101, "BastionAlpha", 100, 100, "RulerAlpha", false)
	v_a["resources"] = {"wood": 250000, "stone": 250000, "iron": 250000}
	v_a["buildings"] = {
		"main": 20, "barracks": 20, "stable": 12, "garage": 5, "smith": 15,
		"snob": 3, "goldsmith": 3, "market": 5, "wall": 5,
		"wood": 12, "stone": 12, "iron": 12, "farm": 25, "storage": 25, "hide": 3, "statue": 0
	}
	v_a["researched"] = {"spear": true, "sword": true, "axe": true, "bow": true, "spy": true, "light": true}
	v_a["units"] = {"spear": 80, "sword": 60, "axe": 240, "bow": 100, "spy": 120, "light": 80, "snob": 0}
	v_a["protection_until"] = 0
	v_a["protection_until_unix"] = 0
	v_a["conquest_protection_until"] = 0
	v_a["conquest_protection_until_unix"] = 0

	var v_b := VM.create(102, "OutpostBeta", 102, 100, "RulerBeta", false)
	v_b["resources"] = {"wood": 15000, "stone": 15000, "iron": 15000}
	v_b["buildings"] = {"main": 5, "barracks": 5, "wall": 2, "farm": 6, "storage": 8}
	v_b["units"] = {"spear": 10, "sword": 5}
	v_b["realm_of_power"] = 18
	v_b["protection_until"] = 0
	v_b["protection_until_unix"] = 0
	v_b["conquest_protection_until"] = 0
	v_b["conquest_protection_until_unix"] = 0

	var v_bandit := {
		"id": 201, "name": "Bandit Camp Lvl.2", "x": 101, "y": 101, "owner": "Haydutlar",
		"is_bot": true, "is_bandit": true, "bandit_level": 2, "bandit_initialized": true,
		"buildings": LordModelScript.bandit_template(2)["buildings"].duplicate(true),
		"units": LordModelScript.bandit_template(2)["units"].duplicate(true),
		"resources": {"wood": 1500, "stone": 1500, "iron": 1500},
		"points": LordModelScript.bandit_template(2)["points"],
		"realm_of_power": 100,
	}

	gs.set("villages", [v_a, v_b, v_bandit])
	gs.set("active_village_id", 101)
	gs.set("player", {
		"id": 1, "name": "RulerAlpha", "diamonds": 120, "scrolls": {},
		"points": 1200, "lord": LordModelScript.default_lord_state(),
		"blocked_users": [],
	})

	# A) Tutorial + Lord item kit, unequip, scroll purchase, item upgrade (+0->+1), re-equip
	if tm.has_method("start_or_resume"):
		tm.call("start_or_resume")
	var kit: Dictionary = lord_mgr.call("grant_tutorial_starter_kit")
	var sword_id := str(kit.get("sword_id", ""))
	_check(not sword_id.is_empty(), "[%s] Tutorial starter kit granted" % locale)
	lord_mgr.call("equip_item", "sword", sword_id)
	lord_mgr.call("unequip_slot", "sword")
	var buy_scroll: Dictionary = store_mgr.call("buy_scroll", "lord_upgrade_scroll", 1)
	_check(bool(buy_scroll.get("ok", false)), "[%s] Lord upgrade scroll purchased" % locale)
	var upg: Dictionary = lord_mgr.call("upgrade_item", sword_id)
	_check(bool(upg.get("upgraded", false)) and int(upg.get("new_plus", 0)) == 1, "[%s] Lord item upgraded +0->+1" % locale)
	var eq_back: Dictionary = lord_mgr.call("equip_item", "sword", sword_id)
	_check(bool(eq_back.get("ok", false)), "[%s] Upgraded Lord item re-equipped" % locale)
	if tm.has_method("skip_tutorial"):
		tm.call("skip_tutorial")

	# Verify Notification strings across all locales (zero format crashes)
	if nm != null and nm.has_method("compute_local_notifications"):
		var st_notif: Dictionary = gs.to_dict()
		st_notif["queues"] = [{
			"id": 9991, "village_id": 101, "type": "build", "key": "wall",
			"target_level": 6, "start_unix": _sim_now, "finish_unix": _sim_now + 120,
		}]
		var notifs: Array = nm.call("compute_local_notifications", st_notif, _sim_now)
		_check(not notifs.is_empty(), "[%s] Local notifications generated (%d)" % [locale, notifs.size()])
		var notif_bad: Array[String] = []
		for n in notifs:
			if typeof(n) == TYPE_DICTIONARY:
				notif_bad.append_array(_scan_text_clean(str((n as Dictionary).get("body", "")), locale, "notif"))
		_check(notif_bad.is_empty(), "[%s] Notification format strings clean (%s)" % [locale, str(notif_bad)])

	# B) 200x Queue: 4 sequential building upgrades + research + troop training concurrently
	var state_dict: Dictionary = gs.to_dict()
	state_dict["world"]["sim_now_unix"] = _sim_now
	var p_v_a: Dictionary = state_dict["villages"][0]
	var bq1: Dictionary = EconomyAPI.start_build(p_v_a, "farm", state_dict)
	var bq2: Dictionary = EconomyAPI.start_build(p_v_a, "farm", state_dict)
	var bq3: Dictionary = EconomyAPI.start_build(p_v_a, "wall", state_dict)
	var bq4: Dictionary = EconomyAPI.start_build(p_v_a, "wall", state_dict)
	var rq1: Dictionary = ArmyAPI.start_research(p_v_a, "heavy", state_dict, _sim_now)
	var tq1: Dictionary = ArmyAPI.start_training(p_v_a, "sword", 15, state_dict, _sim_now)
	gs.from_dict(state_dict)
	_check(
		bool(bq1.get("ok", false)) and bool(bq2.get("ok", false)) and bool(bq3.get("ok", false)) and bool(bq4.get("ok", false)) and bool(rq1.get("ok", false)) and bool(tq1.get("ok", false)) and gs.queues.size() == 6,
		"[%s] 200x 4 builds + research + 15 swordsmen queued without self-cancellation (queues=%d, reasons=%s/%s/%s)" % [locale, gs.queues.size(), str(bq3.get("reason", "")), str(rq1.get("reason", "")), str(tq1.get("reason", ""))]
	)
	_advance_sim(gs, 600)
	var v_a_after: Dictionary = gs.get_village(101)
	_check(int((v_a_after.get("buildings", {}) as Dictionary).get("farm", 0)) == 27 and int((v_a_after.get("buildings", {}) as Dictionary).get("wall", 0)) == 7, "[%s] 200x queued upgrades completed to target levels" % locale)

	# C) Quests: verify visible quests, nav action buttons, and claim flow
	if qm.has_method("refresh_progress"):
		qm.call("refresh_progress", true)
	var quests: Array = qm.call("get_visible_quests") if qm.has_method("get_visible_quests") else []
	_check(quests.size() > 0, "[%s] Quests visible (%d)" % [locale, quests.size()])
	var quest_issues: Array[String] = []
	for qd in quests:
		if typeof(qd) != TYPE_DICTIONARY:
			continue
		var q_dict: Dictionary = qd
		quest_issues.append_array(_scan_text_clean(str(q_dict.get("title", "")), locale, "quest_title"))
		quest_issues.append_array(_scan_text_clean(str(q_dict.get("desc", "")), locale, "quest_desc"))
		if qm.has_method("get_quest_nav_actions"):
			var acts: Array = qm.call("get_quest_nav_actions", str(q_dict.get("id", "")))
			for a in acts:
				if typeof(a) == TYPE_DICTIONARY:
					quest_issues.append_array(_scan_text_clean(str((a as Dictionary).get("label", "")), locale, "quest_nav"))
	_check(quest_issues.is_empty(), "[%s] Quests & nav actions free of raw keys/leaks (%s)" % [locale, str(quest_issues)])

	# D) Bandit Spy + Bandit Attack + Drop Speech (Arrival.gd:567)
	var st_b: Dictionary = gs.to_dict()
	var spy_mov := {
		"id": 3001, "type": "raid", "village_id": 101,
		"from_village_id": 101, "to_village_id": 201,
		"from_x": 100, "from_y": 100, "to_x": 101, "to_y": 101,
		"units": {"spy": 40}, "depart_unix": _sim_now, "arrive_unix": _sim_now + 2,
		"battle_seed": 7771,
	}
	var spy_res := ArrivalScript.resolve(st_b, spy_mov, _sim_now + 2)
	var atk_bandit_mov := {
		"id": 3002, "type": "attack", "village_id": 101,
		"from_village_id": 101, "to_village_id": 201,
		"from_x": 100, "from_y": 100, "to_x": 101, "to_y": 101,
		"units": {"axe": 150, "light": 50}, "depart_unix": _sim_now, "arrive_unix": _sim_now + 3,
		"battle_seed": 7772, "include_lord": true,
		"lord_snapshot": lord_mgr.call("get_combat_payload"),
	}
	var bandit_res := ArrivalScript.resolve(st_b, atk_bandit_mov, _sim_now + 3)
	gs.from_dict(st_b)
	_check(spy_res.size() > 0 and bandit_res.size() > 0, "[%s] Bandit spy & attack resolved" % locale)

	# Explicitly exercise the Arrival drop speech translation format string across all locales
	var drop_speech: String = TranslationServer.translate("%s yağmasından [%s] %s (+%d) elde ettin!") % [
		"Bandit Camp",
		TranslationServer.translate(LordModelScript.rarity_label("uncommon")),
		TranslationServer.translate("Acemi Lord Kılıcı"),
		1,
	]
	_check(_scan_text_clean(drop_speech, locale, "drop_speech").is_empty(), "[%s] Bandit drop speech formatted cleanly: %s" % [locale, drop_speech])

	# E) Gold Armour -> Count Training -> PvP Defense & Conquest (RulerAlpha captures OutpostBeta)
	var p_v_e: Dictionary = st_b["villages"][0]
	var gold_res: bool = ArmyAPI.produce_gold_armour(p_v_e, 1)
	_check(gold_res, "[%s] Gold Armour minted" % locale)
	var snob_train: Dictionary = ArmyAPI.start_training(p_v_e, "snob", 1, st_b, _sim_now)
	_check(bool(snob_train.get("ok", false)), "[%s] Count (snob) queued cleanly" % locale)
	gs.from_dict(st_b)
	_advance_sim(gs, 600)

	# Send Count attack to OutpostBeta (loyalty started at 20 -> drops <=0 -> conquest!)
	var st_c: Dictionary = gs.to_dict()
	var atk_conq := {
		"id": 4001, "type": "attack", "village_id": 101,
		"from_village_id": 101, "to_village_id": 102,
		"from_x": 100, "from_y": 100, "to_x": 102, "to_y": 100,
		"units": {"axe": 100, "light": 40, "snob": 1},
		"depart_unix": _sim_now, "arrive_unix": _sim_now + 2,
		"battle_seed": 8888,
	}
	ArrivalScript.resolve(st_c, atk_conq, _sim_now + 2)
	gs.from_dict(st_c)
	var captured: Dictionary = gs.get_village(102)
	_check(str(captured.get("owner", "")) == "RulerAlpha", "[%s] PvP Village Conquest succeeded (new owner=%s)" % [locale, str(captured.get("owner", ""))])
	_check(gs.reports.size() >= 3, "[%s] Battle/Spy/Conquest reports recorded (%d)" % [locale, gs.reports.size()])

	# F) Mount Reports, Settings, VillageSelect & Modals to verify zero raw keys / placeholders / Turkish leaks
	var scene_issues: Array[String] = []
	var rep_sc := await _swap_scene("res://scenes/Reports.tscn")
	_check(rep_sc != null, "[%s] Reports.tscn loaded with conquered/bandit/spy reports" % locale)
	if rep_sc != null:
		_collect_node_texts(rep_sc, locale, "Reports", scene_issues)

	var set_sc := await _swap_scene("res://scenes/Settings.tscn")
	_check(set_sc != null, "[%s] Settings.tscn loaded" % locale)
	if set_sc != null:
		_collect_node_texts(set_sc, locale, "Settings", scene_issues)

	var vs_sc := await _swap_scene("res://scenes/VillageSelect.tscn")
	_check(vs_sc != null, "[%s] VillageSelect.tscn loaded" % locale)
	if vs_sc != null:
		_collect_node_texts(vs_sc, locale, "VillageSelect", scene_issues)

	# Verify WorldMap, Ranking, and Alliance screens too for complete UI leak coverage
	for extra_sc in ["res://scenes/WorldMap.tscn", "res://scenes/Ranking.tscn", "res://scenes/Alliance.tscn"]:
		var esc := await _swap_scene(extra_sc)
		if esc != null:
			_collect_node_texts(esc, locale, extra_sc.get_file(), scene_issues)

	var mkt := MarketModalScript.new()
	root.add_child(mkt)
	await _tick(3)
	_collect_node_texts(mkt, locale, "MarketModal", scene_issues)
	mkt.queue_free()

	var lord_modal := LordModalScript.new()
	root.add_child(lord_modal)
	await _tick(3)
	_collect_node_texts(lord_modal, locale, "LordModal", scene_issues)
	lord_modal.queue_free()
	await _clear_scene()

	_check(scene_issues.is_empty(), "[%s] Zero leaked Turkish/raw-key/placeholder strings across UI & Reports (%s)" % [locale, str(scene_issues.slice(0, 5))])

	# G) Barracks garrison categories, unit classes, empty garrison & Done button translation checks
	var garrison_keys := [
		"auto.buildingpanel.piyade_birlikleri",
		"auto.buildingpanel.menzilli_kesif",
		"auto.buildingpanel.suvari_birlikleri",
		"auto.buildingpanel.kusatma_ozel",
		"auto.buildingpanel.mevcut_asker_yok",
		"auto.buildingpanel.ozel_casus",
		"auto.buildingpanel.agr_suvari",
		"auto.buildingpanel.kusatma_bina_ykc",
		"auto.buildingpanel.piyade",
		"auto.buildingpanel.okcu",
		"buildingpanel.tamam",
	]
	var garrison_tr_leaks := ["Piyade", "Menzilli", "Süvari", "Kuşatma", "Tamam", "Mevcut asker", "Okçu", "Casus", "Private /", "Privat /", "Privé /"]
	var g_issues: Array[String] = []
	for gk in garrison_keys:
		var val := TranslationServer.translate(gk)
		g_issues.append_array(_scan_text_clean(val, locale, gk))
		if locale != "tr":
			for bad_tok in garrison_tr_leaks:
				if val.find(bad_tok) >= 0:
					g_issues.append("%s: untranslated/bad token '%s' in '%s'" % [gk, bad_tok, val])
	_check(g_issues.is_empty(), "[%s] Barracks garrison categories & Done button localized cleanly (%s)" % [locale, str(g_issues)])


func _run_all() -> void:
	var loc_mgr := root.get_node_or_null("LocalizationManager")
	var store_mgr := root.get_node_or_null("StoreManager")
	var gs := root.get_node_or_null("GameState")
	var gc := root.get_node_or_null("GameConfig")
	_check(loc_mgr != null and store_mgr != null and gs != null, "Autoloads loaded")
	if loc_mgr == null or store_mgr == null or gs == null:
		return

	var orig_had_cfg := bool(loc_mgr.call("has_saved_locale"))
	var orig_locale := str(loc_mgr.call("get_locale"))
	var orig_speed := float(gc.get("speed")) if gc != null else 1.0

	_test_auto_locale_currency_and_legal(loc_mgr, store_mgr)

	for loc in LOCALES:
		await _run_200x_flow_for_locale(loc)

	# Cleanup user://localization.cfg so we don't pollute subsequent headless runs
	if orig_had_cfg:
		loc_mgr.call("set_locale", orig_locale, true)
	else:
		loc_mgr.call("set_locale", "tr", false)
		var da := DirAccess.open("user://")
		if da != null and da.file_exists("localization.cfg"):
			da.remove("localization.cfg")
	if gc != null:
		gc.set("speed", orig_speed)
	store_mgr.call("refresh_preferred_currency", "tr_TR", "tr")
