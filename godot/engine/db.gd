extends Node
## 遊戲資料庫：讀取 data/*.json（由舊版 TypeScript 資料轉出）與模型的關節、尺寸資料

var parts := {}; var parts_list: Array; var slots: Array; var rarity: Array; var series: Dictionary; var stat_name: Dictionary; var lower_better: Dictionary
var affix: Dictionary; var paints: Array; var max_lv: int
var enemies := {}; var missions: Array; var chapters: Array; var diffs: Array; var arena: Array; var buffs: Array
var skills := {}; var skill_list: Array; var frames: Array
var talents: Array; var branches: Array; var achs: Array; var gacha: Dictionary
var mechs: Dictionary; var props: Dictionary
const DMG_NAME := {"kin": "實彈", "eng": "能量", "exp": "爆炸"}
## 裝備系列對應的機體模型
const KIT := {"vanguard": "titan", "azure": "walker", "bastion": "kaino", "yaksha": "samurai", "seraph": "alien"}
## 敵方機體使用的模型（整台原廠外觀）；其餘沿用裝備系列組合
const BODY := {"grunt": "grunt", "raider": "raider", "sniper": "sniper", "heavy": "heavy", "missiler": "missiler", "elite": "elite", "b_colossus": "titanx", "b_kain": "shogun", "b_seraph": "alien",
	"a1": "titan", "a2": "missiler", "a3": "walker", "a4": "sniper", "a5": "samurai", "a6": "elite", "a7": "heavy", "a8": "shogun", "lia": "sentinel"}


func _init() -> void:
	var p: Dictionary = _load("data/parts.json"); parts_list = p.PARTS; slots = p.SLOTS; rarity = p.RARITY; series = p.SERIES; stat_name = p.STAT_NAME; lower_better = p.LOWER_BETTER; affix = p.AFFIX; paints = p.PAINTS; max_lv = int(p.MAX_LV)
	for x: Dictionary in parts_list:
		x.rarity = int(x.rarity); x.tier = int(x.tier); parts[x.id] = x
	enemies = _load("data/enemies.json").ENEMIES
	var m: Dictionary = _load("data/missions.json"); missions = m.MISSIONS; chapters = m.CHAPTERS; diffs = m.DIFFS; arena = m.ARENA; buffs = m.BUFFS
	var s: Dictionary = _load("data/skills.json"); skill_list = s.SKILLS; frames = s.FRAMES
	for x: Dictionary in skill_list:
		x.rar = int(x.rar); skills[x.id] = x
	var l: Dictionary = _load("data/loadout.json"); talents = l.TALENTS; branches = l.BRANCH; achs = _load("data/progress.json").ACHS; gacha = _load("data/gacha.json")
	mechs = _load("assets/mech/mechs.json"); props = _load("assets/prop/props.json")


func _load(f: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://" + f))
func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func joint(body: String, j: String) -> Vector3: return v3(mechs[body].joints[j])
func hex(n: Variant) -> Color: return Color.hex((int(n) << 8) | 255)
