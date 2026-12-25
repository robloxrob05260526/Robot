import type { Save } from '../core/save.ts';
import type { AffixKey, Item, Series, Slot, StatKey, Stats, Weapon } from '../data/parts.ts';
import { LOWER_BETTER, PART, RARITY, SERIES } from '../data/parts.ts';
import type { MechSpec } from '../mech/model.ts';

export interface Mods { dmg: number; rate: number; reload: number; crit: number; critDmg: number; melee: number; impact: number; od: number; eng: number; taken: number; heal: number; odTime: number; speed: number; dashCost: number }
export interface Frame extends Stats { mods: Mods; right: Weapon; left: Weapon; shoulder: Weapon; power: number; over: number; sets: { series: Series; n: number }[] }

export interface Talent { id: string; name: string; desc: string; max: number; per: number; branch: 0 | 1 | 2 }
export const BRANCH = ['火力', '生存', '機動'];
export const TALENTS: Talent[] = [
  { id: 'dmg', name: '火控專精', desc: '武器傷害 +%', max: 10, per: 2, branch: 0 }, { id: 'crit', name: '弱點直覺', desc: '爆擊率 +%', max: 5, per: 2, branch: 0 }, { id: 'critDmg', name: '致命一擊', desc: '爆擊傷害 +%', max: 5, per: 8, branch: 0 }, { id: 'reload', name: '快速換彈', desc: '裝填速度 +%', max: 5, per: 4, branch: 0 }, { id: 'melee', name: '劍道宗師', desc: '近戰傷害 +%', max: 5, per: 6, branch: 0 },
  { id: 'ap', name: '裝甲強化', desc: '最大 AP +%', max: 10, per: 2.5, branch: 1 }, { id: 'def', name: '應力分散', desc: '全防禦 +%', max: 5, per: 4, branch: 1 }, { id: 'stability', name: '不動如山', desc: '姿態穩定 +%', max: 5, per: 6, branch: 1 }, { id: 'heal', name: '戰場回收', desc: '擊破回復 AP +%', max: 5, per: 0.6, branch: 1 }, { id: 'taken', name: '求生意志', desc: '受到傷害 −%', max: 5, per: 2, branch: 1 },
  { id: 'speed', name: '疾風步', desc: '移動速度 +%', max: 5, per: 2, branch: 2 }, { id: 'regen', name: '爐心調校', desc: 'EN 回充 +%', max: 10, per: 2.5, branch: 2 }, { id: 'dashCost', name: '瞬衝節能', desc: '瞬衝耗能 −%', max: 5, per: 4, branch: 2 }, { id: 'od', name: '覺醒共鳴', desc: '覺醒充能 +%', max: 5, per: 6, branch: 2 }, { id: 'odTime', name: '極限延長', desc: '覺醒時間 +秒', max: 5, per: 0.5, branch: 2 },
];
export const TALENT_ROW: Record<string, number> = Object.fromEntries([0, 1, 2].flatMap((b) => TALENTS.filter((t) => t.branch === b).map((t, i) => [t.id, i])));
/** 同分支前一格至少投入 2 點才能解鎖 */
export function talentOpen(s: Save, t: Talent) { const row = TALENT_ROW[t.id]!; if (!row) return true; const prev = TALENTS.filter((x) => x.branch === t.branch)[row - 1]!; return (s.talents[prev.id] ?? 0) >= 2; }

export const itemMul = (i: Item) => (1 + i.lv * 0.07) * (RARITY[i.rar].mul / RARITY[PART[i.id]!.rarity].mul);
export function itemStats(i: Item): Partial<Stats> { const m = itemMul(i), o: Partial<Stats> = {}; for (const [k, v] of Object.entries(PART[i.id]!.stats) as [StatKey, number][]) { const soft = k === 'speed' || k === 'boost' || k === 'dash' || k === 'lift' || k === 'aim' || k === 'lockSpd' || k === 'lock'; o[k] = LOWER_BETTER[k] ? v : soft ? v * (1 + (m - 1) * 0.3) : v * m; } return o; }
export function itemWeapon(i: Item): Weapon | null { const w = PART[i.id]!.weapon; return w ? { ...w, dmg: w.dmg * itemMul(i), impact: w.impact * (1 + (itemMul(i) - 1) * 0.4) } : null; }
export const equipped = (s: Save, slot: Slot, eq = s.eq) => s.items.find((i) => i.uid === eq[slot])!;

export function frame(s: Save, eq = s.eq): Frame {
  const st: Stats = { ap: 0, defK: 0, defE: 0, defX: 0, stability: 300, weight: 0, speed: 0, load: 0, boost: 0, dash: 0, dashEn: 0, lift: 0, enCap: 0, enRegen: 0, lock: 0, lockSpd: 0, aim: 0 };
  const aff: Record<AffixKey, number> = { ap: 0, dmg: 0, rate: 0, reload: 0, crit: 0, critDmg: 0, def: 0, speed: 0, regen: 0, melee: 0, impact: 0, od: 0 }, count: Partial<Record<Series, number>> = {}, slots = Object.keys(eq) as Slot[];
  for (const k of slots) { const i = equipped(s, k, eq); for (const [a, v] of Object.entries(itemStats(i)) as [StatKey, number][]) st[a] += v; for (const [a, v] of i.aff) aff[a] += v; const se = PART[i.id]!.series; count[se] = (count[se] ?? 0) + 1; }
  const t = (id: string) => (s.talents[id] ?? 0) * TALENTS.find((x) => x.id === id)!.per, two = (x: Series) => (count[x] ?? 0) >= 2, four = (x: Series) => (count[x] ?? 0) >= 4;
  const lvl = 1 + (s.lv - 1) * 0.008; // 駕駛員等級的小幅全能力加成
  st.ap *= (1 + (aff.ap + t('ap')) / 100 + (two('bastion') ? 0.12 : 0)) * lvl; const df = 1 + (aff.def + t('def')) / 100; st.defK *= df; st.defE *= df; st.defX *= df; st.stability *= 1 + t('stability') / 100; st.enRegen *= 1 + (aff.regen + t('regen')) / 100 + (two('seraph') ? 0.2 : 0);
  const over = st.weight / st.load, slow = over > 1 ? Math.max(0.55, 1 - (over - 1) * 0.9) : 1 + (1 - over) * 0.12, sp = (1 + (aff.speed + t('speed')) / 100 + (two('azure') ? 0.08 : 0)) * slow;
  st.speed *= sp; st.boost *= sp; st.dash *= 0.5 + 0.5 * sp; st.lift *= 0.6 + 0.4 * slow;
  const mods: Mods = { dmg: (1 + (aff.dmg + t('dmg')) / 100 + (four('vanguard') ? 0.1 : 0)) * lvl, rate: 1 + aff.rate / 100, reload: 1 + (aff.reload + t('reload')) / 100 + (two('vanguard') ? 0.12 : 0), crit: 0.05 + (aff.crit + t('crit')) / 100 + (four('yaksha') ? 0.12 : 0), critDmg: 1.5 + (aff.critDmg + t('critDmg')) / 100, melee: 1 + (aff.melee + t('melee')) / 100 + (two('yaksha') ? 0.2 : 0), impact: 1 + aff.impact / 100, od: 1 + (aff.od + t('od')) / 100, eng: four('seraph') ? 1.18 : 1, taken: (1 - t('taken') / 100) * (four('bastion') ? 0.88 : 1), heal: t('heal') / 100 + (four('yaksha') ? 0.05 : 0), odTime: 8 + t('odTime') + (four('seraph') ? 3 : 0), speed: 1, dashCost: (1 - t('dashCost') / 100) * (four('azure') ? 0.7 : 1) };
  const right = itemWeapon(equipped(s, 'right', eq))!, left = itemWeapon(equipped(s, 'left', eq))!, shoulder = itemWeapon(equipped(s, 'shoulder', eq))!;
  const dps = (w: Weapon) => (w.kind === 'shield' ? 220 : (w.dmg * w.count * w.mag) / (w.mag / Math.max(0.4, w.rate) + w.reload) * (w.kind === 'funnel' ? 12 : 1));
  const off = (dps(right) + dps(left) * 0.8 * (left.kind === 'melee' ? mods.melee : 1) + dps(shoulder) * 0.8) * mods.dmg * (1 + mods.crit * (mods.critDmg - 1)), ehp = (st.ap * (1 + (st.defK + st.defE + st.defX) / 300)) / mods.taken;
  return { ...st, mods, right, left, shoulder, over, power: Math.round(Math.sqrt(off * ehp) * 0.62 + st.boost * 6 + st.enRegen * 5), sets: (Object.keys(count) as Series[]).filter((x) => count[x]! >= 2).map((x) => ({ series: x, n: count[x]! })) };
}
export const setText = (x: { series: Series; n: number }) => `${SERIES[x.series].name} ${x.n} 件：${SERIES[x.series].two}${x.n >= 4 ? '、' + SERIES[x.series].four : ''}`;
export function specOf(s: Save, eq = s.eq): MechSpec {
  const g = (k: Slot) => PART[equipped(s, k, eq).id]!; return { head: g('head').series, core: g('core').series, arms: g('arms').series, legs: g('legs').series, booster: g('booster').series, right: g('right').weapon!.model, left: g('left').weapon!.model, shoulder: g('shoulder').weapon!.model, paint: s.paint, bladeColor: g('left').weapon!.color };
}
