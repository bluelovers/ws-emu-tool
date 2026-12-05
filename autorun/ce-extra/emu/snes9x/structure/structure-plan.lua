-- snes 結構的計畫管線：模板子樹計畫（基準位址取自 address list 的 base record）
-- 與計畫項 spec 組裝（位址重基 base + 0x(原偏移 + index × stride)）。
-- 計畫樹的讀取（rt_level_plan）、通用 spec 組裝（rt_item_spec）與計畫樹套用
-- （rt_sync_subtree）屬共用層 record-tools；此處只綁 snes 的位址基準與重基格式。
-- 依賴 record-tools 的 rt_level_plan / rt_item_spec 與 snes9x-shared 的
-- snes_base_address / snes_offset_address；呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-tools.lua]])
-- 依賴 snes9x 的基準位址與位址重基（snes_base_address / snes_offset_address）。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/snes9x-shared.lua]])

-- 模板子樹計畫：機制同 rt_level_plan，基準位址取自 address list 的 base record。
-- 只描述「模板長什麼樣」；index／stride 等決策由套用端 rt_sync_subtree 傳入。
function rt_subtree_plan(tag, parent)
	return rt_level_plan(tag, parent, snes_base_address())
end

-- 依計畫項組出欲寫入的 spec：通用組裝（rt_item_spec）後，位址可解析時重基為
-- base+0x(原位址 + index*stride)。
function rt_plan_spec(item, index, stride, keep_options)
	local spec = rt_item_spec(item, keep_options)
	if item.offset ~= nil then
		spec.Address = snes_offset_address(item.offset + index * stride)
	end
	return spec
end
