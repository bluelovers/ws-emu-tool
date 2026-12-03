# inputQuery

`gui` / `dialog`

## 簽章

```
inputQuery(caption, prompt, initialstring): string | nil
```

顯示輸入對話框，回傳使用者輸入的字串；取消時回傳 nil（`CE_LUA_Documentation.md:389`）。

## 專案用法

提示使用者輸入前綴，並以 `nil` 判斷取消：

```lua
-- plugin/DDLEditor/main.lua:63
name = inputQuery(title, prompt, '')

-- plugin/DDLEditor/main.lua:160
newPrefix = inputQuery(title, "Enter new prefix:", currentPrefix:sub(0, string.len(currentPrefix) - 1))
```

其他使用處：`plugin/DDLEditor/main.lua:162,165`（重複前綴時的重新輸入提示）。
