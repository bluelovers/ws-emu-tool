-- record 子節點序列機制：列舉子節點、比對序列、依指定順序重排、依鍵排序。
-- 重排以逐筆 appendToEntry 完成（同父重掛會把該記錄移到末尾，逐筆重掛即得
-- 指定順序），desired 中原本不在 rec 下的記錄會被一併掛入；順序完全由呼叫端
-- 指定，機制不承載任何排序決策。
-- 依賴 record-path 的 rp_* 與 lib/syntax/enum 的 enumCreate；
-- 呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
local enum = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/syntax/enum.lua]])

-- record 排序鍵領域：sort by 可取用的內建鍵，成員值即 rp_prop 的屬性名
-- （呼叫端以 ENUM_RO_SORT_BY.Id 這類成員取用，屬性名不外露為魔術字串）；
-- 取鍵函式 fn 由呼叫端自備，不屬此 enum。
ENUM_RO_SORT_BY = enum.enumCreate({
	-- 依 record ID（數值升冪；無 ID 視為最小）
	Id = "ID",
	-- 依 Address 字串（字典序）
	Addr = "Address",
	-- 依 Description 字串（字典序）
	Desc = "Description",
}, "ENUM_RO_SORT_BY")

-- 取 rec 的子節點序列：以 Count/Child[] 直取，不依賴 record ID。
function ro_children(rec)
	local out = {}
	local okC, n = pcall(function() return rec.Count end)
	if not okC or type(n) ~= "number" or n <= 0 then return out end
	local ok0, ch0 = pcall(function() return rec.Child[0] end)
	local base = (ok0 and ch0 ~= nil) and 0 or 1
	for i = base, base + n - 1 do
		local ok, ch = pcall(function() return rec.Child[i] end)
		if ok and ch then out[#out + 1] = ch end
	end
	return out
end

-- 兩序列是否同序同物（以 record 參照逐一比對）。
function ro_same_order(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i] ~= b[i] then return false end
	end
	return true
end

-- 依指定順序重排 rec 的子節點：desired 為 record 陣列，順序即指定順序，
-- 須涵蓋 rec 的全部子節點（未列舉者留在原位會使比對不一致，刪除與否由
-- 呼叫端決定）。實際順序一致時不動任何記錄；逐筆重掛後仍不一致（如執行
-- 環境不支援同父搬移）回傳 false 與錯誤訊息。回傳 true 或 false, err。
function ro_apply_order(rec, desired)
	if rec == nil or desired == nil then return true end
	if ro_same_order(ro_children(rec), desired) then return true end
	for _, d in ipairs(desired) do
		local ok, e = pcall(function() d:appendToEntry(rec) end)
		if not ok then return false, tostring(e) end
	end
	if not ro_same_order(ro_children(rec), desired) then
		return false, "child order not aligned"
	end
	return true
end

-- 鍵值比較：同為 number 數值升冪，否則以 tostring 字典序；nil 視為最小。
local function ro_key_less(x, y)
	if x == nil then return y ~= nil end
	if y == nil then return false end
	if type(x) == "number" and type(y) == "number" then return x < y end
	return tostring(x) < tostring(y)
end

-- 取內建排序鍵的屬性名（by 須為 ENUM_RO_SORT_BY 的成員值，即 rp_prop 可讀
-- 的 record 屬性名）；非內建鍵回傳 nil，由 ro_sort_by 拋錯。
local function ro_sort_prop(by)
	for _, prop in enum.enumPairs(ENUM_RO_SORT_BY) do
		if prop == by then return by end
	end
	return nil
end

-- 依指定鍵穩定排序：回傳新陣列，不改動輸入 list。
-- by 為 ENUM_RO_SORT_BY 成員值（Id／Addr／Desc）或取鍵函式 fn(rec) -> key
-- （number／string，回傳 nil 視為最小）；fn 為單參取鍵函式，需要自訂比較
-- 規則（如遞減）時先自行排序出順序，再交 ro_apply_order 套用。
-- 鍵比較：同為 number 數值升冪，否則 tostring 字典序；同鍵保持輸入相對順序
-- （穩定排序，重複描述的欄位不會被打亂）。
function ro_sort_by(list, by)
	local prop
	if type(by) ~= "function" then
		prop = ro_sort_prop(by)
		if prop == nil then
			error("ro_sort_by: unknown sort by: " .. tostring(by), 2)
		end
	end
	local decorated = {}
	for i, rec in ipairs(list or {}) do
		local key
		if prop ~= nil then key = rp_prop(rec, prop) else key = by(rec) end
		decorated[i] = { rec = rec, key = key, idx = i }
	end
	table.sort(decorated, function(a, b)
		if ro_key_less(a.key, b.key) then return true end
		if ro_key_less(b.key, a.key) then return false end
		return a.idx < b.idx
	end)
	local sorted = {}
	for i, d in ipairs(decorated) do sorted[i] = d.rec end
	return sorted
end

-- 依指定鍵排序後重排 rec 的子節點：ro_sort_by 取順序、ro_apply_order 套用；
-- 回傳 true 或 false, err（同 ro_apply_order），by 不合法時拋錯（同 ro_sort_by）。
function ro_apply_sort(rec, by)
	return ro_apply_order(rec, ro_sort_by(ro_children(rec), by))
end
