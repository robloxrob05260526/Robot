// 關卡圖與王牌肖像：直接從遊戲場景拍攝。先開 `npx vite --port 5199`，再執行 `npm run art`（需要 playwright 與 cwebp 或 Pillow）
import { createRequire } from 'node:module'; import fs from 'node:fs'; import { execFileSync } from 'node:child_process';
const { chromium } = createRequire(process.env.PW_ROOT ?? '/opt/')('playwright'), OUT = new URL('../public/ui/', import.meta.url).pathname, only = process.argv[2], TMP = `/tmp/art-${process.pid}.png`;
const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage({ viewport: { width: 800, height: 400 } });
p.on('pageerror', (e) => console.log('PE', e.message)); await p.addInitScript(() => { const R = requestAnimationFrame.bind(window); window.__run = true; window.requestAnimationFrame = (f) => (window.__run ? R(f) : 0); });
await p.goto('http://localhost:5199/'); await p.waitForFunction(() => window.sf?.ui && !document.getElementById('boot'), null, { timeout: 120000 }); await p.evaluate(() => { window.__run = false; sf.save.set.quality = 'high'; sf.stage.autoRes = false; sf.stage.setQuality('high'); });
const put = (n, u, w) => { fs.writeFileSync(TMP, Buffer.from(u.split(',')[1], 'base64')); execFileSync('python3', ['-c', `from PIL import Image; i=Image.open('${TMP}').convert('RGB'); i=i.resize((${w}, i.height*${w}//i.width), 3); i.save('${OUT}${n}.webp', quality=80, method=6)`]); };
const list = [...Array.from({ length: 12 }, (_, i) => ['m', i]), ...Array.from({ length: 8 }, (_, i) => ['a', i])].filter(([k, i]) => !only || `${k}${i + 1}` === only || k === only);
for (const [k, i] of list) {
  await p.setViewportSize(k === 'm' ? { width: 800, height: 400 } : { width: 400, height: 400 });
  const u = await p.evaluate(async ([k, i]) => {
    const { Battle } = await import('/src/game/battle.ts'), { makeCfg } = await import('/src/meta/progress.ts'), THREE = await import('/node_modules/.vite/deps/three.js'), { MISSIONS } = await import('/src/data/missions.ts');
    const sc = new THREE.Scene(), hk = new Proxy({}, { get: () => () => {} }); sf.hangar.leave(); sf.stage.resize(); const bt = await Battle.create(sf.stage, sc, makeCfg(sf.save, k === 'm' ? { kind: 'mission', id: MISSIONS[i].id, diff: 0 } : { kind: 'arena', i }), sf.save.set, hk);
    // 每關的主角：首領或代表性敵機；直接在玩家前方生成
    const who = k === 'a' ? (await import('/src/data/missions.ts')).ARENA[i].id : ['', 'raider', 'b_spider', 'heavy', '', 'b_kain', 'sniper', 'elite', 'b_colossus', '', 'missiler', 'b_seraph'][i];
    for (let n = 0; n < 50; n++) bt.update(0.05, sf.REST); let s = bt.player; if (who) { bt.spawnQ.length = 0; bt.born(who); s = bt.units.at(-1); for (let n = 0; n < 14; n++) { s.spawnT = 5; if (s.model) s.pos.y = 0; bt.update(0.02, sf.REST); }; }
    const c = sf.stage.cam, v = new THREE.Vector3(), q = new THREE.Vector3(), H = s.h ?? 9, port = k === 'a'; c.clearViewOffset(); c.near = 0.3; s.center(v); const d = port ? H * 0.98 : H * (s.boss && H > 11 ? 1.75 : 1.9); let y = s.yaw + 0.5;
    for (const t of [0.5, -0.5, 0.8, -0.8, 0.2, -0.2, 1.1, -1.1]) { q.set(Math.sin(s.yaw + t), 0.02, Math.cos(s.yaw + t)); const o = v.clone(); if (bt.arena.ray(o, q, d + 3) >= d + 1.5 && ![...bt.arena.props, ...bt.arena.cyls].some((b) => { const X = b.x - v.x, Z = b.z - v.z, L = X * q.x + Z * q.z; return L > 0 && L < d + 6 && Math.abs(X * q.z - Z * q.x) < 4 + (b.r ?? 1); }) && !bt.units.some((u) => u !== s && u.alive && Math.hypot(u.pos.x - v.x - q.x * d, u.pos.z - v.z - q.z * d) < 14)) { y = s.yaw + t; break; } }
    if (port) { c.fov = 30; q.set(v.x, v.y + H * 0.27, v.z); c.position.set(q.x + Math.sin(y) * d, q.y - 0.5, q.z + Math.cos(y) * d); c.lookAt(q); }
    else { c.fov = 40; c.position.set(v.x + Math.sin(y) * d, Math.max(1.5, v.y - H * 0.3), v.z + Math.cos(y) * d); c.lookAt(v.x, v.y + H * 0.1, v.z); c.setViewOffset(800, 400, -150, 0, 800, 400); }
    for (const u of bt.units) if (u !== s && u.team && Math.hypot(u.pos.x - v.x, u.pos.z - v.z) < 7) (u.root ?? u.model?.root)?.traverse((o) => (o.visible = false));
    c.aspect = innerWidth / innerHeight; c.updateProjectionMatrix(); c.updateMatrixWorld(); sf.stage.render(sc, 1); const o = document.getElementById('c').toDataURL('image/png'); bt.dispose(); return o;
  }, [k, i]);
  put(`${k}${i + 1}`, u, k === 'm' ? 640 : 256); console.log(k, i + 1);
}
await b.close();
