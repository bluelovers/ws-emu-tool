# createMenuItem

`gui` / `menu`

## 簽章

```
createMenuItem(ownermenu): menuitem
```

建立 menu item 並加入 owner menu（`CE_LUA_Documentation.md:1027`）。

## 專案用法

建立選單項目後再設置 caption / onClick：

```lua
-- plugin/DDLEditor/main.lua:744-747
local renameBtn = createMenuItem(cbDropDownListPopupMenu)
local prefixBtn = createMenuItem(cbDropDownListPopupMenu)
local namesPrefixBtn = createMenuItem(cbDropDownListPopupMenu)
local optionsPrefixBtn = createMenuItem(cbDropDownListPopupMenu)
```

`lib/menu.lua:29` 同樣以 `createMenuItem(parent)` 建立後依 `opts.index` 決定插入或追加。
