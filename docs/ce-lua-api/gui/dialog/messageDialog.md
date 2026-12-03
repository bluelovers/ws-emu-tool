# messageDialog

`gui` / `dialog`

## 簽章

```
messageDialog(text, type, buttons...): integer
messageDialog(title, text, type, buttons...): integer
messageDialog(text): integer
```

顯示訊息對話框，可指定圖示/聲音與按鈕（`mbOK`、`mbYes`…），回傳使用者選擇（`CE_LUA_Documentation.md:392-394`）。

## 專案用法

錯誤提示與確認對話框：

```lua
-- plugin/DDLEditor.lua:44
messageDialog('Dropdown List Editor failed to load.' .. '\r\n' .. tostring(err), mtError, mbOK)

-- plugin/DDLEditor/main.lua:454
local confirm = messageDialog('Are you sure?', mtConfirmation, mbYes, mbNo)

-- plugin/DDLEditor/main.lua:541
local confirm = messageDialog("Do you want to save changes to " .. subName, mtConfirmation, mbYes, mbNo, mbCancel)
```

其他使用處：`init.lua:78`、`plugin/DDLEditor/main.lua:37,40,233,247,428,523,603,728,734`。
