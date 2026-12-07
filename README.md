# Firewall Breakers (v0.3.0)

**Learn the Attack to Understand the Defense.** *(Authorized, Simulated Red-Team Strategy Game)*

A 2D reverse tower defense game built with **Godot 4.7.2** and **GDScript**, forked from *Firewall Defenders* and pre-exported for zero-config static WebAssembly hosting on **Vercel**. Every unit, ability, and mission is abstract and simulated—always test real systems only with explicit written authorization.

## Gameplay Highlights
- **5-Stage Red-Team Loop:** Rules of Engagement → Recon (`SCAN`) → Wave Loadout & Gateway Selection → Real-Time Ability Execution (`SPOOF`, `PIVOT`, `OBFUSCATE`, `EXFIL`) → Debrief & Defender's Playbook.
- **Stealth vs. Speed (Detection 0–100%):** Noise from sensors (`IDS/IPS`, `EDR Sentinel`), `Honeypot` trips, destroyed units, and active abilities escalates Defender AI responses at **40% (Alerted)** and **70% (Incident Declared: `ISOLATE` / `FILTER`)**, triggering **100% Lockdown** failure if unmanaged.
- **13 Attack Units & Deterministic Defender AI:** `Phishing Bait`, `DDoS Swarm`, `SQL Injection`, `Worm` (+ `mini_worm`), `Trojan`, `Data Exfiltrator`, plus 6 Specialists (`Credential Thief`, `Zero-Day`, `Ransomware` boss, `Insider Threat`, `DNS Impersonator`, `Supply Chain Intruder`) across **Server Room**, **Data Center**, and **Cyber City**.
- **21 Campaign Missions + 8 Advanced Ops + 8 Seeded Challenges + Attack Range Sandbox:** Chapters 1–7 (3 missions each), 8 attacker-perspective Advanced Operations, 12+ Attack Encyclopedia entries, and 14 graded quizzes.

## Deploy Free on Vercel (Zero Build Setup)
1. Import this GitHub repository in [Vercel](https://vercel.com/new).
2. Leave **Framework Preset** as `Other` — [vercel.json](./vercel.json) automatically serves `releases/v0.3.0/web` (`index.html`, `index.wasm`, `index.pck`) with strict `Content-Security-Policy` (exact inline script SHA-256 + `'wasm-unsafe-eval'`), `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`, and `Strict-Transport-Security` headers.
3. Click **Deploy** — playable directly in desktop and mobile browsers.
