--DDLEditor 下拉選單 (Dropdown List) 定義的共用層：
--三前綴預設值、定義行樣式與組裝、options 旗標的解析與序列化，
--以及主腳本 DEFS 標記區塊 (Marked Block) 的定義追加。

local markedBlock = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/marked-block.lua")

local textCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/text/text-common.lua")

local ENUM_DROPDOWN_ATTRS = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/node-type/dropdown-attrs.lua")

local ddlCommon = {}

--主腳本中所有下拉選單定義（清單／名單／options）所在的標記區塊名稱。
ddlCommon.DEFS_BLOCK_NAME = 'DDLEditor-DEFS'

--三前綴的預設值：編輯器設定檔可覆寫，未載入 DDLEditor 時以此為準。
ddlCommon.DEFAULT_PREFIX = 'myDropDownList_'
ddlCommon.DEFAULT_NAMES_PREFIX = 'myDropDownListName_'
ddlCommon.DEFAULT_OPTIONS_PREFIX = 'myDropDownListOptions_'

--主腳本定義行的比對樣式；解析與序列化一律引用此處。
--*_VALUE_PATTERN 於已知名稱後擷取值；*_FIND_PATTERN 不取值、供 gsub 定位；
--*_DEFINITION_PATTERN 由呼叫端拼上前綴後掃描，擷取名稱（後者另擷取清單內容）。
ddlCommon.LIST_VALUE_PATTERN = '%s*=%s*%[%[(.-)%]%]'
ddlCommon.OPTIONS_VALUE_PATTERN = '%s*=%s*%{(.-)%}'
ddlCommon.LIST_FIND_PATTERN = '%s*=%s*%[%[.-%]%]%s*'
ddlCommon.OPTIONS_FIND_PATTERN = '%s*=%s*%{.-%}%s*'
ddlCommon.LIST_DEFINITION_PATTERN = '([^\r\n]-)[ \t]*=[ \t]*%[%[(.-)%]%]'
ddlCommon.ANY_DEFINITION_PATTERN = '([^\r\n]-)[ \t]*=[ \t]*[%[{]'

--options 表（runtime 與解析結果）的鍵一律為 ENUM_DROPDOWN_ATTRS 成員名，
--即 record 屬性原名；三旗標的欄位名與序列化皆引用該 enum，不另設對照表。

--解析 options 定義字串為具名三旗標表（鍵為 ENUM_DROPDOWN_ATTRS 成員名）：
--具名欄位優先，舊版逗號三值依 DropDownReadOnly、DropDownDescriptionOnly、
--DisplayAsDropDownListItem 順序為後備。
function ddlCommon.parseOptions(options)
	if options == nil then options = '' end
	local a, b, c = string.match(options, '%s*(%a*)%s*,%s*(%a*)%s*,%s*(%a*)')
	local resolved = {
		[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = textCommon.toBoolean(a),
		[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = textCommon.toBoolean(b),
		[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = textCommon.toBoolean(c),
	}
	for field, value in options:gmatch('([%a_]+)%s*=%s*(%a+)') do
		if field == ENUM_DROPDOWN_ATTRS.DropDownReadOnly then
			resolved[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = textCommon.toBoolean(value)
		elseif field == ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly then
			resolved[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = textCommon.toBoolean(value)
		elseif field == ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem then
			resolved[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = textCommon.toBoolean(value)
		end
	end
	return resolved
end

--讀取 options 表的單一旗標：具名欄位優先，舊版位置索引後備；僅真正的 true 算成立。
local function resolveFlag(options, field, index)
	local value = options[field]
	if value == nil then value = options[index] end
	return value == true
end

--規格化 runtime options 表（可為 nil）為具名三旗標表。
function ddlCommon.resolveOptions(options)
	if options == nil then options = {} end
	return {
		[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = resolveFlag(options, ENUM_DROPDOWN_ATTRS.DropDownReadOnly, 1),
		[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = resolveFlag(options, ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly, 2),
		[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = resolveFlag(options, ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem, 3),
	}
end

--序列化三旗標為主腳本中的 options 表字面值。
local function formatOptions(opts)
	return '{' ..
		ENUM_DROPDOWN_ATTRS.DropDownReadOnly .. '=' .. tostring(opts[ENUM_DROPDOWN_ATTRS.DropDownReadOnly]) ..
		', ' .. ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly .. '=' .. tostring(opts[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly]) ..
		', ' .. ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem .. '=' .. tostring(opts[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem]) ..
		'}'
end

--組出清單／名單定義行：<variableName> = [[content]]；內容為空時即空定義。
function ddlCommon.listLine(variableName, content)
	return variableName .. ' = [[' .. content .. ']]'
end

--組出 options 定義行；三旗標全 false 時回傳 nil——呼叫端據此省略整行，
--與清單／名單內容為空時留白刪除舊定義的行為一致。
function ddlCommon.optionsLine(variableName, opts)
	opts = ddlCommon.resolveOptions(opts)
	local anyFlag = opts[ENUM_DROPDOWN_ATTRS.DropDownReadOnly]
		or opts[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly]
		or opts[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem]
	if not anyFlag then return nil end
	return variableName .. ' = ' .. formatOptions(opts)
end

--把定義逐段追加到主腳本的 DEFS 標記區塊，段落以空行相隔。
--成功回傳新文字；失敗回傳 nil、錯誤階段（'markers-invalid' | 'set-failed'）與細節，
--對使用者的措辭由呼叫端決定。
function ddlCommon.appendDefinitions(text, definitions)
	local verified, verifyErr = markedBlock.verifyForSet(text, ddlCommon.DEFS_BLOCK_NAME)
	if verified == nil then
		return nil, 'markers-invalid', verifyErr
	end
	local content = markedBlock.get(text, ddlCommon.DEFS_BLOCK_NAME)
	if content == nil then content = '' end
	local joined = table.concat(definitions, '\r\n\r\n')
	if content ~= '' then joined = content .. '\r\n\r\n' .. joined end
	local newText, setErr = markedBlock.set(text, ddlCommon.DEFS_BLOCK_NAME, joined)
	if newText == nil then
		return nil, 'set-failed', setErr
	end
	return newText
end

return ddlCommon
