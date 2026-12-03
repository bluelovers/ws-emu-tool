# CE Lua API 說明書

按 **領域 / 模組 / 節點** 三級分組：資料夾為領域與模組，檔案為單一 API 節點。

- 簽章來源：`cheatengine-mcp-bridge/AI_Context/CE_LUA_Documentation.md`
- 專案使用位置：`autorun/ce-extra/**/*.lua`
- 清單來源：`test/temp/lua-fn-ce.json`（由 `test/scripts/lua-fn.ts` 掃描產生）

## 領域：system（系統）

| 模組 | 節點 |
| :--- | :--- |
| `environment` | [getCheatEngineDir](system/environment/getCheatEngineDir.md) |
| `filesystem` | [fileExists](system/filesystem/fileExists.md)、[getFileList](system/filesystem/getFileList.md) |
| `conversion` | [dwordToByteTable](system/conversion/dwordToByteTable.md) |

## 領域：address-list（位址清單）

| 模組 | 節點 |
| :--- | :--- |
| `address-list` | [getAddressList](address-list/address-list/getAddressList.md)、[getMemoryRecord](address-list/address-list/getMemoryRecord.md)、[createMemoryRecord](address-list/address-list/createMemoryRecord.md) |
| `memory-record` | [appendToEntry](address-list/memory-record/appendToEntry.md)、[record-delete](address-list/memory-record/record-delete.md) |

## 領域：gui（介面）

| 模組 | 節點 |
| :--- | :--- |
| `form` | [createFormFromFile](gui/form/createFormFromFile.md)、[getForm](gui/form/getForm.md)、[getFormCount](gui/form/getFormCount.md)、[getMainForm](gui/form/getMainForm.md) |
| `dialog` | [inputQuery](gui/dialog/inputQuery.md)、[messageDialog](gui/dialog/messageDialog.md) |
| `menu` | [createPopupMenu](gui/menu/createPopupMenu.md)、[createMenuItem](gui/menu/createMenuItem.md)、[menuitem-add](gui/menu/menuitem-add.md)、[menuitem-insert](gui/menu/menuitem-insert.md) |

## 領域：data（資料結構）

| 模組 | 節點 |
| :--- | :--- |
| `stringlist` | [createStringlist](data/stringlist/createStringlist.md) |
