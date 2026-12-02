-- 已知節點 (known node) 的封裝：CT 元素 ↔ CE Lua record 的內容與選項讀寫。
--
-- 節點定義（註冊於 NT_TYPES[tag]，每個節點類型一個檔案）：
--   container  內容載體的 record 屬性；其 .Text 即 CT 元素的文字內容。
--   options    選項定義陣列：xml = CT 屬性名，lua = record 屬性名，kind = 值型別。
-- 選項定義由 nt_read / nt_write 共同套用，也供外部（如 CT 屬性對應）直接取用。

-- 依賴 record-path 的 rp_prop（安全屬性讀取）；呼叫端未先載入時自行補載。
if type(rp_prop) ~= "function" then
	dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib-ce/record/record-path.lua]])
end

NT_TYPES = NT_TYPES or {}

-- 取節點定義；未註冊代表呼叫端傳錯 tag，直接拋錯不靜默。
local function node_def(tag)
	local def = NT_TYPES[tag]
	if def == nil then error("unknown node type: " .. tostring(tag), 3) end
	return def
end

-- 選項值依定義的 kind 正規化；CT 屬性的 "1"/"0"、"true"/"false" 字串
-- 與布林等價，其餘 kind 原樣通過。
local function coerce(kind, v)
	if kind ~= "boolean" then return v end
	if type(v) == "boolean" then return v end
	if v == "1" or v == "true" then return true end
	if v == "0" or v == "false" then return false end
	error("invalid boolean option value: " .. tostring(v), 3)
end

-- 讀出 rec 的節點設定；節點不存在或無內容（含空清單）回傳 nil，
-- 使複製方得以區分「有選項設定」與「無」。spec 以 CT 屬性名為鍵。
function nt_read(tag, rec)
	local def = node_def(tag)
	local holder = rp_prop(rec, def.container)
	if holder == nil then return nil end
	local okT, text = pcall(function() return holder.Text end)
	if not okT or type(text) ~= "string" or text == "" then return nil end
	local spec = { text = text }
	for _, opt in ipairs(def.options) do
		local v = rp_prop(rec, opt.lua)
		if v ~= nil then spec[opt.xml] = v end
	end
	return spec
end

-- 把 spec 寫入 rec：先寫 CT 元素文字（經 container 的 .Text），再依選項定義
-- 寫入 record 屬性；spec 缺少的鍵跳過。任何寫入失敗都拋錯，
-- 由呼叫端決定容忍（計錯）或中止。
function nt_write(tag, rec, spec)
	local def = node_def(tag)
	if type(spec) ~= "table" then error("spec must be a table", 2) end
	if spec.text ~= nil then
		local holder = rp_prop(rec, def.container)
		if holder == nil then error("node container unavailable: " .. tag, 2) end
		holder.Text = spec.text
	end
	for _, opt in ipairs(def.options) do
		local v = spec[opt.xml]
		if v ~= nil then rec[opt.lua] = coerce(opt.kind, v) end
	end
end

-- DropDownList 節點：項目清單是 CT 的 <DropDownList> 元素文字，
-- 寫入方式為 record.DropDownList.Text；三個選項掛在 record 本身。
NT_TYPES.DropDownList = {
	container = "DropDownList",
	options = {
		{ xml = "ReadOnly", lua = "DropDownReadOnly", kind = "boolean" },
		{ xml = "DescriptionOnly", lua = "DropDownDescriptionOnly", kind = "boolean" },
		{ xml = "DisplayValueAsItem", lua = "DisplayAsDropDownListItem", kind = "boolean" },
	},
}
