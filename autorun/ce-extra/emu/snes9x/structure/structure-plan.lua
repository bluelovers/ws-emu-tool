-- snes 結構的計畫管線：模板子樹計畫（位址偏移取自 base record）、計畫項 spec
-- 組裝（位址重基 base + 0x(原偏移 + index × stride)）與計畫樹遞迴套用。
-- 只描述「模板長什麼樣」與「如何套到目標上」；index／stride 等決策由套用端
-- （各 structure 腳本）傳入，位址基準與重基格式由 snes9x-shared 提供。
-- 依賴 record-tools 的 rt_sync_children / rt_child_by_desc、record-path 的
-- rp_*、node-type 的 nt_read、lib/table 的 shallowCopy 與 snes9x-shared 的
-- snes_base_address / snes_offset_address；呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-tools.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/init.lua]])
local tableCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/table/table-common.lua]])
-- 依賴 snes9x 的基準位址與位址重基（snes_base_address / snes_offset_address）。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/snes9x-shared.lua]])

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
		local children = ro_children(rec)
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
