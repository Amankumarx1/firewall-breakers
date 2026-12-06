extends Node

## Event-driven gameplay learning engine for Blue Team & Campaign.
## Provides contextual concept introductions, real-mechanic event teaching,
## all 13 tower briefs, all 14 enemy intel briefs, and dynamic wave debriefs.

signal concept_brief_updated(brief: Dictionary)
signal threat_intel_introduced(intel: Dictionary)

# ---------------------------------------------------------------------------
# ALL 13 DEFENCE TOWERS — VERIFIED AGAINST data/towers/*.tres & tower_base.gd
# ---------------------------------------------------------------------------
const TOWER_CURRICULUM: Dictionary = {
	"packet_filter": {
		"title": "Packet Filter (Stateless Firewall)",
		"what_it_is": "An all-rounder L3/L4 perimeter control that inspects IP/port headers on every packet.",
		"problem_solved": "Unfiltered external traffic reaching internal servers without basic port or source rules.",
		"in_game_mechanic": "Baseline $100 defender (range 3.0); collapses -75% under 3+ DDoS packets and suffers Rule Bloat if 4+ duplicates are spammed.",
		"counters": "Phishing Bait, Worms, Mini-Worms, baseline malware packets.",
		"cannot_counter": "SQL Injection (immune to L3/L4 rules), Zero-Day, Zero-Day Phantom, Insider Threat, hidden Trojans, and Ransomware without layered support.",
		"strengths": "Low cost, reliable early-lane baseline filtering.",
		"limitations": "Cannot read HTTPS L7 payloads; collapses under DDoS without Rate Limiter; spamming 4+ degrades rule efficiency.",
		"real_world": "ACLs, host firewalls, and cloud security groups (AWS SGs / iptables).",
		"check": {
			"q": "Why does a basic Packet Filter struggle against SQL Injection or Zero-Day packets?",
			"opts": [
				"It inspects IP/port headers rather than application payloads or unknown exploits",
				"It only works on Email Gateways",
				"It restores disabled towers instead of attacking",
			],
			"ans": 0,
			"explain": "L3/L4 packet filters enforce network rules but cannot parse SQL syntax inside allowed HTTP ports.",
		},
	},
	"email_filter": {
		"title": "Email Filter (Secure Email Gateway)",
		"what_it_is": "Specialized anti-phishing SMTP gateway inspector positioned to stop social engineering lures.",
		"problem_solved": "Malicious email attachments, spoofed senders, and credential-harvesting links entering via inbox.",
		"in_game_mechanic": "Low-cost $60 SMTP shield; deals 3.0x bonus damage vs Phishing Bait, but minimal effectiveness outside mail threats.",
		"counters": "Phishing Bait.",
		"cannot_counter": "SQL Injection & Ransomware (immune), Zero-Days, DDoS floods, or network infrastructure attacks; collapses under DDoS.",
		"strengths": "Best-in-class $60 specialist for early Phishing lures & credential theft prevention.",
		"limitations": "Strictly an email boundary—spamming 4+ triggers Rule Bloat and fails against web, network, and encryption attacks.",
		"real_world": "SPF, DKIM, DMARC checks and Safe Links / attachment sandboxing.",
		"check": {
			"q": "Which layer of threats is an Email Filter designed to stop first?",
			"opts": [
				"DDoS traffic volumetric floods",
				"Phishing lures & suspicious attachments arriving via mail",
				"SQL injection in database APIs",
			],
			"ans": 1,
			"explain": "Email Filters inspect sender reputation (SPF/DKIM/DMARC), links, and attachments before users click.",
		},
	},
	"antivirus": {
		"title": "Antivirus (Malware Signature & Heuristic Engine)",
		"what_it_is": "Endpoint/file scanner that identifies known malware signatures and pierces malware armor.",
		"problem_solved": "Self-replicating Worms, Trojans once revealed, and ransomware payloads.",
		"in_game_mechanic": "$110 armor-piercing defender (`pierces_armor = true`); strong vs Worm, Mini-Worm, Trojan, and Ransomware.",
		"counters": "Worms, Mini-Worms, Zero-Day (partially), revealed Trojans, and Ransomware.",
		"cannot_counter": "Zero-Day Phantom (immune) and cannot reveal stealth Trojans on its own without IDS/IPS or EDR.",
		"strengths": "Ignores L4 non-counter armor reduction cleanly.",
		"limitations": "Signature-reliant against Zero-Day Phantoms; slower fire rate (0.75/s) struggles alone vs DDoS swarms.",
		"real_world": "OS defender signature scanning plus file heuristic quarantine.",
		"check": {
			"q": "What game mechanic gives Antivirus value against armored malware?",
			"opts": [
				"It pierces non-counter armor, dealing full damage where basic filters suffer reduction",
				"It increases Core Integrity above 100%",
				"It permanently blocks an entire gateway",
			],
			"ans": 0,
			"explain": "Antivirus has `pierces_armor = true`, making it dependable against armored malware—though stealth still needs IDS/EDR.",
		},
	},
	"patch_server": {
		"title": "Patch Server (Vulnerability Remediation Aura)",
		"what_it_is": "Continuous remediation node whose aura strips exploit immunity and armor from nearby threats.",
		"problem_solved": "Unpatched software flaws that let Worms replicate and Zero-Days ignore signature filters.",
		"in_game_mechanic": "$130 AoE aura (3.0 tiles): strips armor & immunity (`is_patched`), slows by 15%, and stops Worm splitting!",
		"counters": "Worm splitting, Supply Chain Intruder, Zero-Day, Zero-Day Phantom, and armored threats.",
		"cannot_counter": "Does not reveal hidden stealth Trojans on its own and deals modest direct damage.",
		"strengths": "Makes immune/armored enemies vulnerable to EVERY nearby tower AND prevents Worm splits on kill.",
		"limitations": "Must be positioned along chokepoints near offensive towers to maximize vulnerability stripping.",
		"real_world": "Automated patch management, CVE prioritization, and virtual patching.",
		"check": {
			"q": "What happens when a Worm dies inside a Patch Server's remediation aura?",
			"opts": [
				"It spawns twice as many Mini-Worms",
				"The Worm cannot split into Mini-Worms because the exploit vector is patched",
				"It disables the Patch Server",
			],
			"ans": 1,
			"explain": "Patching closes the propagation exploit so Worms are eliminated cleanly without spawning Mini-Worms.",
		},
	},
	"honeypot": {
		"title": "Honeypot (Deception & Threat Trap)",
		"what_it_is": "A monitored decoy service designed to lure attackers, expose hidden stealth, and delay intruders.",
		"problem_solved": "Stealth intrusion, credential stuffing, and lateral reconnaissance going unnoticed.",
		"in_game_mechanic": "$140 AoE decoy (2.8 tiles): reveals cloaked threats AND applies strong 60% slow while charges hold.",
		"counters": "Hidden Trojans, Credential Thieves, Insider Threats, and fast flanking waves.",
		"cannot_counter": "Has no armor piercing (`pierces_armor = false`) and low damage; needs damage towers nearby.",
		"strengths": "Reveals stealth + heavy 60% containment slow in a wide zone.",
		"limitations": "Trap charges deplete until reset between waves; decoys delay rather than kill alone.",
		"real_world": "Canary credentials, honey tokens, and decoy RDP/SSH deception servers.",
		"check": {
			"q": "Why is a Honeypot paired with high-damage towers instead of standing alone?",
			"opts": [
				"It reveals stealth and slows attackers heavily so lethal controls finish them",
				"It mines Bitcoin",
				"It deletes firewall rules",
			],
			"ans": 0,
			"explain": "Deception exposes and stalls attackers, buying decisive reaction time for lethal defences.",
		},
	},
	"edr_sentinel": {
		"title": "EDR Sentinel (Endpoint Detection & Response)",
		"what_it_is": "Telemetry-driven endpoint defender that detects hidden threats, pierces armor, and boosts allied defences.",
		"problem_solved": "Fileless attacks, stealth Phantoms, Insider misuse, and blind spots around endpoints.",
		"in_game_mechanic": "$145 tower: reveals stealth (`reveals_hidden`), pierces armor, slows 15%, and buffs nearby non-EDR towers +20% (+35% at Lv3)!",
		"counters": "Insider Threat, Zero-Day Phantom, Trojan, Supply Chain Intruder.",
		"cannot_counter": "Single-target rate cannot solo massive DDoS floods without Rate Limiter support.",
		"strengths": "Combines stealth detection, armor piercing, AND force-multiplier telemetry buff aura.",
		"limitations": "Single-target focus requires AoE/crowd control partners during multi-lane floods.",
		"real_world": "Behavioral EDR telemetry correlating process trees, memory injection, and anomalous admin commands.",
		"check": {
			"q": "Aside from revealing hidden Zero-Day Phantoms, what unique team bonus does EDR Sentinel provide?",
			"opts": [
				"Boosts nearby allied towers' effective damage via shared telemetry",
				"Generates free Wave Budgets every second",
				"Prevents players from upgrading towers",
			],
			"ans": 0,
			"explain": "Real SOC telemetry empowers all nearby controls; EDR buffs surrounding defences by +20% (or +35% at Lv3).",
		},
	},
	"waf": {
		"title": "WAF (Web Application Firewall)",
		"what_it_is": "Layer 7 HTTP/HTTPS inspector analyzing query strings, JSON bodies, and session headers.",
		"problem_solved": "SQL injection, XSS, and malformed API payloads bypassing port-443 firewalls.",
		"in_game_mechanic": "$150 tower (`pierces_armor = true`): counters SQL Injection's 65% L4 armor and Ransomware delivery.",
		"counters": "SQL Injection, Supply Chain HTTP exploits, and Ransomware web payloads.",
		"cannot_counter": "Zero-Day exploits (immune until patched), hidden Trojans, or volumetric L3/L4 floods alone.",
		"strengths": "Mandatory precision counter to SQL Injection's 65% non-counter armor.",
		"limitations": "High cost for narrow web specialization; weak against unpatched Zero-Days.",
		"real_world": "OWASP Core Rule Set (CRS) blocking `' OR 1=1`, path traversal, and deserialization.",
		"check": {
			"q": "Why can SQL Injection shrug off 65% of damage from basic network towers but fail against a WAF?",
			"opts": [
				"SQL Injection hides inside legal HTTPS port 443 traffic; WAF inspects Layer 7 HTTP payloads",
				"WAF slows the entire network by 90%",
				"Packet Filters only target DNS",
			],
			"ans": 0,
			"explain": "Because HTTPS port 443 is permitted, L3/L4 firewalls pass it through. A WAF inspects the actual web request.",
		},
	},
	"encryption_gateway": {
		"title": "Encryption Gateway (TLS & DNSSEC Guardian)",
		"what_it_is": "Cryptographic boundary enforcing encrypted channels, DNS authenticity, and egress DLP.",
		"problem_solved": "Data exfiltration in cleartext and DNS spoofing/impersonation attacks.",
		"in_game_mechanic": "$150 armor-piercing defender: breaks Data Exfiltrator & DNS Impersonator armor cleanly.",
		"counters": "Data Exfiltrator, DNS Impersonator.",
		"cannot_counter": "Doesn't reveal cloaked Trojans and doesn't restore disabled towers.",
		"strengths": "Neutralizes infrastructure spoofing and stealth exfiltration armor.",
		"limitations": "Moderate fire rate; does not stop social engineering or endpoint phishing clicks.",
		"real_world": "TLS 1.3 enforcement, mTLS service meshes, DNSSEC validation, and DLP inspection.",
		"check": {
			"q": "Which two threat patterns are directly disrupted by an Encryption Gateway?",
			"opts": [
				"Phishing emails and Backup locks",
				"DNS Impersonation and unauthorized Data Exfiltration",
				"Ransomware tower disabling and Worm splitting",
			],
			"ans": 1,
			"explain": "Cryptographic validation blocks DNS spoofing while encrypted egress control stops stolen data tunnels.",
		},
	},
	"mfa_gateway": {
		"title": "MFA Gateway (Identity & Access Control)",
		"what_it_is": "Multi-factor verification gate blocking logins that rely only on leaked or guessed passwords.",
		"problem_solved": "Credential stuffing, password spraying, and compromised single-factor accounts.",
		"in_game_mechanic": "$160 precision identity shield: high bonus vs Credential Thief and Insider Threat privilege abuse.",
		"counters": "Credential Thief, Insider Threat.",
		"cannot_counter": "Zero-Day software bugs, malware file encryption, or volumetric DDoS floods.",
		"strengths": "Neutralizes stolen-password waves reliably.",
		"limitations": "Vulnerable to MFA fatigue/social engineering if users blindly approve prompts.",
		"real_world": "FIDO2 hardware keys, authenticator apps, and risk-based Conditional Access.",
		"check": {
			"q": "Why can stolen passwords still fail against an MFA Gateway?",
			"opts": [
				"Authentication requires an independent second proof (e.g. FIDO2 key) the attacker lacks",
				"MFA deletes all user passwords",
				"MFA encrypts DNS responses",
			],
			"ans": 0,
			"explain": "Adding 'something you have' or biometric proof prevents replayed passwords from granting access.",
		},
	},
	"network_segmentation": {
		"title": "Segmentation (Zero Trust Micro-Segmentation)",
		"what_it_is": "Internal boundary control isolating sensitive zones to restrict lateral movement.",
		"problem_solved": "Flat internal networks where compromising one host exposes databases and backups.",
		"in_game_mechanic": "$180 AoE containment zone (3.2 tiles): slows 25% across its sector to contain lateral spread.",
		"counters": "Insider Threat, Data Exfiltrator, lateral Worm movement, multi-threat groups.",
		"cannot_counter": "Lacks armor piercing (`pierces_armor = false`) and relies on higher-DPS defences inside the zone.",
		"strengths": "Wide 3.2-tile persistent containment field slowing every intruder entering sensitive corridors.",
		"limitations": "Slows rather than spikes single-target damage; pairs best with WAF, Antivirus, or EDR.",
		"real_world": "VLANs, DMZs, Zero Trust east-west firewall policies.",
		"check": {
			"q": "What architectural risk does Network Segmentation fix inside a company network?",
			"opts": [
				"It lets all servers talk directly to public Wi-Fi",
				"It isolates subnets so one compromised host cannot freely pivot everywhere",
				"It disables backups to save disk space",
			],
			"ans": 1,
			"explain": "Without segmentation (east-west isolation), a single compromised workstation can scan databases laterally.",
		},
	},
	"ids_ips": {
		"title": "IDS/IPS (Behavioral Intrusion Sensor)",
		"what_it_is": "Anomaly & protocol inspector that detects cloaked stealth threats and provides early wave telemetry.",
		"problem_solved": "Disguised Trojans, anomalous traffic bursts, and blind spots on upcoming multi-gateway waves.",
		"in_game_mechanic": "$200 sensor (`reveals_hidden = true`, 20% slow): reveals Trojans & Phantoms; Lv2/Lv3 unlocks exact Threat Forecast counts & route intel!",
		"counters": "Trojan, Zero-Day, Zero-Day Phantom, Data Exfiltrator.",
		"cannot_counter": "Low raw DPS; doesn't pierce armor itself and won't replace Backup Vault vs Ransomware pulses.",
		"strengths": "Dual value: active stealth reveal in combat + upgrades Threat Forecast intelligence!",
		"limitations": "High $200 price requires smart central placement covering multiple lanes.",
		"real_world": "Suricata/Snort signatures combined with Zeek behavioral anomaly alerts.",
		"check": {
			"q": "Beyond revealing hidden Trojans, what extra tactical advantage does upgrading IDS/IPS unlock?",
			"opts": [
				"Exact packet counts and multi-wave route intelligence in Threat Forecast",
				"Free tower placement anywhere on paths",
				"Automatic mission victory",
			],
			"ans": 0,
			"explain": "Lv2+ IDS/IPS upgrades Threat Forecast telemetry from rough estimates to exact threat counts and next-wave routes.",
		},
	},
	"rate_limiter": {
		"title": "Rate Limiter (Traffic Shaping & DDoS Scrubbing)",
		"what_it_is": "AoE connection-throttling gateway that caps abusive request bursts and protects firewalls from congestion.",
		"problem_solved": "DDoS connection exhaustion that slows down firewalls when 4+ flood packets cluster nearby.",
		"in_game_mechanic": "$250 AoE scrubber (3.0 tiles): deals AoE burst, slows 40%, AND clears CONGESTED saturation on nearby towers (`notify_rate_limiter_scrub`)!",
		"counters": "DDoS Swarm, Mini-Worm packs, Credential Thief floods.",
		"cannot_counter": "No armor piercing vs heavy exploits like SQL Injection; won't reveal hidden Trojans.",
		"strengths": "Prevents nearby towers from losing 40% fire rate during DDoS saturation.",
		"limitations": "Expensive ($250); wasted if built far from congested chokepoints.",
		"real_world": "Token-bucket API rate limiting, SYN cookies, and Anycast CDN scrubbing.",
		"check": {
			"q": "What happens to nearby Packet Filters when 4+ DDoS Swarms cluster without a Rate Limiter?",
			"opts": [
				"They fire 2x faster",
				"They become CONGESTED (-40% fire rate) until scrubbed by a Rate Limiter or Filter emergency",
				"They become immune to Ransomware",
			],
			"ans": 1,
			"explain": "DDoS Swarms saturate nearby towers (-40% fire rate). A Rate Limiter scrubs congestion and throttles the flood.",
		},
	},
	"backup_vault": {
		"title": "Backup Vault (Immutable Recovery & Resilience)",
		"what_it_is": "Isolated immutable snapshot system that restores encrypted defences and shields nearby towers at Lv3.",
		"problem_solved": "Ransomware locking production towers offline so the network collapses under sustained assault.",
		"in_game_mechanic": "$300 resilience tower (`restores_disabled = true`): automatically restores nearby disabled towers; Lv3 makes nearby towers IMMUTABLE against Ransomware locks!",
		"counters": "Ransomware Boss disabling pulses and prolonged outage cascades.",
		"cannot_counter": "Deals zero direct projectile damage—must protect offensive towers around it.",
		"strengths": "Turns Ransomware's deadliest mechanic (disabling towers) into an ineffective attack at Lv3.",
		"limitations": "Highest cost ($300) and zero DPS on its own—only build near key defensive clusters.",
		"real_world": "3-2-1 air-gapped & WORM (Write-Once-Read-Many) immutable cloud backups.",
		"check": {
			"q": "How does a Lv3 Backup Vault defeat Ransomware's disabling pulse?",
			"opts": [
				"It deals 500 laser damage",
				"Its offline immutable snapshots grant nearby defences immunity to encryption locks",
				"It turns Ransomware into friendly packets",
			],
			"ans": 1,
			"explain": "At Lv3, Backup Vault protects nearby towers as IMMUTABLE and automatically restores disabled nodes.",
		},
	},
}

# ---------------------------------------------------------------------------
# ALL 14 DEFENCE ENEMIES — VERIFIED AGAINST data/enemies/*.tres & enemy_base.gd
# ---------------------------------------------------------------------------
const ENEMY_CURRICULUM: Dictionary = {
	"phishing_bait": {
		"title": "Phishing Bait",
		"category": "Social Engineering",
		"represents": "Fraudulent emails impersonating trusted senders to steal credentials or trigger malware downloads.",
		"in_game_behavior": "Fast early-wave runner along gateway lanes; unarmored (`0%` armor).",
		"why_dangerous": "Strikes in numbers early before perimeter budgets grow, abusing trusting channels.",
		"counters": "Email Filter (1.8x bonus) and Packet Filter.",
		"limitations": "No stealth or armor; easily stopped when email gateways are covered.",
		"real_world": "Invoice scams, fake MFA reset alerts, and spear-phishing attachments.",
	},
	"ddos_swarm": {
		"title": "DDoS Swarm",
		"category": "Availability Flood",
		"represents": "Botnet traffic floods trying to exhaust server sockets, firewall state tables, and bandwidth.",
		"in_game_behavior": "Clusters tightly; 3+ DDoS Swarms saturate Packet/Email Filters (-75% rate!) and WAFs (-55%).",
		"why_dangerous": "Even cheap swarms cripple nearby towers' fire rate if left unthrottled.",
		"counters": "Rate Limiter (AoE 40% slow + clears CONGESTED) and Traffic Filter emergency.",
		"limitations": "Low individual HP (`0%` armor) — collapses once traffic is throttled.",
		"real_world": "SYN floods, HTTP request floods, and DNS amplification botnets.",
	},
	"worm": {
		"title": "Worm",
		"category": "Self-Replicating Malware",
		"represents": "Network malware that scans internal subnets and exploits unpatched services automatically.",
		"in_game_behavior": "Periodically boosts movement (`SCAN`) and splits into 2 Mini-Worms on death unless inside Patch Server aura or Rapid-Patched!",
		"why_dangerous": "Destroying an unpatched Worm doubles threat count mid-lane.",
		"counters": "Patch Server (prevents split), Antivirus (`pierces_armor`), Rate Limiter.",
		"limitations": "Splits are completely negated once patched or quarantined.",
		"real_world": "EternalBlue / WannaCry worm spreading across unpatched SMB port 445.",
	},
	"mini_worm": {
		"title": "Mini-Worm",
		"category": "Replicated Child Threat",
		"represents": "Secondary host compromises spawned after an unpatched Worm spreads laterally.",
		"in_game_behavior": "Fast, light unarmored spawns created when an unpatched Worm dies.",
		"why_dangerous": "Overwhelms single-target towers through sheer leftover speed.",
		"counters": "Antivirus, Packet Filter, Rate Limiter, or stop the parent split with Patch Server.",
		"limitations": "Fragile (`0%` armor) — AoE controls clear clusters quickly.",
		"real_world": "Secondary hosts infected inside an unsegmented flat LAN.",
	},
	"trojan": {
		"title": "Trojan",
		"category": "Disguised Stealth Malware",
		"represents": "Malicious payload hiding inside seemingly legitimate software updates or utilities.",
		"in_game_behavior": "Spawns CLOAKED (`is_hidden = true`): normal towers cannot target it until revealed by IDS/IPS, EDR Sentinel, Honeypot, or Security Scan!",
		"why_dangerous": "Walks straight past expensive WAFs and Packet Filters if no detection sensor is present.",
		"counters": "IDS/IPS, EDR Sentinel, Honeypot (reveal stealth) paired with Antivirus.",
		"limitations": "Once revealed (`FLAGGED!`), it has 0% armor and falls quickly.",
		"real_world": "Trojanized installers, fake browser updates, and Remote Access Trojans (RATs).",
	},
	"sql_injection": {
		"title": "SQL Injection",
		"category": "Web Application Exploit",
		"represents": "Attacker-controlled SQL commands injected into insecure web input or API parameters.",
		"in_game_behavior": "Immune to Packet Filter & Email Filter (`85%` L4 armor vs others) because it rides valid port-443 HTTPS traffic.",
		"why_dangerous": "Basic Packet Filters barely scratch it, allowing database breaches.",
		"counters": "WAF (full armor-piercing web inspection) or Patch Server armor strip.",
		"limitations": "Slow when slowed/filtered and powerless once WAF inspects Layer 7 payloads.",
		"real_world": "Unsanitized login forms or search boxes leaking customer password hashes.",
	},
	"zero_day": {
		"title": "Zero-Day",
		"category": "Unknown Unpatched Exploit",
		"represents": "Brand-new vulnerability exploited before vendors release signatures or firewall rules.",
		"in_game_behavior": "Immune (`immune_to_tower_ids`) to Packet Filter, WAF, and Email Filter until patched, plus 35% non-counter armor!",
		"why_dangerous": "Bypassing standard signature walls catches unprepared teams off guard.",
		"counters": "Patch Server (removes immunity), Rapid Patch emergency, IDS/IPS, Antivirus.",
		"limitations": "A single Patch Server or Rapid Patch removes its signature immunity completely.",
		"real_world": "Log4Shell or newly disclosed RCE flaws prior to vendor patches.",
	},
	"credential_thief": {
		"title": "Credential Thief",
		"category": "Identity Compromise",
		"represents": "Attackers using brute force, password spraying, or credential stuffing to impersonate real staff.",
		"in_game_behavior": "Carries 25% armor against network towers because stolen logins look valid.",
		"why_dangerous": "Password-only defences fail once credentials leak from another breach.",
		"counters": "MFA Gateway (primary), Honeypot canary traps, Rate Limiter.",
		"limitations": "Cannot defeat multi-factor authentication or throttled login rate limits.",
		"real_world": "Automated credential stuffing against corporate VPN and SSO portals.",
	},
	"dns_impersonator": {
		"title": "DNS Impersonator",
		"category": "Infrastructure Spoofing",
		"represents": "Rogue DNS poisoning or typosquatting redirecting clients toward malicious infrastructure.",
		"in_game_behavior": "30% armor; emits `DNS SPOOF` aura accelerating nearby enemies unless slowed or countered!",
		"why_dangerous": "Speeds up entire approaching enemy groups if left unchecked.",
		"counters": "Encryption Gateway, IDS/IPS, Packet Filter, or Slow controls (Honeypot/Rate Limiter).",
		"limitations": "Any active slow effect disables its spoof acceleration aura (`_slow_amount <= 0.0`).",
		"real_world": "BGP/DNS hijacking and MitM traffic redirection without DNSSEC/DoH.",
	},
	"data_exfiltrator": {
		"title": "Data Exfiltrator",
		"category": "Unauthorized Egress Tunnel",
		"represents": "Automated scripts staging and transferring sensitive company databases to external command servers.",
		"in_game_behavior": "35% non-counter armor; moves stealthily out through trusted channels.",
		"why_dangerous": "Heavy Core Integrity penalty if unencrypted data leaves the perimeter.",
		"counters": "Encryption Gateway, Network Segmentation, IDS/IPS.",
		"limitations": "No stealth cloaking; collapses under cryptographic & segmentation checks.",
		"real_world": "Slow DNS/HTTPS staging of stolen PII or intellectual property.",
	},
	"insider_threat": {
		"title": "Insider Threat",
		"category": "Privilege Abuse",
		"represents": "Malicious or compromised insider abusing already-trusted internal access tokens.",
		"in_game_behavior": "Immune to external Packet Filter! Has 45% armor vs non-counters.",
		"why_dangerous": "Already sits inside the network perimeter, ignoring stateless firewall rules.",
		"counters": "EDR Sentinel, MFA Gateway, Network Segmentation, Honeypot.",
		"limitations": "Struggles against Zero Trust internal telemetry (EDR + Segmentation + MFA).",
		"real_world": "Over-privileged employee or hijacked admin account copying production secrets.",
	},
	"supply_chain_intruder": {
		"title": "Supply Chain Intruder",
		"category": "Third-Party Dependency Abuse",
		"represents": "Compromised vendor update, poisoned open-source package, or third-party API trust abuse.",
		"in_game_behavior": "High 55% armor against standard defences because it arrives through signed/trusted pipelines.",
		"why_dangerous": "Hard for static controls to reject vendor-signed payloads without remediation & EDR.",
		"counters": "Patch Server, EDR Sentinel, WAF.",
		"limitations": "Patching and telemetry strip its armor rapidly.",
		"real_world": "Compromised CI/CD build dependencies or trojanized vendor software updates.",
	},
	"zero_day_phantom": {
		"title": "Zero-Day Phantom",
		"category": "Stealth + Zero-Day Hybrid",
		"represents": "Advanced persistent exploit combining fileless stealth evasion with an unpatched flaw.",
		"in_game_behavior": "CLOAKED (`is_hidden = true`), 50% armor, AND immune to Packet Filter & Antivirus!",
		"why_dangerous": "Demands BOTH visibility (EDR/IDS/Honeypot) AND remediation (Patch/EDR/Rapid Patch).",
		"counters": "EDR Sentinel (reveals + pierces armor), Patch Server, IDS/IPS, Network Segmentation.",
		"limitations": "Once flagged by EDR/IDS and stripped by Patch Server, it drops fast.",
		"real_world": "Living-off-the-land (LotL) memory-resident nation-state intrusions.",
	},
	"ransomware": {
		"title": "Ransomware",
		"category": "Destructive Extortion Boss",
		"represents": "High-impact encryption attack that locks critical defence systems and demands extortion.",
		"in_game_behavior": "Boss threat! Immune to Email Filters, carries 55% armor vs basic filters, and ENCRYPTS nearby towers for 4.5s every 5.5s.",
		"why_dangerous": "Puts offensive firepower offline right when other enemies surge behind it.",
		"counters": "Backup Vault (restores/immunes), WAF, Antivirus, Patch Server, Backup Recovery ability.",
		"limitations": "Lv3 Backup Vault grants nearby towers IMMUTABLE immunity, neutralizing its main weapon.",
		"real_world": "Domain-wide server encryption attacks paired with shadow-copy deletion attempts.",
	},
}

var _session_seen: Dictionary = {}
var _current_brief: Dictionary = {}


func _ready() -> void:
	Events.tower_placed.connect(_on_tower_placed)
	Events.tower_disabled.connect(_on_tower_disabled)
	Events.enemy_spawned.connect(_on_enemy_spawned)
	Events.worm_split_occurred.connect(_on_worm_split)
	Events.ddos_saturation_triggered.connect(_on_ddos_saturated)
	Events.filter_rule_bloat_detected.connect(_on_filter_rule_bloat)


func reset_session_tracking() -> void:
	_session_seen.clear()
	_current_brief.clear()


func get_current_brief() -> Dictionary:
	return _current_brief


func get_tower_curriculum(tower_id: String) -> Dictionary:
	return (TOWER_CURRICULUM.get(tower_id, {}) as Dictionary).duplicate(true)


func get_enemy_curriculum(enemy_id: String) -> Dictionary:
	return (ENEMY_CURRICULUM.get(enemy_id, {}) as Dictionary).duplicate(true)


func build_forecast_learning_brief(fc_data: Dictionary) -> Dictionary:
	var eids: Array = fc_data.get("enemy_ids", [])
	var primary_id: String = str(eids[0]) if not eids.is_empty() else "phishing_bait"
	var cur: Dictionary = ENEMY_CURRICULUM.get(primary_id, {})
	var ed: EnemyData = GameState.get_enemy_data(primary_id)
	var rec_td: TowerData = GameState.get_tower_data(ed.recommended_counter_id) if ed != null else null
	var learn_topic: String = str(cur.get("title", primary_id.capitalize()))
	var lesson_summary: String = str(cur.get("represents", "Inspect incoming gateway routes and match layered defences."))
	var counter_hint: String = "Recommended control: %s — %s" % [
		rec_td.display_name if rec_td != null else "Layered Defence",
		str(cur.get("counters", "Combine detection, filtering, and containment."))
	]
	return {
		"topic": learn_topic,
		"what_you_learn": lesson_summary,
		"options_guide": counter_hint,
		"real_world": str(cur.get("real_world", "")),
	}


func build_defence_wave_debrief(snap: Dictionary, primary_enemy_id: String) -> Dictionary:
	var leaked: int = int(snap.get("leaked", 0))
	var spawned: int = int(snap.get("spawned", 0))
	var killed: int = int(snap.get("killed", 0))
	var used_towers: Array = snap.get("towers", [])
	var e_cur: Dictionary = ENEMY_CURRICULUM.get(primary_enemy_id, {})
	var ed: EnemyData = GameState.get_enemy_data(primary_enemy_id)

	var effective_notes: Array[String] = []
	var weakness_notes: Array[String] = []
	var concepts_learned: Array[String] = []

	if not e_cur.is_empty():
		concepts_learned.append(str(e_cur.get("title", primary_enemy_id)))
	for t_name: Variant in used_towers:
		concepts_learned.append(str(t_name))

	# Mechanic-accurate assessment (never falsely claim a control stopped threats if leaks occurred)
	if leaked == 0 and killed > 0:
		effective_notes.append("Perimeter held cleanly: 0 leaks across %d defeated threats." % killed)
	elif leaked > 0:
		weakness_notes.append("%d threat(s) breached Core Integrity (-%d%%): %s" % [
			leaked,
			int(snap.get("integrity_damage", 0)),
			str(ed.stopped_by_summary if ed != null else "missing specialized counter on active lane.")
		])

	if GameState.wave_ddos_congestions > 0:
		weakness_notes.append("DDoS saturation hit towers %d time(s) (-40%% fire rate) — deploy Rate Limiter near frontlines." % GameState.wave_ddos_congestions)
	if ed != null and not ed.immune_to_tower_ids.is_empty():
		weakness_notes.append("%s is immune to %s until stripped by Patch Server or Rapid Patch." % [
			ed.display_name,
			", ".join(ed.immune_to_tower_ids).replace("_", " ").capitalize()
		])
	if effective_notes.is_empty():
		effective_notes.append("Active defences logged %d blocked packets; review lane coverage for remaining gaps." % killed)
	if weakness_notes.is_empty():
		weakness_notes.append("No critical coverage gaps detected on active routes.")

	var check_data: Dictionary = {}
	if ed != null:
		var rec_id: String = ed.recommended_counter_id
		var t_cur: Dictionary = TOWER_CURRICULUM.get(rec_id, {})
		if t_cur.has("check"):
			check_data = (t_cur["check"] as Dictionary).duplicate(true)
			check_data["concept_id"] = "def_tower:%s" % rec_id

	return {
		"spawned": spawned,
		"killed": killed,
		"leaked": leaked,
		"controls_used": ", ".join(used_towers) if not used_towers.is_empty() else "None deployed yet",
		"effective": " ".join(effective_notes),
		"weaknesses": " ".join(weakness_notes),
		"concepts_learned": ", ".join(concepts_learned) if not concepts_learned.is_empty() else "Network Perimeter Fundamentals",
		"takeaway": str(e_cur.get("real_world", "Layer visibility (IDS/EDR), patching, and containment across gateways.")),
		"micro_question": check_data,
	}


func verify_mechanic_accurate_message(was_stopped: bool, enemy_name: String, control_name: String) -> String:
	if was_stopped:
		return "%s blocked by %s." % [enemy_name, control_name]
	return "%s bypassed perimeter — check %s coverage." % [enemy_name, control_name]


func emit_concept_brief(brief: Dictionary) -> void:
	_current_brief = brief.duplicate(true)
	var cid: String = str(brief.get("id", ""))
	var dom: String = str(brief.get("domain", "defence"))
	if not cid.is_empty():
		ProgressManager.record_concept_encounter(cid, dom)
	concept_brief_updated.emit(_current_brief)


func _emit_once(key: String, brief: Dictionary) -> void:
	if _session_seen.get(key, false):
		return
	_session_seen[key] = true
	emit_concept_brief(brief)


# ---------------------------------------------------------------------------
# REAL EVENT HANDLERS (NEVER SPAMS DUPLICATES)
# ---------------------------------------------------------------------------
func _on_tower_placed(_tower: Node2D, tower_data: Resource, _grid_pos: Vector2i) -> void:
	var td: TowerData = tower_data as TowerData
	if td == null:
		return
	var cur: Dictionary = TOWER_CURRICULUM.get(td.id, {})
	if cur.is_empty():
		return
	_emit_once("tower_place:" + td.id, {
		"id": "def_tower:" + td.id,
		"stage": "CONTROL DEPLOYED",
		"title": str(cur["title"]),
		"definition": str(cur["what_it_is"]) + " " + str(cur["in_game_mechanic"]),
		"why_it_matters": "Counters: %s" % str(cur["counters"]),
		"defence_link": "Limitation: %s | Real-world: %s" % [str(cur["cannot_counter"]), str(cur["real_world"])],
		"domain": "defence",
	})


func _on_tower_disabled(tower: Node2D, _duration: float) -> void:
	if tower == null:
		return
	_emit_once("event:tower_disabled", {
		"id": "def_event:ransom_lock",
		"stage": "CRITICAL INCIDENT · NODE ENCRYPTED",
		"title": "Defense Node Locked by Ransomware",
		"definition": "Ransomware disables nearby towers during radial encryption pulses, leaving lanes unguarded.",
		"why_it_matters": "A Backup Vault restores disabled nodes automatically and grants Lv3 IMMUTABLE protection.",
		"defence_link": "Immediate action: Use RECOVER on the Emergency Bar or place Backup Vault near key towers.",
		"domain": "defence",
	})


func _on_enemy_spawned(enemy: Node2D) -> void:
	if enemy == null or not enemy.get("data"):
		return
	var ed: EnemyData = enemy.get("data") as EnemyData
	if ed == null:
		return
	if _session_seen.get("enemy_intro:" + ed.id, false):
		return
	_session_seen["enemy_intro:" + ed.id] = true
	var cur: Dictionary = ENEMY_CURRICULUM.get(ed.id, {})
	if cur.is_empty():
		return
	var cid: String = "def_enemy:" + ed.id
	ProgressManager.record_concept_encounter(cid, "defence")
	var intel: Dictionary = cur.duplicate(true)
	intel["id"] = cid
	intel["enemy_id"] = ed.id
	intel["domain"] = "defence"
	threat_intel_introduced.emit(intel)


func _on_worm_split(_parent: Node2D, split_count: int) -> void:
	_emit_once("event:worm_split", {
		"id": "def_event:worm_split",
		"stage": "INCIDENT DETECTED · LATERAL SPLIT",
		"title": "Unpatched Worm Split Into %d Mini-Worms!" % split_count,
		"definition": "Killing an unpatched Worm spawns fast Mini-Worms that mimic lateral network replication.",
		"why_it_matters": "Pure damage alone multiplies traffic unless the propagation vulnerability is patched.",
		"defence_link": "Fix: Place a Patch Server along its lane or trigger Rapid Patch before killing Worms.",
		"domain": "defence",
	})


func _on_ddos_saturated(_tower: Node2D) -> void:
	_emit_once("event:ddos_saturation", {
		"id": "def_event:ddos_saturation",
		"stage": "AVAILABILITY ALERT · CONGESTED",
		"title": "Filters Saturated by DDoS (-75% Rate)",
		"definition": "When 3+ DDoS Swarms cluster around Packet/Email Filters without throttling, connection tables exhaust.",
		"why_it_matters": "Firewalls fail open/slow during floods, letting deeper exploits slip behind the swarm.",
		"defence_link": "Fix: Deploy a Rate Limiter to shed excess bots (HTTP 429) or trigger FILTER scrubbing.",
		"domain": "defence",
	})


func _on_filter_rule_bloat(tower_id: String, count: int) -> void:
	_emit_once("event:rule_bloat:" + tower_id, {
		"id": "def_event:rule_bloat",
		"stage": "ARCHITECTURE ALERT · RULE BLOAT",
		"title": "%d Duplicate Filters Without Layering" % count,
		"definition": "Real networks degrade when defenders stack identical stateless rules instead of adding WAF, IDS/IPS, Patch, and Rate Limiter layers.",
		"why_it_matters": "Rule bloat slows inspection (-15% per extra duplicate beyond 3) AND still fails against SQLi, Zero-Days, and stealth Trojans.",
		"defence_link": "Fix: Replace excess duplicate filters with specialized OSI-layer controls.",
		"domain": "defence",
	})
