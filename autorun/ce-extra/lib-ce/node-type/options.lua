-- Options（flags 集合字串）輔助：解析既有設定值與合併多組選項。
-- 值格式與 CE Lua 側一致："[moHideChildren, moRecursiveSetValue]"；
-- 裸名（無方括號）視為單一選項。純字串邏輯，不接觸 record。

-- 解析選項值為名稱陣列；nil / 空字串回傳空陣列，保留原有順序。
function opt_parse(v)
	if v == nil then return {} end
	if type(v) == "table" then return v end
	if type(v) ~= "string" then error("invalid options value: " .. tostring(v), 2) end
	local s = v:match("^%[(.*)%]$") or v
	local out = {}
	for name in s:gmatch("[^,]+") do
		name = name:match("^%s*(.-)%s*$")
		if name ~= "" then out[#out + 1] = name end
	end
	return out
end

-- 合併多組選項（字串或已解析陣列皆可），回傳 flags 字串。
-- 同名選項只保留首次出現的順序，重複項忽略。
function opt_merge(...)
	local seen, order = {}, {}
	for i = 1, select("#", ...) do
		for _, name in ipairs(opt_parse((select(i, ...)))) do
			if not seen[name] then
				seen[name] = true
				order[#order + 1] = name
			end
		end
	end
	return "[" .. table.concat(order, ", ") .. "]"
end

-- 從選項值移除指定名稱（字串或陣列），回傳 flags 字串；未列出的名稱忽略。
function opt_remove(v, remove)
	local drop = {}
	for _, name in ipairs(opt_parse(remove)) do drop[name] = true end
	local out = {}
	for _, name in ipairs(opt_parse(v)) do
		if not drop[name] then out[#out + 1] = name end
	end
	return "[" .. table.concat(out, ", ") .. "]"
end
