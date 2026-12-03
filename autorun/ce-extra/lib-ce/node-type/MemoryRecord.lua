-- MemoryRecord（CT 的 CheatEntry）節點：CT 元素／屬性直接對應 record 自身屬性，
-- 無內容載體；子層 CheatEntries 不屬本節點，由呼叫端以 appendToEntry 組裝。
-- CT 的 <ID> 為唯讀（Lua ID 不可寫），不列入定義。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/core.lua]])

NT_TYPES.MemoryRecord = {
	element = "CheatEntry",
	fields = {
		{ xml = "Description",  lua = "Description",   kind = "string",  form = "elem" },
		{ xml = "GroupHeader",  lua = "IsGroupHeader", kind = "boolean", form = "elem" },
		{ xml = "VariableType", lua = "VarType",       kind = "string",  form = "elem" },
		{ xml = "ShowAsHex",    lua = "ShowAsHex",     kind = "boolean", form = "elem" },
		{ xml = "ShowAsSigned", lua = "ShowAsSigned",  kind = "boolean", form = "elem" },
		{ xml = "Address",      lua = "Address",       kind = "string",  form = "elem" },
		-- CT 以 6 位 hex 文字存（如 8080FF）；CE Lua 側 Color 為 integer，寫入轉換待實測。
		{ xml = "Color",        lua = "Color",         kind = "string",  form = "elem" },
		-- Options；values 依 CE Lua 文件（AI_Context/CE_LUA_Documentation.md）收錄完整 7 個已知值
		{
			xml = "Options",
			lua = "Options",
			kind = "flags",
			form = "elem-attrs",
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
		-- MemoryRecord 的 attr 系列：CE Lua 文件未收錄，lua 欄位屬推測
		{ xml = "NoCheckbox",          lua = "NoCheckbox",          kind = "boolean", form = "attr" },
		{ xml = "ValueOnActivate",     lua = "ValueOnActivate",     kind = "string",  form = "attr" },
		{ xml = "RestoreOnDeactivate", lua = "RestoreOnDeactivate", kind = "boolean", form = "attr" },
	},
}
