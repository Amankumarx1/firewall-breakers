class_name CampaignManager
extends RefCounted

const CERTIFICATION_DISCLAIMER: String = (
	"EDUCATIONAL MILESTONE NOTICE: In-game ranks (including Cyber Guardian) and Final Security "
	+ "Assessment scores measure progress inside Firewall Defenders and are NOT real-world "
	+ "professional cybersecurity certifications."
)


func _get_autoload(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func _pm() -> Node:
	return _get_autoload("ProgressManager")


func _lm() -> Node:
	return _get_autoload("LearningManager")


func get_chapters() -> Array[Dictionary]:
	var lm: Node = _lm()
	if lm == null:
		return []
	var arr: Variant = lm.get("campaign_chapters")
	if arr is Array:
		var out: Array[Dictionary] = []
		for item: Variant in arr:
			if item is Dictionary:
				out.append(item)
		return out
	return []


func get_chapter(ch_num: int) -> Dictionary:
	for ch: Dictionary in get_chapters():
		if int(ch.get("chapter", 0)) == ch_num:
			return ch
	return {}


func is_chapter_unlocked(ch_num: int) -> bool:
	if ch_num <= 1:
		return true
	var pm: Node = _pm()
	if pm == null:
		return ch_num == 1
	var completed_map: Dictionary = pm.get("completed_chapters") as Dictionary
	var ch: Dictionary = get_chapter(ch_num)
	var reqs: Array = ch.get("required_chapters", [ch_num - 1])
	if reqs.is_empty():
		return true
	for r: Variant in reqs:
		var r_num: int = int(r)
		var r_key_id: String = "ch_%02d" % r_num
		if not bool(completed_map.get(str(r_num), false)) and not bool(completed_map.get(r_key_id, false)):
			return false
	return true


func is_chapter_completed(ch_num: int) -> bool:
	var pm: Node = _pm()
	if pm == null:
		return false
	var completed_map: Dictionary = pm.get("completed_chapters") as Dictionary
	return bool(completed_map.get(str(ch_num), false)) or bool(completed_map.get("ch_%02d" % ch_num, false))


func _extract_quiz_score(val: Variant) -> int:
	if val is Dictionary:
		return int((val as Dictionary).get("correct", 0))
	if typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT:
		return int(val)
	return 0


func evaluate_objective(ch: Dictionary, obj: Dictionary) -> Dictionary:
	var pm: Node = _pm()
	var ch_num: int = int(ch.get("chapter", 1))
	var ch_id: String = str(ch.get("id", "ch_%02d" % ch_num))
	var kind: String = str(obj.get("kind", ""))
	var req: int = maxi(1, int(obj.get("required", 1)))
	var desc: String = str(obj.get("desc", "Complete objective"))
	var current: int = 0

	if pm != null:
		var completed_lessons: Dictionary = pm.get("completed_lessons") as Dictionary
		var completed_missions: Dictionary = pm.get("completed_missions") as Dictionary
		var completed_labs: Dictionary = pm.get("completed_labs") as Dictionary
		var ch_objs: Dictionary = pm.get("chapter_objectives") as Dictionary
		var ch_quizzes: Dictionary = pm.get("chapter_quiz_scores") as Dictionary

		match kind:
			"lesson_prefix":
				var prefix: String = str(obj.get("prefix", ""))
				current = int(pm.call("count_lessons_by_prefix", prefix))
			"total_lessons":
				current = completed_lessons.size()
			"lesson_any":
				var ids: Array = obj.get("ids", [])
				for lid: Variant in ids:
					if bool(completed_lessons.get(str(lid), false)):
						current += 1
			"stage_flag":
				var flag_key: String = str(obj.get("key", ""))
				current = 1 if bool(ch_objs.get(flag_key, false)) else 0
			"chapter_quiz":
				current = _extract_quiz_score(ch_quizzes.get(ch_id, 0))
			"mission":
				var mid: String = str(obj.get("mission_id", ""))
				current = 1 if bool(completed_missions.get(mid, false)) else 0
			"lab":
				var lab_id: String = str(obj.get("lab_id", ""))
				current = 1 if bool(completed_labs.get(lab_id, false)) else 0

	var done: bool = current >= req
	if pm != null and done:
		var obj_id: String = str(obj.get("id", kind))
		var ch_objs_ref: Dictionary = pm.get("chapter_objectives") as Dictionary
		ch_objs_ref["%s:%s" % [ch_id, obj_id]] = true

	return {
		"id": str(obj.get("id", kind)),
		"kind": kind,
		"desc": desc,
		"current": mini(current, req),
		"raw_current": current,
		"required": req,
		"done": done,
	}


func get_chapter_status(ch: Dictionary) -> Dictionary:
	var ch_num: int = int(ch.get("chapter", 1))
	var ch_id: String = str(ch.get("id", "ch_%02d" % ch_num))
	var unlocked: bool = is_chapter_unlocked(ch_num)
	var completed: bool = is_chapter_completed(ch_num)
	var objs: Array = ch.get("objectives", [])
	var eval_list: Array[Dictionary] = []
	var done_count: int = 0

	for o_var: Variant in objs:
		if o_var is Dictionary:
			var ev: Dictionary = evaluate_objective(ch, o_var as Dictionary)
			eval_list.append(ev)
			if bool(ev.get("done", false)):
				done_count += 1

	var pm: Node = _pm()
	var quiz_best: int = 0
	if pm != null:
		var ch_quizzes: Dictionary = pm.get("chapter_quiz_scores") as Dictionary
		quiz_best = _extract_quiz_score(ch_quizzes.get(ch_id, 0))
	var quiz_arr: Array = ch.get("quiz", [])

	return {
		"chapter": ch_num,
		"id": ch_id,
		"unlocked": unlocked,
		"completed": completed,
		"done_count": done_count,
		"total_count": eval_list.size(),
		"all_objectives_done": eval_list.size() > 0 and done_count == eval_list.size(),
		"objectives_eval": eval_list,
		"quiz_best": quiz_best,
		"quiz_total": quiz_arr.size(),
	}


func record_stage_flag(flag_key: String, xp_reward: int = 30, label: String = "") -> int:
	var pm: Node = _pm()
	if pm == null or flag_key.is_empty():
		return 0
	var ch_objs: Dictionary = pm.get("chapter_objectives") as Dictionary
	if bool(ch_objs.get(flag_key, false)):
		return 0
	ch_objs[flag_key] = true
	if xp_reward > 0:
		pm.call("award_xp", xp_reward, "learn")
	if not label.is_empty():
		pm.call("add_recent_activity", "%s (+%d XP)" % [label, xp_reward])
	pm.call("save_profile")
	return xp_reward


func complete_chapter_if_ready(ch: Dictionary) -> Dictionary:
	var status: Dictionary = get_chapter_status(ch)
	if not bool(status.get("unlocked", false)):
		return {"completed": false, "reason": "Chapter is locked."}
	if not bool(status.get("all_objectives_done", false)):
		return {
			"completed": false,
			"reason": "Complete all %d chapter objectives (%d/%d done)." % [
				int(status.get("total_count", 0)),
				int(status.get("done_count", 0)),
				int(status.get("total_count", 0)),
			],
			"status": status,
		}

	var ch_num: int = int(ch.get("chapter", 1))
	var ch_title: String = str(ch.get("title", "Chapter %d" % ch_num))
	var xp_reward: int = int(ch.get("xp_reward", 120))
	var awarded: int = 0
	var pm: Node = _pm()
	if pm != null:
		awarded = int(pm.call("mark_chapter_completed", ch_num, ch_title, xp_reward))
	var report: Dictionary = build_chapter_report(ch, awarded)
	if ch_num == 10:
		report["final_assessment"] = build_final_assessment_report()
	return {
		"completed": true,
		"awarded_xp": awarded,
		"report": report,
	}


func build_chapter_report(ch: Dictionary, awarded_xp: int = 0) -> Dictionary:
	var ch_num: int = int(ch.get("chapter", 1))
	var ch_id: String = str(ch.get("id", "ch_%02d" % ch_num))
	var pm: Node = _pm()
	var quiz_score: int = 0
	if pm != null:
		var ch_quizzes: Dictionary = pm.get("chapter_quiz_scores") as Dictionary
		quiz_score = _extract_quiz_score(ch_quizzes.get(ch_id, 0))
	var quiz_total: int = (ch.get("quiz", []) as Array).size()

	return {
		"chapter": ch_num,
		"id": ch_id,
		"title": str(ch.get("title", "")),
		"xp_earned": awarded_xp,
		"quiz_score": quiz_score,
		"quiz_total": quiz_total,
		"what_you_learned": str(ch.get("what_you_learned", "")),
		"recommended_next": str(ch.get("recommended_next", "")),
		"is_final": ch_num == 10,
	}


func build_final_assessment_report() -> Dictionary:
	var pm: Node = _pm()
	var net_pct: int = 0
	var atk_pct: int = 0
	var def_pct: int = 0
	var labs_pct: int = 0
	var quiz_pct: int = 0
	var ir_pct: int = 0
	var exam_score: int = 0
	var rank_title: String = "Cyber Beginner"
	var level_num: int = 1
	var total_xp_val: int = 0

	if pm != null:
		var lessons: Dictionary = pm.get("completed_lessons") as Dictionary
		var missions: Dictionary = pm.get("completed_missions") as Dictionary
		var labs: Dictionary = pm.get("completed_labs") as Dictionary
		var chapters_done: Dictionary = pm.get("completed_chapters") as Dictionary
		var ch_quizzes: Dictionary = pm.get("chapter_quiz_scores") as Dictionary

		var net_done: int = int(pm.call("count_lessons_by_prefix", "net:"))
		var atk_done: int = int(pm.call("count_lessons_by_prefix", "atk:"))
		var def_done: int = int(pm.call("count_lessons_by_prefix", "def:"))
		var ch1_q: int = _extract_quiz_score(ch_quizzes.get("ch_01", 0))
		exam_score = _extract_quiz_score(ch_quizzes.get("ch_10", 0))

		net_pct = clampi(
			int(round((minf(float(net_done), 6.0) / 6.0) * 65.0 + (35.0 if is_chapter_completed(1) else (minf(float(ch1_q), 5.0) / 5.0) * 35.0))),
			0, 100
		)
		var threat_labs_done: int = (1 if bool(labs.get("lab_threat_id", false)) else 0) + (1 if bool(labs.get("lab_app_config", false)) else 0)
		atk_pct = clampi(
			int(round(float(threat_labs_done) * 30.0 + (minf(float(atk_done), 5.0) / 5.0) * 40.0)),
			0, 100
		)
		var def_missions_done: int = (
			(1 if bool(missions.get("def_server_room", false)) else 0)
			+ (1 if bool(missions.get("def_data_center", false)) else 0)
			+ (1 if bool(missions.get("def_cyber_city", false)) else 0)
		)
		def_pct = clampi(
			int(round(float(def_missions_done) * 20.0 + (minf(float(def_done), 5.0) / 5.0) * 40.0)),
			0, 100
		)
		labs_pct = clampi(int(round((minf(float(labs.size()), 5.0) / 5.0) * 100.0)), 0, 100)
		quiz_pct = clampi(int(pm.call("get_quiz_accuracy_pct")), 0, 100)
		ir_pct = clampi(
			(50 if bool(labs.get("lab_ir", false)) else 0)
			+ (30 if is_chapter_completed(8) else 0)
			+ (20 if (bool(lessons.get("def:incident_response", false)) or bool(lessons.get("def:siem", false))) else 0),
			0, 100
		)
		rank_title = str(pm.call("get_rank_title"))
		level_num = int(pm.call("get_player_level"))
		total_xp_val = int(pm.get("total_xp"))

	var weak_areas: Array[String] = []
	var recommendations: Array[String] = []
	if net_pct < 50:
		weak_areas.append("Networking Fundamentals (%d%%)" % net_pct)
		recommendations.append("Review DNS, TCP 3-Way Handshake, and OSI Model inside Campaign Chapter 1 Stage 2.")
	if atk_pct < 50:
		weak_areas.append("Threat Analysis & Hardening (%d%%)" % atk_pct)
		recommendations.append("Review Threat Encyclopedia entries and Practical Vulnerability Labs in Chapters 2 & 3.")
	if def_pct < 50:
		weak_areas.append("Defensive Architecture (%d%%)" % def_pct)
		recommendations.append("Revisit Firewall/WAF/IDS lessons and Server Room / Data Center Defence maps.")
	if labs_pct < 50:
		weak_areas.append("Hands-On Practical Labs (%d%%)" % labs_pct)
		recommendations.append("Complete all Practical Labs directly inside Campaign Chapter Stages.")
	if ir_pct < 50:
		weak_areas.append("Incident Response & Containment (%d%%)" % ir_pct)
		recommendations.append("Complete Lab 5: Incident Response and review SIEM/Backup recovery playbooks.")
	if quiz_pct < 60:
		weak_areas.append("Knowledge Retention Quizzes (%d%% accuracy)" % quiz_pct)
		recommendations.append("Replay mission Concept Briefs and Wave Debrief knowledge checks to reinforce weak topics.")

	if weak_areas.is_empty():
		recommendations.append("All core domains >=50%! Challenge Cyber City Defence Mode or test Advanced quizzes.")

	var domain_avg: float = float(net_pct + atk_pct + def_pct + labs_pct + quiz_pct + ir_pct) / 6.0
	var exam_pct: float = (float(exam_score) / 8.0) * 100.0
	var overall_score: int = clampi(int(round(domain_avg * 0.75 + exam_pct * 0.25)), 0, 100)

	var report: Dictionary = {
		"overall_score": overall_score,
		"exam_score": exam_score,
		"exam_total": 8,
		"networking_pct": net_pct,
		"attack_pct": atk_pct,
		"defence_pct": def_pct,
		"labs_pct": labs_pct,
		"quiz_pct": quiz_pct,
		"ir_pct": ir_pct,
		"weak_areas": weak_areas,
		"recommendations": recommendations,
		"rank_title": rank_title,
		"level": level_num,
		"total_xp": total_xp_val,
		"certification_note": CERTIFICATION_DISCLAIMER,
	}

	if pm != null:
		pm.set("final_assessment_report", report.duplicate(true))
		pm.call("save_profile")

	return report


# --- CYBER OPERATIONS: ADVANCED MISSIONS (OPTIONAL POST-CAMPAIGN) ---
func is_advanced_campaign_unlocked() -> bool:
	return is_chapter_completed(10)


func get_advanced_chapters() -> Array[Dictionary]:
	var lm: Node = _lm()
	if lm == null:
		return []
	var arr: Variant = lm.get("advanced_chapters")
	if arr is Array:
		var out: Array[Dictionary] = []
		for item: Variant in arr:
			if item is Dictionary:
				out.append(item)
		return out
	return []


func get_advanced_chapter_status(adv: Dictionary) -> Dictionary:
	var pm: Node = _pm()
	var unlocked: bool = is_advanced_campaign_unlocked()
	var aid: String = str(adv.get("id", ""))
	var completed: bool = false
	var lesson_id: String = str(adv.get("lesson_id", ""))
	var lab_id: String = str(adv.get("lab_id", ""))
	var def_map: String = str(adv.get("defence_map", ""))

	var l_done: bool = true
	var lab_done: bool = true
	var d_done: bool = true
	if pm != null:
		completed = bool((pm.get("completed_adv_chapters") as Dictionary).get(aid, false))
		var lessons: Dictionary = pm.get("completed_lessons") as Dictionary
		var missions: Dictionary = pm.get("completed_missions") as Dictionary
		var labs: Dictionary = pm.get("completed_labs") as Dictionary
		if not lesson_id.is_empty():
			l_done = bool(lessons.get(lesson_id, false))
		if not lab_id.is_empty():
			lab_done = bool(labs.get(lab_id, false))
		else:
			lab_done = bool((pm.get("chapter_objectives") as Dictionary).get("ch_01:investigate", false))
		if not def_map.is_empty():
			d_done = bool(missions.get("def_" + def_map, false))
		elif not lab_id.is_empty():
			d_done = bool(labs.get(lab_id, false))

	var done_cnt: int = (1 if l_done else 0) + (1 if lab_done else 0) + (1 if d_done else 0)
	return {
		"id": aid,
		"unlocked": unlocked,
		"completed": completed,
		"lesson_done": l_done,
		"lab_done": lab_done,
		"defence_done": d_done,
		"done_count": done_cnt,
		"total_count": 3,
		"all_done": unlocked and done_cnt == 3,
	}


func complete_advanced_chapter(adv: Dictionary) -> Dictionary:
	var st: Dictionary = get_advanced_chapter_status(adv)
	if not bool(st.get("all_done", false)):
		return {"completed": false, "reason": "Complete Lesson, Investigation & Lab/Defence stages first (%d/3)." % int(st.get("done_count", 0))}
	var pm: Node = _pm()
	var awarded: int = 0
	if pm != null:
		awarded = int(pm.call("mark_adv_chapter_completed", str(adv["id"]), str(adv["title"]), int(adv.get("xp_reward", 240))))
	return {"completed": true, "awarded_xp": awarded}
