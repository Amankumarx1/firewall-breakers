# CHANGELOG — FIREWALL DEFENDERS

## [1.0.0] — Streamlined Blue Team & Campaign Release

### Core Architecture & Gameplay
- **Focused Experience (Attack Mode & Standalone Learning Hub Removed):** Removed redundant Attack Mode scenes/scripts/assets and standalone Learning Hub classroom menus so all education happens directly inside **Defence Mode** and **Campaign Mode**.
- **Realistic Attack & Defence Mechanics:**
  - Enforced OSI-layer immunity/bypass rules (`sql_injection` immune to `packet_filter` & `email_filter`; `ransomware` immune to `email_filter`; `email_filter` specialized for `phishing_bait`).
  - Added **DDoS Saturation Collapse** (`-75%` fire rate on unthrottled `packet_filter`/`email_filter`) and **Filter Rule Bloat** (`-15%` per duplicate filter beyond 3).
  - Updated `SEC SCAN` emergency sweep to temporary `6.5s` tracking, `FILTER` to active saturation scrubbing, and `RECOVER` to 2 uses/wave.
- **GameplayLearningManager & Knowledge Mastery:** Contextual concept briefs, real-time incident explanations, all 13 tower curriculum briefs, all 14 enemy Threat Intelligence intros, pre-wave learning forecasts, post-wave debriefs + optional decision checks, and persistent concept mastery tracking in `ProgressManager`.
- **Responsive Multi-Device & Safety Hardening:** `1920 x 1080` responsive layout profiles, desktop screen-size clamping, direct `user://` safe storage for mobile/web, and Web mobile VRAM texture compression enabled.
