-- MemoryRecord（CT 的 CheatEntry）節點：CT 元素／屬性直接對應 record 自身屬性，
-- 無內容載體；子層 CheatEntries 不屬本節點，由呼叫端以 appendToEntry 組裝。
-- CT 的 <ID> 為唯讀（Lua ID 不可寫），不列入定義。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/core.lua]])

local ENUM_NT_KINDS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-kind.lua]])
local ENUM_NT_FORMS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-form.lua]])

NT_TYPES.MemoryRecord = {
	element = "CheatEntry",
	fields = {
		{ xml = "Description",  lua = "Description",   kind = ENUM_NT_KINDS.String, form = ENUM_NT_FORMS.Elem },
		{ xml = "GroupHeader",  lua = "IsGroupHeader", kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Elem },
		{ xml = "VariableType", lua = "VarType",       kind = ENUM_NT_KINDS.String, form = ENUM_NT_FORMS.Elem },
		{ xml = "ShowAsHex",    lua = "ShowAsHex",     kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Elem },
		{ xml = "ShowAsSigned", lua = "ShowAsSigned",  kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Elem },
		{ xml = "Address",      lua = "Address",       kind = ENUM_NT_KINDS.String, form = ENUM_NT_FORMS.Elem },
		-- CT 以 6 位 hex 文字存（如 8080FF）；CE Lua 側 Color 為 integer，寫入轉換待實測。
		{ xml = "Color",        lua = "Color",         kind = ENUM_NT_KINDS.String, form = ENUM_NT_FORMS.Elem },
		-- Options；values 依 CE Lua 文件（AI_Context/CE_LUA_Documentation.md）收錄完整 7 個已知值
		{
			xml = "Options",
			lua = "Options",
			kind = ENUM_NT_KINDS.Flags,
			form = ENUM_NT_FORMS.ElemAttrs,
			values = {
				"moHideChildren",
				"moRecursiveSetValue",
				"moManualExpandCollapse",
				"moActivateChildrenAsWell",
				"moDeactivateChildrenAsWell",
				"moAllowManualCollapseAndExpand",
				"moAlwaysHideChildren",
			}
		},
		-- MemoryRecord 的 ENUM_NT_FORMS.Attr 系列：CE Lua 文件未收錄，lua 以 nil 表示未確認（讀寫以 xml 代替）
		{ xml = "NoCheckbox",          lua = nil, kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Attr },
		{ xml = "ValueOnActivate",     lua = nil, kind = ENUM_NT_KINDS.String, form = ENUM_NT_FORMS.Attr },
		{ xml = "RestoreOnDeactivate", lua = nil, kind = ENUM_NT_KINDS.Boolean, form = ENUM_NT_FORMS.Attr },
	},
}
