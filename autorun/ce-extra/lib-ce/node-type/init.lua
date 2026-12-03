-- node-type 載入檔：集中管理各節點定義的載入，呼叫端只需 dofile 本檔。
-- core.lua（含 options.lua）由各節點檔案自行補載，此處不重複引入。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/MemoryRecord.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/DropDownList.lua]])
