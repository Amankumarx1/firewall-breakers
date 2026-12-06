extends Node

signal xp_gained(amount: int, mode: String)
signal level_up(new_level: int, title: String)
signal achievement_unlocked(ach_id: String, title: String)
signal profile_updated()

const PROFILE_PATH: String = "user://player_profile.json"

const RANKS: Array[Dictionary] = [
	{"level": 1, "xp": 0, "title": "Cyber Beginner"},
	{"level": 2, "xp": 150, "title": "Network Explorer"},
	{"level": 3, "xp": 350, "title": "Security Apprentice"},
	{"level": 4, "xp": 650, "title": "Threat Hunter"},
	{"level": 5, "xp": 1000, "title": "Junior Analyst"},
	{"level": 6, "xp": 1450, "title": "Security Specialist"},
	{"level": 7, "xp": 2000, "title": "Red Team Operator"},
	{"level": 8, "xp": 2600, "title": "Blue Team Operator"},
	{"level": 9, "xp": 3300, "title": "Incident Responder"},
	{"level": 10, "xp": 4200, "title": "Cyber Guardian"},
]

const ACHIEVEMENTS_CATALOG: Array[Dictionary] = [
	{"id": "first_lesson", "title": "First Steps", "desc": "Learn and verify your first cybersecurity concept in gameplay.", "reward": 25, "icon": "res://assets/ui/icons/learning.png"},
	{"id": "net_explorer", "title": "Network Explorer", "desc": "Complete Chapter 1: Network Fundamentals.", "reward": 50, "icon": "res://assets/ui/icons/campaign.png"},
	{"id": "threat_id", "title": "Threat Identifier", "desc": "Study 5 different attack types in Threat Concepts.", "reward": 50, "icon": "res://assets/ui/icons/warning.png"},
	{"id": "def_strategist", "title": "Defence Strategist", "desc": "Complete 5 defensive controls/challenges.", "reward": 50, "icon": "res://assets/ui/icons/shield.png"},
	{"id": "lab_specialist", "title": "Lab Specialist", "desc": "Complete all 5 Practical Labs.", "reward": 75, "icon": "res://assets/ui/icons/learning.png"},
	{"id": "red_apprentice", "title": "Security Analyst", "desc": "Complete Threat ID & Secure App Config Labs.", "reward": 60, "icon": "res://assets/ui/icons/learning.png"},
	{"id": "blue_defender", "title": "Blue Team Defender", "desc": "Survive 5 Defence Mode waves.", "reward": 60, "icon": "res://assets/ui/icons/shield.png"},
	{"id": "incident_responder", "title": "Incident Responder", "desc": "Complete Chapter 8: Incident Response.", "reward": 75, "icon": "res://assets/ui/icons/warning.png"},
	{"id": "perfect_knowledge", "title": "Perfect Knowledge", "desc": "Achieve 100% on an eligible chapter or mission quiz.", "reward": 50, "icon": "res://assets/ui/icons/star_filled.png"},
	{"id": "guardian", "title": "Cyber Guardian", "desc": "Complete the full 10-chapter Campaign.", "reward": 150, "icon": "res://assets/ui/shield_emblem.png"},
	{"id": "phishing_detective", "title": "Phishing Detective", "desc": "Complete Lab 3: Detect Phishing.", "reward": 65, "icon": "res://assets/ui/icons/warning.png"},
	{"id": "packet_analyst", "title": "Packet Analyst", "desc": "Complete the Network Traffic Investigation mission.", "reward": 65, "icon": "res://assets/ui/icons/learning.png"},
	{"id": "access_expert", "title": "Access Control Expert", "desc": "Complete Privilege Escalation Lab & Access Audit.", "reward": 75, "icon": "res://assets/ui/icons/shield.png"},
	{"id": "soc_analyst", "title": "SOC Analyst", "desc": "Complete the SOC Alert Triage Practical Lab.", "reward": 70, "icon": "res://assets/ui/icons/warning.png"},
	{"id": "incident_commander", "title": "Incident Commander", "desc": "Complete Malware Investigation & Incident Response Lab.", "reward": 85, "icon": "res://assets/ui/icons/campaign.png"},
	{"id": "zero_day_survivor", "title": "Zero-Day Survivor", "desc": "Clear a Defence Mode wave featuring Zero-Day Phantoms or win Cyber City.", "reward": 90, "icon": "res://assets/ui/icons/star_filled.png"},
	{"id": "supply_chain_guardian", "title": "Supply Chain Guardian", "desc": "Complete the Supply Chain Security Investigation mission.", "reward": 75, "icon": "res://assets/ui/icons/shield.png"},
	{"id": "master_defender", "title": "Master Defender", "desc": "Complete an Advanced Challenge Mode run or unlock 4 Security Research nodes.", "reward": 110, "icon": "res://assets/ui/shield_emblem.png"},
]

var player_username: String = "Defender"
var total_xp: int = 0
var attack_xp: int = 0
var defence_xp: int = 0
var learning_xp: int = 0
var learning_streak: int = 0
var completed_missions: Dictionary = {}
var completed_lessons: Dictionary = {}
var completed_labs: Dictionary = {}
var completed_chapters: Dictionary = {}
var chapter_objectives: Dictionary = {}
var chapter_quiz_scores: Dictionary = {}
var final_assessment_report: Dictionary = {}
var recent_activity: Array = []
var completed_objectives: Dictionary = {}
var mission_reports: Dictionary = {}
var unlocked_chapters: int = 1
var quiz_correct: int = 0
var quiz_total: int = 0
var unlocked_achievements: Dictionary = {}
var research_points: int = 0
var unlocked_research: Dictionary = {}
var completed_adv_chapters: Dictionary = {}
var challenge_records: Dictionary = {}
var unlocked_cosmetics: Dictionary = {}
var equipped_cosmetics: Dictionary = {
	"badge": "default_shield",
	"tower_skin": "standard_navy",
	"ui_theme": "dark_navy",
	"core_style": "cyan_core",
}
var active_campaign_chapter: int = 0
var last_run_from_campaign: bool = false
var concepts_encountered: Dictionary = {}
var concepts_understood: Dictionary = {}
var concepts_mastered: Dictionary = {}
var concept_mistakes: Dictionary = {}
var concept_attempts: Dictionary = {}
var concept_xp_awarded: Dictionary = {}
var attack_concepts_learned: Dictionary = {}
var defence_concepts_learned: Dictionary = {}
var _save_dirty: bool = false
var _save_cooldown: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_profile()


func _process(delta: float) -> void:
	if _save_dirty:
		_save_cooldown -= delta
		if _save_cooldown <= 0.0:
			flush_save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _save_dirty:
			flush_save_now()


func get_player_level() -> int:
	var lv: int = 1
	for r: Dictionary in RANKS:
		if total_xp >= int(r["xp"]):
			lv = int(r["level"])
	return lv


func get_rank_title() -> String:
	var title: String = "Cyber Beginner"
	for r: Dictionary in RANKS:
		if total_xp >= int(r["xp"]):
			title = str(r["title"])
	return title


func get_next_level_xp() -> int:
	var cur_lv: int = get_player_level()
	for r: Dictionary in RANKS:
		if int(r["level"]) == cur_lv + 1:
			return int(r["xp"])
	return int(RANKS.back()["xp"])


func get_quiz_accuracy_pct() -> int:
	if quiz_total <= 0:
		return 0
	return int(round(float(quiz_correct) / float(quiz_total) * 100.0))


func award_xp(amount: int, mode: String) -> void:
	if amount <= 0:
		return
	var prev_lv: int = get_player_level()
	total_xp += amount
	if mode == "attack":
		attack_xp += amount
	elif mode == "defence":
		defence_xp += amount
	elif mode == "learn":
		learning_xp += amount
	xp_gained.emit(amount, mode)
	var new_lv: int = get_player_level()
	if new_lv > prev_lv:
		level_up.emit(new_lv, get_rank_title())
	save_profile()
	profile_updated.emit()


func award_objective_xp(obj_key: String, xp_amount: int) -> int:
	if completed_objectives.get(obj_key, false):
		return 0
	completed_objectives[obj_key] = true
	var mode_str: String = "defence" if obj_key.begins_with("def:") else "attack"
	if xp_amount > 0:
		award_xp(xp_amount, mode_str)
	else:
		save_profile()
	if count_objectives_by_prefix("def:") >= 5:
		unlock_achievement("blue_defender")
	return xp_amount


func count_objectives_by_prefix(prefix: String) -> int:
	var n: int = 0
	for k: Variant in completed_objectives.keys():
		if str(k).begins_with(prefix) and bool(completed_objectives[k]):
			n += 1
	return n


func add_recent_activity(entry: String) -> void:
	recent_activity.push_front(entry)
	if recent_activity.size() > 12:
		recent_activity.resize(12)


func record_quiz_completion(quiz_id: String, correct: int, total: int) -> void:
	if total <= 0:
		return
	var prev: Dictionary = chapter_quiz_scores.get(quiz_id, {"correct": 0, "total": total})
	if correct >= int(prev.get("correct", 0)):
		chapter_quiz_scores[quiz_id] = {"correct": correct, "total": total}
	if total >= 2 and correct == total:
		unlock_achievement("perfect_knowledge")
	save_profile()
	profile_updated.emit()


func mark_chapter_completed(ch_num: int, ch_title: String, xp_reward: int) -> int:
	var cid: String = "ch_%02d" % ch_num
	var first_time: bool = not completed_chapters.get(cid, false)
	completed_chapters[cid] = true
	var awarded: int = xp_reward if first_time else 0
	if ch_num >= unlocked_chapters and unlocked_chapters < 10:
		unlocked_chapters = ch_num + 1
	if awarded > 0:
		award_xp(awarded, "learn")
		add_recent_activity("Cleared Chapter %02d: %s (+%d XP)" % [ch_num, ch_title, awarded])
	if ch_num == 1:
		unlock_achievement("net_explorer")
	if ch_num == 8:
		unlock_achievement("incident_responder")
	if ch_num >= 10:
		unlock_achievement("guardian")
	save_profile()
	profile_updated.emit()
	return awarded


func save_mission_report(mission_id: String, report: Dictionary) -> void:
	mission_reports[mission_id] = report.duplicate(true)
	save_profile()


func mark_mission_completed(mission_id: String, mode: String, xp_reward: int) -> int:
	var first_time: bool = not completed_missions.get(mission_id, false)
	completed_missions[mission_id] = true
	var awarded: int = xp_reward if first_time else (0 if mode == "attack" else maxi(25, int(xp_reward * 0.4)))
	if awarded > 0:
		award_xp(awarded, mode)
		if first_time:
			award_research_points(2, "Mission: %s" % mission_id)
		add_recent_activity("Cleared Mission: %s (+%d XP)" % [mission_id, awarded])
	if mode == "attack" and completed_missions.has("recon") and completed_missions.has("sqli_lab"):
		unlock_achievement("red_apprentice")
	if mission_id == "phishing_sim":
		unlock_achievement("phishing_detective")
	if mission_id == "traffic_inv":
		unlock_achievement("packet_analyst")
	if mission_id == "supply_chain":
		unlock_achievement("supply_chain_guardian")
	if mission_id == "privesc_inv" and completed_labs.has("lab_acl_audit"):
		unlock_achievement("access_expert")
	if mission_id == "malware_sim" and (completed_labs.has("lab_ir") or completed_labs.has("lab_ir_playbook")):
		unlock_achievement("incident_commander")
	if mission_id == "def_cyber_city":
		unlock_achievement("zero_day_survivor")
	if active_campaign_chapter > 0:
		if active_campaign_chapter >= unlocked_chapters and unlocked_chapters < 10:
			unlocked_chapters = active_campaign_chapter + 1
		if active_campaign_chapter >= 10:
			unlock_achievement("guardian")
		active_campaign_chapter = 0
	save_profile()
	profile_updated.emit()
	return awarded


func count_lessons_by_prefix(prefix: String) -> int:
	var n: int = 0
	for k: Variant in completed_lessons.keys():
		if str(k).begins_with(prefix) and bool(completed_lessons[k]):
			n += 1
	return n


func mark_lesson_completed(lesson_id: String) -> void:
	if completed_lessons.get(lesson_id, false):
		return
	completed_lessons[lesson_id] = true
	learning_streak += 1
	award_xp(25, "learn")
	unlock_achievement("first_lesson")
	if count_lessons_by_prefix("net:") >= 3:
		unlock_achievement("net_explorer")
	if count_lessons_by_prefix("atk:") >= 5:
		unlock_achievement("threat_id")
	if count_lessons_by_prefix("def:") >= 5:
		unlock_achievement("def_strategist")
	save_profile()
	profile_updated.emit()


func mark_lab_completed(lab_id: String, xp_reward: int) -> int:
	if completed_labs.get(lab_id, false):
		return 0
	completed_labs[lab_id] = true
	learning_streak += 1
	award_xp(xp_reward, "learn")
	add_recent_activity("Completed Lab: %s (+%d XP)" % [lab_id, xp_reward])
	if completed_labs.size() >= 5:
		unlock_achievement("lab_specialist")
	if lab_id == "lab_phishing":
		unlock_achievement("phishing_detective")
	if completed_labs.has("lab_threat_id") and completed_labs.has("lab_app_config"):
		unlock_achievement("red_apprentice")
	if lab_id == "lab_soc_triage":
		unlock_achievement("soc_analyst")
	if lab_id == "lab_acl_audit":
		unlock_achievement("access_expert")
	if lab_id == "lab_ir" or lab_id == "lab_ir_playbook":
		unlock_achievement("incident_commander")
	award_research_points(1, "Practical Lab: %s" % lab_id)
	save_profile()
	profile_updated.emit()
	return xp_reward


func award_research_points(amount: int, source_label: String = "") -> void:
	if amount <= 0:
		return
	research_points += amount
	if not source_label.is_empty():
		add_recent_activity("Research Points +%d RP (%s)" % [amount, source_label])
	save_profile()
	profile_updated.emit()


func unlock_research_node(node_id: String, cost_rp: int, title: String) -> bool:
	if bool(unlocked_research.get(node_id, false)) or research_points < cost_rp:
		return false
	research_points -= cost_rp
	unlocked_research[node_id] = true
	add_recent_activity("Researched: %s (-%d RP)" % [title, cost_rp])
	if unlocked_research.size() >= 4:
		unlock_achievement("master_defender")
	save_profile()
	profile_updated.emit()
	return true


func mark_adv_chapter_completed(adv_id: String, title: String, xp_reward: int) -> int:
	var first_time: bool = not bool(completed_adv_chapters.get(adv_id, false))
	completed_adv_chapters[adv_id] = true
	var awarded: int = xp_reward if first_time else 0
	if awarded > 0:
		award_xp(awarded, "learn")
		award_research_points(2, "Cyber Ops: %s" % title)
		add_recent_activity("Cleared Cyber Ops: %s (+%d XP)" % [title, awarded])
	save_profile()
	profile_updated.emit()
	return awarded


func record_challenge_result(challenge_id: String, won: bool, stats: Dictionary, rp_reward: int, xp_reward: int) -> Dictionary:
	var prev: Dictionary = challenge_records.get(challenge_id, {})
	var first_clear: bool = won and not bool(prev.get("cleared", false))
	var waves_done: int = int(stats.get("waves_survived", 0))
	var score: int = int(stats.get("score", 0))
	var integ: int = int(stats.get("integrity", 0))
	var updated: Dictionary = {
		"cleared": bool(prev.get("cleared", false)) or won,
		"best_wave": maxi(int(prev.get("best_wave", 0)), waves_done),
		"best_score": maxi(int(prev.get("best_score", 0)), score),
		"best_integrity": maxi(int(prev.get("best_integrity", 0)), integ if won else 0),
		"attempts": int(prev.get("attempts", 0)) + 1,
	}
	challenge_records[challenge_id] = updated
	var awarded_xp: int = 0
	var awarded_rp: int = 0
	if first_clear:
		awarded_xp = xp_reward
		awarded_rp = rp_reward
		award_xp(awarded_xp, "defence")
		award_research_points(awarded_rp, "Challenge: %s" % challenge_id)
		unlock_achievement("master_defender")
		add_recent_activity("Cleared Challenge: %s (+%d XP, +%d RP)" % [challenge_id, awarded_xp, awarded_rp])
	elif won:
		awarded_xp = 35
		award_xp(awarded_xp, "defence")
	save_profile()
	profile_updated.emit()
	return {"xp": awarded_xp, "rp": awarded_rp, "first_clear": first_clear}


func record_concept_encounter(concept_id: String, domain: String = "defence") -> int:
	if concept_id.is_empty():
		return 0
	concepts_encountered[concept_id] = int(concepts_encountered.get(concept_id, 0)) + 1
	if domain == "attack":
		attack_concepts_learned[concept_id] = true
	else:
		defence_concepts_learned[concept_id] = true
	var award: int = 0
	var xp_key: String = "enc:" + concept_id
	if not bool(concept_xp_awarded.get(xp_key, false)):
		concept_xp_awarded[xp_key] = true
		award = 5
		award_xp(award, "attack" if domain == "attack" else "defence")
	else:
		save_profile()
		profile_updated.emit()
	if concepts_encountered.size() >= 1:
		unlock_achievement("first_lesson")
	return award


func record_concept_decision(concept_id: String, domain: String, is_correct: bool) -> Dictionary:
	if concept_id.is_empty():
		return {"xp": 0, "understood": false, "mastered": false}
	var prev_attempts: int = int(concept_attempts.get(concept_id, 0))
	concept_attempts[concept_id] = prev_attempts + 1
	concepts_encountered[concept_id] = maxi(1, int(concepts_encountered.get(concept_id, 0)))
	if domain == "attack":
		attack_concepts_learned[concept_id] = true
	else:
		defence_concepts_learned[concept_id] = true
	var award: int = 0
	var mastered_now: bool = false
	if is_correct:
		concepts_understood[concept_id] = true
		var u_key: String = "und:" + concept_id
		if not bool(concept_xp_awarded.get(u_key, false)):
			concept_xp_awarded[u_key] = true
			award += 15
		if prev_attempts == 0:
			concepts_mastered[concept_id] = true
			mastered_now = true
			var m_key: String = "mst:" + concept_id
			if not bool(concept_xp_awarded.get(m_key, false)):
				concept_xp_awarded[m_key] = true
				award += 10
	else:
		concept_mistakes[concept_id] = int(concept_mistakes.get(concept_id, 0)) + 1
	if award > 0:
		award_xp(award, "attack" if domain == "attack" else "defence")
	else:
		save_profile()
		profile_updated.emit()
	return {"xp": award, "understood": is_correct, "mastered": mastered_now}


func mark_concept_mastered(concept_id: String, domain: String = "defence") -> int:
	if concept_id.is_empty():
		return 0
	concepts_encountered[concept_id] = maxi(1, int(concepts_encountered.get(concept_id, 0)))
	concepts_understood[concept_id] = true
	concepts_mastered[concept_id] = true
	if domain == "attack":
		attack_concepts_learned[concept_id] = true
	else:
		defence_concepts_learned[concept_id] = true
	var award: int = 0
	var m_key: String = "mst:" + concept_id
	if not bool(concept_xp_awarded.get(m_key, false)):
		concept_xp_awarded[m_key] = true
		award = 15
		award_xp(award, "attack" if domain == "attack" else "defence")
	else:
		save_profile()
		profile_updated.emit()
	return award


func get_knowledge_summary() -> Dictionary:
	var mistake_sum: int = 0
	for v: Variant in concept_mistakes.values():
		mistake_sum += int(v)
	var repeated_cnt: int = 0
	for v2: Variant in concept_attempts.values():
		if int(v2) > 1:
			repeated_cnt += 1
	return {
		"encountered": concepts_encountered.size(),
		"understood": concepts_understood.size(),
		"mastered": concepts_mastered.size(),
		"mistakes": mistake_sum,
		"repeated_attempts": repeated_cnt,
		"attack_count": attack_concepts_learned.size(),
		"defence_count": defence_concepts_learned.size(),
	}


func equip_cosmetic(slot: String, item_id: String) -> void:
	equipped_cosmetics[slot] = item_id
	save_profile()
	profile_updated.emit()


func record_quiz_answer(is_correct: bool) -> void:
	quiz_total += 1
	if is_correct:
		quiz_correct += 1
		award_xp(15, "learn")
	save_profile()
	profile_updated.emit()


func unlock_achievement(ach_id: String) -> void:
	if unlocked_achievements.get(ach_id, false):
		return
	unlocked_achievements[ach_id] = true
	for a: Dictionary in ACHIEVEMENTS_CATALOG:
		if str(a["id"]) == ach_id:
			var rwd: int = int(a.get("reward", 0))
			if rwd > 0:
				award_xp(rwd, "learn")
			add_recent_activity("Achievement Unlocked: %s (+%d XP)" % [str(a["title"]), rwd])
			achievement_unlocked.emit(ach_id, str(a["title"]))
			Events.toast_requested.emit("Achievement: %s (+%d XP)" % [str(a["title"]), rwd], false)
			break
	save_profile()


func set_username(new_name: String) -> void:
	var cleaned: String = new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Defender"
	player_username = cleaned.substr(0, 24)
	save_profile()
	profile_updated.emit()


func save_profile() -> void:
	_save_dirty = true
	if _save_cooldown <= 0.0:
		_save_cooldown = 1.2


func flush_save_now() -> void:
	_save_dirty = false
	_save_cooldown = 0.0
	var payload: Dictionary = {
		"schema_version": 5,
		"player_username": player_username,
		"total_xp": total_xp,
		"attack_xp": attack_xp,
		"defence_xp": defence_xp,
		"learning_xp": learning_xp,
		"learning_streak": learning_streak,
		"completed_missions": completed_missions,
		"completed_lessons": completed_lessons,
		"completed_labs": completed_labs,
		"completed_chapters": completed_chapters,
		"completed_adv_chapters": completed_adv_chapters,
		"chapter_objectives": chapter_objectives,
		"chapter_quiz_scores": chapter_quiz_scores,
		"final_assessment_report": final_assessment_report,
		"recent_activity": recent_activity,
		"completed_objectives": completed_objectives,
		"mission_reports": mission_reports,
		"unlocked_chapters": unlocked_chapters,
		"quiz_correct": quiz_correct,
		"quiz_total": quiz_total,
		"unlocked_achievements": unlocked_achievements,
		"research_points": research_points,
		"unlocked_research": unlocked_research,
		"challenge_records": challenge_records,
		"unlocked_cosmetics": unlocked_cosmetics,
		"equipped_cosmetics": equipped_cosmetics,
		"concepts_encountered": concepts_encountered,
		"concepts_understood": concepts_understood,
		"concepts_mastered": concepts_mastered,
		"concept_mistakes": concept_mistakes,
		"concept_attempts": concept_attempts,
		"concept_xp_awarded": concept_xp_awarded,
		"attack_concepts_learned": attack_concepts_learned,
		"defence_concepts_learned": defence_concepts_learned,
	}
	payload["schema_version"] = 6
	SaveManager.save_json_dict(SaveManager.PROFILE_PATH, payload)


func load_profile() -> void:
	var had_file: bool = FileAccess.file_exists(SaveManager.PROFILE_PATH)
	var defaults: Dictionary = {
		"schema_version": 5,
		"player_username": "Defender",
		"total_xp": 0,
		"attack_xp": 0,
		"defence_xp": 0,
		"learning_xp": 0,
		"learning_streak": 0,
		"completed_missions": {},
		"completed_lessons": {},
		"completed_labs": {},
		"completed_chapters": {},
		"completed_adv_chapters": {},
		"chapter_objectives": {},
		"chapter_quiz_scores": {},
		"final_assessment_report": {},
		"recent_activity": [],
		"completed_objectives": {},
		"mission_reports": {},
		"unlocked_chapters": 1,
		"quiz_correct": 0,
		"quiz_total": 0,
		"unlocked_achievements": {},
		"research_points": 0,
		"unlocked_research": {},
		"challenge_records": {},
		"unlocked_cosmetics": {},
		"equipped_cosmetics": {
			"badge": "default_shield",
			"tower_skin": "standard_navy",
			"ui_theme": "dark_navy",
			"core_style": "cyan_core",
		},
		"concepts_encountered": {},
		"concepts_understood": {},
		"concepts_mastered": {},
		"concept_mistakes": {},
		"concept_attempts": {},
		"concept_xp_awarded": {},
		"attack_concepts_learned": {},
		"defence_concepts_learned": {},
	}
	var d: Dictionary = SaveManager.load_json_dict(SaveManager.PROFILE_PATH, defaults)
	player_username = str(d.get("player_username", "Defender")).strip_edges()
	if player_username.is_empty():
		player_username = "Defender"
	total_xp = maxi(0, int(d.get("total_xp", 0)))
	attack_xp = maxi(0, int(d.get("attack_xp", 0)))
	defence_xp = maxi(0, int(d.get("defence_xp", 0)))
	learning_xp = maxi(0, int(d.get("learning_xp", 0)))
	learning_streak = maxi(0, int(d.get("learning_streak", 0)))
	completed_missions = (d.get("completed_missions", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_missions")) == TYPE_DICTIONARY else {}
	completed_lessons = (d.get("completed_lessons", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_lessons")) == TYPE_DICTIONARY else {}
	completed_labs = (d.get("completed_labs", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_labs")) == TYPE_DICTIONARY else {}
	completed_chapters = (d.get("completed_chapters", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_chapters")) == TYPE_DICTIONARY else {}
	completed_adv_chapters = (d.get("completed_adv_chapters", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_adv_chapters")) == TYPE_DICTIONARY else {}
	chapter_objectives = (d.get("chapter_objectives", {}) as Dictionary).duplicate(true) if typeof(d.get("chapter_objectives")) == TYPE_DICTIONARY else {}
	chapter_quiz_scores = (d.get("chapter_quiz_scores", {}) as Dictionary).duplicate(true) if typeof(d.get("chapter_quiz_scores")) == TYPE_DICTIONARY else {}
	final_assessment_report = (d.get("final_assessment_report", {}) as Dictionary).duplicate(true) if typeof(d.get("final_assessment_report")) == TYPE_DICTIONARY else {}
	recent_activity = (d.get("recent_activity", []) as Array).duplicate(true) if typeof(d.get("recent_activity")) == TYPE_ARRAY else []
	completed_objectives = (d.get("completed_objectives", {}) as Dictionary).duplicate(true) if typeof(d.get("completed_objectives")) == TYPE_DICTIONARY else {}
	mission_reports = (d.get("mission_reports", {}) as Dictionary).duplicate(true) if typeof(d.get("mission_reports")) == TYPE_DICTIONARY else {}
	unlocked_chapters = maxi(1, int(d.get("unlocked_chapters", 1)))
	quiz_correct = maxi(0, int(d.get("quiz_correct", 0)))
	quiz_total = maxi(0, int(d.get("quiz_total", 0)))
	unlocked_achievements = (d.get("unlocked_achievements", {}) as Dictionary).duplicate(true) if typeof(d.get("unlocked_achievements")) == TYPE_DICTIONARY else {}
	research_points = maxi(0, int(d.get("research_points", 0)))
	unlocked_research = (d.get("unlocked_research", {}) as Dictionary).duplicate(true) if typeof(d.get("unlocked_research")) == TYPE_DICTIONARY else {}
	challenge_records = (d.get("challenge_records", {}) as Dictionary).duplicate(true) if typeof(d.get("challenge_records")) == TYPE_DICTIONARY else {}
	unlocked_cosmetics = (d.get("unlocked_cosmetics", {}) as Dictionary).duplicate(true) if typeof(d.get("unlocked_cosmetics")) == TYPE_DICTIONARY else {}
	equipped_cosmetics = (d.get("equipped_cosmetics", defaults["equipped_cosmetics"]) as Dictionary).duplicate(true) if typeof(d.get("equipped_cosmetics")) == TYPE_DICTIONARY else defaults["equipped_cosmetics"].duplicate(true)
	concepts_encountered = (d.get("concepts_encountered", {}) as Dictionary).duplicate(true) if typeof(d.get("concepts_encountered")) == TYPE_DICTIONARY else {}
	concepts_understood = (d.get("concepts_understood", {}) as Dictionary).duplicate(true) if typeof(d.get("concepts_understood")) == TYPE_DICTIONARY else {}
	concepts_mastered = (d.get("concepts_mastered", {}) as Dictionary).duplicate(true) if typeof(d.get("concepts_mastered")) == TYPE_DICTIONARY else {}
	concept_mistakes = (d.get("concept_mistakes", {}) as Dictionary).duplicate(true) if typeof(d.get("concept_mistakes")) == TYPE_DICTIONARY else {}
	concept_attempts = (d.get("concept_attempts", {}) as Dictionary).duplicate(true) if typeof(d.get("concept_attempts")) == TYPE_DICTIONARY else {}
	concept_xp_awarded = (d.get("concept_xp_awarded", {}) as Dictionary).duplicate(true) if typeof(d.get("concept_xp_awarded")) == TYPE_DICTIONARY else {}
	attack_concepts_learned = (d.get("attack_concepts_learned", {}) as Dictionary).duplicate(true) if typeof(d.get("attack_concepts_learned")) == TYPE_DICTIONARY else {}
	defence_concepts_learned = (d.get("defence_concepts_learned", {}) as Dictionary).duplicate(true) if typeof(d.get("defence_concepts_learned")) == TYPE_DICTIONARY else {}
	if not had_file:
		save_profile()
