import type { Save } from '../core/save.ts';
import { pay } from '../core/save.ts';
import type { Rarity, Series } from '../data/parts.ts';
import { PART } from '../data/parts.ts';
import { SK_MAX, SK_SLOTS, SKILL, SKILLS, type SkillId } from '../data/skills.ts';

/** 各稀有度機率（%），合計 100 */
export const RATE: Record<Rarity, number> = { 0: 55, 1: 32, 2: 10.5, 3: 2.5 };
/** 每 10 抽至少一個 SR 以上；連續 50 抽未出 UR 時第 50 抽必得 */
export const PITY_SR = 10, PITY_UR = 50;
export const TICKET_PRICE = 3000;
/** 滿級後再抽到時改發晶片 */
export const REFUND: Record<Rarity, number> = { 0: 1, 1: 2, 2: 6, 3: 15 };

export interface Pull { id: SkillId; rar: Rarity; from: number; lv: number; chips: number }
/** 抽獎券優先，不足的張數以資金補足 */
export const drawCost = (s: Save, n: number) => { const tix = Math.min(s.sk.tix, n); return { tix, credits: (n - tix) * TICKET_PRICE }; };

export function roll(s: Save, r = Math.random): Pull {
  const k = s.sk, x = r() * 100; let rar: Rarity = x < RATE[3] ? 3 : x < RATE[3] + RATE[2] ? 2 : x < RATE[3] + RATE[2] + RATE[1] ? 1 : 0;
  if (k.ur + 1 >= PITY_UR) rar = 3; else if (k.sr + 1 >= PITY_SR && rar < 1) rar = 1;
  k.ur = rar === 3 ? 0 : k.ur + 1; k.sr = rar >= 1 ? 0 : k.sr + 1; k.n++;
  const pool = SKILLS.filter((d) => d.rar === rar), d = pool[Math.floor(r() * pool.length)]!, from = k.own[d.id] ?? 0, full = from >= SK_MAX, chips = full ? REFUND[rar] : 0;
  if (full) s.chips += chips; else k.own[d.id] = from + 1;
  return { id: d.id, rar, from, lv: full ? from : from + 1, chips };
}
export function draw(s: Save, n: number, r = Math.random): Pull[] | null {
  const c = drawCost(s, n); if (!pay(s, { credits: c.credits })) return null; s.sk.tix -= c.tix; return Array.from({ length: n }, () => roll(s, r));
}

/** 目前機型由核心部位的系列決定 */
export const frameOf = (s: Save): Series => PART[s.items.find((i) => i.uid === s.eq.core)!.id]!.series;
export const loadOf = (s: Save, f = frameOf(s)) => s.sk.load[f];
/** 裝入指定格；同一技能在同機型只能裝一格，已在別格時兩格互換 */
export function equipSkill(s: Save, f: Series, slot: number, id: SkillId) {
  if (slot < 0 || slot >= SK_SLOTS || !s.sk.own[id]) return false; const l = s.sk.load[f], at = l.indexOf(id); if (at >= 0) l[at] = l[slot]!; l[slot] = id; return true;
}
export const unequipSkill = (s: Save, f: Series, slot: number) => { s.sk.load[f][slot] = null; };
/** 出擊時帶入戰鬥的技能（空格略過，保留格號） */
export const battleSkills = (s: Save) => loadOf(s).map((id) => (id ? { id, lv: s.sk.own[id] ?? 1 } : null));
export const skillName = (id: SkillId) => SKILL[id].name;
