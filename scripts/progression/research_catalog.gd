class_name ResearchCatalog
extends RefCounted

const NODES: Array[Dictionary] = [
	{
		"id": "net_filter_1",
		"category": "Network Security",
		"title": "Deep Packet Inspection I",
		"cost_rp": 2,
		"requires": "",
		"desc": "+12% range for Packet Filter and Network Segmentation nodes.",
	},
	{
		"id": "net_worm_contain",
		"category": "Network Security",
		"title": "Zero-Trust Lateral Firewall",
		"cost_rp": 3,
		"requires": "net_filter_1",
		"desc": "+20% lateral slow effectiveness inside segmented zones.",
	},
	{
		"id": "app_waf_1",
		"category": "Application Security",
		"title": "Rule Signature Tuning",
		"cost_rp": 2,
		"requires": "",
		"desc": "+15% damage for WAF and Email Filter inspections.",
	},
	{
		"id": "app_upgrade_discount",
		"category": "Application Security",
		"title": "DevSecOps Automation",
		"cost_rp": 3,
		"requires": "app_waf_1",
		"desc": "Reduces tower upgrade Budget cost by 15%.",
	},
	{
		"id": "end_edr_range",
		"category": "Endpoint Security",
		"title": "Telemetry Sensor Calibration",
		"cost_rp": 2,
		"requires": "",
		"desc": "+15% detection range for EDR Sentinel and IDS/IPS sensors.",
	},
	{
		"id": "end_patch_eff",
		"category": "Endpoint Security",
		"title": "Rapid CVE Remediation",
		"cost_rp": 3,
		"requires": "end_edr_range",
		"desc": "+15% damage & faster vulnerability strip for Antivirus and Patch Server.",
	},
	{
		"id": "id_mfa_1",
		"category": "Identity Security",
		"title": "Hardened Token Enforcement",
		"cost_rp": 2,
		"requires": "",
		"desc": "+20% counter damage for MFA Gateway and stronger Honeypot lure slow.",
	},
	{
		"id": "id_auth_resilience",
		"category": "Identity Security",
		"title": "Zero-Trust Auth Monitoring",
		"cost_rp": 3,
		"requires": "id_mfa_1",
		"desc": "Reduces Server Core damage from Credential Thief and Insider Threat by 25%.",
	},
	{
		"id": "ir_backup_rec",
		"category": "Incident Response",
		"title": "Snapshot Pre-Staging",
		"cost_rp": 2,
		"requires": "",
		"desc": "+25% Backup Vault restore speed and +1 recovery charge per vault.",
	},
	{
		"id": "ir_emrg_cd",
		"category": "Incident Response",
		"title": "SOAR Playbook Optimization",
		"cost_rp": 3,
		"requires": "ir_backup_rec",
		"desc": "Reduces Defensive Emergency Action cooldowns by 18%.",
	},
]


static func get_all_nodes() -> Array[Dictionary]:
	return NODES


static func get_categories() -> Array[String]:
	return [
		"Network Security",
		"Application Security",
		"Endpoint Security",
		"Identity Security",
		"Incident Response",
	]


static func get_node_by_id(node_id: String) -> Dictionary:
	for n: Dictionary in NODES:
		if str(n["id"]) == node_id:
			return n
	return {}


static func has_research(node_id: String) -> bool:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var pm: Node = (ml as SceneTree).root.get_node_or_null("ProgressManager")
		if pm != null:
			var unlocked: Variant = pm.get("unlocked_research")
			if unlocked is Dictionary:
				return bool((unlocked as Dictionary).get(node_id, false))
	return false


static func can_unlock(node_id: String) -> Dictionary:
	var nd: Dictionary = get_node_by_id(node_id)
	if nd.is_empty():
		return {"ok": false, "reason": "Unknown research node."}
	if has_research(node_id):
		return {"ok": false, "reason": "Already researched."}
	var req: String = str(nd.get("requires", ""))
	if not req.is_empty() and not has_research(req):
		var req_nd: Dictionary = get_node_by_id(req)
		return {"ok": false, "reason": "Requires: %s" % str(req_nd.get("title", req))}
	var cost: int = int(nd.get("cost_rp", 2))
	var ml: MainLoop = Engine.get_main_loop()
	var rp: int = 0
	if ml is SceneTree:
		var pm: Node = (ml as SceneTree).root.get_node_or_null("ProgressManager")
		if pm != null:
			rp = int(pm.get("research_points"))
	if rp < cost:
		return {"ok": false, "reason": "Need %d RP (have %d RP)." % [cost, rp]}
	return {"ok": true, "cost": cost}
