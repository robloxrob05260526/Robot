# 對戰中繼站

讓 Android 版與 Windows 版跨網路對戰的小型轉送服務，跑在 Cloudflare Workers 的免費方案。每個房間最多兩人，只轉送訊息，不保存任何資料。網頁版與同 Wi-Fi 對戰用不到它。

## 部署

1. 在 Cloudflare 的 Workers & Pages 建立 Worker，選擇從 GitHub 匯入這個儲存庫，根目錄填 `relay`。或在本機執行 `npm install`、`npx wrangler deploy`。
2. 把得到的網址改成 `wss://` 開頭，填進 `godot/data/net.json` 的 `relay`。留空時遊戲不會顯示「網路對戰」。
3. 重新輸出 Android 與 Windows 版。

本機測試用 `npx wrangler dev`。
