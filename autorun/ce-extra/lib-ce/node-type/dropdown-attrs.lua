local enum = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/syntax/enum.lua")

-- DropDownList 三旗標的 CE Lua record 屬性名：
-- 節點定義（DropDownList.lua 的 lua 欄位）
-- 與 DDLEditor（選項表鍵、解析與序列化）都引用此處
return enum.enumCreate({
	-- 只允許指定值
	DropDownReadOnly = "DropDownReadOnly",
	-- 只顯示描述，不顯示值
	DropDownDescriptionOnly = "DropDownDescriptionOnly",
	-- 顯示為 value:description 格式
	DisplayAsDropDownListItem = "DisplayAsDropDownListItem",
}, "ENUM_DROPDOWN_ATTRS")
