// 把舊版 TypeScript 的遊戲資料轉成 Godot 讀取的 JSON。執行：npx esbuild godot/pipeline/dump_data.ts --bundle --platform=node --format=esm | node --input-type=module -
import { writeFileSync } from 'node:fs';
import * as P from '../../src/data/parts.ts';
import * as E from '../../src/data/enemies.ts';
import * as M from '../../src/data/missions.ts';
import * as S from '../../src/data/skills.ts';
import * as L from '../../src/game/loadout.ts';
import * as G from '../../src/meta/progress.ts';
import * as C from '../../src/meta/gacha.ts';
const all = { parts: P, enemies: E, missions: M, skills: S, loadout: L, progress: G, gacha: C } as Record<string, Record<string, unknown>>;
for (const [f, m] of Object.entries(all)) writeFileSync(`godot/data/${f}.json`, JSON.stringify(Object.fromEntries(Object.entries(m).filter(([, v]) => typeof v !== 'function' && v !== undefined)), null, 1));
