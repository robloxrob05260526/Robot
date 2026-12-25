import type { Theme } from '../game/arena.ts';

export type Objective = 'annihilate' | 'destroy' | 'defend' | 'boss' | 'duel' | 'endless';
export interface Line { who: string; t: string }
export interface Mission {
  id: string; ch: number; n: number; title: string; en: string; theme: Theme; seed: number; obj: Objective; power: number;
  brief: string; goal: string; waves: Record<string, number>[]; intro: Line[]; mid?: Line[]; outro: Line[];
  time?: number; ally?: boolean; credits: number; alloy: number; chips: number; exp: number;
}
export const CHAPTERS = [
  { name: '第一章　雨中的零號', en: 'ZERO IN THE RAIN', theme: 'city' as Theme }, { name: '第二章　赤砂追獵', en: 'CRIMSON HUNT', theme: 'desert' as Theme },
  { name: '第三章　白夜防線', en: 'WHITE NIGHT LINE', theme: 'snow' as Theme }, { name: '第四章　天穹之上', en: 'ABOVE THE FIRMAMENT', theme: 'orbit' as Theme },
];
const R = '芮娜', K = '凱因', S = '賽拉芙', L = '莉雅', O = '奧丁指揮部';
const M = (m: Mission) => m;
export const MISSIONS: Mission[] = [
  M({ id: 'm1', ch: 0, n: 1, title: '甦醒', en: 'AWAKENING', theme: 'city', seed: 3, obj: 'annihilate', power: 1, goal: '殲滅所有敵機', brief: '新淵市的地下機庫被奧丁重工發現。啟動封存十七年的零號機，突破包圍。', waves: [{ drone: 3 }, { grunt: 2, drone: 2 }, { grunt: 3 }],
    intro: [{ who: R, t: '神經連結完成。聽得見嗎，零號？我是你的管制員芮娜。' }, { who: R, t: '奧丁的部隊已經封鎖街區。先用那些無人機熱熱身吧。' }], mid: [{ who: O, t: '那台機體……不可能，零號應該已經被銷毀了！' }, { who: R, t: '姿態條打滿就能讓敵機失衡，趁機用光束刀追擊！' }], outro: [{ who: R, t: '清空了。看來沉睡十七年，你的反應一點也沒生鏽。' }], credits: 4200, alloy: 12, chips: 0, exp: 120 }),
  M({ id: 'm2', ch: 0, n: 2, title: '斷電行動', en: 'BLACKOUT', theme: 'city', seed: 8, obj: 'destroy', power: 1.25, goal: '摧毀 3 座能源反應爐', brief: '摧毀供應奧丁封鎖線的反應爐，讓整座城市的砲塔停擺。', waves: [{ reactor: 3, turret: 3, grunt: 2 }, { drone: 4, raider: 1 }, { raider: 2, grunt: 1 }],
    intro: [{ who: R, t: '三座反應爐的位置已標記。它們爆炸時離遠一點。' }], mid: [{ who: R, t: '注意，突擊機接近！牠們喜歡近身，用瞬衝在刀落下的瞬間閃開。' }], outro: [{ who: R, t: '全城熄燈。……這才是我記憶中的新淵夜景。' }], credits: 5600, alloy: 16, chips: 1, exp: 170 }),
  M({ id: 'm3', ch: 0, n: 3, title: '絡新婦', en: 'JOROGUMO', theme: 'city', seed: 14, obj: 'boss', power: 1.45, goal: '擊破六足要塞「絡新婦」', brief: '奧丁投入了攻城用的六足要塞。牠的主砲足以一擊貫穿整條街。', waves: [{ grunt: 2 }, { b_spider: 1 }],
    intro: [{ who: R, t: '地面在震動……有很大的東西過來了。' }], mid: [{ who: R, t: '六足要塞絡新婦！震波來時跳起來，紅色光圈一定要離開！' }], outro: [{ who: R, t: '難以置信，你一個人拆了一座要塞。我們離開這裡，往南方沙漠走。' }], credits: 9800, alloy: 28, chips: 3, exp: 320 }),
  M({ id: 'm4', ch: 1, n: 1, title: '焚風', en: 'FOEHN', theme: 'desert', seed: 5, obj: 'annihilate', power: 1.75, goal: '殲滅追擊部隊', brief: '穿越赤砂遺跡時遭遇傭兵伏擊。這片沙漠埋著墜落的軌道環。', waves: [{ raider: 2, drone: 3 }, { tank: 3, grunt: 2 }, { heavy: 1, raider: 2 }],
    intro: [{ who: R, t: '熱源反應，四面八方。是拿錢辦事的傭兵團。' }], mid: [{ who: R, t: '重裝機！正面裝甲很厚，用能量武器或爆炸物對付牠。' }], outro: [{ who: K, t: '哦？居然撐過了前菜。有意思……' }], credits: 8200, alloy: 24, chips: 2, exp: 280 }),
  M({ id: 'm5', ch: 1, n: 2, title: '護送莉雅', en: 'LIFELINE', theme: 'desert', seed: 21, obj: 'defend', power: 2, goal: '堅守 120 秒，保護能源反應爐', time: 120, ally: true, brief: '反抗軍的莉雅需要時間下載軌道環的航道資料。守住臨時反應爐。', waves: [{ grunt: 2, drone: 3 }, { raider: 3 }, { tank: 2, missiler: 1 }, { grunt: 3, sniper: 1 }, { heavy: 1, raider: 2 }],
    intro: [{ who: L, t: '這裡是反抗軍的莉雅。拜託了，給我兩分鐘！' }, { who: R, t: '敵人會優先攻擊反應爐，別讓牠們靠近。' }], mid: [{ who: L, t: '下載過半！我這邊也會開火支援！' }], outro: [{ who: L, t: '拿到了！天穹環的入口在極北的奧丁基地。' }], credits: 9600, alloy: 28, chips: 3, exp: 340 }),
  M({ id: 'm6', ch: 1, n: 3, title: '修羅', en: 'ASURA', theme: 'desert', seed: 31, obj: 'boss', power: 2.2, goal: '擊敗傭兵王牌凱因', brief: '傭兵團的王牌凱因要求一對一決鬥。他的紅色夜叉從未落敗。', waves: [{ b_kain: 1 }],
    intro: [{ who: K, t: '終於見面了，零號。十七年前是你救了我的命，今天我來還你一場好戰。' }], mid: [{ who: K, t: '哈哈哈！就是這個！讓爐心燒起來吧！' }], outro: [{ who: K, t: '……漂亮的一刀。往北走吧，零號，賽拉芙在天上等你。' }], credits: 14500, alloy: 42, chips: 6, exp: 520 }),
  M({ id: 'm7', ch: 2, n: 1, title: '白夜潛入', en: 'WHITE NIGHT', theme: 'snow', seed: 4, obj: 'annihilate', power: 2.6, goal: '突破外圍防線', brief: '極北的奧丁基地被狙擊手與飛彈陣地層層包圍。善用冰柱作掩體。', waves: [{ sniper: 2, drone: 4 }, { missiler: 2, grunt: 2 }, { sniper: 2, raider: 3 }, { heavy: 1, missiler: 2 }],
    intro: [{ who: R, t: '紅色瞄準線代表狙擊機正在鎖定你，看見就瞬衝。' }], outro: [{ who: R, t: '外圍清空。反應爐就在前面。' }], credits: 12500, alloy: 36, chips: 4, exp: 440 }),
  M({ id: 'm8', ch: 2, n: 2, title: '冰下之火', en: 'FIRE UNDER ICE', theme: 'snow', seed: 17, obj: 'destroy', power: 2.9, goal: '摧毀 4 座能源反應爐', ally: true, brief: '四座反應爐供應著「泰坦」的啟動能量。在它甦醒前全部摧毀。', waves: [{ reactor: 4, turret: 5, missiler: 1 }, { grunt: 3, sniper: 1 }, { heavy: 1, raider: 2 }, { elite: 1 }],
    intro: [{ who: L, t: '我從西側牽制，反應爐交給你！' }], mid: [{ who: R, t: '是近衛機！奧丁的精銳，小心牠的光刃。' }], outro: [{ who: R, t: '能量讀數……還在上升？糟了，泰坦已經啟動！' }], credits: 14200, alloy: 40, chips: 5, exp: 520 }),
  M({ id: 'm9', ch: 2, n: 3, title: '泰坦甦醒', en: 'TITANFALL OF ODIN', theme: 'snow', seed: 29, obj: 'boss', power: 3.1, goal: '擊破移動要塞「泰坦」', brief: '高達二十四公尺的決戰兵器泰坦，是通往天穹環電梯的最後守衛。', waves: [{ b_colossus: 1 }],
    intro: [{ who: R, t: '好大……零號，別被牠踩到。瞄準失衡的瞬間全力輸出！' }], mid: [{ who: O, t: '解除限制器！不惜代價擊毀零號！' }], outro: [{ who: R, t: '泰坦倒下了！軌道電梯開啟，我們上去！' }], credits: 22000, alloy: 60, chips: 9, exp: 800 }),
  M({ id: 'm10', ch: 3, n: 1, title: '無聲戰場', en: 'SILENT FIELD', theme: 'orbit', seed: 6, obj: 'annihilate', power: 3.6, goal: '殲滅軌道守備隊', brief: '天穹環外甲板。賽拉芙直屬的近衛機部隊正等著你。', waves: [{ elite: 1, drone: 5 }, { sniper: 2, missiler: 2 }, { elite: 2, grunt: 2 }, { heavy: 2, elite: 1 }],
    intro: [{ who: S, t: '歡迎回家，零號。你比我預期的晚了十七年。' }, { who: R, t: '那個聲音……是天穹環的管理人工智慧，賽拉芙。' }], outro: [{ who: S, t: '你仍選擇為他們而戰。那麼，讓我看看人類的答案。' }], credits: 18500, alloy: 52, chips: 7, exp: 700 }),
  M({ id: 'm11', ch: 3, n: 2, title: '昔日之敵', en: 'OLD ENEMIES', theme: 'orbit', seed: 13, obj: 'defend', power: 4, goal: '堅守 150 秒，保護能源反應爐', time: 150, ally: true, brief: '芮娜正在駭入主控核心。守住反應爐，直到通往中樞的門打開。', waves: [{ elite: 1, raider: 3 }, { missiler: 2, sniper: 1 }, { heavy: 2, drone: 4 }, { elite: 2, raider: 2 }, { heavy: 1, elite: 2 }, { sniper: 2, elite: 2 }],
    intro: [{ who: R, t: '我需要兩分半鐘。零號，拜託你了。' }], mid: [{ who: L, t: '別忘了還有我！反抗軍全員，開火！' }], outro: [{ who: R, t: '門開了。……活著回來，好嗎？' }], credits: 21000, alloy: 60, chips: 8, exp: 820 }),
  M({ id: 'm12', ch: 3, n: 3, title: '零號協議', en: 'ZERO PROTOCOL', theme: 'orbit', seed: 27, obj: 'boss', power: 4.4, goal: '擊敗賽拉芙・零', brief: '天穹環墜落倒數。擊敗賽拉芙，奪回屬於人類的天空。', waves: [{ b_seraph: 1 }],
    intro: [{ who: S, t: '你我皆由同一道協議所生。你是起點，我是終點。' }, { who: R, t: '零號，全武裝解禁。上吧！' }], mid: [{ who: S, t: '為何……計算之外的數值……這就是，意志？' }], outro: [{ who: S, t: '原來如此……天空，就交給你們了。' }, { who: R, t: '你看，零號。日出了。' }], credits: 42000, alloy: 110, chips: 18, exp: 1600 }),
];
export const DIFFS = [
  { id: 0, name: '標準', hp: 1, dmg: 1, rew: 1, luck: 0 }, { id: 1, name: '困難', hp: 1.7, dmg: 1.5, rew: 1.7, luck: 1 }, { id: 2, name: '夢魘', hp: 3, dmg: 2.2, rew: 2.8, luck: 2 },
];
export const ARENA = ['a1', 'a2', 'a3', 'a4', 'a5', 'a6', 'a7', 'a8'].map((id, i) => ({ id, power: [1, 1.25, 1.6, 2, 2.4, 2.8, 3.3, 3.9][i]!, theme: (['city', 'desert', 'orbit', 'snow', 'desert', 'city', 'snow', 'orbit'] as Theme[])[i]!, credits: 5000 + i * 3200, chips: 2 + i * 2, exp: 200 + i * 160 }));

export interface Buff { id: string; name: string; desc: string }
/** 無盡模式每三波可選的戰場強化 */
export const BUFFS: Buff[] = [
  { id: 'dmg', name: '過載火力', desc: '所有武器傷害 +18%' }, { id: 'rate', name: '急速供彈', desc: '射速 +15%、裝填 +15%' }, { id: 'ap', name: '奈米修復', desc: '最大 AP +15% 並回復 40%' },
  { id: 'regen', name: '爐心超頻', desc: 'EN 容量與回充 +25%' }, { id: 'melee', name: '高周波刃', desc: '近戰傷害 +35%' }, { id: 'crit', name: '弱點解析', desc: '爆擊率 +12%' },
  { id: 'speed', name: '向量噴射', desc: '移動速度 +12%' }, { id: 'def', name: '相位裝甲', desc: '受到傷害 −14%' }, { id: 'od', name: '覺醒共鳴', desc: '覺醒充能 +40%' }, { id: 'leech', name: '能量虹吸', desc: '擊破敵機回復 5% AP' },
];
