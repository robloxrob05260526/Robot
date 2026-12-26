import assert from 'node:assert/strict';
import test from 'node:test';
import { decode, encode, newSave, sanitize } from '../src/core/save.ts';
import { FRAMES, SK_MAX, SK_SLOTS, SKILLS, skCd, skPower } from '../src/data/skills.ts';
import { battleSkills, draw, drawCost, equipSkill, frameOf, loadOf, PITY_SR, PITY_UR, RATE, REFUND, roll, TICKET_PRICE, unequipSkill } from '../src/meta/gacha.ts';

/** 固定種子的亂數，讓機率測試可重現 */
const rng = (a: number) => () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };

test('機率合計 100%，每個稀有度都有技能，耗電不超過最小電能槽', () => { assert.equal(RATE[0] + RATE[1] + RATE[2] + RATE[3], 100); for (const r of [0, 1, 2, 3]) assert.ok(SKILLS.some((d) => d.rar === r)); for (const d of SKILLS) assert.ok(d.cost > 0 && d.cost <= 96, d.id); assert.equal(new Set(SKILLS.map((d) => d.id)).size, SKILLS.length); });
test('大量抽取時實際比例不低於公告機率（保底只會更高）', () => { const s = newSave(), r = rng(7), n = [0, 0, 0, 0], N = 60000; for (let i = 0; i < N; i++) n[roll(s, r).rar]!++; const pc = n.map((x) => (x / N) * 100); assert.ok(pc[3]! > 2.4 && pc[3]! < 5, `UR ${pc[3]}`); assert.ok(pc[2]! > 9.5 && pc[2]! < 11.5, `SSR ${pc[2]}`); assert.ok(pc[1]! > 31 && pc[1]! < 36, `SR ${pc[1]}`); });
test('保底：手氣最差時每 10 抽必有 SR，第 50 抽必為 UR', () => { const s = newSave(), p = Array.from({ length: PITY_UR }, () => roll(s, () => 0.999)); for (let i = 0; i < PITY_UR; i += PITY_SR) assert.ok(p.slice(i, i + PITY_SR).some((x) => x.rar >= 1)); assert.equal(p.at(-1)!.rar, 3); assert.ok(p.slice(0, -1).every((x) => x.rar < 3)); assert.equal(s.sk.ur, 0); });
test('抽獎先扣抽獎券，不足以資金補，資金不夠時不扣任何東西', () => { const s = newSave(); s.sk.tix = 4; s.credits = TICKET_PRICE * 6; assert.deepEqual(drawCost(s, 10), { tix: 4, credits: TICKET_PRICE * 6 }); assert.equal(draw(s, 10)!.length, 10); assert.equal(s.sk.tix, 0); assert.equal(s.credits, 0); s.sk.tix = 3; assert.equal(draw(s, 10), null); assert.equal(s.sk.tix, 3); });
test('重複抽到會升級，滿級後改發晶片', () => { const s = newSave(); s.sk.own = {}; for (const d of SKILLS) s.sk.own[d.id] = SK_MAX; const c = s.chips, p = roll(s, () => 0.999); assert.equal(p.lv, SK_MAX); assert.equal(p.chips, REFUND[p.rar]); assert.equal(s.chips, c + p.chips); s.sk.own[p.id] = 2; const q = roll(s, () => 0.999); if (q.id === p.id) assert.equal(q.lv, 3); assert.ok(skPower(SKILLS[0]!, 5) > skPower(SKILLS[0]!, 1) && skCd(SKILLS[0]!, 5) < skCd(SKILLS[0]!, 1)); });
test('每台機型各自最多 3 格，互不影響；同技能不重複裝，會換格', () => {
  const s = newSave(), ids = SKILLS.slice(0, 4).map((d) => d.id), [A, B] = FRAMES as [typeof FRAMES[number], typeof FRAMES[number]]; for (const i of ids) s.sk.own[i] = 1; for (const f of FRAMES) for (let i = 0; i < SK_SLOTS; i++) unequipSkill(s, f, i);
  for (let i = 0; i < 3; i++) assert.ok(equipSkill(s, A, i, ids[i]!)); assert.equal(equipSkill(s, A, 3, ids[3]!), false); assert.equal(s.sk.load[A].length, SK_SLOTS); assert.ok(s.sk.load[B].every((x) => x === null));
  equipSkill(s, A, 0, ids[2]!); assert.deepEqual(s.sk.load[A], [ids[2], ids[1], ids[0]]); assert.equal(equipSkill(s, A, 0, SKILLS[9]!.id), !!s.sk.own[SKILLS[9]!.id]);
  loadOf(s, frameOf(s))[1] = null; assert.equal(battleSkills(s).length, SK_SLOTS); assert.equal(battleSkills(s)[1], null);
});
test('舊存檔補發 10 張抽獎券；竄改的技能資料會被修正', () => {
  const o = JSON.parse(JSON.stringify(newSave())); delete o.sk; assert.equal(sanitize(o)!.sk.tix, 10);
  const id = SKILLS[0]!.id, f = FRAMES[0]!, b = sanitize({ ...newSave(), sk: { own: { [id]: 99, fake: 3 }, load: { [f]: [id, id, 'fake', id, id] }, tix: -9, sr: 1e9, ur: 'x', n: null } })!; assert.ok(b.sk.own[id]! <= SK_MAX); assert.ok(!('fake' in b.sk.own)); assert.equal(b.sk.load[f].length, SK_SLOTS); assert.equal(b.sk.load[f].filter((x) => x === id).length, 1); assert.ok(b.sk.tix >= 0 && b.sk.ur >= 0);
  const s = newSave(); s.sk.own[id] = 3; s.sk.tix = 7; const d = decode(encode(s))!; assert.equal(d.sk.own[id], 3); assert.equal(d.sk.tix, 7);
});
