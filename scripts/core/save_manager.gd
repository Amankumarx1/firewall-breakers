class_name SaveManager
extends RefCounted

## Handles local user:// persistence cleanly separated from UI scripts.
## Safely handles missing or corrupted files without wiping valid state.

const PROFILE_PATH: String = "user://player_profile.json"
const SETTINGS_PATH: String = "user://settings.cfg"
const PROGRESS_PATH: String = "user://progress.json"


static func _try_parse_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	if raw.strip_edges().is_empty():
		return {}
	var json: JSON = JSON.new()
	var err: Error = json.parse(raw)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data as Dictionary


static func load_json_dict(path: String, defaults: Dictionary = {}) -> Dictionary:
	var out: Dictionary = defaults.duplicate(true)
	if not FileAccess.file_exists(path):
		var bak_only: Dictionary = _try_parse_json_dict(path + ".bak")
		if not bak_only.is_empty():
			push_warning("SaveManager: primary %s missing; recovered from backup." % path)
			for k: Variant in bak_only.keys():
				out[k] = bak_only[k]
		return out
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("SaveManager: unable to read %s; trying backup." % path)
		var bak_read: Dictionary = _try_parse_json_dict(path + ".bak")
		if not bak_read.is_empty():
			for k: Variant in bak_read.keys():
				out[k] = bak_read[k]
		return out
	var raw: String = f.get_as_text()
	f.close()
	if raw.strip_edges().is_empty():
		push_warning("SaveManager: empty save file %s; checking backup." % path)
		var bak_empty: Dictionary = _try_parse_json_dict(path + ".bak")
		if not bak_empty.is_empty():
			for k: Variant in bak_empty.keys():
				out[k] = bak_empty[k]
		return out
	var json: JSON = JSON.new()
	var err: Error = json.parse(raw)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveManager: corrupted JSON at %s (%s); checking backup." % [path, json.get_error_message()])
		var bak_corrupt: Dictionary = _try_parse_json_dict(path + ".bak")
		if not bak_corrupt.is_empty():
			push_warning("SaveManager: restored valid state from %s.bak." % path)
			for k: Variant in bak_corrupt.keys():
				out[k] = bak_corrupt[k]
		return out
	var parsed: Dictionary = json.data as Dictionary
	for k: Variant in parsed.keys():
		out[k] = parsed[k]
	return out


static func save_json_dict(path: String, data: Dictionary) -> bool:
	var payload_str: String = JSON.stringify(data, "\t")
	# Preserve last known valid primary save into .bak before replacing
	var existing_valid: Dictionary = _try_parse_json_dict(path)
	if not existing_valid.is_empty():
		var bak_f: FileAccess = FileAccess.open(path + ".bak", FileAccess.WRITE)
		if bak_f != null:
			bak_f.store_string(JSON.stringify(existing_valid, "\t"))
			bak_f.flush()
			bak_f.close()

	if OS.has_feature("web") or OS.has_feature("mobile"):
		var mobile_f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if mobile_f == null:
			push_warning("SaveManager: failed to open %s on mobile/web storage." % path)
			return false
		mobile_f.store_string(payload_str)
		mobile_f.flush()
		mobile_f.close()
		return true

	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: failed to open %s for writing." % tmp_path)
		return false
	f.store_string(payload_str)
	f.flush()
	f.close()
	if FileAccess.file_exists(path):
		var err_rm: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if err_rm != OK:
			var direct: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if direct != null:
				direct.store_string(payload_str)
				direct.close()
				return true
			return false
	var err_rn: Error = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))
	if err_rn != OK:
		var direct2: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if direct2 != null:
			direct2.store_string(payload_str)
			direct2.close()
			return true
		return false
	return true


static func load_settings_dict() -> Dictionary:
	var out: Dictionary = {
		"master_volume": 1.0,
		"music_volume": 0.75,
		"sfx_volume": 0.85,
		"fullscreen": false,
		"resolution_index": 1,
		"ui_scale": 1.0,
		"animation_mode": 0,
		"show_tooltips": true,
		"show_damage_indicators": true,
		"show_learning_explanations": true,
	}
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		return out
	out["master_volume"] = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	out["music_volume"] = clampf(float(cfg.get_value("audio", "music_volume", 0.75)), 0.0, 1.0)
	out["sfx_volume"] = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	out["fullscreen"] = bool(cfg.get_value("display", "fullscreen", false))
	out["resolution_index"] = clampi(int(cfg.get_value("display", "resolution_index", 1)), 0, 2)
	out["ui_scale"] = clampf(float(cfg.get_value("display", "ui_scale", 1.0)), 0.85, 1.25)
	out["animation_mode"] = clampi(int(cfg.get_value("accessibility", "animation_mode", 0)), 0, 2)
	out["show_tooltips"] = bool(cfg.get_value("gameplay", "show_tooltips", true))
	out["show_damage_indicators"] = bool(cfg.get_value("gameplay", "show_damage_indicators", true))
	out["show_learning_explanations"] = bool(cfg.get_value("gameplay", "show_learning_explanations", true))
	return out


static func save_settings_dict(s: Dictionary) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "master_volume", float(s.get("master_volume", 1.0)))
	cfg.set_value("audio", "music_volume", float(s.get("music_volume", 0.75)))
	cfg.set_value("audio", "sfx_volume", float(s.get("sfx_volume", 0.85)))
	cfg.set_value("display", "fullscreen", bool(s.get("fullscreen", false)))
	cfg.set_value("display", "resolution_index", int(s.get("resolution_index", 1)))
	cfg.set_value("display", "ui_scale", float(s.get("ui_scale", 1.0)))
	cfg.set_value("accessibility", "animation_mode", int(s.get("animation_mode", 0)))
	cfg.set_value("gameplay", "show_tooltips", bool(s.get("show_tooltips", true)))
	cfg.set_value("gameplay", "show_damage_indicators", bool(s.get("show_damage_indicators", true)))
	cfg.set_value("gameplay", "show_learning_explanations", bool(s.get("show_learning_explanations", true)))
	return cfg.save(SETTINGS_PATH) == OK


static func export_save_code() -> String:
	var payload: Dictionary = {
		"v": 1,
		"profile": load_json_dict(PROFILE_PATH, {}),
		"progress": load_json_dict(PROGRESS_PATH, {}),
		"codex": load_json_dict("user://codex_save.json", {}),
	}
	var raw_json: String = JSON.stringify(payload)
	return "FD1:" + Marshalls.utf8_to_base64(raw_json)


static func import_save_code(raw_code: String) -> Dictionary:
	var trimmed: String = raw_code.strip_edges()
	if not trimmed.begins_with("FD1:"):
		return {"ok": false, "msg": "Invalid code format — expected FD1:..."}
	var b64: String = trimmed.substr(4).strip_edges()
	if b64.is_empty():
		return {"ok": false, "msg": "Save code is empty."}
	var decoded: String = Marshalls.base64_to_utf8(b64)
	if decoded.is_empty():
		return {"ok": false, "msg": "Failed to decode save code."}
	var json: JSON = JSON.new()
	if json.parse(decoded) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "msg": "Corrupted save code JSON."}
	var data: Dictionary = json.data as Dictionary
	if int(data.get("v", 0)) != 1:
		return {"ok": false, "msg": "Unsupported save code version."}
	var prof_d: Variant = data.get("profile", {})
	var prog_d: Variant = data.get("progress", {})
	var codex_d: Variant = data.get("codex", {})
	if typeof(prof_d) != TYPE_DICTIONARY or typeof(prog_d) != TYPE_DICTIONARY:
		return {"ok": false, "msg": "Save code missing profile/progress records."}
	save_json_dict(PROFILE_PATH, prof_d as Dictionary)
	save_json_dict(PROGRESS_PATH, prog_d as Dictionary)
	if typeof(codex_d) == TYPE_DICTIONARY and not (codex_d as Dictionary).is_empty():
		save_json_dict("user://codex_save.json", codex_d as Dictionary)
	return {"ok": true, "msg": "Save code imported! Progress restored."}
