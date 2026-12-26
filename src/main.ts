import './style.css';
import * as THREE from 'three';
import { audio } from './core/audio';
import { Input, type Actions } from './core/input';
import { connectCloud, load, store, type Save } from './core/save';
import { MISSIONS } from './data/missions';
import { PART } from './data/parts';
import { Battle } from './game/battle';
import { equipped, specOf } from './game/loadout';
import { makeCfg, settle, type Sortie } from './meta/progress';
import { Hangar, Thumbs, type View } from './render/hangar';
import { Stage } from './render/stage';
import { Hud } from './ui/hud';
import { Ui, type App } from './ui/screens';

const canvas = document.getElementById('c') as HTMLCanvasElement, boot = document.getElementById('boot')!;
let save: Save = load(), stage: Stage, hangar: Hangar, ui: Ui, hud: Hud, input: Input, battle: Battle | null = null, scene: THREE.Scene | null = null, cur: Sortie | null = null, loading = false, over = false, view: View = 'title';
const REST: Actions = { mx: 0, my: 0, lx: 0, ly: 0, right: false, left: false, shoulder: false, dash: false, jump: false, od: false, lock: false, swap: false, pause: false, sk: [false, false, false] };

/** 依版面決定機體要讓出多少空間給面板 */
function layout() { const p = innerWidth / innerHeight < 0.9, w = innerWidth; if (view === 'title') hangar.frame(p ? 0 : 0.17, p ? 0.03 : 0); else if (view === 'hub') hangar.frame(p ? 0 : w > 900 ? -0.12 : -0.17, p ? -0.1 : 0.02); else hangar.frame(p ? 0 : -0.29, p ? -0.29 : 0); }
function settings() { const s = save.set; if (stage.quality !== s.quality) stage.setQuality(s.quality); stage.autoRes = s.autoRes; audio.volumes(s.music, s.sfx); if (battle && hud) hud.place(); }
const app: App = {
  get save() { return save; }, thumbs: null as unknown as Thumbs, view(v) { view = v; hangar.look(v); layout(); }, mech(f) { hangar.set(specOf(save), f); }, paintLive() { hangar.set(specOf(save)); }, commit() { store(save); }, settings, replace(s) { save = s; store(save); settings(); hangar.set(specOf(save), true); },
  sortie(o) { void start(o); }, full() { const d = document; if (d.fullscreenElement) void d.exitFullscreen(); else { try { void d.documentElement.requestFullscreen({ navigationUI: 'hide' }).then(() => (screen.orientation as unknown as { lock?(o: string): Promise<void> }).lock?.('landscape').catch(() => {})).catch(() => ui.toast('這個瀏覽器不支援全螢幕')); } catch { ui.toast('這個瀏覽器不支援全螢幕'); } } },
  resume() { if (!battle) return; battle.paused = false; input.reset(); input.active = true; if (input.mode === 'key') input.grab(); }, retreat() { if (battle) { battle.paused = false; battle.quit(); } }, restart() { if (cur) void start(cur); }, hangar() { home(); }, keys(done) { hud.edit(save.set, () => { store(save); done(); }); },
};
function pause() { if (!battle || battle.paused || battle.state === 'end' || over) return; battle.paused = true; input.active = false; input.release(); input.reset(); audio.quiet(); ui.pause(cur?.kind === 'endless'); }
function drop() { if (battle) { battle.dispose(); battle = null; scene = null; } hud.show(null); input.active = false; input.release(); }
function home() { drop(); hangar.enter(); hangar.set(specOf(save)); ui.go('hub'); void audio.music('hangar'); }
const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));
async function start(o: Sortie) {
  if (loading) return; loading = true; cur = o; ui.closeAll(); const cfg = makeCfg(save, o), done = ui.briefing(cfg.title, cfg.en, cfg.goal, o.kind === 'mission' ? MISSIONS.find((m) => m.id === o.id)!.brief : '', o.kind === 'mission' ? `m${MISSIONS.findIndex((m) => m.id === o.id) + 1}` : o.kind === 'arena' ? { city: 'm1', desert: 'm5', snow: 'm9', orbit: 'm10' }[cfg.theme] : { city: 'm3', desert: 'm4', snow: 'm7', orbit: 'm11' }[cfg.theme]), t0 = performance.now(); ui.hide(); const pics = (['right', 'left', 'shoulder'] as const).map((k) => app.thumbs.url(equipped(save, k).id)) as [string, string, string]; void audio.music(''); audio.play('scan'); await wait(420); drop(); hangar.leave(); over = false;
  try {
    const sc = new THREE.Scene(), b = await Battle.create(stage, sc, cfg, save.set, {
      line: (l) => { hud.line(l); audio.play('radio', { v: 0.5 }); }, banner: (t, s, k) => hud.banner(t, s, k), toast: (t) => hud.toast(t), skill: (d) => hud.skill(d), vibrate: (ms) => { if (save.set.vibrate) try { navigator.vibrate?.(ms); } catch { /* 不支援 */ } },
      buff: (pick) => { b.paused = true; input.active = false; input.release(); ui.buff((id) => { b.paused = false; input.reset(); input.active = true; if (input.mode === 'key') input.grab(); pick(id); }); },
      end: (r) => { if (over) return; over = true; input.active = false; input.release(); const w = settle(save, o, r); store(save); hud.show(null); ui.result(o, r, w); void audio.music('hangar'); },
    });
    b.update(0.001, REST); stage.render(sc, 0); await wait(Math.max(0, 1300 - (performance.now() - t0))); scene = sc; battle = b; const n = (['right', 'left', 'shoulder'] as const).map((k) => PART[equipped(save, k).id]!.name) as [string, string, string]; hud.show(b, save.set, n, pics); input.reset(); input.active = true; if (input.mode === 'key') input.grab();
  } catch (e) { console.error(e); home(); ui.toast('戰場載入失敗，請再試一次', true); } finally { loading = false; done(); }
}
let last = performance.now(), frames = 0;
function loop(now: number) {
  requestAnimationFrame(loop); const ms = now - last; last = now; const dt = Math.min(0.1, ms / 1000); if (document.hidden) return; frames++;
  if (battle && scene) { const a = input.read(save.set.sens, save.set.invert, dt); if (a.pause) pause(); if (!battle.paused) { if (frames > 60) stage.adapt(ms); battle.update(dt, a); if (battle && !over) hud.update(dt, stage.cam); } if (battle && scene) stage.render(scene, now / 1000); if (over) app.thumbs.tick(); }
  else if (!loading) { hangar.update(dt); stage.render(hangar.scene, now / 1000); app.thumbs.tick(); }
}
async function main() {
  stage = new Stage(canvas); stage.quality = save.set.quality; stage.autoRes = save.set.autoRes; stage.resize(); audio.volumes(save.set.music, save.set.sfx); input = new Input(canvas); await Promise.race([document.fonts.ready, wait(2500)]);
  hangar = await Hangar.create(stage); app.thumbs = new Thumbs(stage.r, hangar.scene.environment); hangar.set(specOf(save)); hangar.enter(); hud = new Hud(input, pause); document.body.append(hud.root); ui = new Ui(app); ui.go('title'); hangar.update(0.016); stage.render(hangar.scene, 0); boot.classList.add('out'); setTimeout(() => boot.remove(), 600); requestAnimationFrame(loop); void audio.preload();
  const un = () => { audio.unlock(); if (!battle && !loading) void audio.music('hangar'); removeEventListener('pointerdown', un); removeEventListener('keydown', un); }; addEventListener('pointerdown', un); addEventListener('keydown', un); addEventListener('resize', layout); document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });
  let px = 0, drag = false; canvas.addEventListener('pointerdown', (e) => { if (!battle) { drag = true; px = e.clientX; } }); addEventListener('pointermove', (e) => { if (drag) { hangar.rotate(e.clientX - px); px = e.clientX; } }); addEventListener('pointerup', () => (drag = false)); addEventListener('pointercancel', () => (drag = false));
  canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); ui.modal('畫面中斷', () => [document.createTextNode('顯示晶片暫時中斷，重新整理頁面即可繼續，進度已保存。')], { keep: true }); });
  void connectCloud(() => save).then((s) => { if (s && !battle && !loading) { save = s; settings(); hangar.set(specOf(save), true); ui.go(ui.screen); ui.toast('已載入雲端進度'); } });
  if (import.meta.env.DEV) Object.assign(window, { sf: { get save() { return save; }, get battle() { return battle; }, get scene() { return scene; }, stage, hangar, ui, hud, input, start, home, REST, app } });
}
main().catch((e) => { console.error(e); boot.textContent = '無法啟動 3D 畫面。請改用支援 WebGL 2 的瀏覽器，或開啟硬體加速後重新整理。'; });
