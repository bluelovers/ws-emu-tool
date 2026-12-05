-- Options（flags 集合字串）輔助：解析既有設定值、合併與移除選項。
-- 值格式與 CE Lua 側一致："[moHideChildren, moRecursiveSetValue]"；
-- 裸名（無方括號）視為單一選項。純字串邏輯，不接觸 record。
--
-- 新版（opt_parse / opt_merge / opt_remove）：一律回傳具名屬性表
-- （{ moHideChildren = true, ... }），過程中不做排序。
-- 排序只發生在寫入序列化（opt_format）：依欄位定義的 values 排出
-- flags 字串，不保留輸入的既有排序；values 由呼叫端自欄位定義取得
-- （如 NT_TYPES.MemoryRecord 的 Options.values），可為陣列或 ENUM_* 唯讀代理。
-- 依賴 lib/syntax/enum 的 enumPairs；呼叫端未先載入時自行補載。
local enum = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/syntax/enum.lua]])
-- 舊版（*_list）：保留輸入順序的陣列邏輯，僅供仍需原順序的既有呼叫端。

-- 共用：字串拆解（去方括號、依逗號切斷、去空白），回傳名稱陣列。
-- nil / 空字串回傳空陣列；表輸入原樣回傳（視為已解析）。
local function split_flags(v)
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

-- 共用：名稱陣列串接為 flags 字串。
local function join_flags(names)
	return "[" .. table.concat(names, ", ") .. "]"
end

-- 舊版：解析選項值為名稱陣列，保留原有順序。
function opt_parse_list(v)
	return split_flags(v)
end

-- 舊版：合併多組選項（字串或已解析陣列皆可），回傳 flags 字串。
-- 同名選項只保留首次出現的順序，重複項忽略。
function opt_merge_list(...)
	local seen, order = {}, {}
	for i = 1, select("#", ...) do
		for _, name in ipairs(opt_parse_list((select(i, ...)))) do
			if not seen[name] then
				seen[name] = true
				order[#order + 1] = name
			end
		end
	end
	return join_flags(order)
end

-- 舊版：從選項值移除指定名稱（字串或陣列），回傳 flags 字串；未列出的名稱忽略。
function opt_remove_list(v, remove)
	local drop = {}
	for _, name in ipairs(opt_parse_list(remove)) do drop[name] = true end
	local out = {}
	for _, name in ipairs(opt_parse_list(v)) do
		if not drop[name] then out[#out + 1] = name end
	end
	return join_flags(out)
end

-- 新版：解析選項值為具名屬性表（{ name = true }）；nil / 空字串回傳空表。
-- 陣列輸入視為未解析結果轉為具名表，其餘表輸入原樣回傳。
function opt_parse(v)
	if type(v) == "table" and v[1] == nil then return v end
	local out = {}
	for _, name in ipairs(split_flags(v)) do out[name] = true end
	return out
end

-- 新版：合併多組選項（字串、陣列或具名表皆可），回傳具名表；重複項忽略。
-- 不排序（排序屬寫入序列化，見 opt_format）。
function opt_merge(...)
	local set = {}
	for i = 1, select("#", ...) do
		for name in pairs(opt_parse((select(i, ...)))) do set[name] = true end
	end
	return set
end

-- 新版：從選項值移除指定名稱，回傳具名表；不排序。
function opt_remove(v, remove)
	local drop = opt_parse(remove)
	local set = {}
	for name in pairs(opt_parse(v)) do
		if not drop[name] then set[name] = true end
	end
	return set
end

-- values 迭代器：enum（enumCreate 的唯讀代理）以 enum.enumPairs 取——唯讀
-- 代理在 Lua 5.1 的 raw ipairs 下取不到項目；其餘（陣列／nil）沿用 ipairs。
-- enum 以陣列建立時，來源索引升冪即定義順序。
local function opt_values_iter(values)
	if values == nil then return ipairs({}) end
	local ok, iter, state, ctl = pcall(enum.enumPairs, values)
	if ok then return iter, state, ctl end
	return ipairs(values)
end

-- 寫入序列化：具名表轉 flags 字串，依 values 定義排序；
-- values 未收錄的名稱依遭遇順序墊在尾端。
function opt_format(set, values)
	local out, seen = {}, {}
	for _, name in opt_values_iter(values) do
		if set[name] then out[#out + 1] = name end
		seen[name] = true
	end
	for name in pairs(set) do
		if not seen[name] then out[#out + 1] = name end
	end
	return join_flags(out)
end
