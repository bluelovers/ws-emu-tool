# getFormCount

`gui` / `form`

## 簽章

```
getFormCount(): integer
```

回傳主程式已建立的 form 總數（`CE_LUA_Documentation.md:690`）。

## 專案用法

作為 `getForm` 迴圈上界（倒序走訪）：

```lua
-- lib-ce/LuaScript.lua:3
for i = getFormCount() - 1, 0, -1 do
```
