-- node-type 欄位 kind（寫入型別）的已知值 enum，單一事實來源：
-- 節點定義（MemoryRecord.lua / DropDownList.lua 的 kind 欄位）與
-- core.lua 的驗證、寫入分支都引用此處，改名只改這一個檔案。
-- 鍵為可識別名稱，值為規格字面值（與既有定義完全相同）。
-- kind 屬開放集合：未註冊值由 core.node_def 放行、原樣通過；
-- 此 enum 供定義與已知分支（Boolean / Flags）取用。與 form 分屬不同領域，
-- 不共用同一個 enum。
local enum = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/syntax/enum.lua")

return enum.enumCreate({
	-- 原樣寫入：值不做任何轉換，直接寫入 record 屬性。
	String = "string",
	-- 布林寫入：接受布林值與 "1"/"0"、"true"/"false"，其餘值寫入當下拋錯。
	Boolean = "boolean",
	-- 集合字串寫入：解析為選項集合後，依欄位 values 排序序列化。
	Flags = "flags",
}, "ENUM_NT_KINDS")
