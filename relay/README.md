# Firewall Defenders — Cross-Play WebSocket Relay

Lightweight, zero-dependency Node.js RFC 6455 WebSocket room relay supporting cross-play between **Web (Vercel)** and **Windows Desktop (`.exe`)** clients.

## Run Locally (Same Machine or LAN)
```bash
node relay/server.js
```
Listens on `ws://0.0.0.0:8765` (health endpoint: `http://localhost:8765/health`).

## Deploy Free Online (Public `wss://` for Vercel)
Deploy the `relay/` folder as a standard Node web service (start command: `node server.js`, port `env.PORT`):
- **Render / Railway / Fly.io** all provide automatic TLS (`wss://your-relay-url`).
- Paste your `wss://` URL into the **Multiplayer Lobby** relay field in-game.
