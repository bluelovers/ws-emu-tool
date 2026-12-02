-- 位址清單的描述路徑查找。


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

-- 改編自 findMemoryRecords：以 re（Lua pattern）與 parentId（-1 表示僅頂層）
-- 掃描整張表（al.MemoryRecord[] 涵蓋全部子層），limit 缺省表示不限筆數。
-- 回傳 { success=true, total, limit, returned, records }，
-- 或 { success=false, error, error_code }。
function find_records(query)
	query = query or {}
	local re = query.re
	local rawPid = query.parentId

	if re == nil and rawPid == nil then
		return { success = false, error = "re or parentId required", error_code = "INVALID_PARAMS" }
	end
	if re ~= nil and type(re) ~= "string" then
		return { success = false, error = "re must be a string", error_code = "INVALID_PARAMS" }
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
		return true
	end

	local limit = query.limit
	local al = rp_get_al()
	if not al then
		return { success = false, error = "Cannot get AddressList", error_code = "CE_API_UNAVAILABLE" }
	end
	local okC, count = pcall(function() return al.Count end)
	if not okC then count = 0 end

	local records, total = {}, 0
	for i = 0, count - 1 do
		local okR, rec = pcall(function() return al.MemoryRecord[i] end)
		if okR and rec then
			local desc = tostring(rp_prop(rec, "Description") or "")
			if matches(rec, desc) then
				total = total + 1
				if limit == nil or not (#records >= limit) then
					records[#records + 1] = rec
				end
			end
		end
	end

	return { success = true, total = total, limit = limit, returned = #records, records = records }
end

-- 改編自 getMemoryRecordByPath：query 為描述條件陣列，第 1 步不設層級限制
-- （scope 為 nil），之後每步以上一步選中的 record ID 作為 parentId；
-- 每步 limit=1，取顯示順序第一筆。
-- 回傳 { success=true, path, records, record } 或
-- { success=false, error, error_code, path }；path 元素為
-- { index, parentId, matched, id, description }，失敗時保留已完成的步驟。
function get_record_by_path(query)
	if type(query) ~= "table" or #query == 0 then
		return { success = false, error = "query must be a non-empty array", error_code = "INVALID_PARAMS", path = {} }
	end

	local path, records = {}, {}
	local scope
	for i = 1, #query do
		local step = query[i]
		if type(step) ~= "table" then
			return { success = false, error = "query[" .. i .. "] must be an object", error_code = "INVALID_PARAMS", path = path }
		end
		if step.parentId ~= nil then
			return { success = false, error = "parentId is set by the path", error_code = "INVALID_PARAMS", path = path }
		end

		local q = {}
		for k, v in pairs(step) do q[k] = v end
		q.limit = 1
		q.parentId = scope

		local res = find_records(q)
		if not res.success then
			res.path = path
			return res
		end
		if res.total == 0 then
			return { success = false, error = "No match at query[" .. i .. "]", error_code = "NOT_FOUND", path = path }
		end

		local rec = res.records[1]
		local rid = rp_rec_id(rec)
		if rid == nil then
			return { success = false, error = "Matched record at query[" .. i .. "] has no id", error_code = "INTERNAL_ERROR", path = path }
		end

		table.insert(path, {
			index       = i,
			parentId    = scope,
			matched     = res.total,
			id          = rid,
			description = tostring(rp_prop(rec, "Description") or ""),
		})
		table.insert(records, rec)
		scope = rid
	end

	return { success = true, depth = #path, path = path, records = records, record = records[#records] }
end

-- 描述轉成完全比對的 pattern，並逸出其中的魔術字元（同 marked-block.lua 的 escapeName）。
function rp_plain_pattern(desc)
	return "^" .. (desc:gsub("(%W)", "%%%1")) .. "$"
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
