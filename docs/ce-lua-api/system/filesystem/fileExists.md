# fileExists

`system` / `filesystem`

## 簽章

```
fileExists(pathtofile): boolean
```

判斷指定路徑的檔案是否存在（`CE_LUA_Documentation.md:178`）。

## 專案用法

載入 `.frm` 表單檔前的存在性檢查：

```lua
-- plugin/DDLEditor.lua:23
if not fileExists(formFile) then
```
