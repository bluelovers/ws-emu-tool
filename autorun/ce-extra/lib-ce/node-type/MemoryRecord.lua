-- MemoryRecord（CT 的 CheatEntry）節點：CT 元素／屬性直接對應 record 自身屬性，
-- 無內容載體；子層 CheatEntries 不屬本節點，由呼叫端以 appendToEntry 組裝。
-- CT 的 <ID> 為唯讀（Lua ID 不可寫），不列入定義。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/core.lua]])

NT_TYPES.MemoryRecord = {
	fields = {
		{ xml = "Description", lua = "Description", kind = "string" },
		{ xml = "Options", lua = "Options", kind = "flags" },
		{ xml = "GroupHeader", lua = "IsGroupHeader", kind = "boolean" },
		{ xml = "VariableType", lua = "VarType", kind = "string" },
		{ xml = "ShowAsHex", lua = "ShowAsHex", kind = "boolean" },
		{ xml = "ShowAsSigned", lua = "ShowAsSigned", kind = "boolean" },
		{ xml = "Address", lua = "Address", kind = "string" },
	},
}
