class_name CosmeticsCatalog
extends RefCounted

## Purely visual cosmetic unlocks (badges, tower skins, UI banners, Server Core appearances).
## Zero gameplay stat modifications.

const ITEMS: Array[Dictionary] = [
	{"id": "default_shield", "slot": "badge", "title": "Defender Emblem", "desc": "Standard cyan guardian crest.", "color": Color(0.0, 0.85, 1.0, 1.0), "free": true},
	{"id": "red_hawk", "slot": "badge", "title": "Red Recon Crest", "desc": "Unlocked via Red Team Apprentice achievement.", "color": Color(1.0, 0.26, 0.43, 1.0), "ach": "red_apprentice"},
	{"id": "blue_bastion", "slot": "badge", "title": "Bastion Sentinel Crest", "desc": "Unlocked via Blue Team Defender achievement.", "color": Color(0.29, 0.87, 0.50, 1.0), "ach": "blue_defender"},
	{"id": "guardian_crown", "slot": "badge", "title": "Cyber Guardian Crown", "desc": "Unlocked via Cyber Guardian achievement.", "color": Color(0.96, 0.73, 0.26, 1.0), "ach": "guardian"},
	{"id": "supply_seal", "slot": "badge", "title": "Verified Supply Seal", "desc": "Unlocked via Supply Chain Guardian achievement.", "color": Color(0.71, 0.42, 1.0, 1.0), "ach": "supply_chain_guardian"},

	{"id": "standard_navy", "slot": "tower_skin", "title": "Standard Navy", "desc": "Default tactical tower palette.", "color": Color(1.0, 1.0, 1.0, 1.0), "free": true},
	{"id": "cyber_emerald", "slot": "tower_skin", "title": "Emerald Matrix", "desc": "Cool emerald accent tint (Unlocked at 150 XP).", "color": Color(0.78, 1.0, 0.88, 1.0), "min_xp": 150},
	{"id": "neon_crimson", "slot": "tower_skin", "title": "Red Ops Alloy", "desc": "Subtle crimson trim (Unlocked via Phishing Detective or Packet Analyst).", "color": Color(1.0, 0.84, 0.88, 1.0), "ach": "phishing_detective"},
	{"id": "gold_obsidian", "slot": "tower_skin", "title": "Aegis Gold", "desc": "Prestige warm gold trim (Unlocked via Master Defender).", "color": Color(1.0, 0.94, 0.74, 1.0), "ach": "master_defender"},

	{"id": "dark_navy", "slot": "ui_theme", "title": "Dark Navy (Default)", "desc": "Classic Firewall Defenders dark command palette.", "color": Color(0.0, 0.85, 1.0, 1.0), "free": true},
	{"id": "midnight_emerald", "slot": "ui_theme", "title": "SOC Emerald Accent", "desc": "Unlocked via SOC Analyst achievement.", "color": Color(0.29, 0.87, 0.50, 1.0), "ach": "soc_analyst"},
	{"id": "obsidian_gold", "slot": "ui_theme", "title": "Guardian Prestige", "desc": "Unlocked via Cyber Guardian achievement.", "color": Color(0.96, 0.73, 0.26, 1.0), "ach": "guardian"},

	{"id": "cyan_core", "slot": "core_style", "title": "Cyan Shield Core", "desc": "Standard Server Core energy aura.", "color": Color(0.0, 0.85, 1.0, 1.0), "free": true},
	{"id": "emerald_core", "slot": "core_style", "title": "Emerald Fortress Core", "desc": "Unlocked via Zero-Day Survivor achievement.", "color": Color(0.29, 0.87, 0.50, 1.0), "ach": "zero_day_survivor"},
	{"id": "gold_aegis", "slot": "core_style", "title": "Sovereign Gold Core", "desc": "Unlocked via Cyber Guardian achievement.", "color": Color(0.96, 0.73, 0.26, 1.0), "ach": "guardian"},
]


static func get_items() -> Array[Dictionary]:
	return ITEMS


static func get_item(item_id: String) -> Dictionary:
	for it: Dictionary in ITEMS:
		if str(it["id"]) == item_id:
			return it
	return {}


static func is_unlocked(item_id: String, pm: Node) -> bool:
	var it: Dictionary = get_item(item_id)
	if it.is_empty():
		return false
	if bool(it.get("free", false)):
		return true
	if pm == null:
		return false
	var explicit: Dictionary = pm.get("unlocked_cosmetics") as Dictionary
	if bool(explicit.get(item_id, false)):
		return true
	if it.has("ach"):
		var achs: Dictionary = pm.get("unlocked_achievements") as Dictionary
		if bool(achs.get(str(it["ach"]), false)):
			return true
	if it.has("min_xp") and int(pm.get("total_xp")) >= int(it["min_xp"]):
		return true
	return false
