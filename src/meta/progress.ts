import type { Save } from '../core/save.ts';
import { addExp, newSave, rollItem } from '../core/save.ts';
import type { Item } from '../data/parts.ts';
import { ARENA, DIFFS, MISSIONS } from '../data/missions.ts';
import type { Cfg, Result } from '../game/battle.ts';
import { ENEMIES } from '../data/enemies.ts';
import { frame, specOf } from '../game/loadout.ts';
import { battleSkills } from './gacha.ts';
import { SKILLS } from '../data/skills.ts';
import type { Theme } from '../game/arena.ts';

export type Sortie = { kind: 'mission'; id: string; diff: number } | { kind: 'arena'; i: number } | { kind: 'endless'; theme: Theme };
const BASE = frame(newSave()).power;
/** 建議戰力：與敵方耐久、火力同步成長 */
export const recPower = (power: number, diff: number) => Math.round((BASE * 0.94 * Math.sqrt(power * (0.7 + 0.3 * power) * DIFFS[diff]!.hp * DIFFS[diff]!.dmg)) / 10) * 10;
export const cleared = (s: Save, id: string, diff = 0) => (s.clear[`${id}:${diff}`] ?? 0) > 0;
export const stars = (s: Save, id: string, diff = 0) => s.clear[`${id}:${diff}`] ?? 0;
export const missionOpen = (s: Save, i: number) => i === 0 || cleared(s, MISSIONS[i - 1]!.id);
export const diffOpen = (s: Save, id: string, diff: number) => diff === 0 || cleared(s, id, diff - 1);
export const nextMission = (s: Save) => MISSIONS.find((m) => !cleared(s, m.id)) ?? null;
/** 掉落與商店階級：每突破一章提升 */
export const tierOf = (s: Save) => Math.min(3, 1 + [0, 1, 2].filter((c) => MISSIONS.filter((m) => m.ch === c).every((m) => cleared(s, m.id))).length);
export const endlessOpen = (s: Save) => cleared(s, 'm3');

export function makeCfg(s: Save, o: Sortie): Cfg {
  const f = frame(s), base = { frame: f, spec: specOf(s), skills: battleSkills(s), tutorial: false, ally: false, time: 0, mid: [], outro: [], intro: [] };
  if (o.kind === 'mission') { const m = MISSIONS.find((x) => x.id === o.id)!; return { ...base, theme: m.theme, seed: m.seed, obj: m.obj, power: m.power, diff: o.diff, title: m.title, en: m.en, goal: m.goal, waves: m.waves, intro: m.intro, mid: m.mid ?? [], outro: m.outro, time: m.time ?? 0, ally: !!m.ally, tutorial: m.id === 'm1' && !s.tut }; }
  if (o.kind === 'arena') { const a = ARENA[o.i]!, e = ENEMIES[a.id]!; return { ...base, theme: a.theme, seed: 40 + o.i, obj: 'duel', power: a.power, diff: 0, title: `第 ${8 - o.i} 位・${e.name}`, en: e.en, goal: `擊敗${e.name}`, waves: [{ [a.id]: 1 }] }; }
  return { ...base, theme: o.theme, seed: Math.floor(Math.random() * 999), obj: 'endless', power: 1, diff: 0, title: '無盡戰線', en: 'ENDLESS FRONT', goal: '盡可能存活', waves: [] };
}

export interface Reward { credits: number; alloy: number; chips: number; exp: number; tix: number; items: Item[]; up: number; first: boolean; best: boolean }
/** 結算並寫入存檔 */
export function settle(s: Save, o: Sortie, r: Result, rnd = Math.random): Reward {
  const out: Reward = { credits: 0, alloy: 0, chips: 0, exp: 0, tix: 0, items: [], up: 0, first: false, best: false }, st = s.stats, tier = tierOf(s);
  st.kills += r.kills; st.bosses += r.bosses; st.dmg += Math.round(r.dmg); st.time += Math.round(r.time); st.sorties++; if (r.win) st.wins++; st.dodges += r.stats.dodges ?? 0; st.staggers += r.stats.staggers ?? 0; st.melee += r.stats.melee ?? 0; st.ods += r.stats.ods ?? 0; s.score = Math.max(s.score, r.score);
  if (o.kind === 'mission') {
    const m = MISSIONS.find((x) => x.id === o.id)!, D = DIFFS[o.diff]!, key = `${o.id}:${o.diff}`;
    if (r.win) { out.first = !s.clear[key]; out.best = r.stars > (s.clear[key] ?? 0); const k = D.rew * (out.first ? 1.5 : 0.75) * (1 + (r.stars - 1) * 0.1); out.credits = m.credits * k; out.alloy = m.alloy * k; out.chips = m.chips * k; out.exp = m.exp * D.rew; s.clear[key] = Math.max(s.clear[key] ?? 0, r.stars); out.tix = (out.first ? 3 : 1) + (m.obj === 'boss' ? 1 : 0) + o.diff; if (o.id === 'm1') s.tut = true; const n = (out.first || m.obj === 'boss' ? 1 : rnd() < 0.65 ? 1 : 0) + (m.obj === 'boss' && out.first ? 1 : 0); for (let i = 0; i < n; i++) out.items.push(rollItem(s, Math.max(1, Math.min(3, m.ch + (m.obj === 'boss' ? 1 : 0) || 1)), D.luck + (m.obj === 'boss' ? 0.6 : 0), rnd)); }
    else { const k = Math.min(0.3, 0.06 + r.kills * 0.03) * D.rew; out.credits = m.credits * k; out.alloy = m.alloy * k; out.exp = m.exp * k; }
  } else if (o.kind === 'arena') {
    const a = ARENA[o.i]!; if (r.win) { out.first = o.i >= s.arena; const k = out.first ? 1 : 0.35; out.credits = a.credits * k; out.chips = a.chips * k; out.alloy = (10 + o.i * 6) * k; out.exp = a.exp * k; out.tix = out.first ? 4 : 1; s.arena = Math.max(s.arena, o.i + 1); if (out.first) out.items.push(rollItem(s, Math.min(3, 1 + Math.floor(o.i / 2.5)), 1.2, rnd)); } else { out.credits = 500; out.exp = 30; }
  } else { const w = Math.max(0, r.wave - 1); out.best = w > s.endless; s.endless = Math.max(s.endless, w); out.credits = w * (700 + w * 90); out.alloy = w * 3; out.chips = Math.floor(w / 3); out.tix = Math.floor(w / 3); out.exp = w * (45 + w * 4); for (let i = 0; i < Math.min(4, Math.floor(w / 5)); i++) out.items.push(rollItem(s, tier, 0.5 + w * 0.05, rnd)); }
  out.credits = Math.round(out.credits / 10) * 10; out.alloy = Math.round(out.alloy); out.chips = Math.round(out.chips); out.exp = Math.round(out.exp); s.credits += out.credits; s.alloy += out.alloy; s.chips += out.chips; s.sk.tix += out.tix; out.up = addExp(s, out.exp); s.items.push(...out.items); return out;
}

export interface Ach { id: string; name: string; desc: string; goal: number; now(s: Save): number; credits: number; chips: number }
const A = (id: string, name: string, desc: string, goal: number, now: (s: Save) => number, credits: number, chips: number): Ach => ({ id, name, desc, goal, now, credits, chips });
const cl = (s: Save, d: number) => MISSIONS.filter((m) => cleared(s, m.id, d)).length;
export const ACHS: Ach[] = [
  A('k50', '初試身手', '累計擊破 50 架敵機', 50, (s) => s.stats.kills, 5000, 2), A('k300', '獵殺者', '累計擊破 300 架敵機', 300, (s) => s.stats.kills, 16000, 6), A('k1000', '蒼穹死神', '累計擊破 1000 架敵機', 1000, (s) => s.stats.kills, 50000, 20),
  A('b1', '弒巨者', '擊破 1 架首領機', 1, (s) => s.stats.bosses, 6000, 3), A('b10', '要塞終結者', '擊破 10 架首領機', 10, (s) => s.stats.bosses, 28000, 12), A('dg', '幻影', '累計 50 次極限閃避', 50, (s) => s.stats.dodges, 12000, 5), A('sg', '破勢', '使敵機失衡 100 次', 100, (s) => s.stats.staggers, 12000, 5), A('od', '覺醒者', '發動覺醒 30 次', 30, (s) => s.stats.ods, 12000, 5),
  A('c4', '晴空突圍', '通關 3 個任務', 3, (s) => cl(s, 0), 6000, 3), A('c12', '零號協議', '通關全部 12 個任務', 12, (s) => cl(s, 0), 40000, 15), A('h12', '鋼鐵意志', '困難難度通關 12 個任務', 12, (s) => cl(s, 1), 80000, 30), A('n12', '夢魘終結', '夢魘難度通關 12 個任務', 12, (s) => cl(s, 2), 200000, 80), A('st', '完美主義', '標準難度累計 36 顆星', 36, (s) => MISSIONS.reduce((a, m) => a + stars(s, m.id), 0), 40000, 15),
  A('ar', '競技場之王', '擊敗全部 8 位王牌', 8, (s) => s.arena, 60000, 25), A('en10', '防線不倒', '無盡戰線完成 10 波', 10, (s) => s.endless, 20000, 8), A('en25', '永恆戰線', '無盡戰線完成 25 波', 25, (s) => s.endless, 90000, 35), A('up', '改造狂', '累計強化 60 次', 60, (s) => s.stats.upgrades, 20000, 8), A('mx', '極限改造', '將任一零件強化至 +10', 10, (s) => Math.max(...s.items.map((i) => i.lv)), 30000, 12), A('ur', '傳說駕臨', '取得 1 件 UR 零件', 1, (s) => s.items.filter((i) => i.rar === 3).length, 20000, 8), A('sk6', '戰術家', '取得 6 種技能', 6, (s) => Object.keys(s.sk.own).length, 8000, 4), A('sk', '全技能制霸', '取得全部 16 種技能', SKILLS.length, (s) => Object.keys(s.sk.own).length, 60000, 25), A('lv', '王牌駕駛', '駕駛員等級達到 20', 20, (s) => s.lv, 30000, 12),
];
export const canClaim = (s: Save, a: Ach) => !s.ach[a.id] && a.now(s) >= a.goal;
export function claim(s: Save, a: Ach) { if (!canClaim(s, a)) return false; s.ach[a.id] = 1; s.credits += a.credits; s.chips += a.chips; return true; }
export const today = (d = new Date()) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
export function claimDaily(s: Save, day = today()) { if (s.daily === day) return null; s.daily = day; const t = tierOf(s), g = { credits: 3000 + t * 2500, alloy: 10 + t * 8, chips: 1 + t, tix: 3 }; s.sk.tix += g.tix; s.credits += g.credits; s.alloy += g.alloy; s.chips += g.chips; return g; }
