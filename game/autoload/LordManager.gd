extends Node
## LordManager — Lord (Kahraman) durumu, 13 ekipman slotu, envanter tekilliği,
## +0..+8 geliştirme mekaniği, parşömen satın alma, yaralanma/iyileşme ve konuşma balonu kuyruğu.

signal lord_changed()
signal speech_queued(entry: Dictionary)
signal upgrade_finished(result: Dictionary)
signal lord_recovered()

const LordModelScript := preload("res://scripts/model/LordModel.gd")
const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")

const MAX_SPEECH_QUEUE := 12

var _tick_accum: float = 0.0
var _recovery_hook_connected: bool = false


func _ready() -> void:
	ensure_lord_state()
	call_deferred("_connect_hooks")


func _connect_hooks() -> void:
	if _recovery_hook_connected:
		return
	var eb := _autoload("EventBus")
	if eb != null and eb.has_signal("state_changed") and not eb.state_changed.is_connected(_on_state_changed):
		eb.state_changed.connect(_on_state_changed)
		_recovery_hook_connected = true


func _process(delta: float) -> void:
	_tick_accum += delta
	if _tick_accum < 5.0:
		return
	_tick_accum = 0.0
	var gs := _autoload("GameState")
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return
	var ld_raw = (gs.get("player") as Dictionary).get("lord")
	if typeof(ld_raw) != TYPE_DICTIONARY or int((ld_raw as Dictionary).get("injured_until_unix", 0)) <= 0:
		return
	tick_recovery()


func _autoload(node_name: String) -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.get_node_or_null(node_name)
	return null


func _now_unix() -> int:
	var real_now := int(Time.get_unix_time_from_system())
	var gs := _autoload("GameState")
	if gs != null and typeof(gs.get("world")) == TYPE_DICTIONARY:
		var w := gs.get("world") as Dictionary
		var sim_now := int(w.get("sim_now_unix", 0))
		if sim_now > real_now:
			return sim_now
	return real_now


func _persist_and_notify(emit_bus: bool = true) -> void:
	var gs := _autoload("GameState")
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		var p := gs.get("player") as Dictionary
		var ld := ensure_lord_state()
		ld["updated_unix"] = _now_unix()
		p["lord"] = ld
		if typeof(p.get("scrolls")) != TYPE_DICTIONARY:
			p["scrolls"] = {}
		var sc_cnt := maxi(0, int(ld.get("upgrade_scrolls", 0)))
		var p_scrolls := p["scrolls"] as Dictionary
		if sc_cnt > 0:
			p_scrolls["lord_upgrade_scroll"] = sc_cnt
		else:
			p_scrolls.erase("lord_upgrade_scroll")
	var sm_store := _autoload("StoreManager")
	if sm_store != null and sm_store.has_method("_sync_cached_wallet"):
		sm_store.call("_sync_cached_wallet")
	var wm := _autoload("WorldManager")
	if wm != null and wm.has_method("notify_local_mutation"):
		wm.call("notify_local_mutation")
	if wm != null and wm.has_method("request_save_active_world"):
		wm.call("request_save_active_world", true)
	var sm := _autoload("SaveManager")
	if sm != null and sm.has_method("request_save_game"):
		sm.call("request_save_game")
	lord_changed.emit()
	if emit_bus:
		var eb := _autoload("EventBus")
		if eb != null and eb.has_signal("state_changed"):
			eb.state_changed.emit()


func _on_state_changed() -> void:
	var ld := ensure_lord_state()
	lord_changed.emit()
	var q := ld.get("speech_queue", []) as Array
	if not q.is_empty():
		speech_queued.emit(q[0] as Dictionary)


func ensure_lord_state() -> Dictionary:
	var gs := _autoload("GameState")
	if gs == null:
		return LordModelScript.default_lord_state()
	if typeof(gs.get("player")) != TYPE_DICTIONARY:
		gs.set("player", {})
	var p := gs.get("player") as Dictionary
	var cleaned := LordModelScript.ensure_state_dict(p.get("lord", null))
	p["lord"] = cleaned
	return cleaned


func get_lord_state() -> Dictionary:
	return ensure_lord_state()


func get_lord_stats() -> Dictionary:
	return LordModelScript.compute_lord_stats(ensure_lord_state())


func get_scroll_count() -> int:
	return maxi(0, int(ensure_lord_state().get("upgrade_scrolls", 0)))


func add_upgrade_scrolls(qty: int) -> int:
	if qty <= 0:
		return get_scroll_count()
	var ld := ensure_lord_state()
	ld["upgrade_scrolls"] = maxi(0, int(ld.get("upgrade_scrolls", 0))) + qty
	_persist_and_notify(true)
	return int(ld["upgrade_scrolls"])


func is_injured(now_u: int = 0) -> bool:
	var now := now_u if now_u > 0 else _now_unix()
	var ld := ensure_lord_state()
	return int(ld.get("injured_until_unix", 0)) > now


func get_injury_remaining_secs(now_u: int = 0) -> int:
	var now := now_u if now_u > 0 else _now_unix()
	var ld := ensure_lord_state()
	return maxi(0, int(ld.get("injured_until_unix", 0)) - now)


func get_equipped_item(slot_key: String) -> Dictionary:
	var ld := ensure_lord_state()
	var eq := ld.get("equipped", {}) as Dictionary
	var iid := str(eq.get(slot_key, ""))
	if iid.is_empty():
		return {}
	return LordModelScript.find_item_in_list(ld.get("inventory", []) as Array, iid)


func get_item_by_id(item_id: String) -> Dictionary:
	var ld := ensure_lord_state()
	return LordModelScript.find_item_in_list(ld.get("inventory", []) as Array, item_id)


func get_unequipped_items(slot_type_filter: String = "") -> Array[Dictionary]:
	return LordModelScript.get_unequipped_inventory(ensure_lord_state(), slot_type_filter)


func equip_item(slot_key: String, item_id: String) -> Dictionary:
	var ld := ensure_lord_state()
	var sdef := LordModelScript.get_slot_def(slot_key)
	if sdef.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Geçersiz ekipman slotu.")}
	var item := LordModelScript.find_item_in_list(ld["inventory"] as Array, item_id)
	if item.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Eşya envanterde bulunamadı.")}
	if str(item.get("slot_type", "")) != str(sdef.get("slot_type", "")):
		return {"ok": false, "error": TranslationServer.translate("Bu eşya %s slotuna takılamaz.") % str(sdef.get("name", slot_key))}

	var eq := ld["equipped"] as Dictionary
	# Aynı item başka slotta takılıysa önce oradan çıkar (kopyalama/çift takma imkansız)
	var old_slot := LordModelScript.equipped_slot_of(ld, item_id)
	if not old_slot.is_empty():
		eq[old_slot] = ""
	eq[slot_key] = item_id
	_persist_and_notify(false)
	return {"ok": true, "slot_key": slot_key, "item": item, "stats": LordModelScript.compute_lord_stats(ld)}


func unequip_slot(slot_key: String) -> Dictionary:
	var ld := ensure_lord_state()
	var sdef := LordModelScript.get_slot_def(slot_key)
	if sdef.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Geçersiz ekipman slotu.")}
	var eq := ld["equipped"] as Dictionary
	var iid := str(eq.get(slot_key, ""))
	if iid.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Bu slotta takılı eşya yok.")}
	eq[slot_key] = ""
	_persist_and_notify(false)
	return {"ok": true, "slot_key": slot_key, "stats": LordModelScript.compute_lord_stats(ld)}


func preview_upgrade(item_id: String) -> Dictionary:
	var ld := ensure_lord_state()
	var item := LordModelScript.find_item_in_list(ld["inventory"] as Array, item_id)
	if item.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Eşya bulunamadı.")}
	if LordModelScript.is_item_equipped(ld, item_id):
		return {"ok": false, "error": TranslationServer.translate("Takılı eşya geliştirilemez. Önce eşyayı çıkarın.")}
	var cur_plus := int(item.get("plus", 0))
	if cur_plus >= LordModelScript.MAX_PLUS:
		return {"ok": false, "error": TranslationServer.translate("Bu eşya maksimum (+%d) seviyede.") % LordModelScript.MAX_PLUS}
	var next_plus := cur_plus + 1
	var rate := LordModelScript.upgrade_rate_for_plus(cur_plus)
	return {
		"ok": true,
		"item": item.duplicate(true),
		"cur_plus": cur_plus,
		"next_plus": next_plus,
		"rate": rate,
		"destroys_on_fail": rate < 100,
		"current_stats": LordModelScript.compute_item_stats(item, cur_plus),
		"preview_stats": LordModelScript.compute_item_stats(item, next_plus),
	}


func upgrade_item(item_id: String, force_roll: int = -1) -> Dictionary:
	var ld := ensure_lord_state()
	var inv := ld["inventory"] as Array
	var item_idx := -1
	for i in range(inv.size()):
		if typeof(inv[i]) == TYPE_DICTIONARY and str((inv[i] as Dictionary).get("id", "")) == item_id:
			item_idx = i
			break
	if item_idx < 0:
		return {"ok": false, "error": TranslationServer.translate("Eşya envanterde bulunamadı.")}
	if LordModelScript.is_item_equipped(ld, item_id):
		return {"ok": false, "error": TranslationServer.translate("Takılı eşyalar geliştirilemez. Önce eşyayı çıkarın.")}

	var item := inv[item_idx] as Dictionary
	var cur_plus := int(item.get("plus", 0))
	if cur_plus >= LordModelScript.MAX_PLUS:
		return {"ok": false, "error": TranslationServer.translate("Eşya zaten maksimum (+%d) seviyede.") % LordModelScript.MAX_PLUS}

	var scrolls := maxi(0, int(ld.get("upgrade_scrolls", 0)))
	if scrolls < 1:
		return {"ok": false, "error": TranslationServer.translate("Envanterde Geliştirme Parşömeni yok.")}

	var rate := LordModelScript.upgrade_rate_for_plus(cur_plus)
	var roll := force_roll
	if roll < 1 or roll > 100:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		roll = rng.randi_range(1, 100)

	# Önce parşömeni tüket (kopyalama koruması)
	var next_scrolls := maxi(0, scrolls - 1)
	ld["upgrade_scrolls"] = next_scrolls
	var gs := _autoload("GameState")
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		var p := gs.get("player") as Dictionary
		if typeof(p.get("scrolls")) != TYPE_DICTIONARY:
			p["scrolls"] = {}
		var p_scrolls := p["scrolls"] as Dictionary
		if next_scrolls > 0:
			p_scrolls["lord_upgrade_scroll"] = next_scrolls
		else:
			p_scrolls.erase("lord_upgrade_scroll")

	var success := roll <= rate
	var res: Dictionary
	if success:
		var new_plus := cur_plus + 1
		item["plus"] = new_plus
		res = {
			"ok": true,
			"upgraded": true,
			"destroyed": false,
			"rate": rate,
			"roll": roll,
			"old_plus": cur_plus,
			"new_plus": new_plus,
			"scrolls_left": int(ld["upgrade_scrolls"]),
			"item": item.duplicate(true),
		}
	else:
		# Başarısız: eşya ve parşömen kalıcı olarak yanar/yok olur
		inv.remove_at(item_idx)
		res = {
			"ok": true,
			"upgraded": false,
			"destroyed": true,
			"rate": rate,
			"roll": roll,
			"old_plus": cur_plus,
			"new_plus": -1,
			"scrolls_left": int(ld["upgrade_scrolls"]),
			"item": item.duplicate(true),
		}

	if DisplayServer.get_name() != "headless":
		var net := _autoload("NetworkManager")
		if net != null and not str(net.get("auth_token")).is_empty() and net.has_method("api_request"):
			net.api_request("/api/store/use_scroll", HTTPClient.METHOD_POST, {
				"scroll_id": "lord_upgrade_scroll",
				"category": "lord",
			}, Callable())

	_persist_and_notify(true)
	upgrade_finished.emit(res)
	return res


func buy_scroll_with_resources() -> Dictionary:
	var gs := _autoload("GameState")
	if gs == null or not gs.has_method("get_active_village"):
		return {"ok": false, "error": TranslationServer.translate("Aktif köy bulunamadı.")}
	var v: Dictionary = gs.call("get_active_village")
	if v.is_empty():
		return {"ok": false, "error": TranslationServer.translate("Aktif köy bulunamadı.")}
	if typeof(v.get("resources")) != TYPE_DICTIONARY:
		return {"ok": false, "error": TranslationServer.translate("Köy deposu hazır değil.")}
	var res := v["resources"] as Dictionary
	var cost: Dictionary = LordModelScript.SCROLL_RESOURCE_COST
	for rk in ["wood", "stone", "iron"]:
		var need := int(cost.get(rk, 5000))
		var have := int(floor(float(res.get(rk, 0))))
		if have < need:
			return {"ok": false, "error": TranslationServer.translate("Yetersiz hammadde! Her hammaddeden 5.000 adet gerekir.")}

	for rk in ["wood", "stone", "iron"]:
		var need := int(cost.get(rk, 5000))
		res[rk] = maxi(0.0, float(res.get(rk, 0)) - float(need))

	var ld := ensure_lord_state()
	ld["upgrade_scrolls"] = maxi(0, int(ld.get("upgrade_scrolls", 0))) + 1
	var vid := int(v.get("id", -1))
	if gs.has_method("_emit_resources_changed"):
		gs.call("_emit_resources_changed", vid)
	_persist_and_notify(true)
	return {"ok": true, "scrolls_left": int(ld["upgrade_scrolls"]), "error": ""}


func grant_bandit_drop(bandit_level: int, village_name: String = "", seed_hint: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var rng := RandomNumberGenerator.new()
	if seed_hint != 0:
		rng.seed = seed_hint
	else:
		rng.randomize()
	var seq := maxi(1, int(ld.get("next_item_seq", 1)))
	ld["next_item_seq"] = seq + 1
	var item := LordModelScript.roll_bandit_drop(bandit_level, rng, seq, village_name, _now_unix())
	(ld["inventory"] as Array).append(item)

	var prev_hi := int(ld.get("highest_bandit_cleared", 0))
	var lvl := clampi(bandit_level, 1, 10)
	if lvl > prev_hi:
		ld["highest_bandit_cleared"] = lvl
		if lvl < 10 and (lvl == 3 or lvl == 5 or lvl == 7):
			push_speech(
				"bandit_unlock",
				tr("Yeni Haydut Seviyesi!"),
				tr("Sv.%d Haydut Köyünü aştın! Haritada Sv.%d+ köylerinden daha nadir ganimet düşürebilirsin.") % [lvl, lvl + 1],
				"lord_screen",
				""
			)

	var rar_tr := tr(LordModelScript.rarity_label(str(item.get("rarity", "common"))))
	push_speech(
		"item_drop",
		tr("Yeni Ekipman Kazandın!"),
		tr("%s yağmasından [%s] %s (+%d) elde ettin!") % [
			village_name if not village_name.is_empty() else (tr("Haydut Köyü Sv.%d") % lvl),
			rar_tr,
			tr(str(item.get("name", tr("Ekipman")))),
			int(item.get("plus", 0)),
		],
		"item_detail",
		str(item.get("id", ""))
	)
	_persist_and_notify(true)
	return item


func grant_minigame_accessory(slot_type: String = "", rarity: String = "uncommon", plus: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var st := slot_type
	if not (st in LordModelScript.ACCESSORY_SLOTS):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		st = LordModelScript.ACCESSORY_SLOTS[rng.randi_range(0, LordModelScript.ACCESSORY_SLOTS.size() - 1)]
	var seq := maxi(1, int(ld.get("next_item_seq", 1)))
	ld["next_item_seq"] = seq + 1
	var item := LordModelScript.create_item(st, rarity, plus, seq, tr("Mini Oyun Ödülü"), _now_unix())
	(ld["inventory"] as Array).append(item)
	push_speech(
		"minigame_reward",
		tr("Mini Oyun Aksesuarı!"),
		tr("[%s] %s (+%d) Lord envanterine eklendi!") % [
			tr(LordModelScript.rarity_label(str(item.get("rarity", "uncommon")))),
			tr(str(item.get("name", tr("Aksesuar")))),
			int(item.get("plus", 0)),
		],
		"item_detail",
		str(item.get("id", ""))
	)
	_persist_and_notify(true)
	return item


func grant_tutorial_starter_kit() -> Dictionary:
	var ld := ensure_lord_state()
	if bool(ld.get("tutorial_kit_granted", false)):
		return {
			"ok": true,
			"already_granted": true,
			"sword_id": _find_starter_item_id(ld, "sword"),
			"boots_id": _find_starter_item_id(ld, "boots"),
			"earring_id": _find_starter_item_id(ld, "earring"),
			"items": [],
		}

	ld["tutorial_kit_granted"] = true
	var seq := maxi(1, int(ld.get("next_item_seq", 1)))
	var sword := LordModelScript.create_item("sword", "common", 0, seq, "Eğitim Başlangıcı", _now_unix())
	sword["name"] = "Acemi Lord Kılıcı"
	ld["tutorial_sword_id"] = str(sword.get("id", ""))
	seq += 1
	var boots := LordModelScript.create_item("boots", "common", 0, seq, "Eğitim Başlangıcı", _now_unix())
	boots["name"] = "Acemi Lord Çizmesi"
	seq += 1
	var earring := LordModelScript.create_item("earring", "common", 0, seq, "Eğitim Başlangıcı", _now_unix())
	earring["name"] = "Acemi Lord Küpesi"
	seq += 1
	ld["next_item_seq"] = seq

	var inv := ld["inventory"] as Array
	inv.append(sword)
	inv.append(boots)
	inv.append(earring)

	_persist_and_notify(true)
	return {
		"ok": true,
		"already_granted": false,
		"sword_id": str(sword.get("id", "")),
		"boots_id": str(boots.get("id", "")),
		"earring_id": str(earring.get("id", "")),
		"items": [sword, boots, earring],
	}


func _find_starter_item_id(ld: Dictionary, slot_type: String) -> String:
	var inv := ld.get("inventory", []) as Array
	for it in inv:
		if typeof(it) == TYPE_DICTIONARY and str((it as Dictionary).get("slot_type", "")) == slot_type:
			return str((it as Dictionary).get("id", ""))
	return ""


func injure_lord(loss_ratio: float = 0.5, now_u: int = 0) -> int:
	var now := now_u if now_u > 0 else _now_unix()
	var dur := clampi(
		int(round(lerpf(float(LordModelScript.INJURY_MIN_SECONDS), float(LordModelScript.INJURY_MAX_SECONDS), clampf(loss_ratio, 0.0, 1.0)))),
		LordModelScript.INJURY_MIN_SECONDS,
		LordModelScript.INJURY_MAX_SECONDS
	)
	var ld := ensure_lord_state()
	var until := now + dur
	ld["injured_until_unix"] = maxi(int(ld.get("injured_until_unix", 0)), until)
	ld["last_injury_duration"] = dur
	ld["recovery_notified_until"] = 0
	var mins := int(ceil(float(dur) / 60.0))
	push_speech(
		"lord_injured",
		tr("Lord Yaralandı!"),
		tr("Savaşta ağır darbe aldım. Ekipmanlarım güvende ancak %d dakika iyileşmem gerekiyor.") % mins,
		"lord_screen",
		""
	)
	_persist_and_notify(true)
	return int(ld["injured_until_unix"])


func tick_recovery(now_u: int = 0) -> bool:
	var gs := _autoload("GameState")
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return false
	var ld := ensure_lord_state()
	var until := int(ld.get("injured_until_unix", 0))
	if until <= 0:
		return false
	var now := now_u if now_u > 0 else _now_unix()
	if now < until:
		return false
	ld["injured_until_unix"] = 0
	ld["last_injury_duration"] = 0
	if int(ld.get("recovery_notified_until", 0)) != until:
		ld["recovery_notified_until"] = until
		push_speech(
			"lord_recovered",
			tr("Lord İyileşti!"),
			tr("Yaralarım tamamen kapandı, tekrar seferlere liderlik etmeye hazırım!"),
			"lord_screen",
			""
		)
	_persist_and_notify(true)
	lord_recovered.emit()
	return true


# --- Konuşma Balonu Bildirim Kuyruğu ---------------------------------------

func push_speech(type: String, title: String, text: String, target_action: String = "lord_screen", item_id: String = "") -> void:
	var ld := ensure_lord_state()
	var q := ld.get("speech_queue", []) as Array
	# Arka arkaya birebir aynı bildirimi tekrar kuyruğa sokma
	if not q.is_empty():
		var last := q[q.size() - 1] as Dictionary
		if str(last.get("type", "")) == type and str(last.get("text", "")) == text:
			return
	var entry := {
		"id": "%s_%d_%d" % [type, _now_unix(), q.size()],
		"type": type,
		"title": title,
		"text": text,
		"target_action": target_action,
		"item_id": item_id,
		"created_unix": _now_unix(),
	}
	q.append(entry)
	while q.size() > MAX_SPEECH_QUEUE:
		q.remove_at(0)
	speech_queued.emit(entry)
	lord_changed.emit()


func peek_speech() -> Dictionary:
	var ld := ensure_lord_state()
	var q := ld.get("speech_queue", []) as Array
	if q.is_empty():
		return {}
	return (q[0] as Dictionary).duplicate(true)


func dismiss_current_speech() -> void:
	var ld := ensure_lord_state()
	var q := ld.get("speech_queue", []) as Array
	if q.is_empty():
		return
	q.remove_at(0)
	_persist_and_notify(false)


func get_speech_count() -> int:
	var ld := ensure_lord_state()
	return (ld.get("speech_queue", []) as Array).size()


func get_combat_payload(now_u: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var now := now_u if now_u > 0 else _now_unix()
	if int(ld.get("injured_until_unix", 0)) > now:
		return {"present": false}
	var st := LordModelScript.compute_lord_stats(ld)
	st["present"] = true
	return st


# --- Lord'un Avı Mini Oyun Entegrasyonu -------------------------------------

func get_hunt_status(now_u: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var prev_energy := int(ld.get("hunt_energy", -1))
	var prev_upd := int(ld.get("hunt_energy_updated_unix", -1))
	var now := now_u if now_u > 0 else _now_unix()
	var e_info: Dictionary = LordHuntModelScript.sync_energy(ld, now)
	if int(ld.get("hunt_energy", 0)) != prev_energy or int(ld.get("hunt_energy_updated_unix", 0)) != prev_upd:
		_persist_and_notify(false)
	var combat: Dictionary = LordHuntModelScript.compute_hunt_combat_stats(ld)
	var unlocked_m := clampi(int(ld.get("hunt_unlocked_map", 1)), 1, LordHuntModelScript.TOTAL_MAPS)
	var selected_m := unlocked_m
	return {
		"energy": int(e_info.get("energy", 0)),
		"max_energy": int(e_info.get("max_energy", LordHuntModelScript.MAX_ENERGY)),
		"next_regen_secs": int(e_info.get("next_regen_secs", 0)),
		"regen_amount": int(e_info.get("regen_amount", LordHuntModelScript.REGEN_AMOUNT)),
		"regen_interval_sec": int(e_info.get("regen_interval_sec", LordHuntModelScript.REGEN_INTERVAL_SEC)),
		"entry_cost": LordHuntModelScript.ENTRY_COST,
		"can_enter": bool(e_info.get("can_enter", false)),
		"gems": maxi(0, int(ld.get("hunt_gems", 0))),
		"best_room": maxi(0, int(ld.get("hunt_best_room", 0))),
		"boss_kills": maxi(0, int(ld.get("hunt_boss_kills", 0))),
		"unlocked_map": unlocked_m,
		"selected_map": selected_m,
		"total_maps": LordHuntModelScript.TOTAL_MAPS,
		"tutorial_done": bool(ld.get("hunt_tutorial_done", false)),
		"first_craft_done": bool(ld.get("hunt_first_craft_done", false)),
		"combat": combat,
		"active_run": (ld.get("hunt_active_run", {}) as Dictionary).duplicate(true),
	}


func set_hunt_tutorial_done(done: bool = true) -> void:
	var ld := ensure_lord_state()
	ld["hunt_tutorial_done"] = done
	_persist_and_notify(true)


func set_selected_hunt_map(map_index: int) -> int:
	var ld := ensure_lord_state()
	var unlocked_m := clampi(int(ld.get("hunt_unlocked_map", 1)), 1, LordHuntModelScript.TOTAL_MAPS)
	var sel := clampi(map_index, unlocked_m, unlocked_m)
	ld["hunt_selected_map"] = sel
	_persist_and_notify(true)
	return sel


func get_hunt_gems() -> int:
	return maxi(0, int(ensure_lord_state().get("hunt_gems", 0)))


func start_hunt_run(now_u: int = 0, run_id_override: String = "", map_index: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var now := now_u if now_u > 0 else _now_unix()
	var unlocked_m := clampi(int(ld.get("hunt_unlocked_map", 1)), 1, LordHuntModelScript.TOTAL_MAPS)
	var req_map := map_index if map_index > 0 else unlocked_m
	if req_map > unlocked_m or req_map < 1 or req_map > LordHuntModelScript.TOTAL_MAPS:
		return {
			"ok": false,
			"locked_map": true,
			"unlocked_map": unlocked_m,
			"requested_map": req_map,
			"error": tr("hunt.err.map_locked") % maxi(1, req_map - 1),
		}
	if req_map < unlocked_m:
		return {
			"ok": false,
			"already_cleared": true,
			"unlocked_map": unlocked_m,
			"requested_map": req_map,
			"error": tr("hunt.err.map_already_cleared") % [req_map, unlocked_m],
		}
	ld["hunt_selected_map"] = unlocked_m
	var e_info: Dictionary = LordHuntModelScript.sync_energy(ld, now)
	var cur_e := int(e_info.get("energy", 0))
	if cur_e < LordHuntModelScript.ENTRY_COST:
		return {
			"ok": false,
			"error": tr("hunt.err.insufficient_energy"),
			"energy": cur_e,
			"next_regen_secs": int(e_info.get("next_regen_secs", 0)),
		}
	var was_full := cur_e >= LordHuntModelScript.MAX_ENERGY
	var next_e := cur_e - LordHuntModelScript.ENTRY_COST
	ld["hunt_energy"] = next_e
	if was_full or int(ld.get("hunt_energy_updated_unix", 0)) <= 0:
		ld["hunt_energy_updated_unix"] = now

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var rid := run_id_override.strip_edges()
	if rid.is_empty():
		rid = "hunt_%d_%d" % [now, rng.randi_range(100000, 999999)]

	var active_run := {
		"run_id": rid,
		"started_unix": now,
		"map_index": req_map,
		"room_index": 1,
		"pending_gems": 0,
		"claimed": false,
	}
	ld["hunt_active_run"] = active_run

	if DisplayServer.get_name() != "headless":
		var net := _autoload("NetworkManager")
		if net != null and not str(net.get("auth_token")).is_empty() and net.has_method("api_request"):
			net.api_request("/api/hunt/start", HTTPClient.METHOD_POST, {
				"run_id": rid,
				"started_unix": now,
				"map_index": req_map,
			}, Callable())

	_persist_and_notify(true)
	var after_info: Dictionary = LordHuntModelScript.sync_energy(ld, now)
	return {
		"ok": true,
		"run_id": rid,
		"map_index": req_map,
		"unlocked_map": unlocked_m,
		"energy": int(after_info.get("energy", next_e)),
		"next_regen_secs": int(after_info.get("next_regen_secs", 0)),
		"combat": LordHuntModelScript.compute_hunt_combat_stats(ld),
	}


func refill_hunt_energy(now_u: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var now := now_u if now_u > 0 else _now_unix()
	var e_info: Dictionary = LordHuntModelScript.sync_energy(ld, now)
	var cur_e := int(e_info.get("energy", 0))
	if cur_e >= LordHuntModelScript.MAX_ENERGY:
		return {
			"ok": false,
			"error": tr("hunt.energy_full"),
			"energy": cur_e,
			"max_energy": LordHuntModelScript.MAX_ENERGY,
		}

	var gs := _autoload("GameState")
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return {"ok": false, "error": tr("common.loading"), "energy": cur_e}
	var p := gs.get("player") as Dictionary
	var cur_d := maxi(0, int(p.get("diamonds", 0)))
	var cost := LordHuntModelScript.ENERGY_REFILL_DIAMOND_COST
	if cur_d < cost:
		return {
			"ok": false,
			"need_diamonds": true,
			"diamonds": cur_d,
			"cost": cost,
			"energy": cur_e,
			"error": tr("hunt.err.insufficient_diamonds") % [cost, cur_d],
		}

	var next_d := cur_d - cost
	p["diamonds"] = next_d
	ld["hunt_energy"] = LordHuntModelScript.MAX_ENERGY
	ld["hunt_energy_updated_unix"] = now

	var sm := _autoload("StoreManager")
	if sm != null and sm.has_signal("diamonds_changed"):
		sm.set("_last_seen_diamonds", next_d)
		sm.emit_signal("diamonds_changed", next_d)

	if DisplayServer.get_name() != "headless":
		var net := _autoload("NetworkManager")
		if net != null and not str(net.get("auth_token")).is_empty() and net.has_method("api_request"):
			net.api_request("/api/hunt/refill_energy", HTTPClient.METHOD_POST, {}, Callable())

	_persist_and_notify(true)
	return {
		"ok": true,
		"energy": LordHuntModelScript.MAX_ENERGY,
		"max_energy": LordHuntModelScript.MAX_ENERGY,
		"diamonds": next_d,
		"cost": cost,
		"next_regen_secs": 0,
	}


func revive_hunt_lord() -> Dictionary:
	var gs := _autoload("GameState")
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return {"ok": false, "error": tr("common.loading")}
	var p := gs.get("player") as Dictionary
	var cur_d := maxi(0, int(p.get("diamonds", 0)))
	var cost := LordHuntModelScript.REVIVE_DIAMOND_COST
	if cur_d < cost:
		return {
			"ok": false,
			"need_diamonds": true,
			"diamonds": cur_d,
			"cost": cost,
			"error": tr("hunt.revive.need_diamonds") % [cost, cur_d],
		}
	var next_d := cur_d - cost
	p["diamonds"] = next_d
	var sm := _autoload("StoreManager")
	if sm != null and sm.has_signal("diamonds_changed"):
		sm.set("_last_seen_diamonds", next_d)
		sm.emit_signal("diamonds_changed", next_d)
	_persist_and_notify(true)
	return {
		"ok": true,
		"diamonds": next_d,
		"cost": cost,
	}


func claim_hunt_run(run_id: String, outcome: String, rooms_cleared: int, pending_gems: int, map_index: int = 0) -> Dictionary:
	var ld := ensure_lord_state()
	var rid := run_id.strip_edges()
	if rid.is_empty():
		return {"ok": false, "error": "invalid_run_id", "awarded_gems": 0, "total_gems": get_hunt_gems()}
	var claimed_runs: Array = ld.get("hunt_claimed_runs", []) as Array
	if rid in claimed_runs:
		return {
			"ok": false,
			"error": "already_claimed",
			"awarded_gems": 0,
			"total_gems": get_hunt_gems(),
		}

	var active_raw = ld.get("hunt_active_run", {})
	var active_map := 1
	if typeof(active_raw) == TYPE_DICTIONARY and str((active_raw as Dictionary).get("run_id", "")) == rid:
		active_map = int((active_raw as Dictionary).get("map_index", 1))
	var m_idx := clampi(map_index if map_index > 0 else active_map, 1, LordHuntModelScript.TOTAL_MAPS)

	var rc := clampi(rooms_cleared, 0, LordHuntModelScript.TOTAL_ROOMS)
	var awarded: int = LordHuntModelScript.calculate_claim_award(outcome, pending_gems, rc, m_idx)
	claimed_runs.append(rid)
	if claimed_runs.size() > 128:
		claimed_runs = claimed_runs.slice(claimed_runs.size() - 128)
	ld["hunt_claimed_runs"] = claimed_runs
	ld["hunt_gems"] = maxi(0, int(ld.get("hunt_gems", 0))) + awarded
	ld["hunt_best_room"] = maxi(int(ld.get("hunt_best_room", 0)), rc)
	var unlocked_m := clampi(int(ld.get("hunt_unlocked_map", 1)), 1, LordHuntModelScript.TOTAL_MAPS)
	var unlocked_new_map := 0
	if outcome == "victory":
		ld["hunt_boss_kills"] = maxi(0, int(ld.get("hunt_boss_kills", 0))) + 1
		if rc >= LordHuntModelScript.TOTAL_ROOMS and m_idx >= unlocked_m and m_idx < LordHuntModelScript.TOTAL_MAPS:
			unlocked_m = m_idx + 1
			ld["hunt_unlocked_map"] = unlocked_m
			ld["hunt_selected_map"] = unlocked_m
			unlocked_new_map = unlocked_m
	if typeof(active_raw) == TYPE_DICTIONARY and str((active_raw as Dictionary).get("run_id", "")) == rid:
		ld["hunt_active_run"] = {}

	if DisplayServer.get_name() != "headless":
		var net := _autoload("NetworkManager")
		if net != null and not str(net.get("auth_token")).is_empty() and net.has_method("api_request"):
			net.api_request("/api/hunt/claim", HTTPClient.METHOD_POST, {
				"run_id": rid,
				"outcome": outcome,
				"rooms_cleared": rc,
				"pending_gems": maxi(0, pending_gems),
				"map_index": m_idx,
			}, Callable())

	_persist_and_notify(true)
	return {
		"ok": true,
		"run_id": rid,
		"map_index": m_idx,
		"outcome": outcome,
		"pending_gems": maxi(0, pending_gems),
		"awarded_gems": awarded,
		"total_gems": int(ld["hunt_gems"]),
		"unlocked_map": unlocked_m,
		"unlocked_new_map": unlocked_new_map,
	}


func craft_hunt_accessory(force_roll: int = -1) -> Dictionary:
	var ld := ensure_lord_state()
	var gems := maxi(0, int(ld.get("hunt_gems", 0)))
	if gems < LordHuntModelScript.CRAFT_GEM_COST:
		return {
			"ok": false,
			"error": tr("hunt.err.insufficient_gems"),
			"gems_left": gems,
		}

	ld["hunt_gems"] = gems - LordHuntModelScript.CRAFT_GEM_COST

	var roll := force_roll
	var is_manual_test_roll := (roll >= 1 and roll <= 100)
	var first_guaranteed := false
	if not is_manual_test_roll:
		if not bool(ld.get("hunt_first_craft_done", false)):
			roll = 1
			first_guaranteed = true
		else:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			roll = rng.randi_range(1, 100)

	var success := roll <= LordHuntModelScript.CRAFT_SUCCESS_RATE
	ld["hunt_first_craft_done"] = true
	var granted_item: Dictionary = {}
	if success:
		var r_rng := RandomNumberGenerator.new()
		r_rng.randomize()
		var r_roll := r_rng.randf() * 100.0
		var rarity := "uncommon"
		if r_roll < 22.0:
			rarity = "rare"
		elif r_roll > 72.0:
			rarity = "common"
		var plus := 1 if rarity == "rare" else 0
		granted_item = grant_minigame_accessory("", rarity, plus)
	else:
		_persist_and_notify(true)

	if DisplayServer.get_name() != "headless":
		var net := _autoload("NetworkManager")
		if net != null and not str(net.get("auth_token")).is_empty() and net.has_method("api_request"):
			net.api_request("/api/hunt/craft_accessory", HTTPClient.METHOD_POST, {
				"success": success,
				"slot_type": str(granted_item.get("slot_type", "")),
				"rarity": str(granted_item.get("rarity", "")),
			}, Callable())

	return {
		"ok": true,
		"success": success,
		"roll": roll,
		"first_craft_guaranteed": first_guaranteed,
		"gems_spent": LordHuntModelScript.CRAFT_GEM_COST,
		"gems_left": maxi(0, int(ld.get("hunt_gems", 0))),
		"item": granted_item,
	}
