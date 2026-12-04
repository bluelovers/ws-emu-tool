-- DropDownList 三旗標的 CE Lua record 屬性名，單一事實來源：
-- 節點定義（DropDownList.lua 的 lua 欄位）與 DDLEditor（選項表鍵、
-- 解析與序列化）都引用此處，改名只改這一個檔案。
-- 鍵採 record 屬性原名（如 DropDownReadOnly，可識別、可全文追蹤），
-- 以來源表的鍵建立唯讀 enum（ENUM_ 前綴），值同鍵；
-- 讀取未註冊成員或寫入皆會拋錯。
local enum = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/syntax/enum.lua")

return enum.enumCreate({
	DropDownReadOnly = "DropDownReadOnly",
	DropDownDescriptionOnly = "DropDownDescriptionOnly",
	DisplayAsDropDownListItem = "DisplayAsDropDownListItem",
}, "ENUM_DROPDOWN_ATTRS")
