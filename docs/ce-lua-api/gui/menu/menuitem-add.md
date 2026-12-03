# menuitem-add

`gui` / `menu`

## 簽章

```
menuitem.add(menuitem)
```

將 menu item 加入為此 menu item 的子選單項目（`CE_LUA_Documentation.md:1050`；同類 `Menu.Items` 為 MenuItem，故 `PopupMenu.Items.add(...)` 亦屬此方法）。

## 專案用法

```lua
-- plugin/DDLEditor/main.lua:753-756
cbDropDownListPopupMenu.Items.add(renameBtn)
cbDropDownListPopupMenu.Items.add(prefixBtn)
cbDropDownListPopupMenu.Items.add(namesPrefixBtn)
cbDropDownListPopupMenu.Items.add(optionsPrefixBtn)

-- lib/menu.lua:38（省略 index 時追加）
parent.add(item)
```
