-- 或星結構更新：以「000」模板的資料欄位，更新既存的或星節點（001、002…）。
-- 只更新既存節點，不建立新的或星節點；欄位層級則與模板看齊（缺者補、多餘者刪）。
-- 決策（根描述、步長、模板編號）自持；模板計畫、位址重基與遞迴同步由共用層
-- record-tools.lua 提供，與 char-structure.lua 共用同一套機制。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/structure/SF16274/record-tools.lua]])

-- 或星根節點描述（CT 的 <Description>，CE 載入後不帶引號）。
local ORI_ROOT_DESC = "或星 (offset=0x7F7571+N*0x30)"
-- 相鄰或星的位址間隔，即根描述所標示的 N*0x30。
local ORI_STRIDE = 0x30
-- 模板或星編號；其位址即基準，其餘或星位址 = 模板位址 + (編號 - 模板編號) × STRIDE。
local ORI_TEMPLATE_INDEX = "000"

-- 取描述開頭的三位數索引（如 "000 南京樓"、純 "000"）；不符合回傳 nil。
local function ori_index(desc)
	local idx = desc:match("^(%d%d%d)$") or desc:match("^(%d%d%d)%s")
	return idx and tonumber(idx) or nil
end

-- 子樹葉子節點數（無子層者計 1）；供收尾驗證比對模板與目標的欄位數。
local function ori_leaf_count(rec)
	local children = rt_children(rec)
	if #children == 0 then return 1 end
	local n = 0
	for _, ch in ipairs(children) do n = n + ori_leaf_count(ch) end
	return n
end

-- 以模板更新既存或星；回傳字串報告（更新節點數、欄位建立／更新／刪除、
-- 收尾驗證比對與錯誤計數）。
function snes_update_ori_star()
	local root = rt_path_get({ { text = ORI_ROOT_DESC } })
	local children = rt_children(root)
	if #children == 0 then error("no or-star nodes under: " .. ORI_ROOT_DESC, 2) end

	-- 模板：ORI_TEMPLATE_INDEX 編號的節點；找不到即中止，不半套更新。
	local tmpl_idx = tonumber(ORI_TEMPLATE_INDEX)
	local tmpl
	for _, ch in ipairs(children) do
		if ori_index(rt_desc(ch)) == tmpl_idx then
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
	local targets, updated = 0, 0
	for _, ch in ipairs(children) do
		-- 模板自身與非編號命名的節點一律不動（後者不屬於或星）。
		local idx = (ch ~= tmpl) and ori_index(rt_desc(ch)) or nil
		if idx ~= nil then
			targets = targets + 1
			local delta = idx - tmpl_idx
			local ok = c:try(function()
				rt_sync_subtree(c, ENUM_NT_TAGS.MemoryRecord, plan, ch, delta, ORI_STRIDE, {})
			end)
			if ok then updated = updated + 1 end
		end
	end

	-- 收尾驗證：重新清點每個目標的葉子欄位數，須與模板一致（語意驗證，
	-- 不只看呼叫成功）。
	local mismatch = 0
	for _, ch in ipairs(children) do
		if ch ~= tmpl and ori_index(rt_desc(ch)) ~= nil then
			if ori_leaf_count(ch) ~= expect_leaves then mismatch = mismatch + 1 end
		end
	end

	local err_extra = ""
	if c.first_error ~= nil then err_extra = " first_error=" .. c.first_error end
	return string.format(
		"ori_star_updated=%d/%d fields_created=%d fields_updated=%d removed=%d skipped_fields=%d mismatch=%d errors=%d%s",
		updated, targets, c.created, c.updated, c.removed, skipped, mismatch, c.errors, err_extra)
end
