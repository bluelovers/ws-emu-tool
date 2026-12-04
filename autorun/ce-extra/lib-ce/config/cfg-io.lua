local cfgIo = {}

-- CE 未提供建立目錄的 API，以 cmd 的 mkdir 建立（含多層）；
-- 目錄已存在時 cmd 回傳非 0，故成功與否交由後續寫入判定。
-- cmd 只認反斜線路徑分隔符，混合分隔符先正規化。
local function cfgIoEnsureDir(dir)
	runCommand("cmd.exe", '/c mkdir "' .. dir:gsub("/", "\\") .. '"')
end

-- 將 lines 依序寫入設定檔（覆寫既有內容）。
-- 先以原生存檔直接寫入；僅當寫入失敗（如父目錄不存在）才建立路徑後重試，
-- 重試仍失敗以 error 拋出，由呼叫端決定處理方式。
function cfgIo.saveCfgLines(filePath, lines)
	local list = createStringlist()
	for i = 1, #lines do
		list.add(lines[i])
	end
	local ok, saved = pcall(list.saveToFile, filePath)
	if not ok or saved == false then
		local dir = filePath:match("^(.*)[/\\][^/\\]*$")
		if dir ~= nil then cfgIoEnsureDir(dir) end
		ok, saved = pcall(list.saveToFile, filePath)
		if not ok then error(saved, 2) end
		if saved == false then
			error("cfgIo.saveCfgLines failed: " .. filePath, 2)
		end
	end
end

-- 讀取 "key = value" 行的設定檔為對應表；檔案不存在或讀取失敗回傳 nil。
function cfgIo.loadKeyValue(filePath)
	local list = createStringlist()
	if not list.loadFromFile(filePath) then return nil end
	local map = {}
	for line in list.getText():gmatch("[^\r\n]+") do
		local key, value = line:match("^%s*(%S+)%s*=%s*(.-)%s*$")
		if key ~= nil then map[key] = value end
	end
	return map
end

return cfgIo
