--DDLEditor 下拉選單套用 (Apply) 的共用層：以名單 pattern 比對位址清單 (Address List)
--條目、寫入 DropDownList 與三旗標，並在啟用輸出記錄時印出比對結果。

local ddlCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/plugin/DDLEditor/ddl-common.lua")

local ENUM_DROPDOWN_ATTRS = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/node-type/dropdown-attrs.lua")

local ddlApply = {}

--印出一筆比對記錄；主腳本可能在未載入編輯器表單的情境執行，DDLEditor 為 nil 時略過。
local function applyOutputLog(alEntry, matchedName, parentDescription)
	if DDLEditor == nil or DDLEditor.OutputLog ~= true then return end
	print(string.format("%-15s %s", "Node ID:", tostring(alEntry.ID)))
	print(string.format("%-15s %s", "Match Found @", '"' .. alEntry.Description .. '"'))
	if parentDescription == nil then
		print(string.format("%-15s %s", "Matched Name:", '"' .. matchedName .. '"\r\n'))
	else
		print(string.format("%-15s %s", "Matched Name:", '"' .. matchedName .. '"'))
		print(string.format("%-25s %s", "Parent:", '"' .. parentDescription .. '"\r\n'))
	end
end

--把下拉選單內容與三旗標寫入單一條目，並以 managedName 標記其由 DDLEditor 管理。
--旗標的 record 屬性名一律取自 ENUM_DROPDOWN_ATTRS，不寫死字面值；
--opts 的鍵即同一批屬性名（由 resolveOptions 產出）。
local function applySetDropDown(alEntry, list, opts, managedName)
	alEntry.DropDownList.Text = list
	alEntry.DropDownList.DDLEditorManaged = managedName
	alEntry[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = opts[ENUM_DROPDOWN_ATTRS.DropDownReadOnly]
	alEntry[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = opts[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly]
	alEntry[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = opts[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem]
end

--套用一個下拉選單到名單 pattern 挑中的位址清單條目。
--listName 以 Lua pattern 比對條目 Description；寫成 'name:parent' 時還要求父條目命中，
--'*' 表示比對任意條目名。listOptions 可為 nil 或 options 表；
--managedName 寫入 DropDownList.DDLEditorManaged。
--回傳（套用次數, 名單 pattern 數），供呼叫端辨識「有名單卻無任何命中」。
function ddlApply.apply(list, listName, listOptions, managedName)
	--沒有名單就無從挑選條目，直接結束。
	if listName == nil then return 0, 0 end
	local opts = ddlCommon.resolveOptions(listOptions)
	local names = createStringlist()
	names.Text = listName
	local al = getAddressList()
	local applied = 0
	for i = 0, al.Count - 1 do
		for j = 0, names.Count - 1 do
			local namePattern = names[j]
			--':' 之前的段落比對條目本身，之後的段落比對父條目。
			local splitName = namePattern:match('(.*):')
			local splitParent = namePattern:match(':(.*)')
			if splitName == nil then
				if al[i].Description:match(namePattern) then
					applyOutputLog(al[i], namePattern)
					applySetDropDown(al[i], list, opts, managedName)
					applied = applied + 1
				end
			elseif al[i].Parent ~= nil and
					al[i].Parent.Description:match(splitParent) and
					(al[i].Description:match(splitName) or splitName == '*') then
				applyOutputLog(al[i], splitName, al[i].Parent.Description)
				applySetDropDown(al[i], list, opts, managedName)
				applied = applied + 1
			end
		end
	end
	return applied, names.Count
end

return ddlApply
