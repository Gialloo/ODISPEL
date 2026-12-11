"use strict";

const http = require("node:http");
const WebSocket = require("ws");
const crypto = require("node:crypto");
const { spawn } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

// In locale: 127.0.0.1:9080. Sul cloud (Render ecc.) la piattaforma imposta PORT:
// in quel caso ascoltiamo su 0.0.0.0 e usiamo quella porta.
const CLOUD_PORT = process.env.PORT;
const HOST =
  process.env.ODISPEL_SIGNALING_HOST || (CLOUD_PORT ? "0.0.0.0" : "127.0.0.1");
const PORT = Number(process.env.ODISPEL_SIGNALING_PORT || CLOUD_PORT || 9080);
const MAX_CLIENTS_PER_ROOM = 6;
const MAX_MESSAGE_BYTES = 64 * 1024;

// Aggiunte per Multiverse TCG (11/12/2026), senza togliere nulla al signaling WebRTC:
// - codice d'invito generato dal server (room_id "auto"), stanze con metadati (gioco, nome, pubblica)
// - lobby: elenco delle stanze pubbliche in attesa (list_rooms)
// - chat di stanza (chat) con limite di frequenza
// - relay dei messaggi di gioco nella stanza (relay): funziona anche dove WebRTC non passa
// - presentazione del giocatore (hello): nome e token ospite, versione del protocollo
const PROTOCOL = "odispel-2";
const MAX_CHAT_CHARS = 300;
const CHAT_WINDOW_MS = 3000;
const CHAT_MAX_IN_WINDOW = 5;
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // niente 0/O, 1/I/L
// Rientro in partita (11/12/2026): in una stanza con la partita iniziata chi cade
// ha RESUME_GRACE_MS per tornare col suo resume_token; dopo, vale come uscita.
// Proposta Q5 approvata: 2 minuti, poi la partita è persa.
const RESUME_GRACE_MS = Number(process.env.ODISPEL_RESUME_GRACE_MS || 120000);
// Arbitro autoritativo (11/12/2026): per le partite di Multiverse TCG il server avvia un processo
// Godot senza grafica che fa girare il motore delle regole e manda a ogni giocatore solo quello
// che può vedere. Il processo entra nella stanza come host con una chiave segreta; i due giocatori
// sono client. Senza Godot installato (create_match -> no_referee) il gioco usa le stanze di prima.
// MVTCG_REFEREE_CMD: comando JSON, es. ["godot","--headless","--main-pack","mvtcg.pck","-s","res://tools/mv_referee.gd"]
const REFEREE_KEY = process.env.MVTCG_REFEREE_KEY || crypto.randomBytes(16).toString("hex");
const MAX_REFEREES = Number(process.env.MVTCG_MAX_REFEREES || 3);
const REFEREE_TIMEOUT_MS = 30000;
let refereeCmd = null;
try {
  if (process.env.MVTCG_REFEREE_CMD) refereeCmd = JSON.parse(process.env.MVTCG_REFEREE_CMD);
  else {
    const bin = path.join(__dirname, "referee", "godot");
    const pck = path.join(__dirname, "referee", "mvtcg.pck");
    if (fs.existsSync(bin) && fs.existsSync(pck)) {
      refereeCmd = [bin, "--headless", "--main-pack", pck, "-s", "res://tools/mv_referee.gd"];
    }
  }
} catch {
  refereeCmd = null;
}
const referees = new Map(); // roomId -> { proc, creator, timer }


// rooms:   roomId -> { host: socket, clients: Set<socket>, game, name, public, max, started, created }
// clients: socket  -> { roomId, role }
const rooms = new Map();
const clients = new Map();

// Piccolo server HTTP: risponde "ok" a /health (serve a svegliare il server
// e ai controlli della piattaforma); le connessioni WebSocket passano da qui.
const httpServer = http.createServer((req, res) => {
  if (req.url === "/health" || req.url === "/") {
    res.writeHead(200, { "Content-Type": "text/plain" });
    res.end("ok");
    return;
  }
  res.writeHead(404);
  res.end();
});

const server = new WebSocket.Server({
  server: httpServer,
  maxPayload: MAX_MESSAGE_BYTES,
});

function send(socket, message) {
  if (socket.readyState === WebSocket.OPEN) {
    socket.send(JSON.stringify(message));
  }
}

function newCode() {
  for (let attempt = 0; attempt < 50; attempt += 1) {
    let code = "";
    for (let i = 0; i < 6; i += 1) {
      code += CODE_ALPHABET[crypto.randomInt(CODE_ALPHABET.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return crypto.randomUUID().slice(0, 8).toUpperCase();
}

function cleanText(value, max) {
  if (typeof value !== "string") return "";
  return value.replace(/[\u0000-\u001f\u007f]/g, "").trim().slice(0, max);
}

function roomMembers(room) {
  return [room.host, ...room.clients];
}

function publicRoomInfo(roomId, room) {
  return {
    room_id: roomId,
    name: room.name,
    game: room.game,
    host_name: room.host.displayName || "",
    players: 1 + room.clients.size,
    max: room.max,
    started: room.started,
  };
}

// Chi cade da una partita iniziata resta "via" per RESUME_GRACE_MS: il posto è
// tenuto, gli altri ricevono peer_away e poi peer_back (o l'uscita vera).
function dropSocket(socket) {
  const info = clients.get(socket);
  if (!info || socket.away) return;
  const room = rooms.get(info.roomId);
  if (!room || !room.started || RESUME_GRACE_MS <= 0) {
    leaveRoom(socket);
    return;
  }
  socket.away = true;
  for (const member of roomMembers(room)) {
    if (member !== socket) {
      send(member, { type: "peer_away", peer_id: socket.peerId, grace_ms: RESUME_GRACE_MS });
    }
  }
  socket.awayTimer = setTimeout(() => {
    socket.away = false;
    leaveRoom(socket);
  }, RESUME_GRACE_MS);
}

function handleResume(socket, message) {
  if (clients.has(socket)) {
    send(socket, { type: "error", code: "already_in_room" });
    return;
  }
  const room = rooms.get(String(message.room_id || ""));
  const token = String(message.resume_token || "");
  const old = room
    ? roomMembers(room).find((m) => m.away && m.resumeToken && m.resumeToken === token)
    : null;
  if (!old) {
    send(socket, { type: "error", code: "resume_failed" });
    return;
  }
  clearTimeout(old.awayTimer);
  const info = clients.get(old);
  clients.delete(old);
  old.away = false;
  socket.peerId = old.peerId;
  socket.displayName = old.displayName;
  socket.resumeToken = old.resumeToken;
  if (info.role === "host") {
    room.host = socket;
  } else {
    room.clients.delete(old);
    room.clients.add(socket);
  }
  clients.set(socket, { roomId: info.roomId, role: info.role });
  send(socket, {
    type: "resumed",
    room_id: info.roomId,
    role: info.role,
    peer_id: socket.peerId,
    host_peer_id: room.host.peerId,
    resume_token: socket.resumeToken,
  });
  for (const member of roomMembers(room)) {
    if (member !== socket) send(member, { type: "peer_back", peer_id: socket.peerId });
  }
}

function createMatch(socket, message) {
  if (!refereeCmd) {
    send(socket, { type: "error", code: "no_referee" });
    return;
  }
  if (referees.size >= MAX_REFEREES) {
    send(socket, { type: "error", code: "referee_busy" });
    return;
  }
  const roomId = newCode();
  const url = `ws://127.0.0.1:${PORT}`;
  const args = refereeCmd.slice(1).concat([
    "--", url, roomId, message.public === true ? "public" : "private",
    cleanText(message.name, 40) || "Multiverse TCG",
  ]);
  let proc;
  try {
    proc = spawn(refereeCmd[0], args, {
      env: { ...process.env, MVTCG_REFEREE_KEY: REFEREE_KEY },
      stdio: ["ignore", "ignore", "pipe"],
    });
  } catch {
    send(socket, { type: "error", code: "no_referee" });
    return;
  }
  const ref = { proc, creator: socket, timer: null };
  ref.timer = setTimeout(() => {
    if (ref.creator) send(ref.creator, { type: "error", code: "referee_timeout" });
    ref.creator = null;
    proc.kill();
  }, REFEREE_TIMEOUT_MS);
  referees.set(roomId, ref);
  proc.stderr.on("data", (d) => process.stderr.write(`[arbitro ${roomId}] ${d}`));
  proc.on("exit", () => {
    clearTimeout(ref.timer);
    if (ref.creator) send(ref.creator, { type: "error", code: "referee_failed" });
    referees.delete(roomId);
  });
  proc.on("error", () => {
    if (ref.creator) send(ref.creator, { type: "error", code: "no_referee" });
    ref.creator = null;
    referees.delete(roomId);
  });
}

function leaveRoom(socket) {
  const info = clients.get(socket);
  if (!info) return;
  if (socket.awayTimer) clearTimeout(socket.awayTimer);

  clients.delete(socket);
  const room = rooms.get(info.roomId);
  if (!room) return;

  if (info.role === "host") {
    // Senza host la stanza non ha senso: si chiude e i client sono liberi
    // di entrare in un'altra stanza (o di riprovare più tardi).
    rooms.delete(info.roomId);

    for (const member of room.clients) {
      clients.delete(member);
      send(member, { type: "room_closed", reason: "host_left" });
    }

    return;
  }

  room.clients.delete(socket);
  send(room.host, { type: "peer_left", peer_id: socket.peerId });
}

function handleJoin(socket, message) {
  if (clients.has(socket)) {
    send(socket, { type: "error", code: "already_in_room" });
    return;
  }

  // Un host senza codice (o con "auto") riceve un codice d'invito generato dal server.
  const autoCode =
    message.role === "host" &&
    (message.room_id === undefined || message.room_id === "auto");

  if (
    !autoCode &&
    (typeof message.room_id !== "string" ||
      !/^[a-zA-Z0-9_-]{1,48}$/.test(message.room_id))
  ) {
    send(socket, { type: "error", code: "invalid_room_id" });
    return;
  }

  if (message.role !== "host" && message.role !== "client") {
    send(socket, { type: "error", code: "invalid_role" });
    return;
  }

  let roomId = message.room_id;
  if (autoCode) {
    roomId = newCode();
  }
  if (message.role === "client" && typeof roomId === "string") {
    // i codici generati sono maiuscoli: chi li digita in minuscolo entra lo stesso
    if (!rooms.has(roomId) && rooms.has(roomId.toUpperCase())) roomId = roomId.toUpperCase();
  }
  if (typeof message.display_name === "string") {
    socket.displayName = cleanText(message.display_name, 24);
  }

  if (message.role === "host") {
    if (rooms.has(roomId)) {
      send(socket, { type: "error", code: "room_taken" });
      return;
    }

    const maxPlayers = Number.isInteger(message.max_players)
      ? Math.min(Math.max(message.max_players, 2), MAX_CLIENTS_PER_ROOM)
      : MAX_CLIENTS_PER_ROOM;
    const isReferee =
      typeof message.referee_key === "string" && message.referee_key === REFEREE_KEY;
    rooms.set(roomId, {
      auth: isReferee,
      host: socket,
      clients: new Set(),
      game: cleanText(message.game, 24),
      name: cleanText(message.name, 40),
      public: message.public === true,
      max: maxPlayers,
      started: false,
      created: Date.now(),
    });
    clients.set(socket, { roomId, role: "host" });
    socket.resumeToken = crypto.randomBytes(16).toString("hex");
    if (isReferee) {
      const ref = referees.get(roomId);
      if (ref && ref.creator) {
        clearTimeout(ref.timer);
        send(ref.creator, { type: "match_created", room_id: roomId });
        ref.creator = null;
      }
    }

    send(socket, {
      type: "joined",
      room_id: roomId,
      role: "host",
      peer_id: socket.peerId,
      peers: [],
      resume_token: socket.resumeToken,
    });

    return;
  }

  const room = rooms.get(roomId);

  if (!room) {
    // Il client non entra nella stanza: può riprovare sullo stesso socket.
    send(socket, { type: "error", code: "no_host" });
    return;
  }

  if (typeof message.game === "string" && room.game && message.game !== room.game) {
    send(socket, { type: "error", code: "wrong_game" });
    return;
  }

  if (1 + room.clients.size >= Math.min(room.max || MAX_CLIENTS_PER_ROOM, MAX_CLIENTS_PER_ROOM)) {
    send(socket, { type: "error", code: "room_full" });
    return;
  }

  room.clients.add(socket);
  clients.set(socket, { roomId, role: "client" });
  socket.resumeToken = crypto.randomBytes(16).toString("hex");

  send(socket, {
    type: "joined",
    room_id: roomId,
    role: "client",
    peer_id: socket.peerId,
    host_peer_id: room.host.peerId,
    peers: [room.host.peerId],
    host_name: room.host.displayName || "",
    game: room.game,
    auth: room.auth === true,
    resume_token: socket.resumeToken,
  });

  send(room.host, {
    type: "peer_joined",
    peer_id: socket.peerId,
    display_name: socket.displayName || "",
  });
}

server.on("connection", (socket) => {
  socket.peerId = crypto.randomUUID();

  socket.chatTimes = [];
  send(socket, { type: "connected", peer_id: socket.peerId, protocol: PROTOCOL });

  socket.on("message", (raw) => {
    let message;

    try {
      message = JSON.parse(raw.toString());
    } catch {
      send(socket, { type: "error", code: "invalid_json" });
      return;
    }

    if (!message || typeof message.type !== "string") {
      send(socket, { type: "error", code: "invalid_message" });
      return;
    }

    if (message.type === "join") {
      handleJoin(socket, message);
      return;
    }

    if (message.type === "create_match") {
      createMatch(socket, message);
      return;
    }

    if (message.type === "resume") {
      handleResume(socket, message);
      return;
    }

    if (message.type === "leave") {
      // uscita voluta: niente attesa per il rientro
      leaveRoom(socket);
      send(socket, { type: "left" });
      return;
    }

    if (message.type === "hello") {
      socket.displayName = cleanText(message.display_name, 24);
      socket.guestToken = cleanText(message.guest_token, 64);
      send(socket, { type: "hello_ok", peer_id: socket.peerId, protocol: PROTOCOL });
      return;
    }

    if (message.type === "ping") {
      send(socket, { type: "pong", t: message.t ?? null });
      return;
    }

    if (message.type === "list_rooms") {
      const game = cleanText(message.game, 24);
      const list = [];
      for (const [roomId, r] of rooms) {
        if (!r.public || r.started) continue;
        if (game && r.game !== game) continue;
        if (1 + r.clients.size >= r.max) continue;
        list.push(publicRoomInfo(roomId, r));
      }
      list.sort((a, b) => rooms.get(b.room_id).created - rooms.get(a.room_id).created);
      send(socket, { type: "rooms", rooms: list.slice(0, 50) });
      return;
    }

    const info = clients.get(socket);
    const room = info ? rooms.get(info.roomId) : null;

    if (!room) {
      send(socket, { type: "error", code: "not_in_room" });
      return;
    }

    if (message.type === "chat") {
      const text = cleanText(message.text, MAX_CHAT_CHARS);
      if (!text) {
        send(socket, { type: "error", code: "empty_chat" });
        return;
      }
      const now = Date.now();
      socket.chatTimes = socket.chatTimes.filter((t) => now - t < CHAT_WINDOW_MS);
      if (socket.chatTimes.length >= CHAT_MAX_IN_WINDOW) {
        send(socket, { type: "error", code: "chat_rate_limited" });
        return;
      }
      socket.chatTimes.push(now);
      for (const member of roomMembers(room)) {
        send(member, {
          type: "chat",
          from_peer_id: socket.peerId,
          from_name: socket.displayName || "",
          text,
          t: now,
        });
      }
      return;
    }

    if (message.type === "relay") {
      // messaggi di gioco: l'host parla a tutti (o a uno), i client solo all'host
      let targets;
      if (info.role === "client") {
        targets = [room.host];
      } else if (typeof message.target_peer_id === "string") {
        targets = [...room.clients].filter((p) => p.peerId === message.target_peer_id);
      } else {
        targets = [...room.clients];
      }
      for (const target of targets) {
        send(target, {
          type: "relay",
          from_peer_id: socket.peerId,
          payload: message.payload ?? null,
        });
      }
      return;
    }

    if (message.type === "room_update") {
      if (info.role !== "host") {
        send(socket, { type: "error", code: "not_host" });
        return;
      }
      if (typeof message.started === "boolean") room.started = message.started;
      if (typeof message.public === "boolean") room.public = message.public;
      send(socket, { type: "room_updated", started: room.started, public: room.public });
      return;
    }

    if (!["offer", "answer", "ice_candidate"].includes(message.type)) {
      send(socket, { type: "error", code: "unknown_type" });
      return;
    }

    if (
      typeof message.target_peer_id !== "string" ||
      message.target_peer_id === socket.peerId
    ) {
      send(socket, { type: "error", code: "invalid_target" });
      return;
    }

    let target = null;

    if (info.role === "client") {
      // I client parlano solo con l'host, mai tra loro.
      if (message.target_peer_id !== room.host.peerId) {
        send(socket, { type: "error", code: "invalid_target" });
        return;
      }

      target = room.host;
    } else {
      target = [...room.clients].find(
        (peer) => peer.peerId === message.target_peer_id
      );
    }

    if (!target) {
      send(socket, { type: "error", code: "target_not_found" });
      return;
    }

    send(target, {
      type: message.type,
      from_peer_id: socket.peerId,
      payload: message.payload ?? null,
    });
  });

  socket.on("close", () => dropSocket(socket));
  socket.on("error", () => dropSocket(socket));
});

httpServer.on("listening", () => {
  console.log(`ODISPEL signaling in ascolto su ws://${HOST}:${PORT}`);
});

httpServer.on("error", (error) => {
  console.error("Errore signaling:", error.message);
  process.exitCode = 1;
});

httpServer.listen(PORT, HOST);

