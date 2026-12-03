# createFormFromFile

`gui` / `form`

## 簽章

```
createFormFromFile(filename): form
```

由 `.frm` 檔建立並回傳 CE form（`CE_LUA_Documentation.md:1224`）。

## 專案用法

載入 DDLEditor 表單（前以 `fileExists` 檢查）：

```lua
-- plugin/DDLEditor.lua:32
local DDLForm = createFormFromFile(formFile)
```
