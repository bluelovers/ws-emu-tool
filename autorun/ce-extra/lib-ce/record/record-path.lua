-- 位址清單的 record 存取（屬性讀取、扁平走訪、描述取得）與描述路徑查找。

local textCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/text/text-common.lua]])
local tableCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/table/table-common.lua]])

function rp_get_al()
	local ok, al = pcall(getAddressList)
	if not ok or not al then return nil end
	return al
end

-- 數值化 id 樣值（number 與數字字串），其餘回傳 nil。
function rp_id(v)
	if type(v) == "number" then return v end
	if type(v) == "string" then return tonumber(v) end
	return nil
end

-- 安全讀取屬性；CE 拒絕存取或屬性不存在時回傳 nil。
function rp_prop(rec, name)
	local ok, v = pcall(function() return rec[name] end)
	return ok and v or nil
end

-- 取得 record 的數值 ID；無 ID（部分群組標頭）回傳 nil。
function rp_rec_id(rec)
	return rp_id(rp_prop(rec, "ID"))
end

-- 描述文字；無描述或屬性不可讀時回傳空字串。
function rp_desc(rec)
	return tostring(rp_prop(rec, "Description") or "")
end

-- 扁平走訪位址清單的全部記錄（al.MemoryRecord[] 涵蓋全部子層）；
-- Count 與索引讀取以 pcall 保護，取不到的項目直接略過。
function rp_walk(al, fn)
	local okC, count = pcall(function() return al.Count end)
	if not okC then count = 0 end
	for i = 0, count - 1 do
		local okR, rec = pcall(function() return al.MemoryRecord[i] end)
		if okR and rec then fn(rec) end
	end
end

-- 改編自 findMemoryRecords：以 re（Lua pattern）、parentId（-1 表示僅頂層）、
-- addr（位址比對）與 fn（自訂 predicate）掃描整張表（al.MemoryRecord[] 涵蓋
-- 全部子層），limit 缺省表示不限筆數；指定的條件彼此為 AND 關係。
-- fn 以 pcall 呼叫，簽章 fn(rec, desc)，回傳真值代表匹配；fn 拋錯時整筆查詢
-- 以 FN_ERROR 失敗回報，不靜默略過。
-- 回傳 { success=true, total, limit, returned, records }，
-- 或 { success=false, error, error_code }。
function find_records(query)
	query = query or {}
	local re = query.re
	local rawPid = query.parentId
	local addr = query.addr
	local fn = query.fn

	if re == nil and rawPid == nil and addr == nil and fn == nil then
		return { success = false, error = "re, parentId, addr or fn required", error_code = "INVALID_PARAMS" }
	end
	if re ~= nil and type(re) ~= "string" then
		return { success = false, error = "re must be a string", error_code = "INVALID_PARAMS" }
	end
	if addr ~= nil and type(addr) ~= "string" and type(addr) ~= "number" then
		return { success = false, error = "addr must be a string or number", error_code = "INVALID_PARAMS" }
	end
	if fn ~= nil and type(fn) ~= "function" then
		return { success = false, error = "fn must be a function", error_code = "INVALID_PARAMS" }
	end

	local wantedParent, topLevel = nil, false
	if rawPid ~= nil then
		local pid = rp_id(rawPid)
		if pid == nil then
			return { success = false, error = "parentId must be a number", error_code = "INVALID_PARAMS" }
		end
		if pid == -1 then topLevel = true else wantedParent = pid end
	end

	-- 先探測一次 pattern，讓格式錯誤在掃描前就回報。
	if re ~= nil and not pcall(function() string.find("", re) end) then
		return { success = false, error = "Invalid Lua pattern: " .. re, error_code = "INVALID_PARAMS" }
	end

	local function matches(rec, desc)
		if wantedParent ~= nil then
			if rp_rec_id(rp_prop(rec, "Parent")) ~= wantedParent then return false end
		elseif topLevel then
			if rp_prop(rec, "Parent") ~= nil then return false end
		end
		if re ~= nil and not string.find(desc, re) then return false end
		if addr ~= nil then
			local a = rp_prop(rec, "Address")
			if a == nil or tostring(a) ~= tostring(addr) then return false end
		end
		if fn ~= nil then
			local okf, pass = pcall(fn, rec, desc)
			if not okf then return false, "fn raised: " .. tostring(pass) end
			if not pass then return false end
		end
		return true
	end

	local limit = query.limit
	local al = rp_get_al()
	if not al then
		return { success = false, error = "Cannot get AddressList", error_code = "CE_API_UNAVAILABLE" }
	end

	local records, total, fn_error = {}, 0, nil
	rp_walk(al, function(rec)
		if fn_error ~= nil then return end
		local hit, fn_err = matches(rec, rp_desc(rec))
		if not hit and fn_err ~= nil then
			fn_error = { success = false, error = fn_err, error_code = "FN_ERROR" }
			return
		end
		if hit then
			total = total + 1
			if limit == nil or not (#records >= limit) then
				records[#records + 1] = rec
			end
		end
	end)
	if fn_error ~= nil then return fn_error end

	return { success = true, total = total, limit = limit, returned = #records, records = records }
end

-- path 標準化：將各種步驟形式統一為核心可判定的正規形，並完成全部
-- 入場驗證；核心邏輯只接受正規形。接受形式：
--   "*" / "**"                  萬用字串
--   { wildcard = "*" | "**" }   明示萬用（正規化為對應萬用字串）
--   { text = "描述" }           明示純文字，精確比對（正規化為錨定 re）
--   { re = ..., ... }           條件物件（同 find_records 欄位）
-- 條件物件另支援 addr（位址，字串或數字）與 fn（自訂 predicate，
-- 簽章 fn(rec, desc)，回傳真值匹配）；各條件彼此為 AND 關係。
-- text 與 wildcard 互斥，亦不得與 re 併用；wildcard 步驟僅允許 wildcard 鍵。
-- 驗證：query 為非空陣列、maxDepth 為非負整數（預設 2）、步驟不得設
-- parentId、** 不得收尾且其後僅可接條件步驟（正規化後判定）。
-- 回傳 { success=true, query }（query 為含 maxDepth 的正規化陣列）
-- 或 { success=false, error, error_code }。
function rp_normalize_path(query)
	if type(query) ~= "table" or #query == 0 then
		return { success = false, error = "query must be a non-empty array", error_code = "INVALID_PARAMS" }
	end

	local maxDepth = query.maxDepth
	if maxDepth == nil then maxDepth = 2 end
	if type(maxDepth) ~= "number" or maxDepth < 0 or maxDepth % 1 ~= 0 then
		return { success = false, error = "maxDepth must be a non-negative integer", error_code = "INVALID_PARAMS" }
	end

	local out = {}
	for i = 1, #query do
		local step = query[i]
		if step == "*" or step == "**" then
			out[i] = step
		elseif type(step) == "table" then
			if step.parentId ~= nil then
				return { success = false, error = "parentId is set by the path", error_code = "INVALID_PARAMS" }
			end
			if step.fn ~= nil and type(step.fn) ~= "function" then
				return { success = false, error = "fn must be a function at query[" .. i .. "]", error_code = "INVALID_PARAMS" }
			end
			if step.addr ~= nil and type(step.addr) ~= "string" and type(step.addr) ~= "number" then
				return { success = false, error = "addr must be a string or number at query[" .. i .. "]", error_code = "INVALID_PARAMS" }
			end
			local has_text = step.text ~= nil
			local has_wc = step.wildcard ~= nil
			if has_text and has_wc then
				return { success = false, error = "text and wildcard are mutually exclusive at query[" .. i .. "]", error_code = "INVALID_PARAMS" }
			end
			if has_wc then
				if step.wildcard ~= "*" and step.wildcard ~= "**" then
					return { success = false, error = "query[" .. i .. "].wildcard must be * or **", error_code = "INVALID_PARAMS" }
				end
				for k in pairs(step) do
					if k ~= "wildcard" then
						return { success = false, error = "wildcard step at query[" .. i .. "] must only contain the wildcard key", error_code = "INVALID_PARAMS" }
					end
				end
				out[i] = step.wildcard
			elseif has_text then
				if type(step.text) ~= "string" then
					return { success = false, error = "query[" .. i .. "].text must be a string", error_code = "INVALID_PARAMS" }
				end
				if step.re ~= nil then
					return { success = false, error = "text and re are mutually exclusive at query[" .. i .. "]", error_code = "INVALID_PARAMS" }
				end
				local q = tableCommon.shallowCopy(step)
				q.text = nil
				q.re = rp_plain_pattern(step.text)
				out[i] = q
			else
				out[i] = tableCommon.shallowCopy(step)
			end
		else
			return { success = false, error = "query[" .. i .. "] must be an object, * / ** or { text = ... } / { wildcard = ... }", error_code = "INVALID_PARAMS" }
		end
	end

	-- 萬用配置檢查：** 不得收尾，且其後僅可接條件步驟。
	for i = 1, #out do
		if out[i] == "**" then
			if i == #out then
				return { success = false, error = "path must not end with **", error_code = "INVALID_PARAMS" }
			end
			local nxt = out[i + 1]
			if nxt == "*" or nxt == "**" then
				return { success = false, error = "** cannot be followed by a wildcard at query[" .. (i + 1) .. "]", error_code = "INVALID_PARAMS" }
			end
		end
	end

	out.maxDepth = maxDepth
	return { success = true, query = out }
end

-- 萬用路徑回溯搜尋核心：先以 rp_normalize_path 標準化，核心只處理正規形；
-- query 規則與回傳見 get_record_by_path。
-- all=false 取第一筆完整匹配即停；all=true 收集全部完整匹配。
local function path_query(query, all)
	local norm = rp_normalize_path(query)
	if not norm.success then
		return { success = false, error = norm.error, error_code = norm.error_code, path = {} }
	end
	query = norm.query
	local maxDepth = query.maxDepth

	local path, recs, results = {}, {}, {}
	local deepest, attempted_max = {}, 0

	-- 堆疊一筆路徑（rec 非 nil 時同步 records）；同步記錄最深部分路徑。
	local function push(entry, rec)
		path[#path + 1] = entry
		if rec ~= nil then recs[#recs + 1] = rec end
		if #path > #deepest then deepest = tableCommon.shallowCopy(path) end
	end

	local function pop(rec)
		path[#path] = nil
		if rec ~= nil then recs[#recs] = nil end
	end

	-- 惰性建立索引：扁平清單與 parent ID → 子記錄（顯示順序），供萬用步驟走訪。
	local flat, kids
	local function ensure_index()
		if flat ~= nil then return true end
		local al = rp_get_al()
		if not al then return false end
		flat, kids = {}, {}
		rp_walk(al, function(rec)
			flat[#flat + 1] = rec
			local pid = rp_rec_id(rp_prop(rec, "Parent"))
			if pid ~= nil then
				local bucket = kids[pid]
				if bucket == nil then bucket = {}; kids[pid] = bucket end
				bucket[#bucket + 1] = rec
			end
		end)
		return true
	end

	local search
	function search(i, scope_id)
		if i > #query then
			local hit = { depth = #path, path = tableCommon.shallowCopy(path), records = tableCommon.shallowCopy(recs), record = recs[#recs] }
			if all then
				results[#results + 1] = hit
				return false -- 收集後回溯，繼續探索其餘分支
			end
			results[1] = hit
			return true -- 已取得第一筆，停止回溯
		end
		if i > attempted_max then attempted_max = i end
		local step = query[i]

		if step == "**" then
			-- 先試跳 0 層（錨點不變）。
			push({ index = i, parentId = scope_id, id = scope_id, wildcard = "**", description = "**" }, nil)
			local ok, serr = search(i + 1, scope_id)
			pop(nil)
			if ok == nil then return nil, serr end
			if ok then return true end
			-- 再試 1..maxDepth 層：每層依顯示順序展開子記錄。
			if scope_id ~= nil then
				if not ensure_index() then
					return nil, { success = false, error = "Cannot get AddressList", error_code = "CE_API_UNAVAILABLE" }
				end
				local frontier = { scope_id }
				for _ = 1, maxDepth do
					local nxt = {}
					for _, fid in ipairs(frontier) do
						for _, ch in ipairs(kids[fid] or {}) do
							local cid = rp_rec_id(ch)
							if cid ~= nil then
								nxt[#nxt + 1] = cid
								push({ index = i, parentId = scope_id, id = cid, wildcard = "**", description = "**" }, nil)
								local okd, serr = search(i + 1, cid)
								pop(nil)
								if okd == nil then return nil, serr end
								if okd then return true end
							end
						end
					end
					if #nxt == 0 then break end
					frontier = nxt
				end
			end
			return false
		end

		if step == "*" then
			if not ensure_index() then
				return nil, { success = false, error = "Cannot get AddressList", error_code = "CE_API_UNAVAILABLE" }
			end
			local cands = (scope_id == nil) and flat or (kids[scope_id] or {})
			for _, rec in ipairs(cands) do
				local rid = rp_rec_id(rec)
				if rid ~= nil then
					push({
						index = i,
						parentId = scope_id,
						matched = #cands,
						id = rid,
						wildcard = "*",
						description = rp_desc(rec),
					}, rec)
					local ok, serr = search(i + 1, rid)
					pop(rec)
					if ok == nil then return nil, serr end
					if ok then return true end
				end
			end
			return false
		end

		-- 條件步驟：回溯需完整匹配清單，忽略呼叫端的 limit。
		local q = tableCommon.shallowCopy(step)
		q.limit = nil
		q.parentId = scope_id
		local res = find_records(q)
		if not res.success then return nil, res end
		for _, rec in ipairs(res.records) do
			local rid = rp_rec_id(rec)
			if rid ~= nil then
				push({
					index = i,
					parentId = scope_id,
					matched = res.total,
					id = rid,
					description = rp_desc(rec),
				}, rec)
				local ok, serr = search(i + 1, rid)
				pop(rec)
				if ok == nil then return nil, serr end
				if ok then return true end
			end
		end
		return false
	end

	local ok, err = search(1, nil)
	if ok == nil then
		if err.path == nil then err.path = tableCommon.shallowCopy(deepest) end
		return err
	end
	if all then
		return { success = true, total = #results, results = results }
	end
	if ok then
		local r = results[1]
		return { success = true, depth = r.depth, path = r.path, records = r.records, record = r.record }
	end
	return { success = false, error = "No match at query[" .. attempted_max .. "]",
		error_code = "NOT_FOUND", path = tableCommon.shallowCopy(deepest) }
end

-- 改編自 getMemoryRecordByPath：query 先經 rp_normalize_path 標準化並驗證，
-- 核心只處理正規形步驟。步驟形式：
--   "*" / "**"                 萬用：* 匹配任一單層；** 跳過 0..maxDepth 層
--                              （query.maxDepth 預設 2，即 0..2 層）
--   { wildcard = "*" | "**" }  明示萬用（與字串形式等價）
--   { text = "描述" }          明示純文字精確比對（消解與萬用的曖昧）
--   { re = ..., ... }          條件物件（同 find_records 查詢欄位）
--   { addr = ... }             條件：位址字串或數字與 record 的 Address 相等
--   { fn = function }          條件：自訂 predicate，簽章 fn(rec, desc)，回傳真值匹配
-- 各條件欄位（re / addr / fn / text）彼此為 AND 關係；fn 拋錯時以
-- FN_ERROR 回報，不靜默略過。
-- 萬用限制："**" 不得為最後一步；"**" 之後僅可接條件步驟（不得接萬用）。
-- 條件步驟沿用 find_records：第 1 步不設層級限制（scope 為 nil），
-- 之後每步以上一步選中的 record ID 作為 parentId；同層匹配多筆時
-- 依顯示順序回溯嘗試，忽略 step.limit，全部失敗才回傳 NOT_FOUND。
-- 回傳 { success=true, depth, path, records, record } 或
-- { success=false, error, error_code, path }；path 元素為
-- { index, parentId, matched, id, description, wildcard? }，
-- 萬用步驟帶 wildcard="*" 或 "**"（"**" 的 id 為跳層後的錨點 record ID，
-- description 為 "**"）；失敗時保留最深的部分路徑。
function get_record_by_path(query)
	return path_query(query, false)
end

-- 同 get_record_by_path 的查詢與萬用規則，回傳所有完整匹配：
-- { success=true, total, results }，results 各元素為
-- { depth, path, records, record }；無匹配時 success=true、total=0，
-- 結果依 DFS 顯示順序排列。
function get_record_by_path_all(query)
	return path_query(query, true)
end

-- 描述轉成完全比對的 pattern：錨定首尾並逸出魔術字元；逸出與
-- marked-block.lua 共用 lib/text/text-common.lua 的 escapePattern。
function rp_plain_pattern(desc)
	return "^" .. textCommon.escapePattern(desc) .. "$"
end

-- 取 base 相對位址（base 後接 +0xHEX 形式）的十六進位值；格式不符回傳 nil。
function rp_offset_of(base, addr)
	if type(addr) ~= "string" then return nil end
	if addr:sub(1, #base) ~= base then return nil end
	if addr:sub(#base + 1, #base + 1) ~= "+" then return nil end
	local hex = addr:sub(#base + 2):gsub("^0[xX]", "")
	return tonumber(hex, 16)
end

-- rec 是否位於 root_id 子樹內（沿 Parent 鏈上溯）。
-- 祖先缺 ID 時不匹配：寧可漏判也不誤刪（fail-safe）。
function rp_is_under(rec, root_id)
	local p = rp_prop(rec, "Parent")
	while p do
		local pid = rp_prop(p, "ID")
		if pid ~= nil and pid == root_id then return true end
		p = rp_prop(p, "Parent")
	end
	return false
end
