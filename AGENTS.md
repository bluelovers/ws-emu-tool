# AGENTS

## autorun 目錄結構

| 路徑 | 職責 |
| :--- | :--- |
| `autorun/load_ce_extra.lua` | Cheat Engine 啟動時的載入入口 |
| `autorun/ce-extra/init.lua` | ce-extra 載入器：掃描註冊目錄、載入 `*.lua`，並呼叫檔案回傳的初始化 function（傳入 `SELF_DIR`） |
| `autorun/ce-extra/lib/` | **不依賴** Cheat Engine 的純邏輯（字串處理等），可在 CE 之外執行與測試 |
| `autorun/ce-extra/lib-ce/` | **依賴** Cheat Engine API 的共用邏輯（io-ce、menu-ce、LuaScript 等） |
| `autorun/ce-extra/plugin/` | 插件；載入時可回傳 function，由 `init.lua` 於載入後立即呼叫 |
| `autorun/ce-extra/custom-type/` | 自訂型別定義 |
| `autorun/ce-extra/forms/` | 隨附表單檔（`.frm`）；載入時缺失才複製到 CE 的 `autorun\forms`，並輸出安裝資訊 |
| `autorun/ce-extra/emu/` | 預留的載入目標（`init.lua` 中的 `appendDir` 尚未啟用） |

## 分層原則

新邏輯預設放 `lib/`；只有實際呼叫 Cheat Engine API 時才放入 `lib-ce/`。

## 檔案引用規範

引用檔案時需以 `getCheatEngineDir()` 取得基準路徑，禁止使用絕對路徑或依賴當前工作目錄的相對路徑。

例如

```lua
dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/marked-block.lua")
```

## 執行環境限制

本環境不存在任何可執行 Lua 的執行器；不得嘗試執行、搜尋或探索 Lua 解釋器／執行工具。

## 官方 GitHub 原始碼限制

官方 GitHub 內的原始碼為舊版原始碼，且懷疑可能是閹割版，無法查詢到新定義與邏輯。
當有任何需要查詢官方 GitHub 時，若查詢失敗，請勿重試，直接視為「無法探索」並以此狀態繼續任務。
