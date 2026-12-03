# createMemoryRecord

`address-list` / `address-list`

## 簽章

```
addresslist.createMemoryRecord(): memoryrecord
```

建立一個空白 cheat table entry 並加入清單（`CE_LUA_Documentation.md:2395`）。

## 專案用法

node-type 建立節點記錄的起點：

```lua
-- lib-ce/node-type/core.lua:112
local rec = al:createMemoryRecord()
```

用法參考（MCP_Server）：`address_list.lua:21` 以 `pcall(getAddressList)` 取得 addresslist 後再呼叫此類方法。
