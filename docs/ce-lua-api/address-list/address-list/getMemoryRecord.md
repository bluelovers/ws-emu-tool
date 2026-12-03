# getMemoryRecord

`address-list` / `address-list`

## 簽章

```
addresslist.getMemoryRecord(index): memoryrecord
```

addresslist 依索引取得 memory record（`CE_LUA_Documentation.md:2391`）。

## 同族方法

| 簽章 | 說明 |
| :--- | :--- |
| `getMemoryRecordByDescription(description): memoryrecord` | 依描述取得 memory record（`CE_LUA_Documentation.md:2392`）。 |
| `getMemoryRecordsWithDescription(description): table` | 取得所有符合該描述的 memory record 表；描述非唯一時較慢（`CE_LUA_Documentation.md:2393`）。 |
| `getMemoryRecordByID(ID)` | 依 ID 取得 memory record（`CE_LUA_Documentation.md:2394`）。 |

## 專案用法

以點號呼叫走訪索引：

```lua
-- emu/snes9x/snes9x-shared.lua:31,76,113
local list = getAddressList()
local rec = list.getMemoryRecord(i)
```

用法參考（MCP_Server）：`address_list.lua:30` 以 `al:getMemoryRecordByID(id)` 取得同類記錄。
