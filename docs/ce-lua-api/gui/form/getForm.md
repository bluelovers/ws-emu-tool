# getForm

`gui` / `form`

## 簽章

```
getForm(index): form
```

依索引回傳主程式已建立的 form（`CE_LUA_Documentation.md:691`；索引範圍見 `getFormCount`）。

## 專案用法

由後往前掃描 form：

```lua
-- lib-ce/LuaScript.lua:4
local f = getForm(i)
```
