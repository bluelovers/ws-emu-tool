# createStringlist

`data` / `stringlist`

## 簽章

```
createStringlist(): stringlist
```

建立 stringlist 類別物件（`CE_LUA_Documentation.md:1128`）；其方法含 `add`、`delete`、`loadFromFile`、`saveToFile` 等（`CE_LUA_Documentation.md:1084-1097`）。

## 專案用法

作為設定檔容器與暫存字串清單：

```lua
-- plugin/DDLEditor/main.lua:95
local stringList = createStringlist()

-- plugin/DDLEditor/main.lua:759
DDLEditor.configFile = createStringlist()
```

其他使用處：`plugin/DDLEditor/main.lua:635`。

## 設定檔內容

`configFile` 以 `add` 逐行寫入 `key = value`，再以 `saveToFile` 落盤、`loadFromFile` 讀回（`plugin/DDLEditor/main.lua:257-261,267,287`），實際檔案 `autorun/ce-extra/plugin/DDLEditor.cfg` 內容如下：

```
DDLEditor.OutputLog = false
DDLEditor.Prefix = myDropDownList
DDLEditor.NamesPrefix = myDropDownListName
DDLEditor.OptionsPrefix = myDropDownListOptions
```
