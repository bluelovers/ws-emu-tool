dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])

-- 角色記錄間距：分組名「角色 +50」= 每角色 0x50 byte（由既有位址反推驗證）。
local CHAR_STRIDE = 0x50
-- 每組角色數。
local GROUP_SIZE = 10
-- 無既有編號可收割時的預設角色數。
local DEFAULT_COUNT = 60
-- 模板角色編號：結構取自 [root > 000]。
local TEMPLATE_INDEX = "000"

-- 角色結構產生邏輯。
--
--   opts.count      重建範圍 001..count；缺省取既有最大編號，再缺省 60。
--                   給定值小於既有編號時，超出範圍的角色會隨舊結構一併移除。
--   opts.root_desc  根分組描述，缺省 "角色 +50"。
--
-- 重建規則：
--   1. 結構：[root > 000] 的模板欄位 → [root > 其他角色 > 區段群組 > 角色]，
--      每 GROUP_SIZE 個角色一組（001-010、011-020…）；
--      角色欄位位址 = 模板欄位位址 + 編號 × CHAR_STRIDE。
--   2. 名稱先收割後重建：既有 "001 xxx" 保留全名，同編號具名者優先；
--      沒有既有名稱的維持純三位數編號。
--   3. 只退役 root 子樹內的三位數編號角色與區段群組；000、其他角色節點、
--      非數字命名的既有記錄一律保留。
--   4. 退役以刪除父記錄完成，子層一併移除；受管記錄的 record ID 會改變
--      （依附舊 ID 的熱鍵／外部引用會失效）。
--   5. 模板欄位的選項設定隨欄位複製：record Options（如 moManualExpandCollapse）、
--      DropDownList 項目與 DisplayValueAsItem／DropDownReadOnly／DropDownDescriptionOnly
--      旗標（寫入方式同 DDLEditor：DropDownList.Text = 多行字串）；選項寫入在欄位
--      建立完成後補寫，失敗只計入 errors，不中斷該欄位與後續重建。
--   6. 回傳字串含收尾驗證（groups/characters/fields 實際值/預期值）與錯誤計數。
function snes_build_char_structure(opts)
	opts = opts or {}
	local root_desc = opts.root_desc or "角色 +50"
	local root_re = rp_plain_pattern(root_desc)

	local al = rp_get_al()
	if not al then error("cannot get address list", 2) end

	-- 路徑查找（cmd_get_memory_record_by_path 方式）；失敗時錯誤訊息帶已完成路徑。
	local function path_get(query)
		local res = get_record_by_path(query)
		if not res.success then
			local parts = {}
			for _, e in ipairs(res.path or {}) do parts[#parts + 1] = e.description end
			error(string.format("record path not found (%s): [%s]",
				tostring(res.error_code or res.error), table.concat(parts, " > ")), 2)
		end
		return res.record
	end

	local root = path_get({ { re = root_re } })
	local template = path_get({ { re = root_re }, { re = "^" .. TEMPLATE_INDEX } })
	local tmpl_desc = tostring(rp_prop(template, "Description") or "")
	if tmpl_desc:match("^%d%d%d%-") then
		error("template resolved to a group record: " .. tmpl_desc, 2)
	end
	local root_id = rp_rec_id(root)
	if root_id == nil then error("root record has no id: " .. root_desc, 2) end
	local template_id = rp_rec_id(template)
	if template_id == nil then error("template record has no id: " .. tmpl_desc, 2) end

	-- 扁平走訪整張表（al.MemoryRecord[] 涵蓋全部子層）。
	local function each_record(fn)
		local okC, n = pcall(function() return al.Count end)
		if not okC then n = 0 end
		for i = 0, n - 1 do
			local okR, rec = pcall(function() return al.MemoryRecord[i] end)
			if okR and rec then fn(rec) end
		end
	end

	-- 角色編號：純 "001" 或 "001 名稱"；區段群組 "001-010" 不符合。
	local function char_index(desc)
		local idx = desc:match("^(%d%d%d)$") or desc:match("^(%d%d%d)%s")
		return idx and tonumber(idx) or nil
	end

	-- 收割：既有角色名稱（同編號具名者優先）與待退役記錄；000 不納入。
	local names, max_idx, stale = {}, 0, {}
	each_record(function(rec)
		local desc = tostring(rp_prop(rec, "Description") or "")
		local idx = char_index(desc)
		if idx ~= nil and idx > 0 and rp_is_under(rec, root_id) then
			local prev = names[idx]
			if prev == nil or (prev:match("^%d%d%d$") and not desc:match("^%d%d%d$")) then
				names[idx] = desc
			end
			if idx > max_idx then max_idx = idx end
			stale[#stale + 1] = rec
		elseif desc:match("^%d%d%d%-%d%d%d$") and rp_is_under(rec, root_id) then
			stale[#stale + 1] = rec
		end
	end)

	-- 重建範圍：opts.count 優先，其次既有最大編號，最後 DEFAULT_COUNT。
	local count = opts.count or (max_idx > 0 and max_idx) or DEFAULT_COUNT
	count = tonumber(count)
	if count == nil or count ~= math.floor(count) or not (count > 0) then
		error("opts.count must be a positive integer", 2)
	end

	-- 模板欄位（保持顯示順序）：描述、型別、顯示旗標、base 相對位址與選項設定
	-- （Options / DropDownList，缺省不複製）。
	local base = snes_base_address()
	local template_fields, skipped = {}, 0
	local tf = find_records({ parentId = template_id })
	if not tf.success then
		error("cannot list template fields: " .. tostring(tf.error), 2)
	end
	for _, f in ipairs(tf.records) do
		local off = rp_offset_of(base, rp_prop(f, "Address"))
		if off == nil then skipped = skipped + 1 end
		-- 下拉選單項目：無 DropDownList 或空清單維持 nil（重建時不寫入）。
		local ddl = rp_prop(f, "DropDownList")
		local ddl_text = nil
		if ddl ~= nil then
			local okT, text = pcall(function() return ddl.Text end)
			if okT and type(text) == "string" and text ~= "" then ddl_text = text end
		end
		template_fields[#template_fields + 1] = {
			desc = tostring(rp_prop(f, "Description") or ""),
			offset = off,
			vartype = rp_prop(f, "VarType"),
			hex = rp_prop(f, "ShowAsHex"),
			signed = rp_prop(f, "ShowAsSigned"),
			options = rp_prop(f, "Options"),
			ddl = ddl_text,
			ddl_readonly = rp_prop(f, "DropDownReadOnly"),
			ddl_desc_only = rp_prop(f, "DropDownDescriptionOnly"),
			ddl_display = rp_prop(f, "DisplayAsDropDownListItem"),
		}
	end

	-- 退役：只刪待退役集合中最上層者，其子層隨父記錄一併移除。
	local stale_ids = {}
	for _, r in ipairs(stale) do
		local id = rp_prop(r, "ID")
		if id ~= nil then stale_ids[id] = true end
	end
	local delete_roots = {}
	for _, r in ipairs(stale) do
		local covered = false
		local p = rp_prop(r, "Parent")
		while p do
			local pid = rp_prop(p, "ID")
			if pid ~= nil and stale_ids[pid] then
				covered = true
				break
			end
			p = rp_prop(p, "Parent")
		end
		if not covered then delete_roots[#delete_roots + 1] = r end
	end

	local del_ok = 0
	for _, r in ipairs(delete_roots) do
		if pcall(function() r:delete() end) then
			del_ok = del_ok + 1
		end
	end

	-- [root > 其他角色] 節點：既有則沿用，否則建立（群組標頭）。
	local others_rec
	local others = find_records({ re = rp_plain_pattern("其他角色"), parentId = root_id })
	if others.success and others.total > 0 then
		others_rec = others.records[1]
	else
		others_rec = al:createMemoryRecord()
		others_rec.Description = "其他角色"
		others_rec.IsGroupHeader = true
		others_rec.Options = "[moManualExpandCollapse]"
		others_rec:appendToEntry(root)
	end

	-- 重建：區段群組 → 角色（收割到的名稱）→ 模板欄位（位址 + 編號 × CHAR_STRIDE）。
	local groups = math.ceil(count / GROUP_SIZE)
	local exp_fields = count * (#template_fields - skipped)
	local created, err, first_err = 0, 0, nil

	local function try_create(fn)
		local ok, e = pcall(fn)
		if ok then
			created = created + 1
		else
			err = err + 1
			if first_err == nil then first_err = tostring(e) end
		end
		return ok
	end

	for g = 1, groups do
		local g_from = (g - 1) * GROUP_SIZE + 1
		local g_to = math.min(g * GROUP_SIZE, count)
		local g_rec
		try_create(function()
			g_rec = al:createMemoryRecord()
			g_rec.Description = string.format("%03d-%03d", g_from, g_to)
			g_rec.IsGroupHeader = true
			g_rec.Options = "[moManualExpandCollapse]"
			g_rec:appendToEntry(others_rec)
		end)

		for idx = g_from, g_to do
			local c_rec
			if g_rec ~= nil then
				local desc = names[idx] or string.format("%03d", idx)
				try_create(function()
					c_rec = al:createMemoryRecord()
					c_rec.Description = desc
					c_rec.IsGroupHeader = true
					c_rec.Options = "[moManualExpandCollapse]"
					c_rec:appendToEntry(g_rec)
				end)
			end

			if c_rec ~= nil then
				for _, f in ipairs(template_fields) do
					if f.offset ~= nil then
						try_create(function()
							local fr = al:createMemoryRecord()
							fr.Description = f.desc
							if f.vartype ~= nil then fr.VarType = f.vartype end
							if type(f.hex) == "boolean" then fr.ShowAsHex = f.hex end
							if type(f.signed) == "boolean" then fr.ShowAsSigned = f.signed end
							fr.Address = snes_offset_address(f.offset + idx * CHAR_STRIDE)
							fr:appendToEntry(c_rec)

							-- 補寫模板的選項設定（Options / DropDownList）：欄位已建立，
							-- 失敗只計錯不回滾，避免半成品欄位脫離群組。
							local okO, eO = pcall(function()
								if type(f.options) == "string" and f.options ~= "" and f.options ~= "[]" then
									fr.Options = f.options
								end
								if f.ddl ~= nil then fr.DropDownList.Text = f.ddl end
								if type(f.ddl_readonly) == "boolean" then fr.DropDownReadOnly = f.ddl_readonly end
								if type(f.ddl_desc_only) == "boolean" then fr.DropDownDescriptionOnly = f.ddl_desc_only end
								if type(f.ddl_display) == "boolean" then fr.DisplayAsDropDownListItem = f.ddl_display end
							end)
							if not okO then
								err = err + 1
								if first_err == nil then first_err = tostring(eO) end
							end
						end)
					end
				end
			end
		end
	end

	-- 收尾驗證：重新清點 root 子樹的區段群組、角色與欄位（驗語意，不只看呼叫成功）。
	local v_groups, v_chars, v_fields = 0, 0, 0
	each_record(function(rec)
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
	if first_err ~= nil then err_extra = " first_error=" .. first_err end
	return string.format(
		"groups=%d/%d characters=%d/%d fields=%d/%d created=%d removed=%d/%d retired=%d skipped=%d errors=%d%s",
		v_groups, groups, v_chars, count, v_fields, exp_fields,
		created, del_ok, #delete_roots, #stale, skipped, err, err_extra)
end
