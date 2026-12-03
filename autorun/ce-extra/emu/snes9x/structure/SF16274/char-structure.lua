dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/structure/SF16274/record-tools.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/init.lua]])

-- 角色記錄間距：分組名 ROOT_DESC（每角色 0x50 byte，由既有位址反推驗證）。
local CHAR_STRIDE = 0x50
-- 每組角色數。
local GROUP_SIZE = 10
-- 無既有編號可收割時的預設角色數。
local DEFAULT_COUNT = 60
-- 模板角色編號：結構取自 [root > 000]。
local TEMPLATE_INDEX = "000"
-- 區段群組設定值來源：此群組存在時，其設定供其他區段群組繼承。
local GROUP_SRC_DESC = "001-010"
-- 群組標頭類 record（區段群組／其他角色／角色）寫入時的最小選項。
local GROUP_MIN_OPTION = "moManualExpandCollapse"
-- 根分組描述：預設 root_desc 與其餘取用處皆引用此常數，改名只動這一行。
local ROOT_DESC = "角色 0x50"
-- 「其他角色」節點描述。
local OTHERS_DESC = "其他角色"

-- 角色結構產生邏輯。
--
--   opts.count      建置範圍 001..count；缺省取既有最大編號，再缺省 60。
--                   給定值小於既有編號時，超出範圍的角色會被退役移除。
--   opts.root_desc  根分組描述，缺省 ROOT_DESC。
--
-- 建置與更新規則：
--   1. 結構：[root > 000] 的模板欄位 → [root > 其他角色 > 區段群組 > 角色]，
--      每 GROUP_SIZE 個角色一組（001-010、011-020…）；
--      角色欄位位址 = 模板欄位位址 + 編號 × CHAR_STRIDE。
--   2. 名稱先收割後套用：既有 "001 xxx" 保留全名，同編號具名者優先；
--      沒有既有名稱的維持純三位數編號。
--   3. 節點已存在時原位更新：區段群組、角色與模板欄位依編號／描述對應，
--      以編輯方式寫入描述、位址與選項，不刪除重建，record ID 與熱鍵等
--      引用得以保留；既有欄位維持原顯示位置，新增欄位接在末尾。
--   4. 只退役超出範圍的角色、非預期區段群組、落選的重複編號與模板沒有
--      的多餘欄位；000、其他角色節點、非數字命名的既有記錄一律保留。
--   5. 退役以刪除父記錄完成，子層一併移除；被退役記錄的 record ID 會改變
--      （依附舊 ID 的熱鍵／外部引用會失效）。
--   6. 群組類設定值：其他角色保留自身設定；區段群組以 "001-010"（存在時）
--      為設定值來源，其餘群組繼承之，無來源時保留自身設定；
--      群組標頭類 record 寫入時至少含 moManualExpandCollapse。
--   7. 模板欄位的選項設定隨欄位寫入：record Options（如 moManualExpandCollapse）
--      一併寫入；DropDownList 節點（項目清單及其選項）在欄位同步後補寫，
--      失敗只計入 errors 且欄位保留，不中斷後續同步。
--   8. 回傳字串含收尾驗證（groups/characters/fields 實際值/預期值）與建立、
--      更新、錯誤計數。
function snes_build_char_structure(opts)
	opts = opts or {}
	local root_desc = opts.root_desc or ROOT_DESC
	local root = rt_path_get({ { text = root_desc } })

	-- 模板：root 下 ^000 的全部匹配中取非群組描述者（"000"／"000 名稱"）；
	-- 僅命中群組（NNN-NNN）、無命中或查詢失敗皆中斷。
	local tmpl_res = get_record_by_path_all({ { text = root_desc }, { re = "^" .. TEMPLATE_INDEX } })
	local template, tmpl_desc
	if tmpl_res.success then
		for _, cand in ipairs(tmpl_res.results) do
			local d = tostring(rp_prop(cand.record, "Description") or "")
			if not d:match("^%d%d%d%-") then
				template, tmpl_desc = cand.record, d
				break
			end
		end
	end
	if template == nil then
		if not tmpl_res.success then
			error("cannot resolve template: " .. tostring(tmpl_res.error), 2)
		end
		if #tmpl_res.results > 0 then
			error("template resolved to a group record: "
				.. tostring(rp_prop(tmpl_res.results[1].record, "Description") or ""), 2)
		end
		error("template not found: " .. root_desc .. " > " .. TEMPLATE_INDEX, 2)
	end
	local root_id = rp_rec_id(root)
	if root_id == nil then error("root record has no id: " .. root_desc, 2) end
	local template_id = rp_rec_id(template)
	if template_id == nil then error("template record has no id: " .. tmpl_desc, 2) end

	-- 角色編號：純 "001" 或 "001 名稱"；區段群組 "001-010" 不符合。
	local function char_index(desc)
		local idx = desc:match("^(%d%d%d)$") or desc:match("^(%d%d%d)%s")
		return idx and tonumber(idx) or nil
	end

	-- 收割：既有角色與區段群組（同編號具名者優先）；000 不納入。
	-- entry 為收割條目，keep 待重建範圍確定後標記（保留者原位更新）。
	local names, max_idx = {}, 0
	local char_entries, group_entries = {}, {}
	local exist_chars, exist_groups = {}, {}
	local group_src_set, group_src_opts = false, nil
	rt_each(function(rec)
		if not rp_is_under(rec, root_id) then return end
		local desc = tostring(rp_prop(rec, "Description") or "")
		local idx = char_index(desc)
		if idx ~= nil and idx > 0 then
			local e = { rec = rec }
			char_entries[#char_entries + 1] = e
			local prev = names[idx]
			if prev == nil or (prev:match("^%d%d%d$") and not desc:match("^%d%d%d$")) then
				names[idx] = desc
				exist_chars[idx] = e
			end
			if idx > max_idx then max_idx = idx end
		else
			local g_from = desc:match("^(%d%d%d)%-%d%d%d$")
			if g_from ~= nil then
				local e = { rec = rec, g_from = tonumber(g_from) }
				group_entries[#group_entries + 1] = e
				if exist_groups[e.g_from] == nil then exist_groups[e.g_from] = e end
				-- 001-010 為其他區段群組的設定值來源，收割其原始設定。
				if desc == GROUP_SRC_DESC then
					group_src_set = true
					group_src_opts = rp_prop(rec, "Options")
				end
			end
		end
	end)

	-- 重建範圍：opts.count 優先，其次既有最大編號，最後 DEFAULT_COUNT。
	local count = opts.count or (max_idx > 0 and max_idx) or DEFAULT_COUNT
	count = tonumber(count)
	if count == nil or count ~= math.floor(count) or not (count > 0) then
		error("opts.count must be a positive integer", 2)
	end
	local groups = math.ceil(count / GROUP_SIZE)

	-- 模板欄位（保持顯示順序）：spec 為 MemoryRecord 節點設定，另取 base 相對
	-- 位址與 DropDownList 節點；位址不符 base 格式者計入 skipped（不同步），
	-- 模板無下拉項目時 ddl 為 nil（不寫入）。
	local base = snes_base_address()
	local template_fields, skipped = {}, 0
	local tf = find_records({ parentId = template_id })
	if not tf.success then
		error("cannot list template fields: " .. tostring(tf.error), 2)
	end
	for _, f in ipairs(tf.records) do
		local spec = nt_read(ENUM_NT_TAGS.MemoryRecord, f)
		local off = rp_offset_of(base, spec.Address)
		if off == nil then skipped = skipped + 1 end
		template_fields[#template_fields + 1] = {
			spec = spec,
			offset = off,
			ddl = nt_read(ENUM_NT_TAGS.DropDownList, f),
		}
	end

	-- 保留判定：範圍內勝出角色與預期區段群組原位更新，其餘列入退役。
	for idx, e in pairs(exist_chars) do
		e.keep = idx <= count
	end
	for g = 1, groups do
		local ge = exist_groups[(g - 1) * GROUP_SIZE + 1]
		if ge ~= nil then ge.keep = true end
	end
	local stale = {}
	for _, e in ipairs(char_entries) do
		if not e.keep then stale[#stale + 1] = e.rec end
	end
	for _, e in ipairs(group_entries) do
		if not e.keep then stale[#stale + 1] = e.rec end
	end

	-- 群組類 spec（區段群組／其他角色）：群組標頭 + 既有設定併入保留，
	-- 一律至少含 moManualExpandCollapse；角色節點僅保底選項。
	local function group_spec(desc, opts)
		return rt_group_spec(desc, opts, GROUP_MIN_OPTION)
	end

	local function header_spec(desc)
		return rt_header_spec(desc, GROUP_MIN_OPTION)
	end

	local exp_fields = count * (#template_fields - skipped)
	local c = rt_counter()

	-- [root > 其他角色] 節點：既有則保留其設定值原位更新，否則建立（群組標頭）。
	local others_res = get_record_by_path({ { text = root_desc }, { text = OTHERS_DESC } })
	local others_rec = others_res.success and others_res.record or nil
	local others_opts = others_rec ~= nil and rp_prop(others_rec, "Options") or nil
	others_rec = rt_ensure(c, others_rec, ENUM_NT_TAGS.MemoryRecord,
		group_spec(OTHERS_DESC, others_opts), root)

	-- 欄位 spec：位址改為本角色計算值，Options 之後補寫。
	local function field_spec(f, idx)
		local fspec = {}
		for k, v in pairs(f.spec) do fspec[k] = v end
		fspec.Description = tostring(f.spec.Description or "")
		fspec.Options = nil
		fspec.Address = snes_offset_address(f.offset + idx * CHAR_STRIDE)
		return fspec
	end

	-- 補寫模板的選項設定（record Options / DropDownList 節點）：欄位已在位，
	-- 失敗只計錯不回滾。
	local function apply_field_options(fr, f)
		local okO, eO = pcall(function()
			if type(f.spec.Options) == "string" and f.spec.Options ~= "" and f.spec.Options ~= "[]" then
				fr.Options = f.spec.Options
			end
			if f.ddl ~= nil then nt_write(ENUM_NT_TAGS.DropDownList, fr, f.ddl) end
		end)
		if not okO then c:fail(eO) end
	end

	-- 欄位同步：同描述既有欄位原位更新，缺者建立，模板沒有的多餘欄位直接刪除。
	local function sync_fields(c_rec, idx)
		local plan = {}
		for _, f in ipairs(template_fields) do
			if f.offset ~= nil then
				plan[#plan + 1] = { spec = field_spec(f, idx), f = f }
			end
		end
		rt_sync_children(c, ENUM_NT_TAGS.MemoryRecord, c_rec, plan, function(rec, item)
			apply_field_options(rec, item.f)
		end)
	end

	-- 節點同步：區段群組 → 角色（收割到的名稱）→ 模板欄位（位址 + 編號 × CHAR_STRIDE）。
	for g = 1, groups do
		local g_from = (g - 1) * GROUP_SIZE + 1
		local g_to = math.min(g * GROUP_SIZE, count)
		local g_desc = string.format("%03d-%03d", g_from, g_to)
		local ge = exist_groups[g_from]
		-- 設定值：001-010 存在時各群組繼承其設定，否則沿用群組自身既有設定。
		local g_opts
		if group_src_set then
			g_opts = group_src_opts
		elseif ge ~= nil then
			g_opts = rp_prop(ge.rec, "Options")
		end
		local g_rec = rt_ensure(c, ge ~= nil and ge.rec or nil, ENUM_NT_TAGS.MemoryRecord,
			group_spec(g_desc, g_opts), others_rec)

		for idx = g_from, g_to do
			local desc = names[idx] or string.format("%03d", idx)
			local ce = exist_chars[idx]
			local c_rec = rt_ensure(c, ce ~= nil and ce.rec or nil, ENUM_NT_TAGS.MemoryRecord,
				header_spec(desc), g_rec)

			if c_rec ~= nil then
				local okS, eS = pcall(sync_fields, c_rec, idx)
				if not okS then c:fail(eS) end
			end
		end
	end

	-- 退役：只刪退役集合中最上層者（超出範圍角色／非預期群組），
	-- 其子層隨父記錄一併移除；淘汰欄位已在同步時直接刪除。
	for _, r in ipairs(rt_topmost(stale)) do c:remove(r) end

	-- 收尾驗證：重新清點 root 子樹的區段群組、角色與欄位（驗語意，不只看呼叫成功）。
	local v_groups, v_chars, v_fields = 0, 0, 0
	rt_each(function(rec)
		if not rp_is_under(rec, root_id) then return end
		local desc = tostring(rp_prop(rec, "Description") or "")
		local idx = char_index(desc)
		if idx ~= nil and idx >= 1 and count >= idx then
			v_chars = v_chars + 1
			v_fields = v_fields + (rp_prop(rec, "Count") or 0)
		elseif desc:match("^%d%d%d%-%d%d%d$") then
			v_groups = v_groups + 1
		end
	end)

	local err_extra = ""
	if c.first_error ~= nil then err_extra = " first_error=" .. c.first_error end
	return string.format(
		"groups=%d/%d characters=%d/%d fields=%d/%d created=%d updated=%d removed=%d/%d retired=%d skipped=%d errors=%d%s",
		v_groups, groups, v_chars, count, v_fields, exp_fields,
		c.created, c.updated, c.removed, c.removed_total, #stale, skipped, c.errors, err_extra)
end
