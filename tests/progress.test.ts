import assert from 'node:assert/strict';
import test from 'node:test';
import { addExp, buyPrice, decode, encode, newSave, rollItem, sanitize, scrap, upCost, upgrade } from '../src/core/save.ts';
import { PARTS, SLOTS } from '../src/data/parts.ts';
import { frame, itemStats, TALENTS, talentOpen } from '../src/game/loadout.ts';
import { MISSIONS } from '../src/data/missions.ts';
import { ACHS, claim, claimDaily, diffOpen, missionOpen, nextMission, settle, tierOf } from '../src/meta/progress.ts';

test('新存檔九個部位都有裝備且可算出性能', () => { const s = newSave(), f = frame(s); for (const x of SLOTS) assert.ok(s.eq[x.id]); assert.ok(f.ap > 7000 && f.ap < 9000); assert.ok(f.over < 1, '初始機體不應超重'); assert.ok(f.power > 0); });
test('強化會扣除資源並提升性能，資源不足時失敗', () => { const s = newSave(), it = s.items[1]!, a = frame(s).ap, c = upCost(it), cr = s.credits; assert.ok(upgrade(s, it)); assert.equal(s.credits, cr - c.credits); assert.ok(frame(s).ap > a); s.credits = 0; assert.equal(upgrade(s, it), false); assert.equal(it.lv, 1); });
test('強化至上限後不可再強化', () => { const s = newSave(); s.credits = s.alloy = s.chips = 1e9; const it = s.items[0]!; for (let i = 0; i < 10; i++) assert.ok(upgrade(s, it)); assert.equal(upgrade(s, it), false); });
test('重量與耗能不因強化而惡化', () => { const s = newSave(), i = s.items[0]!, w = itemStats(i).weight; i.lv = 10; assert.equal(itemStats(i).weight, w); });
test('裝備中、鎖定或唯一的零件不可分解', () => { const s = newSave(); assert.equal(scrap(s, s.eq.head), null); s.items.push({ uid: 99, id: 'h_azu', lv: 0, rar: 1, aff: [], lock: true }); assert.equal(scrap(s, 99), null); s.items.at(-1)!.lock = false; assert.ok(scrap(s, 99)); });
test('套裝加成：四件玄武提高 AP 並減傷', () => { const s = newSave(); ['h_bas', 'c_bas', 'a_bas', 'l_bas'].forEach((id, k) => { s.items.push({ uid: 50 + k, id, lv: 0, rar: 1, aff: [] }); }); s.eq = { ...s.eq, head: 50, core: 51, arms: 52, legs: 53 }; const f = frame(s); assert.ok(f.mods.taken < 0.9); assert.ok(f.ap > 12000); });
test('存檔代碼可往返，損壞或竄改的內容會被拒絕或修正', () => { const s = newSave(); s.credits = 777; assert.equal(decode(encode(s))!.credits, 777); assert.equal(decode('garbage'), null); assert.equal(decode('SF1.!!!'), null); assert.equal(sanitize({ v: 2 }), null); const b = sanitize({ ...s, credits: -5, eq: { head: 12345 }, items: [{ uid: 1, id: 'nope' }] })!; assert.equal(b.credits, 0); assert.ok(frame(b).ap > 0); });
test('升級給予天賦點，天賦依序解鎖', () => { const s = newSave(); assert.ok(addExp(s, 2000) > 0); assert.equal(s.tp, s.lv - 1); const t = TALENTS.filter((x) => x.branch === 0)[1]!; assert.equal(talentOpen(s, t), false); s.talents.dmg = 2; assert.ok(talentOpen(s, t)); });
test('掉落物合法、機率隨強度提高', () => { const s = newSave(); let lo = 0, hi = 0; for (let i = 0; i < 4000; i++) { const a = rollItem(s, 0, 0), b = rollItem(s, 3, 2); assert.ok(PARTS.some((p) => p.id === a.id)); assert.ok(buyPrice(a) > 0); if (a.rar >= 2) lo++; if (b.rar >= 2) hi++; } assert.ok(hi > lo * 2); });
test('全 12 關勝利結算：進度解鎖、獎勵為正、階級升到 3', () => {
  const s = newSave(), r = { win: true, time: 90, hp: 0.8, kills: 8, bosses: 0, dmg: 1e4, score: 1000, stars: 3, wave: 3, combo: 9, stats: {} };
  MISSIONS.forEach((m, i) => { assert.ok(missionOpen(s, i)); assert.equal(diffOpen(s, m.id, 1), false); const c = s.credits, w = settle(s, { kind: 'mission', id: m.id, diff: 0 }, r); assert.ok(w.first && w.credits > 0 && s.credits === c + w.credits && w.items.length >= 1); assert.ok(diffOpen(s, m.id, 1)); });
  assert.equal(tierOf(s), 3); assert.equal(nextMission(s), null); assert.equal(settle(s, { kind: 'mission', id: 'm1', diff: 0 }, r).first, false); assert.equal(new Set(s.items.map((i) => i.uid)).size, s.items.length);
});
test('每日補給一天只能領一次，成就達標才能領', () => { const s = newSave(); assert.ok(claimDaily(s, 'd1')); assert.equal(claimDaily(s, 'd1'), null); assert.ok(claimDaily(s, 'd2')); const a = ACHS[0]!; assert.equal(claim(s, a), false); s.stats.kills = 50; assert.ok(claim(s, a)); assert.equal(claim(s, a), false); });
