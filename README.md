# Firewall Defenders (v1.0.0)

**Learn. Defend. Secure.**

A 2D pixel-art cybersecurity tower defense and career learning game built with **Godot 4.7.2** and **GDScript**, hardened and configured for free static WebAssembly hosting on **Vercel**.

## Gameplay Highlights
- **Defence Mode (4-Route Blue Team Tower Defense):** Defend the central Server Core across four gateways (**North — Email Gateway**, **East — Public Web Gateway**, **South — Remote Access VPN**, **West — Third-Party API Gateway**) on **Server Room**, **Data Center**, and **Cyber City**, plus **Challenges** and **Cyber Lab**.
- **Realistic OSI-Layer Strategy:** 13 defensive controls vs 14 cyber threats. Stateless Packet Filters and Email Filters cannot inspect HTTPS SQL Injection alone, collapse under unthrottled DDoS floods without a Rate Limiter, and suffer Rule Bloat if duplicated beyond 3 towers without layered WAF, IDS/IPS, EDR, Patch Server, and Backup Vault controls.
- **Campaign Mode (10 Chapters + 8 Cyber Operations):** Learn through interactive networking diagrams, 10 Practical Labs, graded quizzes, and Defence Mode battles.
- **Contextual Gameplay Learning:** Live concept briefs, first-appearance Threat Intelligence cards, pre-wave forecasts, and post-wave debriefs with persistent knowledge mastery tracking.

## Deploy Free on Vercel (Zero Build Setup)
1. Import this GitHub repository in [Vercel](https://vercel.com/new).
2. Leave **Framework Preset** as `Other` — [vercel.json](./vercel.json) automatically serves `releases/v1.0.0/web` with hardened `Content-Security-Policy`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`, and `Strict-Transport-Security` headers.
3. Click **Deploy** — playable in Desktop and Mobile browsers (landscape orientation).
