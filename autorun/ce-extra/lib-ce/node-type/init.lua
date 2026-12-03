-- node-type 載入檔：集中管理各節點定義的載入，呼叫端只需 dofile 本檔。
-- core.lua（含 options.lua）由各節點檔案自行補載，此處不重複引入。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/MemoryRecord.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/DropDownList.lua]])

-- NT_TYPES 的鍵即已註冊的節點 tag；各節點檔載入完畢後，以「鍵值同名」的欄位
-- 自動凍結成唯讀 enum。呼叫端寫 ENUM_NT_TAGS.MemoryRecord 取得 tag，拼錯或引用
-- 未註冊的 tag 會在讀取當下拋錯，而不是靜默傳 nil。
-- 這是載入當下的快照：事後才新增的節點檔不會自動反映，重新執行本檔即可重建。
local ntEnum = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/syntax/enum.lua]])
local ntTagFields = {}
for ntTag in pairs(NT_TYPES) do
	ntTagFields[ntTag] = ntTag
end
ENUM_NT_TAGS = ntEnum.enumCreate(ntTagFields, "ENUM_NT_TAGS")
