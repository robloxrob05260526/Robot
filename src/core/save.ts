import type { AffixKey, Item, Paint, Rarity, Series, Slot } from '../data/parts.ts';
import { AFFIX, MAX_LV, PART, PARTS, PAINTS, RARITY } from '../data/parts.ts';
import { FRAMES, isSkill, SK_MAX, SK_SLOTS, type SkillId } from '../data/skills.ts';
import type { Quality } from '../render/stage.ts';

export interface Settings { quality: Quality; autoRes: boolean; music: number; sfx: number; sens: number; invert: boolean; shake: number; autoLock: boolean; autoFire: boolean; numbers: boolean; vibrate: boolean; lefty: boolean; btn: number; op: number; pad: Record<string, { x: number; y: number; s: number }> }
/** 技能收藏：own 為等級、load 為每種機型的三格配置、sr／ur 為距離上次出貨的抽數 */
export interface SkillBox { own: Partial<Record<SkillId, number>>; load: Record<Series, (SkillId | null)[]>; tix: number; sr: number; ur: number; n: number }
export const newBox = (): SkillBox => ({ own: {}, load: Object.fromEntries(FRAMES.map((f) => [f, Array<SkillId | null>(SK_SLOTS).fill(null)])) as SkillBox['load'], tix: 10, sr: 0, ur: 0, n: 0 });
export interface Save {
  v: 1; at: number; credits: number; alloy: number; chips: number; exp: number; lv: number; tp: number; items: Item[]; next: number; eq: Record<Slot, number>;
  presets: (Record<Slot, number> | null)[]; paint: Paint; talents: Record<string, number>; clear: Record<string, number>; arena: number; endless: number; score: number;
  stats: { kills: number; bosses: number; dodges: number; staggers: number; melee: number; sorties: number; wins: number; dmg: number; upgrades: number; time: number; ods: number }; ach: Record<string, 1>; shop: { day: string; items: Item[]; sold: number[] }; daily: string; tut: boolean; set: Settings; sk: SkillBox;
}
const KEY = 'steel-firmament-save-v1';
export const defaultSettings = (): Settings => ({ quality: 'medium', autoRes: true, music: 0.6, sfx: 0.85, sens: 1, invert: false, shake: 1, autoLock: true, autoFire: false, numbers: true, vibrate: true, lefty: false, btn: 1, op: 0.9, pad: {} });
export function newSave(): Save {
  const base = ['h_van', 'c_van', 'a_van', 'l_van', 'b_van', 'g_van', 'r_rifle', 'w_blade', 's_missile'];
  const items: Item[] = base.map((id, i) => ({ uid: i + 1, id, lv: 0, rar: 0, aff: [] })), eq = {} as Record<Slot, number>;
  items.forEach((i) => (eq[PART[i.id]!.slot] = i.uid));
  return { v: 1, at: 0, credits: 6000, alloy: 20, chips: 0, exp: 0, lv: 1, tp: 0, items, next: 10, eq, presets: [null, null, null], paint: { ...PAINTS[0]!.paint }, talents: {}, clear: {}, arena: 0, endless: 0, score: 0,
    stats: { kills: 0, bosses: 0, dodges: 0, staggers: 0, melee: 0, sorties: 0, wins: 0, dmg: 0, upgrades: 0, time: 0, ods: 0 }, ach: {}, shop: { day: '', items: [], sold: [] }, daily: '', tut: false, set: defaultSettings(), sk: newBox() };
}
/** 驗證並補齊匯入或舊版存檔；格式不符時回傳 null */
export function sanitize(raw: unknown): Save | null {
  if (!raw || typeof raw !== 'object') return null; const r = raw as Partial<Save>, n = newSave();
  if (r.v !== 1 || !Array.isArray(r.items)) return null;
  const num = (v: unknown, d: number) => (typeof v === 'number' && Number.isFinite(v) && v >= 0 ? v : d);
  const seen = new Set<number>(); const item = (i: Item): Item | null => (i && typeof i.uid === 'number' && PART[i.id] && !seen.has(i.uid) ? (seen.add(i.uid), { uid: i.uid, id: i.id, lv: Math.min(MAX_LV, Math.floor(num(i.lv, 0))), rar: Math.min(3, Math.floor(num(i.rar, 0))) as Rarity, aff: (Array.isArray(i.aff) ? i.aff : []).filter((a) => Array.isArray(a) && a[0] in AFFIX && typeof a[1] === 'number').slice(0, 4), lock: !!i.lock, isNew: !!i.isNew }) : null);
  const items = r.items.map(item).filter((i): i is Item => !!i); for (const b of n.items) if (!items.some((i) => i.id === b.id)) { while (seen.has(b.uid)) b.uid += 1000; seen.add(b.uid); items.push(b); }
  const eq = {} as Record<Slot, number>; for (const s of Object.keys(n.eq) as Slot[]) { const u = r.eq?.[s]; eq[s] = items.some((i) => i.uid === u && PART[i.id]!.slot === s) ? u! : items.find((i) => PART[i.id]!.slot === s)!.uid; }
  const rec = (o: unknown) => (o && typeof o === 'object' ? Object.fromEntries(Object.entries(o).filter(([, v]) => typeof v === 'number')) : {}) as Record<string, number>;
  seen.clear();
  return { ...n, at: num(r.at, 0), credits: num(r.credits, 0), alloy: num(r.alloy, 0), chips: num(r.chips, 0), exp: num(r.exp, 0), lv: Math.max(1, Math.min(60, num(r.lv, 1))), tp: num(r.tp, 0), items, next: Math.max(num(r.next, 10), ...items.map((i) => i.uid + 1)), eq,
    presets: [0, 1, 2].map((i) => r.presets?.[i] ?? null), paint: { ...n.paint, ...rec(r.paint) } as Paint, talents: rec(r.talents), clear: rec(r.clear), arena: num(r.arena, 0), endless: num(r.endless, 0), score: num(r.score, 0), stats: { ...n.stats, ...rec(r.stats) } as Save['stats'], ach: rec(r.ach) as Record<string, 1>,
    shop: r.shop && typeof r.shop.day === 'string' && Array.isArray(r.shop.items) ? { day: r.shop.day, items: r.shop.items.map(item).filter((i): i is Item => !!i), sold: Array.isArray(r.shop.sold) ? r.shop.sold : [] } : n.shop, daily: typeof r.daily === 'string' ? r.daily : '', tut: !!r.tut, set: { ...n.set, ...(r.set ?? {}) }, sk: box(r.sk, num) };
}
function box(r: Partial<SkillBox> | undefined, num: (v: unknown, d: number) => number): SkillBox {
  const n = newBox(); if (!r || typeof r !== 'object') return n; // 舊存檔補發起始抽獎券
  for (const [k, v] of Object.entries(r.own ?? {})) { const lv = Math.min(SK_MAX, Math.floor(num(v, 0))); if (isSkill(k) && lv > 0) n.own[k] = lv; }
  for (const f of FRAMES) { const l = r.load?.[f]; if (Array.isArray(l)) for (let i = 0; i < SK_SLOTS; i++) { const id = l[i]; if (isSkill(id) && n.own[id] && !n.load[f].includes(id)) n.load[f][i] = id; } }
  n.tix = Math.floor(num(r.tix, 0)); n.sr = Math.floor(num(r.sr, 0)); n.ur = Math.floor(num(r.ur, 0)); n.n = Math.floor(num(r.n, 0)); return n;
}
export const encode = (s: Save) => 'SF1.' + btoa(unescape(encodeURIComponent(JSON.stringify(s))));
export function decode(t: string): Save | null { try { const c = t.trim(); return c.startsWith('SF1.') ? sanitize(JSON.parse(decodeURIComponent(escape(atob(c.slice(4)))))) : null; } catch { return null; } }

// ── 儲存層：本機為主；在 claude.ai 上另以私人資料庫跨裝置備份 ──
interface CloudDoc { get(): Promise<{ exists: boolean; data(): Record<string, unknown>; metadata?: { fromCache?: boolean } }>; set(v: Record<string, unknown>): Promise<unknown> }
let cloud: CloudDoc | null = null, timer = 0, busy = false, dirty = false;
export function load(): Save { try { const t = localStorage.getItem(KEY); if (t) { const s = sanitize(JSON.parse(t)); if (s) return s; } } catch { /* 無法使用本機儲存時改用新存檔 */ } return newSave(); }
export function store(s: Save) {
  s.at = Date.now(); try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* 隱私模式等情況 */ }
  if (cloud) { dirty = true; clearTimeout(timer); timer = window.setTimeout(() => void push(s), 2500); }
}
async function push(s: Save) { if (busy || !cloud || !dirty) return; busy = true; dirty = false; try { await cloud.set({ at: s.at, save: JSON.stringify(s) }); } catch { /* 下次存檔重試 */ } busy = false; if (dirty) void push(s); }
/** 連上雲端後若有較新的進度則回傳 */
export async function connectCloud(local: () => Save): Promise<Save | null> {
  const c = (window as unknown as { claude?: { use?(n: string): Promise<unknown> } }).claude; if (!c?.use) return null;
  try {
    const [db, user] = (await Promise.all([c.use('db'), c.use('user')])) as [{ doc(p: string): CloudDoc } | null, { id(): Promise<string> } | null]; if (!db || !user) return null;
    const id = await user.id(); if (!id) return null; const doc = db.doc(`data/users/${id}/save`), snap = await doc.get(); if (snap.metadata?.fromCache) return null; /* 離線快取可能較舊，避免覆蓋雲端 */ cloud = doc;
    const d = snap.exists ? snap.data() : null, s = d && typeof d.save === 'string' ? sanitize(JSON.parse(d.save)) : null;
    if (s && s.at > local().at) return s; if (local().at) store(local()); return null;
  } catch { return null; }
}

// ── 養成計算（純函式，方便測試） ──
export const expNeed = (lv: number) => Math.round(120 + lv * 70 + lv * lv * 9);
export function addExp(s: Save, n: number) { s.exp += n; let up = 0; while (s.lv < 60 && s.exp >= expNeed(s.lv)) { s.exp -= expNeed(s.lv); s.lv++; s.tp++; up++; } return up; }
export const upCost = (i: Item) => ({ credits: Math.round((420 * (1 + i.rar * 0.6) * (i.lv + 1) ** 1.45) / 10) * 10, alloy: Math.round((3 + i.lv * 2.2) * (1 + i.rar * 0.4)), chips: i.lv >= 5 ? Math.ceil((i.lv - 4) * (1 + i.rar * 0.5)) : 0 });
export const canPay = (s: Save, c: { credits?: number; alloy?: number; chips?: number }) => s.credits >= (c.credits ?? 0) && s.alloy >= (c.alloy ?? 0) && s.chips >= (c.chips ?? 0);
export function pay(s: Save, c: { credits?: number; alloy?: number; chips?: number }) { if (!canPay(s, c)) return false; s.credits -= c.credits ?? 0; s.alloy -= c.alloy ?? 0; s.chips -= c.chips ?? 0; return true; }
export function upgrade(s: Save, i: Item) { if (i.lv >= MAX_LV || !pay(s, upCost(i))) return false; i.lv++; s.stats.upgrades++; return true; }
export const scrapValue = (i: Item) => ({ credits: Math.round((PART[i.id]!.price * 0.18 + 400 + i.lv * 300) / 10) * 10, alloy: Math.round((5 + i.lv * 3) * (1 + i.rar * 0.9)), chips: i.rar >= 2 ? i.rar - 1 : 0 });
export function scrap(s: Save, uid: number) {
  const i = s.items.find((x) => x.uid === uid); if (!i || i.lock || Object.values(s.eq).includes(uid)) return null;
  const slot = PART[i.id]!.slot; if (s.items.filter((x) => PART[x.id]!.slot === slot).length < 2) return null;
  const v = scrapValue(i); s.items = s.items.filter((x) => x !== i); s.presets = s.presets.map((p) => (p && Object.values(p).includes(uid) ? null : p)); s.credits += v.credits; s.alloy += v.alloy; s.chips += v.chips; return v;
}
export const rollAffixes = (rar: Rarity, r = Math.random): [AffixKey, number][] => { const k = Object.keys(AFFIX) as AffixKey[], out: [AffixKey, number][] = []; for (let n = 0; n < rar + (r() < 0.35 ? 1 : 0); n++) { const a = k.splice(Math.floor(r() * k.length), 1)[0]!, d = AFFIX[a]; out.push([a, Math.round((d.min + r() * (d.max - d.min)) * (1 + rar * 0.12))]); } return out; };
export const rerollCost = (i: Item) => ({ credits: 2500 + i.rar * 2500, chips: 1 + i.rar });
/** 稀有度機率隨關卡強度與難度提升 */
export function rollItem(s: Save, tier: number, luck: number, r = Math.random): Item {
  const x = r() * 100, ur = 0.6 + luck * 1.6 + tier * 0.7, ssr = 6 + luck * 6 + tier * 2.5, sr = 30 + luck * 8 + tier * 4, rar = (x < ur ? 3 : x < ur + ssr ? 2 : x < ur + ssr + sr ? 1 : 0) as Rarity;
  const pool = PARTS.filter((p) => p.tier <= Math.min(3, tier) && p.rarity <= rar), top = pool.filter((p) => p.rarity >= rar - 1), use = top.length ? top : pool; const p = use[Math.floor(r() * use.length)]!;
  return { uid: s.next++, id: p.id, lv: 0, rar, aff: rollAffixes(rar, r), isNew: true };
}
export const buyPrice = (i: Item) => Math.round((Math.max(4800, PART[i.id]!.price) * RARITY[i.rar].mul * (1 + (i.rar - PART[i.id]!.rarity) * 0.45)) / 100) * 100;
export function refreshShop(s: Save, day: string, tier: number) { if (s.shop.day === day && s.shop.items.length) return false; const items: Item[] = []; for (let g = 0; items.length < 6 && g < 60; g++) { const i = rollItem(s, Math.max(1, tier), 1); if (PART[i.id]!.tier > 0 && !items.some((x) => x.id === i.id)) items.push({ ...i, isNew: false }); } s.shop = { day, sold: [], items }; return true; }
