local configPath = {}

--回傳 Cheat Engine 的 autorun 根目錄，結尾含分隔符
function configPath.getCheatEngineAutorunDir()
	return getCheatEngineDir() .. [[autorun/]]
end

--組裝 autorun 下的路徑；scopeName 非空時作為子目錄插入
function configPath.getCheatEngineAutorunPath(filePath, scopeName)
	if scopeName ~= nil and scopeName ~= '' then
		filePath = scopeName .. [[/]] .. filePath
	end
	return configPath.getCheatEngineAutorunDir() .. filePath
end

--設定檔標準路徑：寫入 autorun/.config/ 下，scopeName 非空時作為其子目錄；
--日後新增設定檔請以本函式搭配 scopeName 建立路徑
function configPath.getConfigPath(filePath, scopeName)
	local configScope = [[.config]]
	if scopeName ~= nil and scopeName ~= '' then
		configScope = configScope .. [[/]] .. scopeName
	end
	return configPath.getCheatEngineAutorunPath(filePath, configScope)
end

return configPath
