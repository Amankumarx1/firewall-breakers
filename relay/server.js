/**
 * Zero-dependency WebSocket Room Relay for Firewall Defenders (v1.2.0+)
 * Works with Godot Web (WASM) & Windows Desktop clients using standard RFC 6455 WebSockets.
 *
 * Usage:
 *   node server.js               # listens on 0.0.0.0:8765 (or process.env.PORT)
 * Health check:
 *   GET /health                  # returns 200 OK JSON room stats
 */

"use strict";

const http = require("node:http");
const crypto = require("node:crypto");

const PORT = Number(process.env.PORT || 8765);
const HOST = process.env.HOST || "0.0.0.0";
const ROOM_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

/** @type {Map<string, { code: string, mode: string, mapId: string, seed: number, hostId: number, started: boolean, clients: Map<number, any> }>} */
const rooms = new Map();
let nextPeerId = 100;

function generateRoomCode() {
  for (let attempt = 0; attempt < 40; attempt++) {
    let code = "";
    for (let i = 0; i < 5; i++) {
      code += ROOM_ALPHABET[Math.floor(Math.random() * ROOM_ALPHABET.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return String(Date.now()).slice(-5);
}

function encodeFrame(text, opcode = 0x1) {
  const payload = Buffer.from(text, "utf8");
  const len = payload.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, payload]);
}

function sendJson(client, obj) {
  if (!client || client.closed || !client.socket || client.socket.destroyed) return;
  if (process.env.RELAY_DEBUG) console.log(`[SEND p${client.peerId}]`, obj.type, obj.room_code || "");
  try {
    client.socket.write(encodeFrame(JSON.stringify(obj), 0x1));
  } catch {
    // ignore broken pipe; close event cleans up
  }
}

function broadcastRoom(room, obj, exceptPeerId = -1) {
  for (const [pid, client] of room.clients.entries()) {
    if (pid !== exceptPeerId) {
      sendJson(client, obj);
    }
  }
}

function serializePlayers(room) {
  const list = [];
  for (const c of room.clients.values()) {
    list.push({
      peer_id: c.peerId,
      slot: c.slot,
      name: c.name,
      ready: c.ready,
      is_host: c.peerId === room.hostId,
    });
  }
  list.sort((a, b) => a.slot - b.slot);
  return list;
}

function leaveCurrentRoom(client) {
  if (!client.roomCode) return;
  const room = rooms.get(client.roomCode);
  client.roomCode = "";
  if (!room) return;
  room.clients.delete(client.peerId);
  if (room.clients.size === 0) {
    rooms.delete(room.code);
    return;
  }
  if (client.peerId === room.hostId) {
    const firstRemaining = room.clients.values().next().value;
    room.hostId = firstRemaining.peerId;
    firstRemaining.slot = 1;
  }
  broadcastRoom(room, {
    type: "player_left",
    peer_id: client.peerId,
    host_id: room.hostId,
    players: serializePlayers(room),
  });
}

function handleMessage(client, rawText) {
  let msg;
  try {
    msg = JSON.parse(rawText);
  } catch {
    sendJson(client, { type: "error", msg: "Invalid JSON envelope" });
    return;
  }
  const type = String(msg.type || "");
  if (process.env.RELAY_DEBUG) console.log(`[RECV p${client.peerId}]`, type, msg.room_code || "");
  if (type === "ping") {
    sendJson(client, { type: "pong", t: msg.t || 0 });
    return;
  }

  if (type === "host_room") {
    leaveCurrentRoom(client);
    const code = generateRoomCode();
    client.name = String(msg.name || "Defender").slice(0, 24);
    client.slot = 1;
    client.ready = true;
    client.roomCode = code;
    const room = {
      code,
      mode: String(msg.mode || "coop"),
      mapId: String(msg.map_id || "server_room"),
      seed: Number(msg.seed || Math.floor(10000 + Math.random() * 89999)),
      hostId: client.peerId,
      started: false,
      clients: new Map([[client.peerId, client]]),
    };
    rooms.set(code, room);
    sendJson(client, {
      type: "room_joined",
      room_code: code,
      peer_id: client.peerId,
      slot: 1,
      is_host: true,
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    });
    return;
  }

  if (type === "join_room") {
    const code = String(msg.room_code || "").trim().toUpperCase();
    const room = rooms.get(code);
    if (!room) {
      sendJson(client, { type: "error", msg: `Room '${code}' not found.` });
      return;
    }
    if (room.clients.size >= 2) {
      sendJson(client, { type: "error", msg: `Room '${code}' is already full (2/2 players).` });
      return;
    }
    if (room.started) {
      sendJson(client, { type: "error", msg: `Match in '${code}' already started.` });
      return;
    }
    leaveCurrentRoom(client);
    client.name = String(msg.name || "Teammate").slice(0, 24);
    client.slot = 2;
    client.ready = false;
    client.roomCode = code;
    room.clients.set(client.peerId, client);

    sendJson(client, {
      type: "room_joined",
      room_code: code,
      peer_id: client.peerId,
      slot: 2,
      is_host: false,
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    });
    broadcastRoom(room, {
      type: "room_updated",
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    }, client.peerId);
    return;
  }

  if (type === "leave_room") {
    leaveCurrentRoom(client);
    sendJson(client, { type: "left_room" });
    return;
  }

  const room = rooms.get(client.roomCode);
  if (!room) {
    sendJson(client, { type: "error", msg: "Not currently inside a room." });
    return;
  }

  if (type === "set_ready") {
    client.ready = Boolean(msg.ready);
    broadcastRoom(room, {
      type: "room_updated",
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    });
    return;
  }

  if (type === "update_config" && client.peerId === room.hostId) {
    if (msg.mode) room.mode = String(msg.mode);
    if (msg.map_id) room.mapId = String(msg.map_id);
    if (msg.seed) room.seed = Number(msg.seed);
    broadcastRoom(room, {
      type: "room_updated",
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    });
    return;
  }

  if (type === "start_match" && client.peerId === room.hostId) {
    if (room.clients.size < 2) {
      sendJson(client, { type: "error", msg: "Waiting for Player 2 to join the room." });
      return;
    }
    room.started = true;
    broadcastRoom(room, {
      type: "match_started",
      mode: room.mode,
      map_id: room.mapId,
      seed: room.seed,
      players: serializePlayers(room),
    });
    return;
  }

  if (type === "action") {
    broadcastRoom(room, {
      type: "action",
      sender_id: client.peerId,
      sender_slot: client.slot,
      action: msg.action || "",
      data: msg.data || {},
    }, Boolean(msg.echo) ? -1 : client.peerId);
  }
}

function attachWebSocketFrames(client) {
  let buf = Buffer.alloc(0);
  client.socket.on("data", (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    while (buf.length >= 2) {
      const b0 = buf[0];
      const b1 = buf[1];
      const opcode = b0 & 0x0f;
      const masked = (b1 & 0x80) !== 0;
      let payloadLen = b1 & 0x7f;
      let offset = 2;

      if (payloadLen === 126) {
        if (buf.length < 4) return;
        payloadLen = buf.readUInt16BE(2);
        offset = 4;
      } else if (payloadLen === 127) {
        if (buf.length < 10) return;
        const bigLen = Number(buf.readBigUInt64BE(2));
        if (bigLen > 1048576) {
          client.socket.destroy();
          return;
        }
        payloadLen = bigLen;
        offset = 10;
      }

      const maskLen = masked ? 4 : 0;
      if (buf.length < offset + maskLen + payloadLen) return;

      const maskKey = masked ? buf.subarray(offset, offset + 4) : null;
      offset += maskLen;
      const payload = Buffer.from(buf.subarray(offset, offset + payloadLen));
      buf = buf.subarray(offset + payloadLen);

      if (masked && maskKey) {
        for (let i = 0; i < payload.length; i++) {
          payload[i] ^= maskKey[i & 3];
        }
      }

      if (opcode === 0x8) {
        client.closed = true;
        try {
          client.socket.end(Buffer.from([0x88, 0x00]));
        } catch {}
        leaveCurrentRoom(client);
        return;
      }
      if (opcode === 0x9) {
        try {
          client.socket.write(encodeFrame(payload.toString("utf8"), 0xA));
        } catch {}
        continue;
      }
      if (opcode === 0x1 || opcode === 0x0) {
        handleMessage(client, payload.toString("utf8"));
      }
    }
  });

  const cleanup = () => {
    if (client.closed) return;
    client.closed = true;
    leaveCurrentRoom(client);
  };
  client.socket.on("close", cleanup);
  client.socket.on("error", cleanup);
}

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" });
    res.end(JSON.stringify({ ok: true, rooms: rooms.size, uptime_sec: Math.round(process.uptime()) }));
    return;
  }
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("Firewall Defenders WebSocket Relay running.\n");
});

server.on("upgrade", (req, socket) => {
  const key = req.headers["sec-websocket-key"];
  if (!key) {
    socket.destroy();
    return;
  }
  const accept = crypto
    .createHash("sha1")
    .update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")
    .digest("base64");

  socket.write(
    [
      "HTTP/1.1 101 Switching Protocols",
      "Upgrade: websocket",
      "Connection: Upgrade",
      `Sec-WebSocket-Accept: ${accept}`,
      "",
      "",
    ].join("\r\n")
  );
  socket.setNoDelay(true);

  const client = {
    peerId: ++nextPeerId,
    slot: 1,
    name: "Defender",
    ready: false,
    roomCode: "",
    closed: false,
    socket,
  };
  sendJson(client, { type: "welcome", peer_id: client.peerId });
  attachWebSocketFrames(client);
});

server.listen(PORT, HOST, () => {
  console.log(`RELAY_LISTENING ws://${HOST}:${PORT}`);
});
