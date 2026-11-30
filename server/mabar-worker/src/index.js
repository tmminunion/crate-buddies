import { DurableObject } from "cloudflare:workers";

const MAX_PLAYERS = 4;

export class GameRoom extends DurableObject {
  async fetch(request) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response(JSON.stringify({ ok: true, players: this.ctx.getWebSockets().length }), {
        headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
      });
    }

    const active = this.ctx.getWebSockets();
    if (active.length >= MAX_PLAYERS) {
      return new Response("Room penuh (maks 4 pemain)", { status: 409 });
    }

    const url = new URL(request.url);
    const name = (url.searchParams.get("name") || "Cup Buddy").slice(0, 18);
    const color = Math.max(0, Math.min(3, parseInt(url.searchParams.get("color") || "0", 10) || 0));

    // Cari peerId kosong (1..4) dan cek apakah sudah ada Host
    const usedIds = new Set();
    let hasHost = false;
    for (const sock of active) {
      const meta = sock.deserializeAttachment() || {};
      if (meta.peerId) usedIds.add(meta.peerId);
      if (meta.isHost) hasHost = true;
    }
    let peerId = 1;
    while (usedIds.has(peerId) && peerId <= MAX_PLAYERS) peerId++;
    const isHost = !hasHost;

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ peerId, name, color, isHost });

    // Kirim paket welcome ke pemain baru & broadcast roster ke semua anggota room
    server.send(JSON.stringify({ t: "welcome", peerId, isHost, room: url.pathname.split("/").pop().toUpperCase() }));
    this._broadcastRoster();

    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, message) {
    const meta = ws.deserializeAttachment() || {};
    let data = null;
    try {
      data = typeof message === "string" ? JSON.parse(message) : null;
    } catch {
      return;
    }
    if (!data || typeof data.t !== "string") return;

    if (data.t === "ping") {
      ws.send(JSON.stringify({ t: "pong", ts: data.ts || Date.now() }));
      return;
    }

    if (data.t === "profile") {
      const next = {
        ...meta,
        name: String(data.name || meta.name || "Cup Buddy").slice(0, 18),
        color: Math.max(0, Math.min(3, parseInt(data.color ?? meta.color ?? 0, 10) || 0)),
      };
      ws.serializeAttachment(next);
      this._broadcastRoster();
      return;
    }

    if (data.t === "start" && meta.isHost) {
      this._broadcast({ t: "start", from: meta.peerId, options: data.options || {} }, null);
      return;
    }

    // Relay cepat untuk paket gameplay (state, fire, hit, score, chat)
    data.from = meta.peerId;
    this._broadcast(data, ws);
  }

  webSocketClose(ws) {
    const meta = ws.deserializeAttachment() || {};
    try { ws.close(); } catch {}
    // Migrasi Host otomatis jika Host keluar
    if (meta.isHost) {
      const remaining = this.ctx.getWebSockets().filter((s) => s !== ws);
      if (remaining.length > 0) {
        const nextMeta = remaining[0].deserializeAttachment() || {};
        remaining[0].serializeAttachment({ ...nextMeta, isHost: true });
      }
    }
    this._broadcastRoster(ws);
  }

  webSocketError(ws) {
    this.webSocketClose(ws);
  }

  _broadcast(payload, excludeWs) {
    const raw = JSON.stringify(payload);
    for (const sock of this.ctx.getWebSockets()) {
      if (sock !== excludeWs) {
        try { sock.send(raw); } catch {}
      }
    }
  }

  _broadcastRoster(excludeWs = null) {
    const peers = [];
    for (const sock of this.ctx.getWebSockets()) {
      if (sock === excludeWs) continue;
      const m = sock.deserializeAttachment() || {};
      peers.push({ peerId: m.peerId || 0, name: m.name || "Cup Buddy", color: m.color || 0, isHost: !!m.isHost });
    }
    peers.sort((a, b) => a.peerId - b.peerId);
    this._broadcast({ t: "roster", peers }, excludeWs);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/" || url.pathname === "/health") {
      return new Response(JSON.stringify({ ok: true, service: "thecuptip-mabar", maxPlayers: MAX_PLAYERS }), {
        headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
      });
    }
    const match = url.pathname.match(/^\/room\/([A-Z0-9-]{4,12})$/i);
    if (!match) {
      return new Response("Not Found", { status: 404 });
    }
    const code = match[1].toUpperCase();
    const id = env.GAME_ROOM.idFromName(code);
    return env.GAME_ROOM.get(id).fetch(request);
  },
};
