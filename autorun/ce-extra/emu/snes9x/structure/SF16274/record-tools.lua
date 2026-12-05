-- 結構建立的 record 共用工具：路徑查找、扁平走訪、三位數索引解讀、掛載、
-- 子層列舉、退役剪枝、同步計數，以及 spec 建立／原位更新否則建立／
-- 子節點同步與順序對齊等機制；根描述、步長、模板編號與保底選項等結構決策由各
-- structure 腳本自持，描述取得一律用 record-path 的 rp_desc。
-- 依賴 record-path 的 rp_* 與 get_record_by_path、node-type 的 nt_* 與 opt_merge、
-- lib/table 的 shallowCopy；呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/init.lua]])
local tableCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/table/table-common.lua]])
-- 依賴 snes9x 的基準位址與位址重基（rt_subtree_plan / rt_plan_spec）。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/snes9x-shared.lua]])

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
	rp_walk(al, fn)
end

-- 描述開頭的三位數索引（"001"／"001 名稱"；群組 "001-010" 不符合）；
-- 不符回傳 nil。純解讀機制，是否採用該索引由各 structure 腳本決定。
function rt_index_of(desc)
	local idx = desc:match("^(%d%d%d)$") or desc:match("^(%d%d%d)%s")
	return idx and tonumber(idx) or nil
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

-- 同步計數器：建立／寫入／變更／刪除／錯誤統一計數；try 包裝失敗只計錯不中斷。
-- written 數「實際執行的原位寫入」，changed 數「寫入前比對出確有差異」者。
function rt_counter()
	local c = { created = 0, written = 0, changed = 0, errors = 0, first_error = nil, removed = 0, removed_total = 0 }

	-- 記錄一次失敗（保留第一則錯誤訊息）。
	function c:fail(e)
		self.errors = self.errors + 1
		if self.first_error == nil then self.first_error = tostring(e) end
	end

	-- 報告用的錯誤後綴：有錯誤時為 " first_error=..."，否則空字串。
	function c:error_suffix()
		if self.first_error == nil then return "" end
		return " first_error=" .. self.first_error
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

	-- 嘗試原位寫入：成功另計入 written。
	function c:try_write(fn)
		local ok = self:try(fn)
		if ok then self.written = self.written + 1 end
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

-- 比對欲寫入的 spec 與既有記錄：只比非 nil 的鍵（nil 代表 nt_write 不會碰該
-- 欄位），任一鍵不同即視為有變更；比對不到者一律當作有變更，寧可多計不漏。
local function rt_spec_differs(current, want)
	for k, v in pairs(want) do
		if v ~= nil and current[k] ~= v then return true end
	end
	return false
end

-- 讀既有記錄並判斷與欲寫入 spec 是否有差異；讀取失敗一律回傳 true（視為有
-- 變更），避免把差異誤報成相同。
local function rt_is_changed(tag, rec, spec)
	local ok, current = pcall(nt_read, tag, rec)
	if not ok then return true end
	return rt_spec_differs(current, spec)
end

-- 原位更新否則建立：existing 非 nil 時原位寫入 spec 並掛到 parent；
-- 否則在 parent 下建立（parent 為 nil 時不建立，回傳 nil）。
-- 回傳 record；寫入／變更／建立與失敗皆計入 c，不中斷後續。
function rt_ensure(c, existing, tag, spec, parent)
	if existing ~= nil then
		c:try_write(function()
			local changed = rt_is_changed(tag, existing, spec)
			nt_write(tag, existing, spec)
			rt_ensure_parent(existing, parent)
			if changed then c.changed = c.changed + 1 end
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
-- after(rec, item) 於寫入後補寫（可 nil）。完成後以 rt_align_children
-- 將子節點順序對齊計畫（新增節點原生接在末尾，需重掛到位）。
-- 失敗只計錯不中斷。
function rt_sync_children(c, tag, parent, plan, after)
	local by_desc = {}
	for _, ch in ipairs(rt_children(parent)) do
		local d = rp_desc(ch)
		local bucket = by_desc[d]
		if bucket == nil then bucket = {}; by_desc[d] = bucket end
		bucket[#bucket + 1] = ch
	end
	-- ordered 為計畫順序下的實際節點；任一建立失敗即跳過順序對齊
	-- （建立失敗已計入 errors，避免以不完整序列誤報順序錯誤）。
	local ordered, complete = {}, true
	for _, item in ipairs(plan) do
		local bucket = by_desc[tostring(item.spec.Description or "")]
		local fr = bucket and table.remove(bucket, 1)
		if fr ~= nil then
			ordered[#ordered + 1] = fr
			c:try_write(function()
				local changed = rt_is_changed(tag, fr, item.spec)
				nt_write(tag, fr, item.spec)
				if after then after(fr, item) end
				if changed then c.changed = c.changed + 1 end
			end)
		else
			local rec
			c:try_create(function()
				rec = nt_create(tag, item.spec, parent)
				if after then after(rec, item) end
			end)
			if rec ~= nil then
				ordered[#ordered + 1] = rec
			else
				complete = false
			end
		end
	end
	for _, bucket in pairs(by_desc) do
		for _, ch in ipairs(bucket) do c:remove(ch) end
	end
	if complete then rt_align_children(c, parent, ordered) end
end

-- 兩序列是否同序同物（以 record 參照逐一比對）。
local function rt_same_order(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i] ~= b[i] then return false end
	end
	return true
end

-- 子節點順序對齊：實際順序與 desired 一致時不動任何記錄；不一致時依
-- desired 順序逐一以 appendToEntry 重掛（同父重掛會把該記錄移到末尾，
-- 逐筆重掛即得 desired 順序），使既有與新增記錄都落在計畫位置——新增
-- 記錄原生只接在末尾，缺者補建後必須重掛才能排進計畫位置。
-- 重掛後仍不一致（如執行環境不支援同父搬移）計入 c.errors，不中斷後續。
function rt_align_children(c, parent, desired)
	if parent == nil or desired == nil then return end
	if rt_same_order(rt_children(parent), desired) then return end
	for _, rec in ipairs(desired) do
		if not c:try(function() rec:appendToEntry(parent) end) then return end
	end
	if not rt_same_order(rt_children(parent), desired) then
		c:fail("child order not aligned: " .. tostring(rp_desc(parent)))
	end
end

-- 以描述找 parent 的直接子記錄；找不到回傳 nil。
function rt_child_by_desc(parent, desc)
	for _, ch in ipairs(rt_children(parent)) do
		if rp_desc(ch) == desc then return ch end
	end
	return nil
end

-- 讀取單層模板計畫：parent 的直接子記錄組成 { rec, spec, offset, children }，
-- 模板側尚有子層者以 children 繼續往下，形成計畫樹。
-- 葉子欄位位址不符 base 格式時略過並計入 skipped（無法重基，寫了必錯）；
-- 群組本身沒有位址屬正常，保留且不改其 Address。
-- 回傳 plan, skipped。
local function rt_level_plan(tag, parent, base)
	local res = find_records({ parentId = rp_rec_id(parent) })
	if not res.success then
		error("cannot list template fields: " .. tostring(res.error), 2)
	end
	local plan, skipped = {}, 0
	for _, rec in ipairs(res.records) do
		local spec = nt_read(tag, rec)
		local offset = rp_offset_of(base, spec.Address)
		local children = rt_children(rec)
		if offset ~= nil or #children > 0 then
			local item = { rec = rec, spec = spec, offset = offset, children = {} }
			if #children > 0 then
				local sub, sub_skipped = rt_level_plan(tag, rec, base)
				item.children = sub
				skipped = skipped + sub_skipped
			end
			plan[#plan + 1] = item
		else
			skipped = skipped + 1
		end
	end
	return plan, skipped
end

-- 模板子樹計畫：機制同 rt_level_plan，基準位址取自 address list 的 base record。
-- 只描述「模板長什麼樣」；index／stride 等決策由套用端 rt_sync_subtree 傳入。
function rt_subtree_plan(tag, parent)
	return rt_level_plan(tag, parent, snes_base_address())
end

-- 依計畫項組出欲寫入的 spec：複製模板 spec，位址可解析時重基為
-- base+0x(原位址 + index*stride)；keep_options 為 false 時清掉 Options，
-- 讓目標保留自身既有設定。
function rt_plan_spec(item, index, stride, keep_options)
	local spec = tableCommon.shallowCopy(item.spec)
	spec.Description = tostring(item.spec.Description or "")
	if item.offset ~= nil then
		spec.Address = snes_offset_address(item.offset + index * stride)
	end
	if keep_options == false then spec.Options = nil end
	return spec
end

-- 遞迴套用計畫樹：同描述原位更新、缺者建立、計畫外多餘者刪除（機制同
-- rt_sync_children）；模板側尚有子層者，對實際對應節點繼續往下同步。
-- index／stride 是套用端的決策（哪個索引、每格多少位址），機制在此。
-- opts.keep_options 為 false 時寫入前清掉 Options；opts.after(rec, item) 於
-- 寫入／建立後呼叫，item 為計畫項（含模板原始 spec 與 rec）。
function rt_sync_subtree(c, tag, plan, parent, index, stride, opts)
	opts = opts or {}
	local items = {}
	for _, it in ipairs(plan) do
		items[#items + 1] = { spec = rt_plan_spec(it, index, stride, opts.keep_options), item = it }
	end
	local hook
	if opts.after ~= nil then
		local after = opts.after
		hook = function(rec, pi) after(rec, pi.item) end
	end
	rt_sync_children(c, tag, parent, items, hook)
	for _, it in ipairs(plan) do
		if #it.children > 0 then
			local actual = rt_child_by_desc(parent, tostring(it.spec.Description or ""))
			if actual ~= nil then
				rt_sync_subtree(c, tag, it.children, actual, index, stride, opts)
			end
		end
	end
end
