-- 結構建立的 record 共用工具：路徑查找、扁平走訪、描述讀取、掛載、
-- 子層列舉、退役剪枝、同步計數，以及 spec 建立／原位更新否則建立／
-- 子節點同步等機制；命名、位址與保底選項等結構規則由各 structure 腳本自持。
-- 依賴 record-path 的 rp_* 與 get_record_by_path、node-type 的 nt_* 與 opt_merge；
-- 呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/init.lua]])

-- 路徑查找（cmd_get_memory_record_by_path 方式）；query 支援 "*"／"**"
-- 萬用、{ text = ... }／{ wildcard = ... } 明示形式與 query.maxDepth
-- （** 最大跳層，預設 2），規則見 get_record_by_path。
-- 失敗時錯誤訊息帶已完成路徑。
function rt_path_get(query)
	local res = get_record_by_path(query)
	if not res.success then
		local parts = {}
		for _, e in ipairs(res.path or {}) do parts[#parts + 1] = e.description end
		error(string.format("record path not found (%s): [%s]",
			tostring(res.error_code or res.error), table.concat(parts, " > ")), 2)
	end
	return res.record
end

-- 扁平走訪位址清單（al.MemoryRecord[] 涵蓋全部子層）；取不到清單時拋錯。
function rt_each(fn)
	local al = rp_get_al()
	if not al then error("cannot get address list", 2) end
	local okC, n = pcall(function() return al.Count end)
	if not okC then n = 0 end
	for i = 0, n - 1 do
		local okR, rec = pcall(function() return al.MemoryRecord[i] end)
		if okR and rec then fn(rec) end
	end
end

-- 描述文字；無描述或屬性不可讀時回傳空字串。
function rt_desc(rec)
	return tostring(rp_prop(rec, "Description") or "")
end

-- 確保節點掛在目標父層下（已在位則不動，避免無謂搬移）。
function rt_ensure_parent(rec, parent)
	if parent == nil then return end
	local cur = rp_prop(rec, "Parent")
	if cur == parent then return end
	local cid, pid = rp_rec_id(cur), rp_rec_id(parent)
	if cid ~= nil and cid == pid then return end
	rec:appendToEntry(parent)
end

-- 子記錄清單：以 Count/Child[] 直取，不依賴 record ID。
function rt_children(rec)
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

-- 退役剪枝：只保留集合中最上層者（父已在集合內者由父的刪除一併移除）；
-- 祖先缺 ID 時不視為已被涵蓋（fail-safe：寧可多刪一次也不留殘層）。
function rt_topmost(records)
	local in_set = {}
	for _, r in ipairs(records) do
		local id = rp_prop(r, "ID")
		if id ~= nil then in_set[id] = true end
	end
	local out = {}
	for _, r in ipairs(records) do
		local covered = false
		local p = rp_prop(r, "Parent")
		while p do
			local pid = rp_prop(p, "ID")
			if pid ~= nil and in_set[pid] then
				covered = true
				break
			end
			p = rp_prop(p, "Parent")
		end
		if not covered then out[#out + 1] = r end
	end
	return out
end

-- 同步計數器：建立／更新／刪除／錯誤統一計數；try 包裝失敗只計錯不中斷。
function rt_counter()
	local c = { created = 0, updated = 0, errors = 0, first_error = nil, removed = 0, removed_total = 0 }

	-- 記錄一次失敗（保留第一則錯誤訊息）。
	function c:fail(e)
		self.errors = self.errors + 1
		if self.first_error == nil then self.first_error = tostring(e) end
	end

	-- 嘗試執行：只計錯誤，不計建立／更新。
	function c:try(fn)
		local ok, e = pcall(fn)
		if not ok then self:fail(e) end
		return ok
	end

	-- 嘗試建立：成功另計入 created。
	function c:try_create(fn)
		local ok = self:try(fn)
		if ok then self.created = self.created + 1 end
		return ok
	end

	-- 嘗試更新：成功另計入 updated。
	function c:try_update(fn)
		local ok = self:try(fn)
		if ok then self.updated = self.updated + 1 end
		return ok
	end

	-- 刪除單一記錄；失敗只不計入成功數。
	function c:remove(r)
		self.removed_total = self.removed_total + 1
		if pcall(function() r:delete() end) then
			self.removed = self.removed + 1
		end
	end

	return c
end

-- 群組標頭類 spec：群組標頭 + 既有設定併入保留，floor 為必含的保底選項。
function rt_group_spec(desc, opts, floor)
	return { Description = desc, GroupHeader = true, Options = opt_merge(opts, floor) }
end

-- 角色節點標頭 spec：僅 floor 保底選項，不併入既有設定。
function rt_header_spec(desc, floor)
	return rt_group_spec(desc, nil, floor)
end

-- 原位更新否則建立：existing 非 nil 時原位寫入 spec 並掛到 parent；
-- 否則在 parent 下建立（parent 為 nil 時不建立，回傳 nil）。
-- 回傳 record；更新／建立與失敗皆計入 c，不中斷後續。
function rt_ensure(c, existing, tag, spec, parent)
	if existing ~= nil then
		c:try_update(function()
			nt_write(tag, existing, spec)
			rt_ensure_parent(existing, parent)
		end)
		return existing
	end
	if parent == nil then return nil end
	local rec
	c:try_create(function()
		rec = nt_create(tag, spec, parent)
	end)
	return rec
end

-- 子節點同步：依計畫對應既有子節點——同描述原位更新、缺者建立、計畫外
-- 多餘者直接刪除；計畫項目以 spec.Description 對應，spec 寫入節點，
-- after(rec, item) 於寫入後補寫（可 nil）。失敗只計錯不中斷。
function rt_sync_children(c, tag, parent, plan, after)
	local by_desc = {}
	for _, ch in ipairs(rt_children(parent)) do
		local d = tostring(rp_prop(ch, "Description") or "")
		local bucket = by_desc[d]
		if bucket == nil then bucket = {}; by_desc[d] = bucket end
		bucket[#bucket + 1] = ch
	end
	for _, item in ipairs(plan) do
		local bucket = by_desc[tostring(item.spec.Description or "")]
		local fr = bucket and table.remove(bucket, 1)
		if fr ~= nil then
			c:try_update(function()
				nt_write(tag, fr, item.spec)
				if after then after(fr, item) end
			end)
		else
			c:try_create(function()
				local rec = nt_create(tag, item.spec, parent)
				if after then after(rec, item) end
			end)
		end
	end
	for _, bucket in pairs(by_desc) do
		for _, ch in ipairs(bucket) do c:remove(ch) end
	end
end
