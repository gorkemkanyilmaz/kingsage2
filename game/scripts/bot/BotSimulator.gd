class_name BotSimulator
extends RefCounted
## BotSimulator — Statik Haydut Köylerini O(1) korurken gelecekteki aktif Bot Köyleri
## için BotEconomy / BotArmy / BotWar altyapısını hazır tutar.
##
## Taht ve Kılıç:
##   • Haydut köyleri (`is_bandit == true` veya profilsiz eski bot köyleri) arka planda
##     hammadde üretmez, bina basmaz ve asker yetiştirmez; kaynakları, savunması ve
##     ordusu seviyesine (1..10) göre sabittir.
##   • Yalnızca aktif bot köyü (`is_active_bot_village`) olan köyler (`bot_profile` veya
##     `active_bot = true` taşıyan, `is_bandit == false` köyler) tam AI döngüsünü çalıştırır.

const LordModelScript := preload("res://scripts/model/LordModel.gd")
const BotProfileScript := preload("res://scripts/bot/BotProfile.gd")
const BotEconomyScript := preload("res://scripts/bot/BotEconomy.gd")
const BotArmyScript := preload("res://scripts/bot/BotArmy.gd")
const BotWarScript := preload("res://scripts/bot/BotWar.gd")


static func is_active_bot_village(v: Dictionary) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	if bool(v.get("is_bandit", false)):
		return false
	return bool(v.get("is_bot", false)) and (v.has("bot_profile") or bool(v.get("active_bot", false)))


static func ensure_bandit_village(village: Dictionary) -> bool:
	if typeof(village) != TYPE_DICTIONARY:
		return false
	if is_active_bot_village(village):
		return false
	if not bool(village.get("is_bot", false)) and not bool(village.get("is_bandit", false)):
		return false
	var lvl := LordModelScript.bandit_level_for_village(village)
	var tmpl := LordModelScript.bandit_template(lvl)
	var changed := false
	if not bool(village.get("is_bandit", false)) or int(village.get("bandit_level", 0)) != lvl:
		changed = true
	village["is_bandit"] = true
	village["is_bot"] = true
	village["is_barbarian"] = false
	village["bandit_level"] = lvl
	village["owner"] = str(tmpl.get("owner", "Haydutlar"))
	var cur_name := str(village.get("name", ""))
	if not cur_name.begins_with("Haydut Köyü"):
		village["name"] = str(tmpl.get("name", "Haydut Köyü Sv.%d" % lvl))
		changed = true
	var tmpl_b: Dictionary = tmpl.get("buildings", {}) as Dictionary
	var blds: Dictionary = village.get("buildings", {}) if typeof(village.get("buildings")) == TYPE_DICTIONARY else {}
	if int(blds.get("wall", -1)) != int(tmpl_b.get("wall", 1)) or not village.has("bandit_initialized"):
		village["buildings"] = tmpl_b.duplicate(true)
		village["units"] = (tmpl.get("units", {}) as Dictionary).duplicate(true)
		village["resources"] = (tmpl.get("resources", {"wood": 1000, "stone": 1000, "iron": 1000}) as Dictionary).duplicate(true)
		village["points"] = int(tmpl.get("points", 300))
		village["realm_of_power"] = int(tmpl.get("points", 300))
		village["bandit_initialized"] = true
		village["bandit_resources_fixed"] = true
		changed = true
	elif not bool(village.get("bandit_resources_fixed", false)):
		village["resources"] = (tmpl.get("resources", {"wood": 1000, "stone": 1000, "iron": 1000}) as Dictionary).duplicate(true)
		village["bandit_resources_fixed"] = true
		changed = true
	village.erase("_prod_frac")
	village.erase("last_resource_unix")
	village.erase("next_bot_think_unix")
	village["protection_until"] = 0
	village["protection_until_unix"] = 0
	village["conquest_protection_until"] = 0
	village["conquest_protection_until_unix"] = 0
	return changed


static func process_tick(state: Dictionary, now_unix: int, _delta_seconds: float) -> Array:
	var villages = state.get("villages", [])
	if typeof(villages) != TYPE_ARRAY:
		return []
	var v_arr := villages as Array
	var world = state.get("world", null)
	if typeof(world) == TYPE_DICTIONARY:
		var wd := world as Dictionary
		if int(wd.get("_bandit_scan_count", -1)) == v_arr.size() and not bool(wd.get("_has_active_bots", false)):
			return []

	var world_seed := int((world as Dictionary).get("seed", 1001)) if typeof(world) == TYPE_DICTIONARY else 1001
	var events: Array = []
	var has_active_bots := false
	for v in v_arr:
		if typeof(v) != TYPE_DICTIONARY:
			continue
		var vd := v as Dictionary
		if is_active_bot_village(vd):
			has_active_bots = true
			var next_think := int(vd.get("next_bot_think_unix", 0))
			if now_unix >= next_think:
				var profile := BotProfileScript.get_profile(vd, world_seed)
				var interval := maxi(30, int(profile.get("think_interval", 120)))
				vd["next_bot_think_unix"] = now_unix + interval
				var b_res := BotEconomyScript.think_build(vd, profile, state)
				if bool(b_res.get("action_taken", false)):
					events.append({
						"type": "bot_build_started",
						"village_id": int(vd.get("id", -1)),
						"key": str(b_res.get("building", "")),
					})
				var a_res := BotArmyScript.think_army(vd, profile, state, now_unix)
				if bool(a_res.get("action_taken", false)):
					events.append({
						"type": "bot_army_started",
						"village_id": int(vd.get("id", -1)),
						"unit_key": str(a_res.get("unit_key", "")),
						"count": int(a_res.get("count", 0)),
					})
				if not BotWarScript.peace_mode:
					var w_res := BotWarScript.think_war(vd, profile, state, now_unix)
					if bool(w_res.get("action_taken", false)):
						events.append({
							"type": "bot_raid_sent",
							"village_id": int(vd.get("id", -1)),
							"target_id": int(w_res.get("target_id", -1)),
						})
			continue
		if bool(vd.get("is_bandit", false)) and bool(vd.get("bandit_initialized", false)) and bool(vd.get("bandit_resources_fixed", false)):
			continue
		if bool(vd.get("is_bot", false)) or bool(vd.get("is_bandit", false)):
			ensure_bandit_village(vd)

	if typeof(world) == TYPE_DICTIONARY:
		var wd2 := world as Dictionary
		wd2["_bandit_scan_count"] = v_arr.size()
		wd2["_has_active_bots"] = has_active_bots
	return events
