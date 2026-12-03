# getAddressList

`address-list` / `address-list`

## 簽章

```
getAddressList(): addresslist
```

回傳 cheat table 的 addresslist 物件（`CE_LUA_Documentation.md:702`）。

## 專案用法

取得 addresslist 後走訪記錄：

```lua
-- emu/snes9x/snes9x-shared.lua:29-31
local list = getAddressList()
local rec = list.getMemoryRecord(i)
```

其他使用處：`emu/snes9x/snes9x-shared.lua:74,110`、`plugin/DDLEditor/main.lua:492,639`。
