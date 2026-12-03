# record-delete

`address-list` / `memory-record`

## 簽章

```
memoryrecord.delete()
```

刪除該 memory record。**未列於 `CE_LUA_Documentation.md` MemoryRecord Class 方法清單**（文件僅列出 `beginEdit`/`endEdit` 等），屬實測可用的 CE API。

## 專案用法

一律以 `pcall` 包裹，避免失敗中斷流程：

```lua
-- lib-ce/node-type/core.lua:118
pcall(function() rec:delete() end)

-- emu/snes9x/structure/SF16274/record-tools.lua:126
if pcall(function() r:delete() end) then
```
