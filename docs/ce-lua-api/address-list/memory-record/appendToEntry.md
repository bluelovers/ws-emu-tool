# appendToEntry

`address-list` / `memory-record`

## 簽章

```
memoryrecord.appendToEntry(memrec)
```

將目前的 memory record 接到指定 memory record 底下（`CE_LUA_Documentation.md:2332`）。

## 專案用法

建立記錄後掛到父節點：

```lua
-- lib-ce/node-type/core.lua:115
if parent ~= nil then rec:appendToEntry(parent) end

-- emu/snes9x/structure/SF16274/record-tools.lua:50
rec:appendToEntry(parent)
```
