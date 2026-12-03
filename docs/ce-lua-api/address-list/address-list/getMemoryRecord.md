# getMemoryRecord

`address-list` / `address-list`

## 簽章

```
addresslist.getMemoryRecord(index): memoryrecord
```

addresslist 依索引取得 memory record（`CE_LUA_Documentation.md:2391`；同族另有 `getMemoryRecordByDescription`、`getMemoryRecordByID`）。

## 專案用法

以點號呼叫走訪索引：

```lua
-- emu/snes9x/snes9x-shared.lua:31,76,113
local rec = list.getMemoryRecord(i)
```

用法參考（MCP_Server）：`address_list.lua:30` 以 `al:getMemoryRecordByID(id)` 取得同類記錄。
