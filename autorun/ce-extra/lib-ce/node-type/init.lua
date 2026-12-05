-- node-type 載入檔：集中管理各節點定義的載入，呼叫端只需 dofile 本檔。
-- core.lua（含 options.lua）由各節點檔案自行補載，此處不重複引入。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/MemoryRecord.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/DropDownList.lua]])

local ntEnum = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/syntax/enum.lua]])
local ntTagFields = {}
for ntTag in pairs(NT_TYPES) do
	ntTagFields[ntTag] = ntTag
end

-- 已註冊節點（NT_TYPES）的 tag：
-- 各節點檔載入時註冊，structure 腳本以 ENUM_NT_TAGS.<tag> 取用。
-- 載入當下的快照：事後才新增的節點檔不會自動反映，重新執行本檔即可重建。
ENUM_NT_TAGS = ntEnum.enumCreate(ntTagFields, "ENUM_NT_TAGS")
