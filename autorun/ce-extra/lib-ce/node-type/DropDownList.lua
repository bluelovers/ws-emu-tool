-- DropDownList 節點：項目清單是 CT 的 <DropDownList> 元素文字，
-- 寫入方式為 record.DropDownList.Text；其選項掛在 record 本身。
-- 三個 lua 欄位名均經 CE Lua 文件（AI_Context/CE_LUA_Documentation.md）確認，
-- 屬性名取自 dropdown-attrs.lua（與 DDLEditor 共用的單一來源）。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/core.lua]])

local ENUM_NT_KINDS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-kind.lua]])
local ENUM_NT_FORMS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-form.lua]])

local ENUM_DROPDOWN_ATTRS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/dropdown-attrs.lua]])

NT_TYPES.DropDownList = {
	element = "DropDownList",
	container = "DropDownList",
	fields = {
		{ xml = "ReadOnly", lua = ENUM_DROPDOWN_ATTRS.DropDownReadOnly, kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Attr },
		{ xml = "DescriptionOnly", lua = ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly, kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Attr },
		{ xml = "DisplayValueAsItem", lua = ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem, kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Attr },
	},
}
