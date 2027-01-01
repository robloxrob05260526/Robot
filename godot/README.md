# 鋼穹：零號協議（Godot 版）

Godot 4.7.1、GDScript，Vulkan 行動渲染器加自製後製（`engine/lens.gd`）；沒有 Vulkan 的手機自動退回 OpenGL ES 3。3.0.0 起只發行 Android APK，網頁與 Windows 的輸出設定留著但不再更新。

| 路徑 | 內容 |
| --- | --- |
| `engine/` | 遊戲框架：機體骨架與步行 IK（`rig`）、單位與機甲（`unit`、`mech`、`machine`）、戰鬥（`battle`）、AI、技能、粒子特效（`fx`）、駕駛艙（`cockpit`）、戰場生成（`arena`）、材質與畫質（`gfx`）、存檔與養成（`save`）、機甲自訂（`look`） |
| `shaders/` | 機體塗裝磨損、地面、天空、光束、衝擊、爆煙等著色器 |
| `ui/` | 整備場、選單、戰鬥介面、輸入（觸控、鍵鼠、手把）、抽獎演出 |
| `assets/`、`data/` | 模型、貼圖、音訊；零件、關卡、技能數值與授權清單 |
| `pipeline/` | 模型拆件與貼圖烘焙、匯入設定、字型裁切、匯出設定、網頁打包 |
| `tests/` | 自動對戰（`battle`）、介面截圖（`ui`）、技能截圖（`skills`）、編譯檢查（`check`） |

## 輸出

先把專案複製到另一個資料夾再處理，免得壓縮設定蓋掉開發用的匯入設定。

```bash
python3 pipeline/imports.py release         # 貼圖改用 Basis Universal（手機載入後為 ASTC 4×4）
python3 pipeline/fonts.py <複本>            # 需要 pip install fonttools
python3 pipeline/presets.py <複本> <keystore>
godot --headless --path <複本> --import
godot --headless --path <複本> --export-release android <apk>
```

## 畫質

- `shaders/air.gdshader`：讀深度做環境遮蔽、接觸陰影、陽光散射。`shaders/final.gdshader`：銳化、調色、暗角、高速徑向模糊。`Lens.tune()` 依畫質調整取樣數，「流暢」全部關閉。
- `shaders/ground.gdshader`：三層掃描材質依高度混合，含視差、積水、冰面。`shaders/sky.gdshader` 在反射用的環境圖裡加上地面與天際線；不要改用 `ReflectionProbe`，在行動渲染器下會出現紫色雜訊。
- 貼圖：`pipeline/upscale.py` 以 Real-ESRGAN（ONNX，`$SR_DIR/g.onnx`）放大原始貼圖，`build.py`、`props.py`、`ground.py` 會呼叫它。原模型沒有貼圖的道具在 `Gfx.SKIN` 指定掃描材質。
- 重建機體後要重跑 `python3 pipeline/marks.py`。
- 沒有顯示卡也能測 Vulkan：安裝 `mesa-vulkan-drivers`，設 `VK_ICD_FILENAMES` 指向 `lvp_icd.json`，加上 `--rendering-method mobile --rendering-driver vulkan`。

自動對戰：`godot --headless --path . --fixed-fps 60 res://tests/battle.tscn -- /tmp/x m6 400 fit=1 seed=2`

特效圖集由 `pipeline/fx_atlas.py` 產生；`fx_*` 貼圖是預乘透明，匯入時不可開啟 `fix_alpha_border`，否則煙塵會有亮邊。

## 線上對戰

`engine/net.gd`（連線）、`engine/duel.gd`（對戰規則）、`engine/puppet.gd`（對手的機體）、`ui/versus.gd`（房間大廳）。每個封包都帶完整的最新狀態與對方還沒確認的事件，所以掉包、亂序或只留最新一筆的通道都能用。

| 平台 | 連線方式 |
| --- | --- |
| 網頁 | claude.ai Artifact 的 `room`，發布時要宣告 `room: {}`；雙方都要登入並有權限開啟頁面 |
| Android、Windows | 同一個 Wi-Fi 直接連線；跨網路要先部署 `relay/` |

測試要開兩個行程：`godot --headless --path . res://tests/duel.tscn -- host` 與 `… -- join`（可加 `lag=.05 drop=.05`）；完整大廳流程用 `res://tests/lobby.tscn -- host -` 與 `… -- join -`。

## 機甲自訂

`engine/look.gd` 是資料與規則（塗裝、標誌、外型、外掛、武器外觀、解鎖條件），`ui/custom.gd` 是畫面，`shaders/look.gdshader` 是玩家專用的塗裝著色器。外觀放在存檔的 `look`，組裝時由 `Sv.spec()` 帶出，只影響外觀，不影響數值；外來資料一律先經過 `Look.clean()`。

新增或更換機體模型後要重跑 `python3 pipeline/marks.py`，重新量測可貼標誌的位置與貼圖亮度（`data/marks.json`）；加上 `@iconify-json/game-icons` 的 `icons.json` 路徑則會連同標誌圖集一起重製。

檢查：`godot --headless --path . res://tests/custom.tscn`（資料與存檔）；`tests/look.tscn`（多台並排截圖）；`tests/shoot.tscn -- <輸出> look`（縮圖）。

操控測試（真實鍵鼠事件）：`godot --path . --fixed-fps 60 res://tests/drive.tscn`

素材來源與作者見 `CREDITS.md`。
