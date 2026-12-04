-- DropDownList 三旗標的 CE Lua record 屬性名，單一事實來源：
-- 節點定義（DropDownList.lua 的 lua 欄位）與 DDLEditor（ddl-common 的
-- OPTION_FIELDS）都引用此處，改名只改這一個檔案。
-- 鍵為 CT 屬性名，值為對應的 record 屬性名。

return {
	ReadOnly = "DropDownReadOnly",
	DescriptionOnly = "DropDownDescriptionOnly",
	DisplayValueAsItem = "DisplayAsDropDownListItem",
}
