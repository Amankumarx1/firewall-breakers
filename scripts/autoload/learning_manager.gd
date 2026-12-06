extends Node

var attack_entries: Array[Dictionary] = []
var defence_entries: Array[Dictionary] = []
var networking_lessons: Array[Dictionary] = []
var practical_labs: Array[Dictionary] = []
var mixed_quizzes: Array[Dictionary] = []
var campaign_chapters: Array[Dictionary] = []
var advanced_chapters: Array[Dictionary] = []
var glossary_entries: Array[Dictionary] = []

var selected_campaign_chapter: int = 0


func _ready() -> void:
	attack_entries = _load_json_array("res://data/attack_encyclopedia.json")
	defence_entries = _load_json_array("res://data/defence_encyclopedia.json")
	networking_lessons = _load_json_array("res://data/networking_lessons.json")
	practical_labs = _load_json_array("res://data/learning_labs.json")
	mixed_quizzes = _load_json_array("res://data/learning_quizzes.json")
	campaign_chapters = _load_json_array("res://data/campaign_chapters.json")
	advanced_chapters = _load_json_array("res://data/advanced_campaign.json")
	glossary_entries = _load_json_array("res://data/glossary.json")


func _load_json_array(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		return out
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return out
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for item: Variant in (parsed as Array):
			if typeof(item) == TYPE_DICTIONARY:
				out.append(item as Dictionary)
	return out


func get_attack_entry(entry_id: String) -> Dictionary:
	for a: Dictionary in attack_entries:
		if str(a.get("id", "")) == entry_id:
			return a
	return {}


func get_defence_entry(entry_id: String) -> Dictionary:
	for d: Dictionary in defence_entries:
		if str(d.get("id", "")) == entry_id:
			return d
	return {}


func get_networking_lesson(lesson_id: String) -> Dictionary:
	for n: Dictionary in networking_lessons:
		if str(n.get("id", "")) == lesson_id:
			return n
	return {}


func get_practical_lab(lab_id: String) -> Dictionary:
	for l: Dictionary in practical_labs:
		if str(l.get("id", "")) == lab_id:
			return l
	return {}


func get_all_quiz_questions(difficulty_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q_item: Dictionary in mixed_quizzes:
		var qd: Dictionary = q_item.duplicate(true)
		qd["source"] = str(qd.get("topic", "Mixed Assessment"))
		if difficulty_filter.is_empty() or str(qd.get("difficulty", "Beginner")) == difficulty_filter:
			out.append(qd)

	for a: Dictionary in attack_entries:
		if a.has("quiz") and a["quiz"] is Dictionary:
			var qa: Dictionary = (a["quiz"] as Dictionary).duplicate(true)
			qa["source"] = str(a.get("name", ""))
			qa["difficulty"] = str(a.get("difficulty", "Beginner"))
			if difficulty_filter.is_empty() or str(qa["difficulty"]) == difficulty_filter:
				out.append(qa)

	for d: Dictionary in defence_entries:
		if d.has("quiz") and d["quiz"] is Dictionary:
			var qdef: Dictionary = (d["quiz"] as Dictionary).duplicate(true)
			qdef["source"] = str(d.get("name", ""))
			qdef["difficulty"] = str(d.get("difficulty", "Beginner"))
			if difficulty_filter.is_empty() or str(qdef["difficulty"]) == difficulty_filter:
				out.append(qdef)

	for n: Dictionary in networking_lessons:
		if n.has("quiz") and n["quiz"] is Dictionary:
			var qn: Dictionary = (n["quiz"] as Dictionary).duplicate(true)
			qn["source"] = str(n.get("name", ""))
			qn["difficulty"] = str(n.get("difficulty", "Beginner"))
			if difficulty_filter.is_empty() or str(qn["difficulty"]) == difficulty_filter:
				out.append(qn)
	return out


func get_recommended_next_lesson() -> Dictionary:
	for a: Dictionary in attack_entries:
		if not ProgressManager.completed_lessons.get("atk:" + str(a["id"]), false):
			return {"kind": "attack", "entry": a}
	for d: Dictionary in defence_entries:
		if not ProgressManager.completed_lessons.get("def:" + str(d["id"]), false):
			return {"kind": "defence", "entry": d}
	for n: Dictionary in networking_lessons:
		if not ProgressManager.completed_lessons.get("net:" + str(n["id"]), false):
			return {"kind": "networking", "entry": n}
	return {"kind": "attack", "entry": attack_entries[0]} if not attack_entries.is_empty() else {}
