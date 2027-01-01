# 鋼穹：零號協議

第三人稱 3D 機甲對戰動作遊戲。手機與電腦瀏覽器直接開玩，不需安裝。

> 新版以 Godot 重做，程式在 [`godot/`](godot/README.md)。以下是原本的 three.js 版。

## 內容

- **機體改裝**：9 個部位、49 件零件、5 個系列（先鋒、蒼隼、玄武、夜叉、熾天），外觀會隨裝備改變。
- **養成**：強化至 +10、R／SR／SSR／UR 稀有度、隨機詞條與重鑄、2 件與 4 件套裝、15 項天賦、3 組配裝、四色塗裝。
- **技能**：16 種技能以遊戲內抽獎券或資金抽取（沒有真錢付費），重複抽到會升級。每種機型（核心部位的系列）各有 3 個技能格，施放消耗電能並進入冷卻。
- **戰鬥**：射擊、近戰連段、肩部武器、瞬衝閃避、完美格擋、姿態失衡、覺醒與必殺。
- **模式**：12 關劇情（3 種難度、4 位首領）、8 位王牌競技場、無盡戰線。
- **操作**：觸控、鍵盤滑鼠、標準手把。支援直式與橫式。

## 開發

需要 Node.js 22 以上。

```bash
npm install
npm run dev      # 開發伺服器
npm test         # 數值與進度測試
npm run build    # 輸出到 dist/，可放上任何靜態空間
```

| 路徑 | 內容 |
| --- | --- |
| `src/data` | 零件、敵人、關卡數值。調整平衡從這裡開始 |
| `src/game` | 戰鬥模擬、AI、戰場、特效、性能計算 |
| `src/data/skills.ts`、`src/game/skills.ts`、`src/game/skillfx.ts` | 技能數值、施放流程、技能特效 |
| `src/meta/gacha.ts`、`src/ui/draw.ts` | 抽獎機率與保底、抽獎演出 |
| `src/mech` | 機體造型與動作 |
| `src/render` | 渲染、後製、機庫 |
| `src/ui`、`src/meta` | 介面、進度與獎勵 |
| `tools` | 素材下載（`npm run assets`，約 560 MB，存於 `.cache`）、掃描模型減面（`npm run models`）、材質加工（`npm run textures`）、關卡圖與王牌肖像拍攝（`npm run art`，需先在 5199 埠開啟開發伺服器；`npm run art s` 只重拍技能圖）、配樂（`npm run music`）與字型裁切（`npm run fonts`，修改文字後要重跑）|

素材來源與授權見 [CREDITS.md](CREDITS.md)。
