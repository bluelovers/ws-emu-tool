# getCheatEngineDir

`system` / `environment`

## 簽章

```
getCheatEngineDir(): string
```

回傳 Cheat Engine 所在資料夾（`CE_LUA_Documentation.md:653`），回傳值結尾包含路徑分隔符（如 `C:\Program Files\Cheat Engine\`）。
不需自行補分隔符即可正常串接。

## 專案用法

以字串串接模組相對路徑，作為 `dofile` 的載入基準：

```lua
-- plugin/DDLEditor.lua:22
local formFile = getCheatEngineDir() .. [[\autorun\forms\DDLEditor.frm]]

-- lib-ce/ddl-convert.lua:23
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
```

其他使用處：`lib-ce/menu-ce.lua:2`、`lib/syntax/enum.lua:5`、`lib-ce/node-type/core.lua:27,30`、`plugin/DDLEditor/main.lua:5,267,287`。
