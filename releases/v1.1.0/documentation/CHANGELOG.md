# CHANGELOG — FIREWALL DEFENDERS

## [1.1.0] — Multi-Map Topologies, Widescreen Command HUD & Portable Saves

### Maps, Gameplay & Visual Feedback
- **Distinct Room Layouts & Palettes:** **Server Room**, **Data Center**, and **Cyber City** now feature unique 4-route network topologies, segment zones, server/metro props, and custom tile color grading.
- **Interactive Gateways & Target Intelligence:** Click any gateway badge or use the N/E/S/W selector buttons in **Target Intelligence** to inspect gateway IPs, active threats, Risk Level meters, and trigger targeted **ISOLATE** or **FILTER** countermeasures.
- **Placement Synergy Tethers & Rule Bloat Warnings:** Hovering a tower placement now draws live synergy links to nearby `EDR Sentinel`, `Patch Server`, and `Backup Vault` nodes and warns before placing a 4th duplicate filter (`BLOAT RISK`).
- **On-Map Threat Pips:** Enemies display live micro-status indicators for signature immunity, L4 armor, Patched state, slows, and revealed stealth.

### UI, Audio & Portability
- **Widescreen Desktop Command Rails:** Added live **Mission Objectives**, **Threat Forecast** card, **Target Intelligence**, and a 5-line color-coded **Mission Log** flanking desktop battlefields without crowding compact tablet/mobile screens.
- **Audio & Web Load Optimization:** Compressed music tracks from `.wav` to `.ogg` Vorbis and added tactical `isolate_gate`, `scan_ping`, and `quiz_correct` SFX.
- **Portable Save Codes & Custom Seeds:** Export/Import `FD1:...` save codes inside **Player Profile** to carry progress between Web & Windows, plus **Today Seed** and custom seed controls in **Challenge Mode**.
- **Automated Release Pipeline (`tools/build_release.py`):** Automated Windows `.exe` + Web `.pck` content-hashing + `vercel.json` CSP sync.
- **Cross-Play Multiplayer (2P SOC Co-Op & 1v1 Breach Duel):** Added `NetworkManager` WebSocket client, `MultiplayerLobby` (`Host Room` / `Join by Code`), zero-dependency Node.js RFC 6455 room relay (`relay/server.js`), synced Co-Op tower/upgrade/emergency actions + `P1`/`P2` ownership tags + Alt+Click map pings, and 1v1 Breach Duel opponent threat injection.

---

## [1.0.0] — Streamlined Blue Team & Campaign Release

### Core Architecture & Gameplay
- **Focused Experience (Attack Mode & Standalone Learning Hub Removed):** Removed redundant Attack Mode scenes/scripts/assets and standalone Learning Hub classroom menus so all education happens directly inside **Defence Mode** and **Campaign Mode**.
- **Realistic Attack & Defence Mechanics:**
  - Enforced OSI-layer immunity/bypass rules (`sql_injection` immune to `packet_filter` & `email_filter`; `ransomware` immune to `email_filter`; `email_filter` specialized for `phishing_bait`).
  - Added **DDoS Saturation Collapse** (`-75%` fire rate on unthrottled `packet_filter`/`email_filter`) and **Filter Rule Bloat** (`-15%` per duplicate filter beyond 3).
  - Updated `SEC SCAN` emergency sweep to temporary `6.5s` tracking, `FILTER` to active saturation scrubbing, and `RECOVER` to 2 uses/wave.
- **GameplayLearningManager & Knowledge Mastery:** Contextual concept briefs, real-time incident explanations, all 13 tower curriculum briefs, all 14 enemy Threat Intelligence intros, pre-wave learning forecasts, post-wave debriefs + optional decision checks, and persistent concept mastery tracking in `ProgressManager`.
- **Responsive Multi-Device & Safety Hardening:** `1920 x 1080` responsive layout profiles, desktop screen-size clamping, direct `user://` safe storage for mobile/web, and Web mobile VRAM texture compression enabled.
