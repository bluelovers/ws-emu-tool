-- record 子節點序列機制：列舉子節點、比對序列、依指定順序重排。
-- 順序完全由呼叫端以 desired 指定，機制不承載任何排序決策；重排以逐筆
-- appendToEntry 完成（同父重掛會把該記錄移到末尾，逐筆重掛即得指定順序），
-- desired 中原本不在 rec 下的記錄會被一併掛入。
-- 純 CE record 屬性操作，不依賴其他模組。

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
