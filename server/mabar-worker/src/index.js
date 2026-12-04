import { DurableObject } from "cloudflare:workers";

const MAX_PLAYERS = 4;

// Registry global ringan untuk menampilkan daftar Room Terbuka (GET /rooms)
export class RoomRegistry extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const cors = { "content-type": "application/json", "access-control-allow-origin": "*" };
    const now = Date.now();

    if (request.method === "POST" && url.pathname === "/upsert") {
      const info = await request.json();
      if (info && info.code) {
        const rooms = (await this.ctx.storage.get("rooms")) || {};
        rooms[info.code] = { ...info, updatedAt: now };
        await this.ctx.storage.put("rooms", rooms);
      }
      return new Response(JSON.stringify({ ok: true }), { headers: cors });
    }

    if (request.method === "POST" && url.pathname === "/remove") {
      const { code } = await request.json();
      if (code) {
        const rooms = (await this.ctx.storage.get("rooms")) || {};
        delete rooms[code];
        await this.ctx.storage.put("rooms", rooms);
      }
      return new Response(JSON.stringify({ ok: true }), { headers: cors });
    }

    // GET /list — kembalikan room aktif (bersihkan yang idle > 15 menit)
    const rooms = (await this.ctx.storage.get("rooms")) || {};
    const list = [];
    let dirty = false;
    for (const [code, r] of Object.entries(rooms)) {
      if (!r || now - (r.updatedAt || 0) > 15 * 60 * 1000 || (r.players || 0) <= 0) {
        delete rooms[code];
        dirty = true;
      } else {
        list.push(r);
      }
    }
    if (dirty) await this.ctx.storage.put("rooms", rooms);
    list.sort((a, b) => (b.updatedAt || 0) - (a.updatedAt || 0));
    return new Response(JSON.stringify({ ok: true, rooms: list }), { headers: cors });
  }
}

export class GameRoom extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const code = url.pathname.split("/").pop().toUpperCase();

    if (request.headers.get("Upgrade") !== "websocket") {
      const counts = this._countSockets();
      // ?token=<match_token>: siapa yang keluar saat match Ludo berjalan (dipakai server rank untuk verifikasi)
      const token = url.searchParams.get("token");
      const last = token ? await this.ctx.storage.get("lastMatch") : null;
      const extra = last && last.token === token ? { token, players_at_start: last.players, left: last.left } : {};
      return new Response(JSON.stringify({ ok: true, code, ...counts, ...extra }), {
        headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
      });
    }

    // Kode room = 6 angka (dicek di router). Mode (tdm/ludo) dikirim klien lewat ?mode=, bukan awalan kode.
    const reqMode = url.searchParams.get("mode") === "ludo" ? "ludo" : "tdm";
    const stored = await this.ctx.storage.get("meta");
    if (stored && (stored.mode || "tdm") !== reqMode) {
      return new Response(`Kode room ini dipakai mode ${(stored.mode || "tdm").toUpperCase()}, bukan ${reqMode.toUpperCase()}`, { status: 409 });
    }
    const isSpectator = url.searchParams.get("spectator") === "1";
    // Ludo: tidak boleh bergabung di tengah pertandingan (tamu baru tidak punya peta peer->tim); penonton tetap boleh
    if (reqMode === "ludo" && stored && stored.inMatch && !isSpectator) {
      return new Response("Pertandingan Ludo di room ini sudah berjalan", { status: 409 });
    }
    const name = (url.searchParams.get("name") || "Cup Buddy").slice(0, 18);
    const color = Math.max(0, Math.min(3, parseInt(url.searchParams.get("color") || "0", 10) || 0));
    const reqMap = (url.searchParams.get("map") || "island").slice(0, 16);
    const reqDiff = (url.searchParams.get("diff") || "normal").slice(0, 12);
    const role = url.searchParams.get("role") === "enemy" ? "enemy" : "coop";
    const uid = (url.searchParams.get("uid") || "").trim().slice(0, 64);

    const active = this.ctx.getWebSockets();
    const usedIds = new Set();
    let hasHost = false;
    for (const sock of active) {
      const m = sock.deserializeAttachment() || {};
      if (!m.isSpectator && m.peerId) usedIds.add(m.peerId);
      if (m.isHost) hasHost = true;
    }

    let peerId = 0;
    let isHost = false;
    if (!isSpectator) {
      if (usedIds.size >= MAX_PLAYERS) {
        return new Response("Room penuh (maks 4 pemain) — bisa masuk sebagai Spectator!", { status: 409 });
      }
      peerId = 1;
      while (usedIds.has(peerId) && peerId <= MAX_PLAYERS) peerId++;
      isHost = !hasHost;
    }

    // Simpan metadata room (map, diff, warna, inMatch)
    let roomMeta = stored || {
      code,
      mode: reqMode,
      map: reqMap,
      diff: reqDiff,
      pc: color,
      inMatch: false,
      hostName: name,
    };
    if (isHost) {
      roomMeta.mode = reqMode;
      roomMeta.hostName = name;
      roomMeta.map = reqMap;
      roomMeta.diff = reqDiff;
      roomMeta.pc = color;
      await this.ctx.storage.put("meta", roomMeta);
    }

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ peerId, name, color, role, uid, isHost, isSpectator, code });

    server.send(JSON.stringify({
      t: "welcome",
      peerId,
      isHost,
      isSpectator,
      room: code,
      meta: roomMeta,
    }));

    // Jika pertandingan sudah berjalan, langsung tarik pemain baru / spectator masuk ke arena 3D!
    if (roomMeta.inMatch) {
      server.send(JSON.stringify({
        t: "start",
        from: 1,
        options: {
          mabar_room: code,
          mabar_host: false,
          mabar_spectator: isSpectator,
          map: roomMeta.map,
          diff: roomMeta.diff,
          pc: roomMeta.pc,
        },
      }));
    }

    await this._broadcastRoster();
    await this._syncRegistry(code, roomMeta);

    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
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
        role: data.role === "enemy" ? "enemy" : (data.role === "coop" ? "coop" : (meta.role || "coop")),
        uid: String(data.uid ?? meta.uid ?? "").trim().slice(0, 64),
        avatar_id: String(data.avatar_id ?? meta.avatar_id ?? "av_01").trim().slice(0, 24),
        frame_id: String(data.frame_id ?? meta.frame_id ?? "cyan").trim().slice(0, 24),
      };
      ws.serializeAttachment(next);
      await this._broadcastRoster();
      return;
    }

    if (data.t === "room_config" && meta.isHost) {
      const roomMeta = (await this.ctx.storage.get("meta")) || { code: meta.code || "ROOM" };
      if (data.map) roomMeta.map = String(data.map).slice(0, 16);
      if (data.diff) roomMeta.diff = String(data.diff).slice(0, 12);
      if (data.pc !== undefined) roomMeta.pc = Math.max(0, Math.min(3, parseInt(data.pc, 10) || 0));
      if (data.hostName) roomMeta.hostName = String(data.hostName).slice(0, 18);
      await this.ctx.storage.put("meta", roomMeta);
      this._broadcast({ t: "room_config", meta: roomMeta }, ws);
      await this._syncRegistry(meta.code, roomMeta);
      return;
    }

    if (data.t === "start" && meta.isHost) {
      const roomMeta = (await this.ctx.storage.get("meta")) || { code: meta.code || "ROOM" };
      const opts = data.options || {};
      if (opts.map) roomMeta.map = String(opts.map);
      if (opts.diff) roomMeta.diff = String(opts.diff);
      if (opts.pc !== undefined) roomMeta.pc = parseInt(opts.pc, 10) || 0;
      roomMeta.inMatch = true;
      await this.ctx.storage.put("meta", roomMeta);
      const token = String(opts.mabar?.match_token || "").slice(0, 80);
      if (token) {
        const players = this.ctx.getWebSockets()
          .map((s) => s.deserializeAttachment() || {})
          .filter((m) => !m.isSpectator && m.uid)
          .map((m) => m.uid);
        await this.ctx.storage.put("lastMatch", { token, players, left: [] });
      }
      this._broadcast({ t: "start", from: meta.peerId, options: opts }, null);
      await this._syncRegistry(meta.code, roomMeta);
      return;
    }

    // `ludo_end` = akhir match Ludo; tanpa ini room Ludo tersangkut status "SEDANG MAIN". Paket tetap diteruskan ke peserta lain.
    if ((data.t === "match_result" || data.t === "ludo_end") && meta.isHost) {
      const roomMeta = (await this.ctx.storage.get("meta")) || { code: meta.code || "ROOM" };
      roomMeta.inMatch = false;
      await this.ctx.storage.put("meta", roomMeta);
      await this._syncRegistry(meta.code, roomMeta);
    }

    // Spectator tidak mengirim paket posisi/tembakan
    if (meta.isSpectator) return;

    data.from = meta.peerId;
    this._broadcast(data, ws);
  }

  async webSocketClose(ws) {
    const meta = ws.deserializeAttachment() || {};
    try { ws.close(); } catch {}
    // Catat yang keluar di tengah match, sebelum roster baru disiarkan
    const running = await this.ctx.storage.get("meta");
    if (running?.inMatch && !meta.isSpectator && meta.uid) {
      const last = await this.ctx.storage.get("lastMatch");
      if (last && last.players.includes(meta.uid) && !last.left.includes(meta.uid)) {
        last.left.push(meta.uid);
        await this.ctx.storage.put("lastMatch", last);
      }
    }
    const remaining = this.ctx.getWebSockets().filter((s) => s !== ws);
    const remainingPlayers = remaining.filter((s) => !(s.deserializeAttachment() || {}).isSpectator);

    if (meta.isHost && remainingPlayers.length > 0) {
      const nextMeta = remainingPlayers[0].deserializeAttachment() || {};
      remainingPlayers[0].serializeAttachment({ ...nextMeta, isHost: true });
    }

    await this._broadcastRoster(ws);
    if (remainingPlayers.length === 0) {
      await this.ctx.storage.delete("meta");
      await this._removeFromRegistry(meta.code);
    } else {
      const roomMeta = (await this.ctx.storage.get("meta")) || { code: meta.code };
      await this._syncRegistry(meta.code, roomMeta, ws);
    }
  }

  webSocketError(ws) {
    this.webSocketClose(ws);
  }

  _countSockets(excludeWs = null) {
    let players = 0;
    let spectators = 0;
    for (const s of this.ctx.getWebSockets()) {
      if (s === excludeWs) continue;
      const m = s.deserializeAttachment() || {};
      if (m.isSpectator) spectators++;
      else players++;
    }
    return { players, spectators };
  }

  _broadcast(payload, excludeWs) {
    const raw = JSON.stringify(payload);
    for (const sock of this.ctx.getWebSockets()) {
      if (sock !== excludeWs) {
        try { sock.send(raw); } catch {}
      }
    }
  }

  async _broadcastRoster(excludeWs = null) {
    const peers = [];
    let spectators = 0;
    for (const sock of this.ctx.getWebSockets()) {
      if (sock === excludeWs) continue;
      const m = sock.deserializeAttachment() || {};
      if (m.isSpectator) {
        spectators++;
      } else {
        peers.push({
          peerId: m.peerId || 0,
          name: m.name || "Cup Buddy",
          color: m.color || 0,
          role: m.role || "coop",
          uid: m.uid || "",
          isHost: !!m.isHost,
        });
      }
    }
    peers.sort((a, b) => a.peerId - b.peerId);
    this._broadcast({ t: "roster", peers, spectators }, excludeWs);
  }

  async _syncRegistry(code, roomMeta, excludeWs = null) {
    if (!code || !this.env.ROOM_REGISTRY) return;
    const { players, spectators } = this._countSockets(excludeWs);
    const reg = this.env.ROOM_REGISTRY.get(this.env.ROOM_REGISTRY.idFromName("GLOBAL"));
    if (players <= 0) {
      await reg.fetch("https://reg/remove", { method: "POST", body: JSON.stringify({ code }) });
    } else {
      await reg.fetch("https://reg/upsert", {
        method: "POST",
        body: JSON.stringify({
          code,
          hostName: roomMeta.hostName || "Cup Buddy",
          mode: roomMeta.mode || "tdm",
          map: roomMeta.map || "island",
          diff: roomMeta.diff || "normal",
          pc: roomMeta.pc || 0,
          players,
          maxPlayers: MAX_PLAYERS,
          spectators,
          inMatch: !!roomMeta.inMatch,
        }),
      });
    }
  }

  async _removeFromRegistry(code) {
    if (!code || !this.env.ROOM_REGISTRY) return;
    const reg = this.env.ROOM_REGISTRY.get(this.env.ROOM_REGISTRY.idFromName("GLOBAL"));
    await reg.fetch("https://reg/remove", { method: "POST", body: JSON.stringify({ code }) });
  }
}

// Generic Pub/Sub WebSocket Channel untuk proyek lain: /ch/<app>/<channel>
export class ChannelHub extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const channel = url.pathname.replace(/^\/ch\//i, "");
    const cors = {
      "content-type": "application/json",
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "GET, POST, OPTIONS",
      "access-control-allow-headers": "Content-Type, x-api-key",
    };

    if (request.method === "POST") {
      const raw = await request.text();
      if (!raw) return new Response(JSON.stringify({ ok: false, error: "Empty body" }), { status: 400, headers: cors });
      let payload = raw;
      try {
        JSON.parse(raw);
      } catch {
        payload = JSON.stringify({ t: "msg", from: "server", data: raw });
      }
      const sockets = this.ctx.getWebSockets();
      for (const sock of sockets) {
        try { sock.send(payload); } catch {}
      }
      return new Response(JSON.stringify({ ok: true, channel, sent: sockets.length }), { headers: cors });
    }

    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response(JSON.stringify({ ok: true, channel, online: this.ctx.getWebSockets().length }), { headers: cors });
    }

    const name = (url.searchParams.get("name") || "anon").slice(0, 24);
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ name, joinedAt: Date.now() });

    const online = this.ctx.getWebSockets().length;
    try {
      server.send(JSON.stringify({ t: "connected", channel, name, online }));
    } catch {}
    this._broadcast(JSON.stringify({ t: "presence", channel, online }), server);

    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    if (typeof message !== "string") return;
    const trimmed = message.trim();
    if (!trimmed) return;
    if (trimmed === "ping") {
      try { ws.send(JSON.stringify({ t: "pong" })); } catch {}
      return;
    }
    let isJson = false;
    try {
      const parsed = JSON.parse(trimmed);
      if (parsed && typeof parsed === "object") {
        isJson = true;
        if (parsed.t === "ping") {
          try { ws.send(JSON.stringify({ t: "pong" })); } catch {}
          return;
        }
      }
    } catch {}
    const meta = ws.deserializeAttachment() || {};
    const out = isJson ? trimmed : JSON.stringify({ t: "msg", from: meta.name || "anon", data: trimmed });
    this._broadcast(out, ws);
  }

  async webSocketClose(ws) {
    this._broadcastPresence(ws);
  }

  async webSocketError(ws) {
    this._broadcastPresence(ws);
  }

  _broadcast(raw, excludeWs = null) {
    for (const sock of this.ctx.getWebSockets()) {
      if (sock !== excludeWs) {
        try { sock.send(raw); } catch {}
      }
    }
  }

  _broadcastPresence(excludeWs) {
    const remaining = this.ctx.getWebSockets().filter((s) => s !== excludeWs).length;
    this._broadcast(JSON.stringify({ t: "presence", online: remaining }), excludeWs);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const cors = {
      "content-type": "application/json",
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "GET, POST, OPTIONS",
      "access-control-allow-headers": "Content-Type, x-api-key",
    };
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }
    if (url.pathname === "/" || url.pathname === "/health") {
      return new Response(JSON.stringify({ ok: true, service: "thecuptip-mabar", maxPlayers: MAX_PLAYERS, openRooms: true, channels: true }), { headers: cors });
    }
    if (url.pathname === "/rooms") {
      const reg = env.ROOM_REGISTRY.get(env.ROOM_REGISTRY.idFromName("GLOBAL"));
      return reg.fetch("https://reg/list");
    }
    const chMatch = url.pathname.match(/^\/ch\/([a-z0-9_-]{1,32})\/([a-z0-9_-]{1,64})$/i);
    if (chMatch) {
      const requiredKey = String(env.CHANNEL_API_KEY || "").trim();
      if (requiredKey) {
        const provided = String(url.searchParams.get("key") || request.headers.get("x-api-key") || "").trim();
        if (provided !== requiredKey) {
          return new Response(JSON.stringify({ ok: false, error: "Unauthorized" }), { status: 401, headers: cors });
        }
      }
      const key = `${chMatch[1]}:${chMatch[2]}`.toLowerCase();
      const id = env.CHANNEL_HUB.idFromName(key);
      return env.CHANNEL_HUB.get(id).fetch(request);
    }
    const match = url.pathname.match(/^\/room\/(\d{6})$/);
    if (!match) {
      const isRoomPath = /^\/room\//i.test(url.pathname);
      return new Response(isRoomPath ? "Kode room harus 6 angka" : "Not Found", { status: isRoomPath ? 400 : 404 });
    }
    const code = match[1].toUpperCase();
    const id = env.GAME_ROOM.idFromName(code);
    return env.GAME_ROOM.get(id).fetch(request);
  },
};
