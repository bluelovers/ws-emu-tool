# createPopupMenu

`gui` / `menu`

## 簽章

```
createPopupMenu(owner): popupmenu
```

建立右鍵選單（顯示於控制項的右鍵選單），owner 為所屬 form 或控制項（`CE_LUA_Documentation.md:1071`）。

## 專案用法

為下拉式清單建立專用右鍵選單：

```lua
-- plugin/DDLEditor/main.lua:743
local cbDropDownListPopupMenu = createPopupMenu(DDLEditor)
```
