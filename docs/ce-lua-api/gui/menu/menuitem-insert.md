# menuitem-insert

`gui` / `menu`

## 簽章

```
menuitem.insert(index, menuitem)
```

於指定 index 加入子選單項目（`CE_LUA_Documentation.md:1051`）。

## 專案用法

依呼叫端給定的 index 插入，否則退回 `add`：

```lua
-- lib/menu.lua:36-38
parent.insert(opts.index, item)
--
parent.add(item)
```
