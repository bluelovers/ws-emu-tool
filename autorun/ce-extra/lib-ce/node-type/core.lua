-- 已知節點 (known node) 的封裝核心：CT 元素 ↔ CE Lua record 的讀寫與建立。
--
-- 節點定義註冊於 NT_TYPES[tag]，每個節點類型一個檔案：
--   container （選填）內容載體的 record 屬性；其 .Text 即 CT 元素的文字內容，
--             內容以 spec 的 text 鍵讀寫。
--   element  本節點元素名稱（CT 標籤名），如 MemoryRecord = CheatEntry、
--            DropDownList = DropDownList；供序列化／解析取用。
--   fields    選項／欄位定義：xml = CT 名稱，lua = record 屬性名（nil 或省略時以 xml 代替，
--             用於尚未確認 Lua 側屬性名的欄位），kind = 寫入型別（ENUM_NT_KINDS），
--             form = CT 呈現形式（ENUM_NT_FORMS），必須明示：
--               ENUM_NT_FORMS.Attr      節點元素上的屬性（如 <CheatEntry NoCheckbox="1">）
--               ENUM_NT_FORMS.Elem      節點的子元素，值在文字內容（如 <Description>…</Description>）
--               ENUM_NT_FORMS.ElemAttrs 節點的子元素，值在該子元素的屬性集，
--                            每個旗標一個屬性、值為 "1"、缺席省略
--                            （如 <Options moHideChildren="1" moManualExpandCollapse="1"/>）
--             kind 支援 ENUM_NT_KINDS.String（原樣）、
--             ENUM_NT_KINDS.Boolean（接受 "1"/"0"、"true"/"false"）、
--             ENUM_NT_KINDS.Flags（集合字串，裸名自動補方括號）；其餘 kind 原樣通過。
-- spec 以 xml 名為鍵、值為 CE Lua 側的值；讀、寫與建立共用同一份定義。
-- form 只描述 CT 結構（供序列化／解析取用），不影響 record 側讀寫。
--
-- 登錄範圍：節點定義與 fields 的 values（如 ENUM_NT_FORMS.ElemAttrs 的旗標名）皆取自已知樣本，
-- 只代表「已知節點」與「已知值」，不代表不存在其他節點或其他值。
-- 對應關係：僅已知 xml 時，lua 欄位屬推測（如 MemoryRecord 的 ENUM_NT_FORMS.Attr 系列），實作時需註解說明
-- 實際屬性名需以 CE record 實測為準。

-- 依賴 record-path 的 rp_prop / rp_get_al；呼叫端未先載入時自行補載。
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])

-- 依賴 options 輔助：解析／合併／移除／序列化 flags
dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/options.lua]])

local ENUM_NT_KINDS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-kind.lua]])
local ENUM_NT_FORMS = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/node-type/field-form.lua]])

NT_TYPES = NT_TYPES or {}

-- 取節點定義；未註冊代表呼叫端傳錯 tag，直接拋錯不靜默。
-- 每個 field 必須帶 form（ENUM_NT_FORMS.Attr / Elem / ElemAttrs），否則無法還原 CT 結構，載入即報錯。
local function node_def(tag)
	local def = NT_TYPES[tag]
	if def == nil then error("unknown node type: " .. tostring(tag), 3) end
	for i, field in ipairs(def.fields or {}) do
		if field.form ~= ENUM_NT_FORMS.Attr and field.form ~= ENUM_NT_FORMS.Elem and field.form ~= ENUM_NT_FORMS.ElemAttrs then
			error(string.format("node type %s field #%d (%s): form must be ENUM_NT_FORMS.Attr, ENUM_NT_FORMS.Elem or ENUM_NT_FORMS.ElemAttrs",
				tag, i, tostring(field.xml)), 3)
		end
		if field.form == ENUM_NT_FORMS.ElemAttrs and field.kind ~= ENUM_NT_KINDS.Flags then
			error(string.format("node type %s field #%d (%s): form ENUM_NT_FORMS.ElemAttrs requires kind ENUM_NT_KINDS.Flags",
				tag, i, tostring(field.xml)), 3)
		end
	end
	return def
end

-- 寫入前依 kind 正規化選項值；ENUM_NT_KINDS.Flags 不走此處（由 nt_write 依 values 排序序列化）。
local function encode(kind, v)
	if kind == ENUM_NT_KINDS.Boolean then
		if type(v) == "boolean" then return v end
		if v == "1" or v == "true" then return true end
		if v == "0" or v == "false" then return false end
		error("invalid boolean option value: " .. tostring(v), 3)
	end
	return v
end

-- 讀出 rec 的節點設定。有 container 的節點在內容為空時回傳 nil（視同節點不存在）；
-- 無 container 的節點一律回傳 spec。spec 值為 CE Lua 側原值。
function nt_read(tag, rec)
	local def = node_def(tag)
	local spec = {}
	if def.container ~= nil then
		local holder = rp_prop(rec, def.container)
		if holder == nil then return nil end
		local okT, text = pcall(function() return holder.Text end)
		if not okT or type(text) ~= "string" or text == "" then return nil end
		spec.text = text
	end
	for _, field in ipairs(def.fields or {}) do
		local v = rp_prop(rec, field.lua or field.xml)
		if v ~= nil then spec[field.xml] = v end
	end
	return spec
end

-- 把 spec 寫入 rec：先寫 container 內容（spec.text），再依 fields 寫入；
-- spec 缺少、或未定義於 fields 的鍵跳過。失敗拋錯，由呼叫端決定容忍或中止。
function nt_write(tag, rec, spec)
	local def = node_def(tag)
	if type(spec) ~= "table" then error("spec must be a table", 2) end
	if def.container ~= nil and spec.text ~= nil then
		local holder = rp_prop(rec, def.container)
		if holder == nil then error("node container unavailable: " .. tag, 2) end
		holder.Text = spec.text
	end
	for _, field in ipairs(def.fields or {}) do
		local v = spec[field.xml]
		if v ~= nil then
			-- ENUM_NT_KINDS.Flags 寫入時才依欄位 values 排序序列化（排序不發生在解析／合併）。
			if field.kind == ENUM_NT_KINDS.Flags then
				v = opt_format(opt_parse(v), field.values)
			else
				v = encode(field.kind, v)
			end
			rec[field.lua or field.xml] = v
		end
	end
end

-- 建立 record 並套用 spec；parent 給定時掛入其下。
-- 套用或掛入失敗會刪除新建記錄再拋錯，不在位址清單留下半成品。
function nt_create(tag, spec, parent)
	if type(spec) ~= "table" then error("spec must be a table", 2) end
	local al = rp_get_al()
	if not al then error("cannot get address list", 2) end
	local rec = al:createMemoryRecord()
	local ok, e = pcall(function()
		nt_write(tag, rec, spec)
		if parent ~= nil then rec:appendToEntry(parent) end
	end)
	if not ok then
		pcall(function() rec:delete() end)
		error(e, 0)
	end
	return rec
end
