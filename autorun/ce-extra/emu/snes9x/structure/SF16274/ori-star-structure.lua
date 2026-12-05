-- 或星結構更新：以「000」模板的資料欄位，更新既存的或星節點（001、002…）。
-- 只更新既存節點，不建立新的或星節點；欄位層級則與模板看齊（缺者補、多餘者刪）。
-- 非編號命名的既有節點先以位址比對推回編號，納入更新並自動補上編號。
-- 決策（根描述、步長、模板編號）自持；計畫讀取、子節點同步與計畫樹套用由
-- 共用層 record-tools.lua 提供，模板計畫與位址重基（rt_subtree_plan /
-- rt_plan_spec）由 structure-plan.lua 提供，與 char-structure.lua 共用同一套機制。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-tools.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/structure/structure-plan.lua]])

-- 或星根節點描述（CT 的 <Description>，CE 載入後不帶引號）。
local ORI_ROOT_DESC = "或星 (offset=0x7F7571+N*0x30)"
-- 相鄰或星的位址間隔，即根描述所標示的 N*0x30。
local ORI_STRIDE = 0x30
-- 模板或星編號；其位址即基準，其餘或星位址 = 模板位址 + (編號 - 模板編號) × STRIDE。
local ORI_TEMPLATE_INDEX = "000"
-- 本模組的日誌實例：前綴標示日誌來源，設定未指定者沿用系統層。
local oriLog = log_create({ prefix = "snes_update_ori_star" })

-- 自動補上編號：描述已有三位數前綴者替換之，否則前置 "NNN "（保留原名稱）。
local function ori_with_index(desc, idx)
	local suffix = desc:match("^%d%d%d(.*)$")
	if suffix == nil then suffix = " " .. desc end
	return string.format("%03d", idx) .. suffix
end

-- 取計畫中與 desc 同名欄位的模板位址偏移；找不到或該項本身無位址回傳 nil。
local function ori_plan_offset(plan, desc)
	for _, it in ipairs(plan) do
		if tostring(it.spec.Description or "") == desc then return it.offset end
	end
	return nil
end

-- 以位址比對推回非編號節點的編號：同名欄位的位址差須一致，且為 STRIDE 的
-- 整數倍（差值 ÷ STRIDE 即相對模板的編號差）。回傳編號；無可比對欄位、
-- 差值不一致、非整數倍或落在模板之前時回傳 nil（判定不了就不動它）。
local function ori_index_by_address(plan, rec, stride)
	local base = snes_base_address()
	local delta
	for _, ch in ipairs(ro_children(rec)) do
		local cand = rp_offset_of(base, rp_prop(ch, "Address"))
		local tpl = ori_plan_offset(plan, rp_desc(ch))
		if cand ~= nil and tpl ~= nil then
			local d = cand - tpl
			if d < 0 or d % stride ~= 0 then return nil end
			if delta == nil then delta = d
			elseif delta ~= d then return nil end
		end
	end
	if delta == nil then return nil end
	return math.floor(delta / stride)
end

-- 子樹葉子節點數（無子層者計 1）；供收尾驗證比對模板與目標的欄位數。
local function ori_leaf_count(rec)
	local children = ro_children(rec)
	if #children == 0 then return 1 end
	local n = 0
	for _, ch in ipairs(children) do n = n + ori_leaf_count(ch) end
	return n
end

-- 以模板更新既存或星；回傳字串報告（更新節點數、欄位建立／更新／刪除、
-- 收尾驗證比對與錯誤計數）。
function snes_update_ori_star()
	oriLog:log_info("start",
		"root=" .. ORI_ROOT_DESC, "template=" .. ORI_TEMPLATE_INDEX)
	local root = rt_path_get({ { text = ORI_ROOT_DESC } })
	local children = ro_children(root)
	if #children == 0 then error("no or-star nodes under: " .. ORI_ROOT_DESC, 2) end

	-- 模板：ORI_TEMPLATE_INDEX 編號的節點；找不到即中止，不半套更新。
	local tmpl_idx = tonumber(ORI_TEMPLATE_INDEX)
	local tmpl
	for _, ch in ipairs(children) do
		if rt_index_of(rp_desc(ch)) == tmpl_idx then
			tmpl = ch
			break
		end
	end
	if tmpl == nil then
		error("template or-star not found: " .. ORI_TEMPLATE_INDEX, 2)
	end

	-- 模板計畫（含巢狀的建造群組）與預期葉子欄位數。
	local plan, skipped = rt_subtree_plan(ENUM_NT_TAGS.MemoryRecord, tmpl)
	if #plan == 0 then error("template or-star has no fields: " .. ORI_TEMPLATE_INDEX, 2) end
	local expect_leaves = ori_leaf_count(tmpl)

	local c = rt_counter()
	-- 收集目標：既有編號節點直接納入；非編號節點以位址比對推回編號後納入，
	-- 並自動補上編號。編號寫入失敗則不納入，避免留下「已更新卻仍無編號」
	-- 的節點；位址也比對不出來者列入 unresolved，不動它。
	local list, synced, renamed, unresolved = {}, 0, 0, 0
	for _, ch in ipairs(children) do
		if ch ~= tmpl then
			local desc = rp_desc(ch)
			local idx = rt_index_of(desc)
			if idx == nil then
				idx = ori_index_by_address(plan, ch, ORI_STRIDE)
				if idx ~= nil then
					local ok = c:try(function() ch.Description = ori_with_index(desc, idx) end)
					if ok then renamed = renamed + 1 else idx = nil end
				end
			end
			if idx ~= nil then
				list[#list + 1] = { rec = ch, idx = idx }
			else
				unresolved = unresolved + 1
			end
		end
	end

	oriLog:log_debug("plan", "fields=" .. #plan,
		"leaves=" .. expect_leaves, "targets=" .. #list)
	if unresolved > 0 then
		oriLog:log_warn("unresolved", "count=" .. unresolved)
	end

	-- 心跳：逐目標同步可能耗時，間隔記錄進度以免沉默被誤判為卡死。
	local beat = oriLog:log_beat_new()
	for _, t in ipairs(list) do
		oriLog:log_beat(beat)
		local delta = t.idx - tmpl_idx
		local ok = c:try(function()
			rt_sync_subtree(c, ENUM_NT_TAGS.MemoryRecord, plan, t.rec, delta, ORI_STRIDE,
				{ plan_spec = rt_plan_spec })
		end)
		if ok then synced = synced + 1 end
	end

	-- 收尾驗證：重新清點每個目標的葉子欄位數，須與模板一致（語意驗證，
	-- 不只看呼叫成功）。
	local mismatch = 0
	for _, t in ipairs(list) do
		if ori_leaf_count(t.rec) ~= expect_leaves then mismatch = mismatch + 1 end
	end

	local report = string.format(
		"ori_star_synced=%d/%d renamed=%d unresolved=%d fields_created=%d fields_written=%d fields_changed=%d removed=%d skipped_fields=%d mismatch=%d errors=%d%s",
		synced, #list, renamed, unresolved, c.created, c.written, c.changed, c.removed, skipped, mismatch, c.errors, c:error_suffix())
	oriLog:log_info("done", report)
	return report
end
