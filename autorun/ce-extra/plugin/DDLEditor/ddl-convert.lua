-- 偵測位址清單中既有的下拉選單（DropDownList）設定，轉換為 DDLEditor 的定義格式：
--   <Prefix><name> = [[清單內容]]
--   <NamesPrefix><name> = [[目標名單 pattern]]
--   <OptionsPrefix><name> = {<ENUM_DROPDOWN_ATTRS 三屬性名>=…}
-- 三旗標全 false 時省略 options 行（同 DDLEditor 存檔行為），定義寫入主腳本的
-- DDLEditor-DEFS 標記區塊。
--
-- 自動命名：name = opts.name_prefix .. 計數（自 1 起）；name 已被既有定義
-- （list / names / options 任一前綴）占用且內容不同時續增計數。
-- 略過條件：record 已有 DDLEditorManaged 標記、清單內容已存在於既有定義、
-- Description 為空，或同 Description 的全部 record 之 value type 不一致
-- （names pattern 會命中所有同 desc record，型別不一時套用會誤傷）。
-- 目標名單取該 record 的 Description，以 rp_plain_pattern 轉為精確比對 pattern。
--
-- 依賴 record-path（rp_*）、LuaScript（getLuaScriptLines）、plugin/DDLEditor/ddl-common.lua、
-- lib-ce/node-type/dropdown-attrs.lua（ENUM_DROPDOWN_ATTRS）、lib/text/text-common.lua；
-- 呼叫端未先載入時自行補載。
--
-- 用法：
--   local ddlConvert = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/ddl-convert.lua")
--   local report = ddlConvert.convert({ name_prefix = "list" })
--   -- report.definitions / report.written / report.converted / report.skipped / report.error
--   -- opts.write = false 時只組定義不寫入主腳本。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/LuaScript.lua]])
local ddlCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/plugin/DDLEditor/ddl-common.lua]])
local ENUM_DROPDOWN_ATTRS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/dropdown-attrs.lua]])
local textCommon = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/text/text-common.lua]])

-- 取當前三前綴：DDLEditor 已載入時以其當前值為準（設定檔可改前綴），否則用預設值。
local function current_prefixes()
	if type(DDLEditor) == 'table' and DDLEditor.Prefix ~= nil then
		return DDLEditor.Prefix, DDLEditor.NamesPrefix, DDLEditor.OptionsPrefix
	end
	return ddlCommon.DEFAULT_PREFIX, ddlCommon.DEFAULT_NAMES_PREFIX, ddlCommon.DEFAULT_OPTIONS_PREFIX
end

-- 解析主腳本既有清單定義：回傳 { [name] = content }；name 不跨行，content 可跨行。
local function parse_existing_lists(text, prefix)
	local lists = {}
	for name, content in text:gmatch(prefix .. ddlCommon.LIST_DEFINITION_PATTERN) do
		lists[name] = content
	end
	return lists
end

-- 既有定義的佔用名集合（list / names / options 三前綴合併），新名不得與其重疊。
local function parse_used_names(text, prefix, names_prefix, options_prefix)
	local used = {}
	for _, p in ipairs({ prefix, names_prefix, options_prefix }) do
		for name in text:gmatch(p .. ddlCommon.ANY_DEFINITION_PATTERN) do
			used[name] = true
		end
	end
	return used
end

-- 集合元素數（value type 衝突判定用）。
local function set_size(set)
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	return n
end

-- 既有清單定義中是否已有相同內容。
local function content_exists(lists, text)
	local want = textCommon.normalizeNewlines(text)
	for _, v in pairs(lists) do
		if textCommon.normalizeNewlines(v) == want then return true end
	end
	return false
end

local ddlConvert = {}

-- 偵測並轉換。opts.name_prefix 為必填的自動命名前綴；opts.write 為 false 時只組定義。
-- 回傳 { definitions, written, converted, skipped, error }：
--   definitions  新產生的定義字串（每筆 record 一段，行內以 \r\n 相連）
--   written      是否成功寫入 DEFS 區塊
--   converted    轉換筆數（= #definitions）
--   skipped      { managed, exists, conflict, no_desc } 各略過筆數
--   error        非 nil 時代表未完成（缺參數／主腳本不可用／區塊損壞）
function ddlConvert.convert(opts)
	opts = opts or {}
	local name_prefix = opts.name_prefix
	if type(name_prefix) ~= 'string' or name_prefix == '' then
		return { definitions = {}, written = false, converted = 0,
			skipped = {}, error = 'name_prefix required' }
	end
	local prefix, names_prefix, options_prefix = current_prefixes()

	local lines, script_err = getLuaScriptLines()
	if lines == nil then
		return { definitions = {}, written = false, converted = 0,
			skipped = {}, error = tostring(script_err) }
	end
	local text = lines.Text or ''

	local existing = parse_existing_lists(text, prefix)
	local used = parse_used_names(text, prefix, names_prefix, options_prefix)

	local al = rp_get_al()
	if not al then
		return { definitions = {}, written = false, converted = 0,
			skipped = {}, error = 'cannot get address list' }
	end

	-- 第一趟：desc → value type 集合（names 衝突判定），同時收集帶清單的 record。
	local type_sets, candidates = {}, {}
	rp_walk(al, function(rec)
		local desc = rp_desc(rec)
		local tkey = tostring(rp_prop(rec, 'VarType'))
		local set = type_sets[desc]
		if set == nil then set = {}; type_sets[desc] = set end
		set[tkey] = true

		local holder = rp_prop(rec, 'DropDownList')
		if holder ~= nil then
			local okT, ddl_text = pcall(function() return holder.Text end)
			if okT and type(ddl_text) == 'string' and ddl_text ~= '' then
				candidates[#candidates + 1] =
					{ rec = rec, holder = holder, desc = desc, text = ddl_text }
			end
		end
	end)

	-- 第二趟：依略過條件篩選，分配 name 並組裝定義。
	local skipped = { managed = 0, exists = 0, conflict = 0, no_desc = 0 }
	local definitions, seen = {}, {}
	local counter = 1
	local converted = 0

	for _, c in ipairs(candidates) do
		if tostring(rp_prop(c.holder, 'DDLEditorManaged') or '') ~= '' then
			skipped.managed = skipped.managed + 1
		elseif c.desc == '' then
			skipped.no_desc = skipped.no_desc + 1
		elseif seen[textCommon.normalizeNewlines(c.text)] or content_exists(existing, c.text) then
			skipped.exists = skipped.exists + 1
		elseif set_size(type_sets[c.desc]) > 1 then
			skipped.conflict = skipped.conflict + 1
		else
			-- 佔用即續增：能到這裡表示內容必與佔用者不同（相同者已於 exists 略過）。
			local name
			repeat
				name = name_prefix .. counter
				counter = counter + 1
			until used[name] == nil
			used[name] = true

			local defs = {
				ddlCommon.listLine(prefix .. name, c.text),
				ddlCommon.listLine(names_prefix .. name, rp_plain_pattern(c.desc)),
			}
			local flags = {
				[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = rp_prop(c.rec, ENUM_DROPDOWN_ATTRS.DropDownReadOnly) == true,
				[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = rp_prop(c.rec, ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly) == true,
				[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = rp_prop(c.rec, ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem) == true,
			}
			local optionsLine = ddlCommon.optionsLine(options_prefix .. name, flags)
			if optionsLine ~= nil then defs[#defs + 1] = optionsLine end
			definitions[#definitions + 1] = table.concat(defs, '\r\n')
			seen[textCommon.normalizeNewlines(c.text)] = true
			converted = converted + 1
		end
	end

	-- 寫入 DEFS 區塊；區塊標記損壞時不動主腳本，定義仍回傳。
	local written, err = false, nil
	if #definitions > 0 and opts.write ~= false then
		local new_text, errStage, errDetail = ddlCommon.appendDefinitions(text, definitions)
		if new_text == nil then
			if errStage == 'markers-invalid' then
				err = 'defs block invalid: ' .. tostring(errDetail)
			else
				err = 'defs block update failed: ' .. tostring(errDetail)
			end
		else
			lines.Text = new_text
			written = true
		end
	end

	return {
		definitions = definitions,
		written = written,
		converted = converted,
		skipped = skipped,
		error = err,
	}
end

return ddlConvert
