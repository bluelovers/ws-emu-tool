-- DropDownList 節點：項目清單是 CT 的 <DropDownList> 元素文字，
-- 寫入方式為 record.DropDownList.Text；其選項掛在 record 本身。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/core.lua]])

NT_TYPES.DropDownList = {
	element = "DropDownList",
	container = "DropDownList",
	fields = {
		{ xml = "ReadOnly", lua = "DropDownReadOnly", kind = "boolean", form = "attr" },
		{ xml = "DescriptionOnly", lua = "DropDownDescriptionOnly", kind = "boolean", form = "attr" },
		{ xml = "DisplayValueAsItem", lua = "DisplayAsDropDownListItem", kind = "boolean", form = "attr" },
	},
}
