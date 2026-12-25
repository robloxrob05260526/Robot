export type Slot = 'head' | 'core' | 'arms' | 'legs' | 'booster' | 'generator' | 'right' | 'left' | 'shoulder';
export type Series = 'vanguard' | 'azure' | 'bastion' | 'yaksha' | 'seraph';
export type DmgType = 'kin' | 'eng' | 'exp';
export type Rarity = 0 | 1 | 2 | 3;

export const SLOTS: { id: Slot; name: string; short: string }[] = [
  { id: 'head', name: '頭部', short: '頭' }, { id: 'core', name: '核心', short: '核' },
  { id: 'arms', name: '雙臂', short: '臂' }, { id: 'legs', name: '腿部', short: '腿' },
  { id: 'booster', name: '推進器', short: '推' }, { id: 'generator', name: '發電機', short: '電' },
  { id: 'right', name: '右手武器', short: '右' }, { id: 'left', name: '左手武器', short: '左' },
  { id: 'shoulder', name: '肩部武器', short: '肩' },
];
export const RARITY = [
  { name: 'R', color: '#9fb3c4', mul: 1 }, { name: 'SR', color: '#4fb4ff', mul: 1.12 },
  { name: 'SSR', color: '#ffb52e', mul: 1.26 }, { name: 'UR', color: '#ff4d5e', mul: 1.42 },
] as const;
export const DMG_NAME: Record<DmgType, string> = { kin: '實彈', eng: '能量', exp: '爆炸' };

export interface Stats {
  ap: number; defK: number; defE: number; defX: number; stability: number; weight: number;
  speed: number; load: number; boost: number; dash: number; dashEn: number; lift: number;
  enCap: number; enRegen: number; lock: number; lockSpd: number; aim: number;
}
export type StatKey = keyof Stats;
export const STAT_NAME: Record<StatKey, string> = {
  ap: '裝甲值 AP', defK: '實彈防禦', defE: '能量防禦', defX: '爆炸防禦', stability: '姿態穩定', weight: '重量',
  speed: '步行速度', load: '承重上限', boost: '推進速度', dash: '瞬衝推力', dashEn: '瞬衝耗能', lift: '上升推力',
  enCap: 'EN 容量', enRegen: 'EN 回充', lock: '鎖定距離', lockSpd: '鎖定速度', aim: '射擊穩定',
};
/** 數值越低越好的屬性 */
export const LOWER_BETTER: Partial<Record<StatKey, true>> = { weight: true, dashEn: true };

export type WeaponKind = 'gun' | 'shotgun' | 'beam' | 'rail' | 'cannon' | 'missile' | 'melee' | 'funnel' | 'shield';
export interface Weapon {
  kind: WeaponKind; type: DmgType;
  dmg: number; impact: number;      // 單發傷害／衝擊
  rate: number;                     // 每秒發射次數
  mag: number; reload: number;      // 彈匣、裝填秒數
  speed: number; range: number; spread: number;
  count: number;                    // 每次發射彈數
  splash: number; homing: number; en: number;
  color: number; sfx: string; recoil: number;
  charge?: number;                  // 蓄力秒數
  combo?: number;                   // 近戰連段數
  model: string;
}
export interface PartDef {
  id: string; slot: Slot; name: string; en: string; series: Series; rarity: Rarity;
  price: number; tier: number; desc: string; stats: Partial<Stats>; weapon?: Weapon;
}

const S = (p: PartDef) => p;
const W = (w: Partial<Weapon> & Pick<Weapon, 'kind' | 'type' | 'dmg' | 'model'>): Weapon => ({
  impact: 10, rate: 1, mag: 1, reload: 2, speed: 260, range: 220, spread: 0.008, count: 1, splash: 0, homing: 0, en: 0,
  color: 0xffc46b, sfx: 'rifle1', recoil: 0.3, ...w,
});

export const SERIES: Record<Series, { name: string; en: string; two: string; four: string }> = {
  vanguard: { name: '先鋒', en: 'VANGUARD', two: '裝填速度 +12%', four: '全武器傷害 +10%' },
  azure: { name: '蒼隼', en: 'AZURE', two: '移動速度 +8%', four: '瞬衝耗能 −30%' },
  bastion: { name: '玄武', en: 'BASTION', two: 'AP +12%', four: '受到傷害 −12%' },
  yaksha: { name: '夜叉', en: 'YAKSHA', two: '近戰傷害 +20%', four: '爆擊率 +12%，擊破回復 AP 5%' },
  seraph: { name: '熾天', en: 'SERAPH', two: 'EN 回充 +20%', four: '能量傷害 +18%，覺醒時間 +3 秒' },
};

export const PARTS: PartDef[] = [
  // ── 頭部 ─────────────────────────────────────
  S({ id: 'h_van', slot: 'head', name: '先鋒 VH-01', en: 'VANGUARD HEAD', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '軍方量產型頭部，感測器配置均衡。', stats: { ap: 620, defK: 22, defE: 20, defX: 20, stability: 60, weight: 9, lock: 170, lockSpd: 1 } }),
  S({ id: 'h_azu', slot: 'head', name: '蒼隼「鷹眼」', en: 'AZURE HAWKEYE', series: 'azure', rarity: 1, price: 9800, tier: 1, desc: '後掠天線陣列，鎖定距離與速度頂尖。', stats: { ap: 540, defK: 18, defE: 24, defX: 17, stability: 48, weight: 7, lock: 215, lockSpd: 1.45 } }),
  S({ id: 'h_bas', slot: 'head', name: '玄武「獨目」', en: 'BASTION MONOEYE', series: 'bastion', rarity: 1, price: 11500, tier: 1, desc: '埋入式裝甲頭盔，單眼感測器在重砲下依然運作。', stats: { ap: 980, defK: 34, defE: 27, defX: 34, stability: 110, weight: 15, lock: 160, lockSpd: 0.9 } }),
  S({ id: 'h_yak', slot: 'head', name: '夜叉「般若」', en: 'YAKSHA HANNYA', series: 'yaksha', rarity: 2, price: 26000, tier: 2, desc: '雙角與面甲為近戰導引裝置，威嚇只是附帶效果。', stats: { ap: 760, defK: 27, defE: 25, defX: 25, stability: 84, weight: 9, lock: 185, lockSpd: 1.3 } }),
  S({ id: 'h_ser', slot: 'head', name: '熾天「光環」', en: 'SERAPH HALO', series: 'seraph', rarity: 3, price: 68000, tier: 3, desc: '環形量子天線，傳說能聽見軌道環的低語。', stats: { ap: 900, defK: 30, defE: 38, defX: 29, stability: 92, weight: 10, lock: 240, lockSpd: 1.7 } }),
  // ── 核心 ─────────────────────────────────────
  S({ id: 'c_van', slot: 'core', name: '先鋒 VC-01', en: 'VANGUARD CORE', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '標準駕駛艙核心，容易維修。', stats: { ap: 3100, defK: 60, defE: 54, defX: 56, stability: 180, weight: 34 } }),
  S({ id: 'c_azu', slot: 'core', name: '蒼隼「流線」', en: 'AZURE STREAM', series: 'azure', rarity: 1, price: 15800, tier: 1, desc: '風洞塑形胸甲，為高速而生。', stats: { ap: 2700, defK: 50, defE: 62, defX: 48, stability: 150, weight: 25, boost: 3 } }),
  S({ id: 'c_bas', slot: 'core', name: '玄武「城壁」', en: 'BASTION RAMPART', series: 'bastion', rarity: 1, price: 18500, tier: 1, desc: '複合裝甲厚達一米二，足以正面承受艦砲。', stats: { ap: 4700, defK: 92, defE: 74, defX: 94, stability: 320, weight: 58 } }),
  S({ id: 'c_yak', slot: 'core', name: '夜叉「修羅」', en: 'YAKSHA ASURA', series: 'yaksha', rarity: 2, price: 39000, tier: 2, desc: '過載型爐心外露，攻擊性極強的突擊核心。', stats: { ap: 3500, defK: 70, defE: 66, defX: 64, stability: 230, weight: 31, boost: 2 } }),
  S({ id: 'c_ser', slot: 'core', name: '熾天「聖櫃」', en: 'SERAPH ARK', series: 'seraph', rarity: 3, price: 98000, tier: 3, desc: '封存零號協議原型機的核心，內部構造至今無人能解。', stats: { ap: 4200, defK: 82, defE: 104, defX: 78, stability: 270, weight: 36, enCap: 12 } }),
  // ── 雙臂 ─────────────────────────────────────
  S({ id: 'a_van', slot: 'arms', name: '先鋒 VA-01', en: 'VANGUARD ARMS', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '泛用機械臂，相容所有掛載武裝。', stats: { ap: 1500, defK: 30, defE: 28, defX: 28, stability: 90, weight: 17, aim: 1 } }),
  S({ id: 'a_azu', slot: 'arms', name: '蒼隼「翎羽」', en: 'AZURE PLUME', series: 'azure', rarity: 1, price: 12200, tier: 1, desc: '輕量伺服臂，射擊修正反應靈敏。', stats: { ap: 1250, defK: 25, defE: 32, defX: 24, stability: 70, weight: 12, aim: 1.35 } }),
  S({ id: 'a_bas', slot: 'arms', name: '玄武「盾肩」', en: 'BASTION AEGIS', series: 'bastion', rarity: 1, price: 14000, tier: 1, desc: '巨大肩甲吸收後座力，也吸收敵人的希望。', stats: { ap: 2300, defK: 48, defE: 38, defX: 48, stability: 170, weight: 29, aim: 1.2 } }),
  S({ id: 'a_yak', slot: 'arms', name: '夜叉「斷罪」', en: 'YAKSHA CONVICT', series: 'yaksha', rarity: 2, price: 31000, tier: 2, desc: '爪型前臂與高扭力關節，近戰揮擊更快更重。', stats: { ap: 1750, defK: 35, defE: 33, defX: 32, stability: 110, weight: 15, aim: 1.15 } }),
  S({ id: 'a_ser', slot: 'arms', name: '熾天「六翼」', en: 'SERAPH WINGS', series: 'seraph', rarity: 3, price: 79000, tier: 3, desc: '肩部展開式光翼能穩定所有射擊。', stats: { ap: 2050, defK: 42, defE: 54, defX: 40, stability: 135, weight: 18, aim: 1.6 } }),
  // ── 腿部 ─────────────────────────────────────
  S({ id: 'l_van', slot: 'legs', name: '先鋒 VL-01', en: 'VANGUARD LEGS', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '標準雙足，適應各種地形。', stats: { ap: 2500, defK: 46, defE: 42, defX: 44, stability: 200, weight: 31, speed: 17, load: 160 } }),
  S({ id: 'l_azu', slot: 'legs', name: '蒼隼「踏雲」', en: 'AZURE STRIDER', series: 'azure', rarity: 1, price: 14800, tier: 1, desc: '修長雙足搭載小腿推進器，機動性卓越。', stats: { ap: 2100, defK: 38, defE: 48, defX: 37, stability: 160, weight: 22, speed: 21, load: 142, boost: 4, lift: 3 } }),
  S({ id: 'l_bas', slot: 'legs', name: '玄武「磐石」', en: 'BASTION BEDROCK', series: 'bastion', rarity: 1, price: 17200, tier: 1, desc: '重型承載腿部，扛得起整座軍火庫。', stats: { ap: 3900, defK: 72, defE: 58, defX: 74, stability: 380, weight: 52, speed: 14, load: 270 } }),
  S({ id: 'l_yak', slot: 'legs', name: '夜叉「逆鱗」', en: 'YAKSHA TALON', series: 'yaksha', rarity: 2, price: 36000, tier: 2, desc: '逆關節獸型腿，跳躍力驚人。', stats: { ap: 2650, defK: 50, defE: 49, defX: 47, stability: 210, weight: 27, speed: 20, load: 168, lift: 8 } }),
  S({ id: 'l_ser', slot: 'legs', name: '熾天「無足」', en: 'SERAPH VAULT', series: 'seraph', rarity: 3, price: 90000, tier: 3, desc: '重力懸浮步足，幾乎不留下足跡。', stats: { ap: 3200, defK: 62, defE: 80, defX: 60, stability: 260, weight: 30, speed: 22, load: 205, boost: 4, lift: 5 } }),
  // ── 推進器 ───────────────────────────────────
  S({ id: 'b_van', slot: 'booster', name: '先鋒推進器', en: 'VB-THRUSTER', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '雙噴口標準推進器。', stats: { weight: 10, boost: 40, dash: 78, dashEn: 22, lift: 22 } }),
  S({ id: 'b_azu', slot: 'booster', name: '蒼隼「天翔」', en: 'AZURE SKYRUNNER', series: 'azure', rarity: 1, price: 16800, tier: 1, desc: '四向可變噴口，極速出眾。', stats: { weight: 9, boost: 49, dash: 88, dashEn: 21, lift: 25 } }),
  S({ id: 'b_bas', slot: 'booster', name: '玄武「重躍」', en: 'BASTION HEAVYLIFT', series: 'bastion', rarity: 1, price: 15200, tier: 1, desc: '為重裝機設計的大推力單元。', stats: { weight: 18, boost: 41, dash: 96, dashEn: 26, lift: 28 } }),
  S({ id: 'b_yak', slot: 'booster', name: '夜叉「縮地」', en: 'YAKSHA BLINK', series: 'yaksha', rarity: 2, price: 34000, tier: 2, desc: '爆發式瞬衝，一瞬欺近。', stats: { weight: 10, boost: 46, dash: 116, dashEn: 20, lift: 24 } }),
  S({ id: 'b_ser', slot: 'booster', name: '熾天「光翼」', en: 'SERAPH PINION', series: 'seraph', rarity: 3, price: 86000, tier: 3, desc: '粒子光翼推進，翱翔時灑落光羽。', stats: { weight: 11, boost: 53, dash: 108, dashEn: 17, lift: 32 } }),
  // ── 發電機 ───────────────────────────────────
  S({ id: 'g_van', slot: 'generator', name: '先鋒核融合爐', en: 'VG-FUSION', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '穩定可靠的標準爐心。', stats: { weight: 12, enCap: 100, enRegen: 26 } }),
  S({ id: 'g_azu', slot: 'generator', name: '蒼隼脈衝爐', en: 'AZURE PULSE', series: 'azure', rarity: 1, price: 13800, tier: 1, desc: '容量偏小，但回充極快。', stats: { weight: 9, enCap: 96, enRegen: 37 } }),
  S({ id: 'g_bas', slot: 'generator', name: '玄武雙聯爐', en: 'BASTION TWIN', series: 'bastion', rarity: 1, price: 15500, tier: 1, desc: '雙爐並聯，容量巨大。', stats: { weight: 22, enCap: 160, enRegen: 29 } }),
  S({ id: 'g_yak', slot: 'generator', name: '夜叉過載爐', en: 'YAKSHA OVERLOAD', series: 'yaksha', rarity: 2, price: 33000, tier: 2, desc: '移除安全限制器的危險爐心。', stats: { weight: 12, enCap: 128, enRegen: 41 } }),
  S({ id: 'g_ser', slot: 'generator', name: '熾天零點爐', en: 'SERAPH ZERO-POINT', series: 'seraph', rarity: 3, price: 88000, tier: 3, desc: '從真空中汲取能量的禁忌技術。', stats: { weight: 14, enCap: 165, enRegen: 50 } }),
  // ── 右手武器 ─────────────────────────────────
  S({ id: 'r_rifle', slot: 'right', name: 'AR-7 突擊步槍', en: 'ASSAULT RIFLE', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '射速、威力、射程均衡的制式步槍。', stats: { weight: 12 }, weapon: W({ kind: 'gun', type: 'kin', dmg: 105, impact: 9, rate: 7, mag: 36, reload: 1.7, speed: 330, spread: 0.007, recoil: 0.25, model: 'rifle' }) }),
  S({ id: 'r_gat', slot: 'right', name: '「暴雨」加特林', en: 'TEMPEST GATLING', series: 'bastion', rarity: 1, price: 17500, tier: 1, desc: '六管旋轉機砲，以彈幕淹沒敵人。', stats: { weight: 26 }, weapon: W({ kind: 'gun', type: 'kin', dmg: 62, impact: 6.5, rate: 17, mag: 130, reload: 3, speed: 310, spread: 0.02, sfx: 'rifle2', recoil: 0.14, model: 'gatling' }) }),
  S({ id: 'r_shot', slot: 'right', name: '「碎牙」霰彈砲', en: 'FANGBREAKER', series: 'yaksha', rarity: 1, price: 16000, tier: 1, desc: '近距離一擊轟碎姿態。', stats: { weight: 16 }, weapon: W({ kind: 'shotgun', type: 'kin', dmg: 88, impact: 14, rate: 1.5, mag: 7, reload: 2.1, speed: 270, range: 95, spread: 0.055, count: 11, sfx: 'shotgun', recoil: 0.9, model: 'shotgun' }) }),
  S({ id: 'r_beam', slot: 'right', name: '「蒼穹」光束步槍', en: 'FIRMAMENT BEAM', series: 'azure', rarity: 1, price: 19800, tier: 1, desc: '貫穿力強的精準光束，消耗少量 EN。', stats: { weight: 13 }, weapon: W({ kind: 'beam', type: 'eng', dmg: 390, impact: 26, rate: 2.4, mag: 12, reload: 1.9, speed: 560, range: 280, spread: 0.002, en: 3, color: 0x59c8ff, sfx: 'beam1', recoil: 0.5, model: 'beamrifle' }) }),
  S({ id: 'r_smg', slot: 'right', name: '「蜂鳥」雷射衝鋒槍', en: 'HUMMINGBIRD', series: 'azure', rarity: 1, price: 15200, tier: 1, desc: '高速能量彈，邊衝刺邊掃射的好夥伴。', stats: { weight: 8 }, weapon: W({ kind: 'gun', type: 'eng', dmg: 78, impact: 6, rate: 12, mag: 48, reload: 1.4, speed: 380, range: 150, spread: 0.014, color: 0x6affd8, sfx: 'laser1', recoil: 0.15, model: 'smg' }) }),
  S({ id: 'r_baz', slot: 'right', name: '「雷鳴」重砲', en: 'THUNDERCLAP', series: 'bastion', rarity: 2, price: 38000, tier: 2, desc: '大口徑榴彈，爆風可波及群體。', stats: { weight: 28 }, weapon: W({ kind: 'cannon', type: 'exp', dmg: 1650, impact: 160, rate: 0.75, mag: 4, reload: 3, speed: 170, splash: 11, spread: 0.004, color: 0xff8a3c, sfx: 'cannon', recoil: 1.5, model: 'bazooka' }) }),
  S({ id: 'r_rail', slot: 'right', name: '「天穿」磁軌砲', en: 'SKYPIERCER', series: 'vanguard', rarity: 2, price: 44000, tier: 2, desc: '蓄力後瞬間貫穿戰場，命中即見血。', stats: { weight: 24 }, weapon: W({ kind: 'rail', type: 'kin', dmg: 2900, impact: 190, rate: 0.8, mag: 3, reload: 2.8, range: 400, spread: 0, charge: 0.65, en: 10, color: 0xb9a4ff, sfx: 'rail', recoil: 1.8, model: 'railgun' }) }),
  S({ id: 'r_plasma', slot: 'right', name: '「審判」聖光砲', en: 'JUDGEMENT', series: 'seraph', rarity: 3, price: 105000, tier: 3, desc: '電漿光球著彈後引發能量崩塌。', stats: { weight: 20 }, weapon: W({ kind: 'cannon', type: 'eng', dmg: 1250, impact: 95, rate: 1.7, mag: 9, reload: 2.2, speed: 230, splash: 8, spread: 0.003, en: 5, color: 0xffe27a, sfx: 'beam1', recoil: 0.9, model: 'plasma' }) }),
  // ── 左手武器 ─────────────────────────────────
  S({ id: 'w_blade', slot: 'left', name: 'LB-3 光束刀', en: 'LASER BLADE', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '基本配備的能量刀，三連斬。', stats: { weight: 6 }, weapon: W({ kind: 'melee', type: 'eng', dmg: 1050, impact: 75, rate: 2.6, mag: 3, reload: 2.4, range: 13, combo: 3, color: 0x58ffb0, sfx: 'slash1', model: 'blade' }) }),
  S({ id: 'w_katana', slot: 'left', name: '「鬼哭」斬艦刀', en: 'ONIGIRI', series: 'yaksha', rarity: 2, price: 42000, tier: 2, desc: '高周波實體巨刃，四連段收尾附帶劍氣。', stats: { weight: 16 }, weapon: W({ kind: 'melee', type: 'kin', dmg: 1500, impact: 105, rate: 2.4, mag: 4, reload: 2.6, range: 17, combo: 4, color: 0xff3d4f, sfx: 'slash2', model: 'katana' }) }),
  S({ id: 'w_pile', slot: 'left', name: '「破城」打樁機', en: 'PILE BUNKER', series: 'bastion', rarity: 2, price: 40000, tier: 2, desc: '一擊必殺的浪漫。對失衡目標傷害倍增。', stats: { weight: 20 }, weapon: W({ kind: 'melee', type: 'exp', dmg: 5200, impact: 260, rate: 1.2, mag: 1, reload: 4, range: 12, combo: 1, color: 0xffa040, sfx: 'cannon', model: 'pile' }) }),
  S({ id: 'w_shield', slot: 'left', name: '「守護」光盾', en: 'AEGIS SHIELD', series: 'bastion', rarity: 1, price: 14500, tier: 1, desc: '按住展開能量盾，減傷 80%，展開瞬間可精準格擋。', stats: { weight: 13, defK: 10, defE: 10, defX: 10 }, weapon: W({ kind: 'shield', type: 'eng', dmg: 0, model: 'shield', color: 0x58b8ff, sfx: 'shield', en: 9 }) }),
  S({ id: 'w_smg', slot: 'left', name: '「雙子」副機槍', en: 'GEMINI SMG', series: 'azure', rarity: 1, price: 13800, tier: 1, desc: '左手衝鋒槍，與右手武器形成雙持火網。', stats: { weight: 9 }, weapon: W({ kind: 'gun', type: 'kin', dmg: 66, impact: 6.5, rate: 11, mag: 44, reload: 1.6, speed: 300, range: 150, spread: 0.016, sfx: 'rifle2', recoil: 0.15, model: 'smg' }) }),
  S({ id: 'w_seraph', slot: 'left', name: '「晨星」聖劍', en: 'MORNINGSTAR', series: 'seraph', rarity: 3, price: 112000, tier: 3, desc: '每次揮斬都會釋放遠距光刃。', stats: { weight: 12 }, weapon: W({ kind: 'melee', type: 'eng', dmg: 1850, impact: 110, rate: 2.7, mag: 5, reload: 2.3, range: 17, combo: 5, color: 0xffe27a, sfx: 'slash1', model: 'greatsword' }) }),
  // ── 肩部武器 ─────────────────────────────────
  S({ id: 's_missile', slot: 'shoulder', name: 'MP-6 飛彈莢艙', en: 'MISSILE POD', series: 'vanguard', rarity: 0, price: 0, tier: 0, desc: '六連裝追蹤飛彈。', stats: { weight: 14 }, weapon: W({ kind: 'missile', type: 'exp', dmg: 260, impact: 26, mag: 1, reload: 6, speed: 90, count: 6, splash: 5, homing: 2.6, sfx: 'missile', color: 0xffa050, model: 'pod' }) }),
  S({ id: 's_swarm', slot: 'shoulder', name: '「群狼」垂直飛彈', en: 'WOLFPACK VLS', series: 'bastion', rarity: 1, price: 21000, tier: 1, desc: '十六枚飛彈自天而降，迫使敵人移動。', stats: { weight: 26 }, weapon: W({ kind: 'missile', type: 'exp', dmg: 210, impact: 20, mag: 1, reload: 9.5, speed: 80, count: 16, splash: 6, homing: 2.2, sfx: 'missile', color: 0xff7a3c, model: 'vls' }) }),
  S({ id: 's_cannon', slot: 'shoulder', name: '「雙嶽」肩砲', en: 'TWIN PEAKS', series: 'bastion', rarity: 1, price: 22500, tier: 1, desc: '雙聯裝榴彈砲，衝擊力巨大。', stats: { weight: 30 }, weapon: W({ kind: 'cannon', type: 'exp', dmg: 1150, impact: 130, mag: 1, reload: 5.5, speed: 210, count: 2, splash: 9, spread: 0.01, sfx: 'cannon', recoil: 1.6, color: 0xff8a3c, model: 'twincannon' }) }),
  S({ id: 's_funnel', slot: 'shoulder', name: '「流螢」浮游砲', en: 'FIREFLY BITS', series: 'azure', rarity: 2, price: 46000, tier: 2, desc: '四具浮游砲自主環繞並攻擊鎖定目標 8 秒。', stats: { weight: 15 }, weapon: W({ kind: 'funnel', type: 'eng', dmg: 150, impact: 11, rate: 2.6, mag: 1, reload: 14, range: 140, count: 4, sfx: 'funnel', color: 0x6ad4ff, model: 'funnel' }) }),
  S({ id: 's_laser', slot: 'shoulder', name: '「日冕」聚束砲', en: 'CORONA LANCE', series: 'seraph', rarity: 3, price: 118000, tier: 3, desc: '蓄力後釋放粗大的貫穿光束，足以熔穿艦體。', stats: { weight: 27 }, weapon: W({ kind: 'rail', type: 'eng', dmg: 5200, impact: 230, mag: 1, reload: 9, range: 400, spread: 0, charge: 0.8, en: 18, sfx: 'beam1', recoil: 1.8, color: 0xffd35c, model: 'laser' }) }),
];
export const PART: Record<string, PartDef> = Object.fromEntries(PARTS.map((p) => [p.id, p]));

// ── 隨機詞條 ─────────────────────────────────
export type AffixKey = 'ap' | 'dmg' | 'rate' | 'reload' | 'crit' | 'critDmg' | 'def' | 'speed' | 'regen' | 'melee' | 'impact' | 'od';
export const AFFIX: Record<AffixKey, { name: string; min: number; max: number }> = {
  ap: { name: 'AP', min: 3, max: 8 }, dmg: { name: '武器傷害', min: 3, max: 8 }, rate: { name: '射速', min: 2, max: 6 },
  reload: { name: '裝填速度', min: 4, max: 10 }, crit: { name: '爆擊率', min: 2, max: 6 }, critDmg: { name: '爆擊傷害', min: 6, max: 16 },
  def: { name: '全防禦', min: 3, max: 8 }, speed: { name: '移動速度', min: 2, max: 5 }, regen: { name: 'EN 回充', min: 4, max: 10 },
  melee: { name: '近戰傷害', min: 5, max: 12 }, impact: { name: '衝擊力', min: 4, max: 12 }, od: { name: '覺醒充能', min: 5, max: 14 },
};
export interface Item { uid: number; id: string; lv: number; rar: Rarity; aff: [AffixKey, number][]; lock?: boolean; isNew?: boolean }
export const MAX_LV = 10;

// ── 塗裝 ─────────────────────────────────────
export interface Paint { pri: number; sec: number; acc: number; glow: number }
export const PAINTS: { id: string; name: string; paint: Paint }[] = [
  { id: 'zero', name: '零號白', paint: { pri: 0xd8dde2, sec: 0x2b3f63, acc: 0xd8342b, glow: 0x4fe3ff } },
  { id: 'azure', name: '蒼藍', paint: { pri: 0x2c62b8, sec: 0xe4e8ec, acc: 0xf0b429, glow: 0x7dffea } },
  { id: 'crimson', name: '緋紅', paint: { pri: 0xb3202a, sec: 0x25262c, acc: 0xe8dcc0, glow: 0xffc04a } },
  { id: 'onyx', name: '玄鐵', paint: { pri: 0x2a2d33, sec: 0x4b4f57, acc: 0xc8963c, glow: 0xff5a3c } },
  { id: 'jade', name: '翠林', paint: { pri: 0x4a5d3f, sec: 0x2b2f2a, acc: 0xd9a441, glow: 0x9dff6a } },
  { id: 'violet', name: '紫電', paint: { pri: 0x4b3a8c, sec: 0x1f1d2b, acc: 0x5ee0c0, glow: 0xc78bff } },
  { id: 'sand', name: '沙漠', paint: { pri: 0xb79a6b, sec: 0x5b4a35, acc: 0x9b2f1f, glow: 0xffd36a } },
  { id: 'gold', name: '黃金', paint: { pri: 0xd9a83a, sec: 0xf0ebe0, acc: 0x7a1b2a, glow: 0xfff0b0 } },
];
