import type { Rarity, Series } from './parts.ts';

export type SkillId = 'salvo' | 'napalm' | 'quake' | 'repair' | 'storm' | 'rail' | 'emp' | 'shield' | 'blink' | 'air' | 'tempest' | 'vortex' | 'orbital' | 'nuke' | 'blades' | 'chrono';
export interface SkillDef {
  id: SkillId; name: string; short: string; en: string; rar: Rarity; kind: '攻擊' | '防禦' | '支援' | '控制';
  cost: number; cd: number;     // 消耗電能、冷卻秒數
  k: number;                    // 威力係數：攻擊為戰力倍率，維修為 AP 比例，時間凝滯為秒數
  desc: string; stat: string;   // stat 為詳細頁顯示的威力名稱
}
const S = (d: SkillDef) => d;
/** 技能池。消耗不可超過最小發電機容量（96），否則該機型會永遠放不出來 */
export const SKILLS: SkillDef[] = [
  S({ id: 'salvo', name: '蜂群飛彈', short: '蜂群', en: 'SWARM SALVO', rar: 0, kind: '攻擊', cost: 40, cd: 11, k: 1.5, stat: '總威力', desc: '雙肩齊射 18 枚追蹤飛彈，自動分配給視野內的敵機。' }),
  S({ id: 'napalm', name: '燒夷火牆', short: '火牆', en: 'NAPALM WALL', rar: 0, kind: '攻擊', cost: 45, cd: 14, k: 1.4, stat: '總威力', desc: '向前方鋪開一道 60 公尺的火牆，持續灼燒 5 秒。' }),
  S({ id: 'quake', name: '震地重擊', short: '震地', en: 'GROUND BREAKER', rar: 0, kind: '攻擊', cost: 40, cd: 10, k: 1, stat: '威力', desc: '躍起後重砸地面，裂地衝擊波震飛周圍的敵機。' }),
  S({ id: 'repair', name: '緊急維修', short: '維修', en: 'FIELD REPAIR', rar: 0, kind: '支援', cost: 60, cd: 26, k: 0.22, stat: '回復 AP', desc: '放出四架維修機現場焊補，3 秒內持續回復 AP。' }),
  S({ id: 'storm', name: '鋼雨彈幕', short: '鋼雨', en: 'STEEL RAIN', rar: 1, kind: '攻擊', cost: 50, cd: 13, k: 2.1, stat: '總威力', desc: '所有砲門全開，2.4 秒內向前方敵機潑灑上百發曳光彈。' }),
  S({ id: 'rail', name: '磁軌貫穿砲', short: '磁軌', en: 'RAIL LANCE', rar: 1, kind: '攻擊', cost: 60, cd: 14, k: 1.9, stat: '威力', desc: '蓄能後擊出超音速彈體，貫穿直線上的所有敵機。' }),
  S({ id: 'emp', name: '電磁脈衝', short: '脈衝', en: 'EMP BURST', rar: 1, kind: '控制', cost: 55, cd: 18, k: 0.6, stat: '威力', desc: '清除周圍敵彈，電弧使 45 公尺內的敵機當場失衡。' }),
  S({ id: 'shield', name: '偏轉力場', short: '力場', en: 'DEFLECTOR', rar: 1, kind: '防禦', cost: 50, cd: 20, k: 6, stat: '持續', desc: '展開力場，受到的傷害減少 75%，並把敵彈彈回去。' }),
  S({ id: 'blink', name: '瞬影連斬', short: '連斬', en: 'PHANTOM EDGE', rar: 2, kind: '攻擊', cost: 70, cd: 18, k: 3, stat: '總威力', desc: '無敵狀態下在敵機之間高速穿梭七斬，收刀時所有斬痕同時引爆。' }),
  S({ id: 'air', name: '空襲支援', short: '空襲', en: 'AIR STRIKE', rar: 2, kind: '支援', cost: 70, cd: 24, k: 2.9, stat: '總威力', desc: '呼叫三架攻擊機低空通場，沿目標鋪設地毯式轟炸。' }),
  S({ id: 'tempest', name: '雷暴領域', short: '雷暴', en: 'TEMPEST', rar: 2, kind: '控制', cost: 70, cd: 22, k: 4.2, stat: '總威力', desc: '召來雷雲遮蔽天空，5 秒內落雷不斷劈向周圍的敵機。' }),
  S({ id: 'vortex', name: '重力奇點', short: '奇點', en: 'SINGULARITY', rar: 2, kind: '控制', cost: 75, cd: 22, k: 2.4, stat: '總威力', desc: '生成黑洞把敵機拖向中心並扭曲光線，最後塌縮爆發。' }),
  S({ id: 'orbital', name: '衛星軌道砲', short: '軌道砲', en: 'ORBITAL LANCE', rar: 3, kind: '攻擊', cost: 90, cd: 34, k: 5.4, stat: '總威力', desc: '六道導引光束鎖定目標，隨後光柱從軌道貫下並持續追擊。' }),
  S({ id: 'nuke', name: '戰術核彈', short: '核彈', en: 'TACTICAL NUKE', rar: 3, kind: '攻擊', cost: 95, cd: 45, k: 5, stat: '威力', desc: '彈頭升空後俯衝引爆，火球與蕈狀雲吞沒 55 公尺內的一切。' }),
  S({ id: 'blades', name: '天劍葬列', short: '天劍', en: 'SWORD REQUIEM', rar: 3, kind: '攻擊', cost: 85, cd: 32, k: 4.8, stat: '總威力', desc: '十六柄巨劍自雲端列陣墜下釘住敵機，最後一柄主劍引爆全陣。' }),
  S({ id: 'chrono', name: '時間凝滯', short: '凝滯', en: 'TIME LOCK', rar: 3, kind: '控制', cost: 80, cd: 36, k: 4.5, stat: '持續', desc: '敵機與敵彈幾乎靜止，只有你能自由行動與射擊。' }),
];
export const SKILL = Object.fromEntries(SKILLS.map((s) => [s.id, s])) as Record<SkillId, SkillDef>;
export const isSkill = (v: unknown): v is SkillId => typeof v === 'string' && Object.hasOwn(SKILL, v);

export const SK_SLOTS = 3, SK_MAX = 5;
export const FRAMES: Series[] = ['vanguard', 'azure', 'bastion', 'yaksha', 'seraph'];
/** 每級威力 +15%、冷卻 −4% */
export const skPower = (d: SkillDef, lv: number) => d.k * (1 + 0.15 * (lv - 1));
export const skCd = (d: SkillDef, lv: number) => d.cd * (1 - 0.04 * (lv - 1));
