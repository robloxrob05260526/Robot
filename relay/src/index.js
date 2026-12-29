// 鋼穹：零號協議 對戰中繼。每個房間碼一個 Durable Object，只把一方的封包原樣轉給另一方，不保存任何內容。
import { DurableObject } from 'cloudflare:workers';
const CODE = /^\/([2-9A-HJ-NP-Z]{5})$/, MAX = 8192;

export class Room extends DurableObject {
  async fetch(req) {
    const role = new URL(req.url).searchParams.get('r') === '0' ? 'host' : 'guest';
    const [client, server] = Object.values(new WebSocketPair());
    // 先接受連線再關閉，遊戲端才讀得到關閉代碼
    const refuse = (code, why) => { server.accept(); server.close(code, why); return new Response(null, { status: 101, webSocket: client }); };
    if (this.ctx.getWebSockets(role).length) return refuse(4001, 'full');
    if (role === 'guest' && !this.ctx.getWebSockets('host').length) return refuse(4004, 'no room');
    this.ctx.acceptWebSocket(server, [role]);
    return new Response(null, { status: 101, webSocket: client });
  }
  other(ws) { return this.ctx.getWebSockets(this.ctx.getTags(ws)[0] === 'host' ? 'guest' : 'host'); }
  webSocketMessage(ws, m) {
    if (typeof m !== 'string' || m.length > MAX) return ws.close(1009, 'too big');
    for (const o of this.other(ws)) try { o.send(m); } catch {}
  }
  webSocketClose(ws) {
    try { ws.close(); } catch {}
    for (const o of this.other(ws)) try { o.close(4000, 'left'); } catch {}
  }
  webSocketError(ws) { this.webSocketClose(ws); }
}

export default {
  fetch(req, env) {
    const m = CODE.exec(new URL(req.url).pathname);
    if (!m) return new Response('steel-firmament relay', { status: 200 });
    if (req.headers.get('Upgrade') !== 'websocket') return new Response('需要 WebSocket', { status: 426 });
    return env.ROOM.get(env.ROOM.idFromName(m[1])).fetch(req);
  },
};
