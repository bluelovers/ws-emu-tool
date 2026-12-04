# AGENTS

## autorun 目錄結構

| 路徑 | 職責 |
| :--- | :--- |
| `autorun/load_ce_extra.lua` | Cheat Engine 啟動時的載入入口 |
| `autorun/ce-extra/init.lua` | ce-extra 載入器：掃描註冊目錄、載入 `*.lua`，並呼叫檔案回傳的初始化 function（傳入 `SELF_DIR`） |
| `autorun/ce-extra/lib/` | **不依賴** Cheat Engine 的純邏輯（字串處理等），可在 CE 之外執行與測試 |
| `autorun/ce-extra/lib-ce/` | **依賴** Cheat Engine API 的共用邏輯（io-ce、menu-ce、LuaScript 等） |
| `autorun/ce-extra/plugin/` | 插件；載入時可回傳 function，由 `init.lua` 於載入後立即呼叫；單一插件的專屬檔案收在其子目錄（`plugin/<名稱>/`） |
| `autorun/ce-extra/custom-type/` | 自訂型別定義 |
| `autorun/ce-extra/forms/` | 隨附表單檔（`.frm`）；載入時缺失才複製到 CE 的 `autorun\forms`，並輸出安裝資訊 |
| `autorun/ce-extra/emu/` | 預留的載入目標（`init.lua` 中的 `appendDir` 尚未啟用） |

## 分層原則

放置位置先判斷**這段邏輯的內容是什麼**，再判斷**是否依賴 Cheat Engine API**；順序不可顛倒：

- **功能專屬的決策與流程**（某插件／功能的判斷規則、流程串接、領域知識）：屬該功能私有，放在其目錄（`plugin/<名稱>/`）下，**禁止放入 `lib/`、`lib-ce/`**；共用層是公共資產，不承載任何特定功能的專屬邏輯。
- **不含功能決策的通用機制**（「怎麼做」：走訪、路徑、計數、格式處理、子層同步等）：放共用層，不依賴 CE API 的放 `lib/`，實際呼叫 CE API 的放 `lib-ce/`。
- **跨領域的可共用邏輯即使目前寫在功能模組內，仍須抽離至共用層**：與功能無關的通用轉換與處理（如字串轉布林、換行正規化）屬跨領域資產，不得因「它現在就待在某功能的檔案裡」而私有化；功能模組只保留自身的決策與流程，通用部分一律抽往 `lib/`、`lib-ce/`，並且採用多級目錄分類。

判準是**內容是否綁定特定功能**，而非**目前有幾個使用端**：

- 機制即使目前只有一個使用端，只要不含功能決策，即可放共用層；不得先留在功能目錄、等第二個使用端出現再抽離——那會形成二次抽離重構，徒增維護成本。
- 反之，內容是某功能決策與流程的，即使被多處 `dofile` 引用，也不得藉「已被共用」之名進入共用層。

## 命名識別性

掛在模組物件下的方法／欄位，名稱仍須帶有該模組或領域的語意識別字（例如 `enum.enumCreate`、`enum.enumPairs`、`enum.enumHas`），使日後全文搜尋能精確命中該模組的呼叫點，而不會被 `create`、`pairs`、`has` 等通用詞淹沒。

- **不限制置前或置後**：識別字在前（`enumCreate`）或在後（`createEnum`）皆可。
- **不限制命名風格**：camelCase（`enumCreate`）或 snake_case（`enum_create`）皆可，以同一檔案內保持一致為優先。
- **唯一要求是可識別**：名稱本身須能指出所屬模組／領域，不接受只有通用語意的裸名稱。

模組內部的 private helper 同樣適用（避免搜尋 `freeze`、`readOnly` 這類通用詞時混入雜訊）；模組自行輸出的錯誤訊息若引用自身 API 名稱，也須使用同一識別名稱。

適用於所有新增模組（`lib/`、`lib-ce/`、各目錄的 `*-tools.lua`），參考 `autorun/ce-extra/lib/syntax/enum.lua`。

## 模組表變數命名：與引用端一致

以 `local M = {}` + `function M.xxx()` 形式撰寫模組時，模組表變數名稱必須與外部引用該模組時所用的變數名稱一致，不得使用不具識別性、徒增雜訊的 `M`。

- 使用端範例：`local configPath = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/config/config-path.lua")`
- 定義端即應寫為 `local configPath = {}` / `function configPath.get...()`，而非 `local M = {}` / `function M.get...()`。
- 理由：`M` 無語意，全文搜尋時無法辨識所屬模組，且定義端與使用端名稱不一致，增加對照成本。
- 多個使用端命名不一致時，以語意最明確者為準，並同步修正其餘使用端。

## Enum 的目的：區分語意與領域

Enum 不是為了集中字串，而是為了**標示一個字串所屬的語意與領域**；判斷是否該用 enum，先看它屬不屬於同一個領域。

Lua 無內建 enum，等效實作位於 `autorun/ce-extra/lib/syntax/enum.lua`（以來源表的鍵建立並凍結的唯讀對照表），新需求一律以該模組建立，不得自行用裸表湊對照表。

- **一律以 `ENUM_` 為前綴**：enum 變數名稱統一寫成 `ENUM_<領域>`（如 `ENUM_NT_TAGS`），使全域搜尋 `ENUM_` 即可列出所有 enum，一眼與一般常數、表變數區隔。
- **一個 enum 只涵蓋一個領域**：`ENUM_NT_TAGS` 只代表節點 tag，不兼作 record 屬性名，即使兩者字面值相同（如節點 tag `DropDownList` 與 record 屬性 `DropDownList`）。
- **同名不同領域禁止共用 enum**：字面值相同但語意不同時，不得跨領域替換；不屬於該領域的字面值維持原樣，或另建屬於其領域的 enum。
- **同一領域的魔術字串應改用 enum 取用**：傳給該領域 API 的字面值（如 `nt_read` / `nt_write` / `rt_ensure` 的 tag）改寫為 `ENUM_NT_TAGS.X`，使拼錯或引用未註冊值在讀取當下拋錯，而非靜默傳 `nil`。
- **成員註解撰寫於其上**：enum 與以陣列表示的枚舉，其成員一律將註解撰寫在成員正上方，寫該成員的語意與行為事實（參考 `autorun/ce-extra/lib-ce/node-type/field-kind.lua` 與 `field-form.lua` 的成員註解）。
- **快照語意**：enum 由來源表的鍵自動建立並凍結，事後新增的來源鍵需重新執行建立處才會反映。
- **唯讀**：enum 不可寫入或就地擴充；需新增成員時改動來源表後重建。

參考 `autorun/ce-extra/lib/syntax/enum.lua` 與 `autorun/ce-extra/lib-ce/node-type/init.lua`。

## 魔術字串的定義管理

魔術字串必須以**常數**或 **enum** 定義管理，禁止在使用處直接散落字面值。

- **單一事實來源**：同一字面值只在定義處出現一次，使用處一律引用常數或 enum 成員；改名只改定義處一行，不會因字面值散落而產生維護風險。
- **選擇依據**：單一固定值用常數（如 `ROOT_DESC`、`GROUP_SRC_DESC`、`GROUP_MIN_OPTION`）；屬同一領域、需在讀取當下驗證合法性的集合用 enum（如 `ENUM_NT_TAGS`）。
- **按需抽離**：定義處需被其他檔案引用時，可抽離至獨立檔案（或共用層 `lib/`、`lib-ce/`），由使用端 `dofile` 引入；不得因「定義原本在原檔」而在各處重複宣告。
- **註解同步**：註解提及該字面值時改為引用常數／enum 名稱（如 `缺省 ROOT_DESC` 而非 `缺省 "角色 +50"`），避免註解與代碼隨改名漂移。

參考 `autorun/ce-extra/emu/snes9x/structure/SF16274/char-structure.lua` 的 `ROOT_DESC` / `OTHERS_DESC`。

## 決策邏輯與可共用邏輯分離

建立新模組（structure 腳本、共用工具等）時，必須將**決策邏輯**與**可共用邏輯**分離：

- **決策邏輯**留在使用端腳本：命名規則、位址計算、範圍／保留判定、繼承來源選擇、保底選項值等「做什麼選擇」的規則。
- **可共用邏輯**抽入共用層（如 `lib/`、`lib-ce/`、各目錄的 `*-tools.lua`）：路徑查找、走訪、掛載、子層列舉、剪枝、計數、原位更新否則建立、子節點同步、spec 組裝等「怎麼做」的機制；保底選項等決策值以參數傳入，不得寫死在共用層。

目的：後續追加模組時直接複用既有共用層，避免複製相似邏輯；共用層只做機制，不承載任何特定結構的規則。

## 新邏輯建立原則

新增邏輯時，必須注意**不要將可複用邏輯私有化**。若將共用機制或決策規則硬編碼於單一模組，日後若需要複用時將額外進行重構抽離，增加維護成本。原則如下：

- **建制之初即規劃職責分離與可複用性**：建立新模組時，從**第一個檔案**起就應依職責切分規劃檔案結構——同模組後續檔案明顯會用到的機制，一開始就獨立成檔或放共用層；禁止先私有化在首個檔案、等後續檔案出現才抽離。建立新檔案時亦禁止以複製既有邏輯代替引用；「先私有化→建檔時複製→事後抽離」只會形成連環返工，兩端都須在建制當下就避免。
- **抽離優先**：「怎麼做」的通用機制（不含功能決策）應抽離至共用層（`lib/`、`lib-ce/`）或獨立模組，**不以使用端數量為條件**，即使它現居某功能模組內也須抽出，避免日後出現第二個使用端時再抽離重構；功能專屬的決策與流程則留在該功能目錄內，不得藉通用之名放入共用層。
- **參數化決策**：若需決定邏輯的選項，請以參數形式傳入，而非寫死在共用層或使用端。
- **命名可識別**：模組或函式名稱應明確指出其領域與用途，避免日後因名稱模糊而不敢輕易抽離或重構。
- **單一事實來源**：同一邏輯僅定義於一處，使用處一律引用，改名只改定義處一行。

適用於所有新增模組（`lib/`、`lib-ce/`、各目錄的 `*-tools.lua`），參考 `autorun/ce-extra/lib/syntax/enum.lua`。

## 檔案引用規範

引用檔案時需以 `getCheatEngineDir()` 取得基準路徑，禁止使用絕對路徑或依賴當前工作目錄的相對路徑。

例如

```lua
dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/marked-block.lua")
```

## 執行環境限制

本環境不存在任何可執行 Lua 的執行器；不得嘗試執行、搜尋或探索 Lua 解釋器／執行工具。

## 載入器檔案存取限制

`autorun/ce-extra/init.lua` 與 `autorun/load_ce_extra.lua` 為載入器。**除非任務明確指示處理與載入器相關的工作**（載入入口、掃描範圍、載入順序、載入行為本身），否則不得進行任何與載入器有關的讀取或驗證：

- 不得讀取這兩個檔案的內容。
- 不得查證載入器行為（掃描方式、是否遞迴子目錄、載入時機、是否重複載入、api 回呼時機等）來作為其他任務的「安全性確認」。

一般任務（檔案移動、引用更新、模組修改等）不構成讀取載入器的理由；載入器行為僅在被指示載入器相關任務時才進入查證範圍。

## 官方 GitHub 原始碼限制

官方 GitHub 內的原始碼為舊版原始碼，且懷疑可能是閹割版，無法查詢到新定義與邏輯。
當有任何需要查詢官方 GitHub 時，若查詢失敗，請勿重試，直接視為「無法探索」並以此狀態繼續任務。

## test/scripts 目錄

`test/scripts/` 內放置可執行的 **Node.js 腳本**，用於輔助流程，禁止主動執行。

`node --run ci:build` 只是可用的建置指令，**不得擅自作為驗證手段**：未經使用者明確要求，禁止主動執行，也不得以它通過就宣稱變更已驗證。需要驗證時依任務指定的方式進行；不得自行挑選建置／測試指令充當驗證。

建置過程中會一併執行環境檢查腳本（`test/scripts/ce-env.ts`），其輸出包含：

- **列出 MCP Bridge Files**：列舉 MCP Bridge 根目錄下的 `AI_Context/**/*.md`，以及 `*.lua`（輸出涵蓋根目錄、`autorun/`、`MCP_Server/`、`MCP_Server/lua/` 等各層子目錄），逐一標示存在狀態。
- **同步 celua.txt**：把 CE 官方文件 `celua.txt` 複製進 `test/cache/`，即 `test/cache/celua.txt` 的來源更新方式；`test/cache` 需重新取得來源時執行本指令即可，仍不得手動改寫快取。

**例外許可：MCP Bridge 目錄** — 使用者要求操作或讀取 MCP Bridge 目錄（列舉檔案、確認說明檔／原始碼是否存在）時，**允許執行 `node --run ci:build` 作為 read/glob 的替代**，以其 MCP Bridge Files 輸出作為該目錄的檔案列舉依據（涵蓋 `AI_Context/**/*.md` 與各層 `*.lua`）；此例外僅適用於此情境，不解除上段「不得擅自執行」的約束。

`cheatengine-mcp-bridge` 有兩種不同情境，不可混淆：

| 情境 | 意義 | 對應方式 |
| :--- | :--- | :--- |
| `cheatengine-mcp-bridge`（MCP 工具情境） | 以 MCP 工具去呼叫 MCP 指令 | 依指示使用 MCP 工具，與 `ci:build` 無關 |
| `cheatengine-mcp-bridge` 目錄（檔案情境） | 該工具的說明檔與原始碼（路徑由 `.env` 的 `CHEAT_ENGINE_MCP_BRIDGE_PATH` 指定） | 讀取／列舉可用 `node --run ci:build` 替代 read/glob |

## test/cache 目錄

`test/cache/` 內放置供查證與比對用的 **唯讀快取檔**；為外部來源的落地副本，不得手動改寫內容，需更新時重新取得來源。

除非任務明確指示查證或更新該快取，否則：

- **不得對 `test/cache/` 發起搜尋或讀取**——來源變更的影響範圍只由原始碼內的引用決定，快取不在可改動範圍內，查了不改變任何決策。
- **不得在回報中提醒快取內容與來源的落差**（改名、抽離、重構後的不一致屬預期）；快取只在收到來源更新指示時重新取得。

| 檔案 | 說明 |
| :--- | :--- |
| `test/cache/celua.txt` | Cheat Engine 官方「List of CE specific functions and variables」文件快取，記載 CE Lua API（全域函式、變數）的簽章與用途，作為 API 是否存在的查證依據。 |
| `test/cache/celua-api.json` | 從 `celua.txt` 解析出的 CE API 名稱清單（`celuaApi` 陣列），由 `test/scripts/celua-api.ts` 解析產生，作為「已知 CE API」的比對來源。 |
| `test/cache/lua-fn-ce.json` | CE Lua API 名稱清單：`ceApi` 為記載於 `celua.txt` 的已知名稱，`ceApiUnknown` 為未見於 `celua.txt` 的殘留名稱（供人工查證），供腳本比對代碼中引用的 CE API 是否屬於已知集合。以及了解專案內所使用的 CE API 名稱清單 |
