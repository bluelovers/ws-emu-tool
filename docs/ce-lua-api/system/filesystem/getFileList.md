# getFileList

`system` / `filesystem`

## 簽章

```
getFileList(Path: string, searchMask: string OPTIONAL, SearchSubDirs: boolean OPTIONAL, DirAttrib: integer OPTIONAL): table
```

列出目錄內的檔案，回傳以索引為鍵的檔案名稱表（`CE_LUA_Documentation.md:170`）。

## 專案用法

掃描指定目錄下的 lua 檔：

```lua
-- lib-ce/io-ce.lua:15
local list = getFileList(dir, mask or "*.lua", false) or {}
```
