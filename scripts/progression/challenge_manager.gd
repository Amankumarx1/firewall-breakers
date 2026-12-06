class_name ChallengeManager
extends RefCounted

## Offline deterministic Challenge Mode catalog & rules.
## Clearly labeled as curated local seeded scenarios (no online sync or fake leaderboards).

const CHALLENGES: Array[Dictionary] = [
	{
		"id": "curated_daily_mail",
		"group": "Curated Local Daily-Style Pool",
		"title": "Operation Inbox Storm",
		"desc": "Curated offline seed: heavy Email & Web gateway phishing + SQLi assault on Server Room.",
		"map_id": "server_room",
		"level_path": "res://data/waves/level_01.tres",
		"seed": 40182,
		"total_waves": 8,
		"starting_budget": 550,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": false,
		"rp_reward": 2,
		"xp_reward": 180,
	},
	{
		"id": "curated_daily_zero",
		"group": "Curated Local Daily-Style Pool",
		"title": "Phantom Recon Drill",
		"desc": "Curated offline seed: stealth Trojans, DNS impersonators & Zero-Day Phantoms across 4 routes.",
		"map_id": "data_center",
		"level_path": "res://data/waves/level_02.tres",
		"seed": 77319,
		"total_waves": 10,
		"starting_budget": 600,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": true,
		"rp_reward": 2,
		"xp_reward": 210,
	},
	{
		"id": "curated_weekly_gauntlet",
		"group": "Curated Local Weekly-Style Set",
		"title": "Citadel Multi-Vector Weekly",
		"desc": "Curated local 12-wave set combining Insider Threats, Exfiltrators & Ransomware on Data Center.",
		"map_id": "data_center",
		"level_path": "res://data/waves/level_02.tres",
		"seed": 91045,
		"total_waves": 12,
		"starting_budget": 620,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": true,
		"rp_reward": 3,
		"xp_reward": 260,
	},
	{
		"id": "endless_defence",
		"group": "Endless & Special Challenges",
		"title": "Endless Defence",
		"desc": "Survive scaling multi-route waves indefinitely (Cyber City topology) with RP milestones every 5 waves.",
		"map_id": "cyber_city",
		"level_path": "res://data/waves/level_03.tres",
		"seed": 50501,
		"total_waves": 99,
		"starting_budget": 650,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": true,
		"randomize_waves": true,
		"rp_reward": 3,
		"xp_reward": 240,
	},
	{
		"id": "randomized_waves",
		"group": "Endless & Special Challenges",
		"title": "Randomized Threat Waves",
		"desc": "Deterministic seeded randomized threat mixes across all 4 gateways over 10 waves.",
		"map_id": "server_room",
		"level_path": "res://data/waves/level_01.tres",
		"seed": 88421,
		"total_waves": 10,
		"starting_budget": 600,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": true,
		"rp_reward": 2,
		"xp_reward": 200,
	},
	{
		"id": "restricted_budget",
		"group": "Endless & Special Challenges",
		"title": "Restricted Budget Challenge",
		"desc": "Start with only $420 and reduced wave income. Maximize counter efficiency!",
		"map_id": "server_room",
		"level_path": "res://data/waves/level_01.tres",
		"seed": 31024,
		"total_waves": 8,
		"starting_budget": 420,
		"allow_upgrades": true,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": false,
		"rp_reward": 3,
		"xp_reward": 230,
	},
	{
		"id": "no_upgrade",
		"group": "Endless & Special Challenges",
		"title": "No Tower Upgrade Challenge",
		"desc": "Tower level upgrades are disabled. Win purely with Level 1 layered defense synergy.",
		"map_id": "server_room",
		"level_path": "res://data/waves/level_01.tres",
		"seed": 62910,
		"total_waves": 8,
		"starting_budget": 640,
		"allow_upgrades": false,
		"perfect_required": false,
		"endless": false,
		"randomize_waves": false,
		"rp_reward": 3,
		"xp_reward": 230,
	},
	{
		"id": "perfect_network",
		"group": "Endless & Special Challenges",
		"title": "Perfect Network Challenge",
		"desc": "Zero tolerance: maintain 100% Server Core Integrity across all 8 waves. Any leak fails the challenge!",
		"map_id": "data_center",
		"level_path": "res://data/waves/level_02.tres",
		"seed": 99007,
		"total_waves": 8,
		"starting_budget": 660,
		"allow_upgrades": true,
		"perfect_required": true,
		"endless": false,
		"randomize_waves": false,
		"rp_reward": 4,
		"xp_reward": 300,
	},
]


static func get_all_challenges() -> Array[Dictionary]:
	return CHALLENGES


static func get_challenge(challenge_id: String) -> Dictionary:
	for c: Dictionary in CHALLENGES:
		if str(c["id"]) == challenge_id:
			return c
	return {}


static func compute_challenge_score(stats: Dictionary) -> int:
	var waves: int = int(stats.get("waves_survived", 0))
	var kills: int = int(stats.get("total_kills", 0))
	var integrity: int = int(stats.get("integrity", 0))
	var eff: int = int(stats.get("budget_efficiency", 0))
	return waves * 120 + kills * 12 + integrity * 15 + eff * 4
