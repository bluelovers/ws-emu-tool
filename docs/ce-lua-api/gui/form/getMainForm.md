# getMainForm

`gui` / `form`

## 簽章

```
getMainForm(): form
```

回傳主 form 物件，可用 form 類別的方法與其繼承類別的方法（`CE_LUA_Documentation.md:699`）。

## 專案用法

取得主選單的 Items（MenuItem）作為選單操作入口：

```lua
-- lib-ce/menu-ce.lua:6
return getMainForm().Menu.Items
```
