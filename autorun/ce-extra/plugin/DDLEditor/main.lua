--Dropdown List Editor implementation.
--Not loaded by init.lua's plugin scan: the DDLEditor.lua entry re-runs this
--file on every menu click, so the editor always opens with the latest code.

local configPath = dofile(getCheatEngineDir() .. "/autorun/ce-extra/lib-ce/config/config-path.lua")

dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/LuaScript.lua")

local markedBlock = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/marked-block.lua")

local ddlCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/plugin/DDLEditor/ddl-common.lua")

local ddlApply = dofile(getCheatEngineDir() .. "autorun/ce-extra/plugin/DDLEditor/ddl-apply.lua")

local textCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/text/text-common.lua")

local ENUM_DROPDOWN_ATTRS = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib-ce/node-type/dropdown-attrs.lua")

--Variables----------------------------------------------------------------------------------------

DDLEditor.OutputLog = false
DDLEditor.Prefix = ddlCommon.DEFAULT_PREFIX
DDLEditor.NamesPrefix = ddlCommon.DEFAULT_NAMES_PREFIX
DDLEditor.OptionsPrefix = ddlCommon.DEFAULT_OPTIONS_PREFIX

--Patterns of dropdown list entries in the main Lua script live in
--ddlCommon, the single source shared with ddl-convert.

--Names of the block markers written into the main Lua script
--SHARED holds the addDropDownList function, SHARED-CALLS its calls;
--the definitions block name lives in ddlCommon.DEFS_BLOCK_NAME
local SHARED_BLOCK_NAME = 'DDLEditor-SHARED'
local SHARED_CALLS_BLOCK_NAME = 'DDLEditor-SHARED-CALLS'

--Legacy compatibility: existing DDLEditor.cfg is located at the autorun root, so this path stays unchanged;
--add future config files via configPath.getConfigPath with a scopeName
local CONFIG_FILE_PATH = configPath.getCheatEngineAutorunPath('DDLEditor.cfg')

--Library Functions--------------------------------------------------------------------------------

--Gets the lines of the main Lua script (lib-ce/LuaScript.lua).
--Warns the user why it is unavailable and returns nil in that case.
local function getLuaScript()
	local lines, err = getLuaScriptLines()
	if lines == nil then
		if err == 'is-editing' then
			messageDialog('Main Lua script is being edited.' .. '\r\n' .. 'Finish the current edit first, then retry.', mtError,
				mbOK)
		else
			messageDialog(
				'Main Lua script not found.' ..
				'\r\n' .. 'No Lua script window is open.' .. '\r\n' .. 'Open the main Lua script first, then retry.', mtError,
				mbOK)
		end
	end
	return lines
end

--Finds string in stringList and returns whether there is a duplicate.
local function isDuplicate(string, stringList)
	for i = 0, stringList.Count - 1 do
		if string.find(stringList[i], string) ~= nil then
			return true
		end
	end
	return false
end

--Prompts until a non-empty name is entered (or the dialog is canceled) and replaces spaces with underscores.
local function promptName(title, prompt)
	local name = ''
	while name == '' do
		name = inputQuery(title, prompt, '')
	end
	if name == nil then return end
	name = name:gsub("%s", "_")
	return name
end

--Input Query for name
local function queryName(mode)
	local title = 'Add Dropdown List'
	if mode ~= nil then title = 'Rename Dropdown List' end
	local itemName = promptName(title, 'Give the list a name:')
	if itemName == nil then return end
	--Duplicate Name Check (requires an open Lua script window)
	local luaScript = getLuaScript()
	if luaScript == nil then return end
	while isDuplicate(DDLEditor.Prefix .. itemName .. '%s*=', luaScript) do
		itemName = promptName(title, 'Duplicate found. Give another name:')
		if itemName == nil then return end
	end
	return itemName
end
--Gets the name of the selected dropdown list, or nil when nothing is selected.
local function getSelectedItemName()
	if DDLEditor.cbDropDownList.ItemIndex == -1 then return nil end
	return DDLEditor.cbDropDownList.Items.String[DDLEditor.cbDropDownList.ItemIndex]
end

--Matches one dropdown list value in the main Lua script text.
local function matchList(luaScript, prefix, itemName, pattern)
	return string.match(luaScript.Text, prefix .. itemName .. pattern)
end

--Queries the main Lua script for the selected dropdown list.
--Returns the matched value and whether a selection was read from the script.
local function querySelectedList(prefix, pattern)
	local itemName = getSelectedItemName()
	if itemName == nil then return nil, false end
	local luaScript = getLuaScript()
	if luaScript == nil then return nil, false end
	return matchList(luaScript, prefix, itemName, pattern), true
end

--Builds the three variable names and their find patterns for a dropdown list.
local function getFindPatterns(subName)
	local itemName = {
		DDLEditor.Prefix .. subName,
		DDLEditor.NamesPrefix .. subName,
		DDLEditor.OptionsPrefix .. subName
	}
	return itemName, {
		itemName[1] .. ddlCommon.LIST_FIND_PATTERN,
		itemName[2] .. ddlCommon.LIST_FIND_PATTERN,
		itemName[3] .. ddlCommon.OPTIONS_FIND_PATTERN
	}
end

--Strips the trailing separator a stored prefix carries; the config file and prompts use the bare prefix.
local function trimPrefixSeparator(prefix)
	return prefix:sub(0, string.len(prefix) - 1)
end

--Prompts for a new prefix, rejecting blank input and collisions with the other prefixes.
local function queryNewPrefix(title, currentPrefix, excludePrefix1, excludePrefix2)
	local promptDefault = trimPrefixSeparator(currentPrefix)
	local newPrefix
	local promptFlag = 0
	while true do
		--Query for new prefix
		if promptFlag == 0 then
			newPrefix = inputQuery(title, "Enter new prefix:", promptDefault)
		elseif promptFlag == 1 then
			newPrefix = inputQuery(title, "Only spaces detected. Re-enter new prefix:", promptDefault)
		elseif promptFlag == 2 then
			newPrefix = inputQuery(title, "Duplicate prefix. Re-enter new prefix:", promptDefault)
		end
		--Break if inputQuery was canceled
		if newPrefix == nil then
			promptFlag = nil
			break
		elseif newPrefix:match("%S") == nil then --Set prompt to give another name
			promptFlag = 1
		end
		--Concatenate underscore to new prefix
		newPrefix = newPrefix .. "_"
		if
				newPrefix:find(excludePrefix1) ~= nil or
				newPrefix:find(excludePrefix2) ~= nil or
				excludePrefix1:find(newPrefix) ~= nil or
				excludePrefix2:find(newPrefix) ~= nil
		then
			promptFlag = 2
		else --Replaces any spaces in new prefix with underscores and break
			newPrefix:gsub("%s", "_")
			break
		end
	end
	return newPrefix
end

--Applies a new prefix to the main Lua script and the editor state.
local function applyPrefixChange(title, prefixField, excludePrefix1, excludePrefix2)
	local currentPrefix = DDLEditor[prefixField]
	local newPrefix = queryNewPrefix(title, currentPrefix, excludePrefix1, excludePrefix2)
	if newPrefix == nil then return end
	local luaScript = getLuaScript()
	if luaScript == nil then return end
	luaScript.Text = luaScript.Text:gsub(currentPrefix, newPrefix)
	DDLEditor[prefixField] = newPrefix
end

--Appends definitions to the shared definitions block of the main Lua script.
--Returns true on success; shows a dialog and returns false when the block is corrupted.
local function addDefinitions(definitions)
	local luaScript = getLuaScript()
	if luaScript == nil then return false end
	local newText, errStage, errDetail = ddlCommon.appendDefinitions(luaScript.Text, definitions)
	if newText == nil then
		if errStage == 'markers-invalid' then
			messageDialog('Definitions block ' .. ddlCommon.DEFS_BLOCK_NAME .. ' markers are invalid: ' .. errDetail, mtError, mbOK)
		else
			messageDialog('Definitions block ' .. ddlCommon.DEFS_BLOCK_NAME .. ' could not be updated: ' .. errDetail, mtError, mbOK)
		end
		return false
	end
	luaScript.Text = newText
	return true
end

--Prefix fields of the DDLEditor config; stored with a trailing separator, written without it.
local PREFIX_CONFIG_FIELDS = { 'Prefix', 'NamesPrefix', 'OptionsPrefix' }

--Update config strings
local function updateConfig()
	DDLEditor.configFile.Text = [[]] --Reset strings to build config file anew, removes any redundant lines
	DDLEditor.configFile.add("DDLEditor.OutputLog = " .. tostring(DDLEditor.OutputLog))
	for i = 1, #PREFIX_CONFIG_FIELDS do
		local field = PREFIX_CONFIG_FIELDS[i]
		DDLEditor.configFile.add("DDLEditor." .. field .. " = " .. trimPrefixSeparator(DDLEditor[field]))
	end
end

--Load config file
local function loadConfig()
	local loadResult = DDLEditor.configFile.loadFromFile(CONFIG_FILE_PATH)
	if not loadResult then return false end
	local configText = DDLEditor.configFile.Text
	local readOutputLog = configText:match("DDLEditor%.OutputLog%s*=%s*(%a*)")
	if readOutputLog ~= nil then
		local outputLog = textCommon.toBoolean(readOutputLog)
		DDLEditor.OutputLog = outputLog
		DDLEditor.chkOutputLog.Checked = outputLog
	end
	--A missing prefix line keeps the current (default) prefix instead of raising a concatenate error.
	for i = 1, #PREFIX_CONFIG_FIELDS do
		local field = PREFIX_CONFIG_FIELDS[i]
		local value = configText:match("DDLEditor%." .. field .. "%s*=%s*(%S*)")
		if value ~= nil then DDLEditor[field] = value .. "_" end
	end
	return true
end

--Save config strings to file
local function saveConfig()
	updateConfig()
	return DDLEditor.configFile.saveToFile(CONFIG_FILE_PATH)
end

--Bold save button
local function boldSaveBtn()
	DDLEditor.btnSaveDropDown.Font.Style = '[fsBold]'
	DDLEditor.btnSaveDropDown.Font.Size = 10
end

--Check if save button is bold
local function checkPendingSave()
	if DDLEditor.btnSaveDropDown.Font.Style:find("fsBold") ~= nil then return true end
	return false
end

--Reset save button
local function resetSaveBtn()
	DDLEditor.btnSaveDropDown.Font.Style = ''
	DDLEditor.btnSaveDropDown.Font.Size = 0
end

--Button Functions---------------------------------------------------------------------------------

local function DDLEditor_populateComboBox()
	local luaScript = getLuaScript()
	local n = 0
	if luaScript ~= nil then
		for i = 0, luaScript.Count - 1 do
			--Searches Lua script for droplist prefix and adds name to combobox
			if string.find(luaScript[i], DDLEditor.Prefix .. '.*%s*%=%s*%[%[') ~= nil then
				DDLEditor.cbDropDownList.Items[n] = string.match(luaScript[i], DDLEditor.Prefix .. '(.-)%s*%=%s*%[%[')
				n = n + 1
			end
		end
	end
end

--Loads one list-style value from the main Lua script into the given memo.
local function DDLEditor_loadListValues(prefix, target)
	local tmp, selected = querySelectedList(prefix, ddlCommon.LIST_VALUE_PATTERN)
	if not selected then return end
	target.Lines.Text = tmp
end

local function DDLEditor_loadList()
	DDLEditor_loadListValues(DDLEditor.Prefix, DDLEditor.mmList)
end

local function DDLEditor_loadNames()
	DDLEditor_loadListValues(DDLEditor.NamesPrefix, DDLEditor.mmMatch)
end

local function DDLEditor_loadOptions()
	local tmp, selected = querySelectedList(DDLEditor.OptionsPrefix, ddlCommon.OPTIONS_VALUE_PATTERN)
	if not selected then return end
	local opts = ddlCommon.parseOptions(tmp)
	DDLEditor.chkReadOnly.Checked = opts[ENUM_DROPDOWN_ATTRS.DropDownReadOnly]
	DDLEditor.chkDescriptionOnly.Checked = opts[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly]
	DDLEditor.chkDisplayLike.Checked = opts[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem]
end

--Reloads the three editor views for the current selection and clears the pending-save marker.
local function DDLEditor_loadSelection()
	DDLEditor_loadList()
	DDLEditor_loadNames()
	DDLEditor_loadOptions()
	resetSaveBtn()
	DDLEditor.lastSelected = DDLEditor.cbDropDownList.ItemIndex
end

local function DDLEditor_refresh()
	--Clears all entries and checkboxes
	DDLEditor.cbDropDownList.Items.clear()
	DDLEditor.mmList.Lines.clear()
	DDLEditor.mmMatch.Lines.clear()
	DDLEditor.chkReadOnly.Checked = false
	DDLEditor.chkDescriptionOnly.Checked = false
	DDLEditor.chkDisplayLike.Checked = false
	--Unavailable main Lua script: getLuaScript already warned once, keep the empty state
	if getLuaScript() == nil then
		resetSaveBtn()
		DDLEditor.lastSelected = DDLEditor.cbDropDownList.ItemIndex
		return
	end
	--Searches for any dropdown lists again
	DDLEditor_populateComboBox()
	--Reset combo box's selected index to the first entry if available
	DDLEditor.cbDropDownList.ItemIndex = 0
	--Reload dropdown list and match list to the first entry if available
	DDLEditor_loadSelection()
end

local function DDLEditor_add()
	local itemName = queryName()
	if itemName ~= nil then
		--Add empty Dropdown list definition to the shared definitions block
		if addDefinitions({ ddlCommon.listLine(DDLEditor.Prefix .. itemName, '') }) then
			DDLEditor_refresh()
		end
	end
end

local function DDLEditor_save()
	local subName
	--Queries for name to save new list under, when there were no items(lists) in combobox previously.
	if DDLEditor.cbDropDownList.ItemIndex == -1 then
		subName = queryName()
		if subName == nil then return false end
	else
		--Gets name of currently selected dropdown list.
		subName = getSelectedItemName()
	end
	--[Table Order]-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
	--Dropdown List
	--Names List
	--Options List
	----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
	local itemName, findPattern = getFindPatterns(subName)

	local replacePattern = {}
	replacePattern[1] = ddlCommon.listLine(itemName[1], DDLEditor.mmList.Lines.Text)
	--Blankout replace pattern if content is empty, effectively, deleting old strings.----
	--(Applies to NameList and OptionsList only.)-----------------------------------------
	if DDLEditor.mmMatch.Lines.Text ~= '' then
		replacePattern[2] = ddlCommon.listLine(itemName[2], DDLEditor.mmMatch.Lines.Text)
	else
		replacePattern[2] = ''
	end
	--All three flags off: optionsLine returns nil and the old options line is blanked out.
	replacePattern[3] = ddlCommon.optionsLine(itemName[3], {
		[ENUM_DROPDOWN_ATTRS.DropDownReadOnly] = DDLEditor.chkReadOnly.Checked,
		[ENUM_DROPDOWN_ATTRS.DropDownDescriptionOnly] = DDLEditor.chkDescriptionOnly.Checked,
		[ENUM_DROPDOWN_ATTRS.DisplayAsDropDownListItem] = DDLEditor.chkDisplayLike.Checked,
	}) or ''
	----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

	--Saving Lua script---
	local luaScript = getLuaScript()
	if luaScript == nil then return false end
	--Refuses to modify the script when the definitions block markers are corrupted
	local verified, markerErr = markedBlock.verifyForSet(luaScript.Text, ddlCommon.DEFS_BLOCK_NAME)
	if verified == nil then
		messageDialog('Definitions block ' .. ddlCommon.DEFS_BLOCK_NAME .. ' markers are invalid: ' .. markerErr, mtError, mbOK)
		return false
	end
	local missing = {}
	for i = 3, 1, -1 do
		--Find old string in Lua script and replace with new string if found.
		if string.find(luaScript.Text, findPattern[i]) ~= nil then
			--Double Spacing----------------------------------------------------
			if replacePattern[i] ~= '' then replacePattern[i] = replacePattern[i] .. '\r\n\r\n' end

			luaScript.Text = string.gsub(luaScript.Text, findPattern[i], replacePattern[i], 1)
		else
			--Collects new strings if no old strings found, only if new string is not empty.
			if not (i ~= 1 and replacePattern[i] == '') then
				missing[#missing + 1] = replacePattern[i]
			end
		end
	end
	--Writes the missing definitions into the shared definitions block
	if #missing > 0 and not addDefinitions(missing) then return false end
	--Refresh if there was no lists previously
	if DDLEditor.cbDropDownList.ItemIndex == -1 then DDLEditor_refresh() end
	return true
end

local function DDLEditor_delete()
	local confirm = messageDialog('Are you sure?', mtConfirmation, mbYes, mbNo)
	if confirm == mrYes then
		local subName = getSelectedItemName()
		if subName ~= nil then
			--[Table Order]---------------------------------------------------------------------------------------
			--Dropdown List
			--Names List
			--Options List
			------------------------------------------------------------------------------------------------------
			local _, findPattern = getFindPatterns(subName)
			------------------------------------------------------------------------------------------------------
			local luaScript = getLuaScript()
			if luaScript == nil then return end
			for i = 1, 3 do
				luaScript.Text = string.gsub(luaScript.Text, findPattern[i], '', 1)
			end
			DDLEditor_refresh()
		end
	end
end

local function DDEditor_execute()
	local luaScript = getLuaScript()
	if luaScript == nil then return end
	local unmatched = {}
	for v = 0, DDLEditor.cbDropDownList.Items.Count - 1 do
		local itemName = DDLEditor.cbDropDownList.Items[v]
		--Get dropdown list, name list and options list
		local list = matchList(luaScript, DDLEditor.Prefix, itemName, ddlCommon.LIST_VALUE_PATTERN)
		local listName = matchList(luaScript, DDLEditor.NamesPrefix, itemName, ddlCommon.LIST_VALUE_PATTERN)
		local listOptions = matchList(luaScript, DDLEditor.OptionsPrefix, itemName, ddlCommon.OPTIONS_VALUE_PATTERN)
		local applied, nameCount = ddlApply.apply(list, listName, ddlCommon.parseOptions(listOptions), itemName)
		--Collects lists that have targets but matched no address list entry
		if nameCount > 0 and applied == 0 then
			unmatched[#unmatched + 1] = itemName
		end
	end
	--Warns once about every list whose targets matched nothing
	if #unmatched > 0 then
		messageDialog('No matching address list entries for: ' .. table.concat(unmatched, ', '), mtWarning, mbOK)
	end
end

local function DDLEditor_saveConfirm()
	local subName
	if DDLEditor.cbDropDownList.ItemIndex == -1 then
		--Sets name for new dropdown list.
		subName = 'Untitled'
	else
		--Gets name of currently selected dropdown list.
		subName = DDLEditor.cbDropDownList.Items.String[DDLEditor.lastSelected]
	end
	--Prompts whether to save when there are pending changes.
	if checkPendingSave() then
		--Backup new dropdown list index and change index to last selected to save.
		local indexNew = DDLEditor.cbDropDownList.ItemIndex
		DDLEditor.cbDropDownList.ItemIndex = DDLEditor.lastSelected
		local confirm = messageDialog("Do you want to save changes to " .. subName, mtConfirmation, mbYes, mbNo, mbCancel)
		--Breaks and returns false if confirmation prompt or save dialog is canceled.
		if confirm == mrYes then
			if DDLEditor_save() then
				resetSaveBtn()
			else
				--Restore new index
				DDLEditor.cbDropDownList.ItemIndex = indexNew
				return false
			end
		elseif confirm == mrCancel then
			--Restore new index
			DDLEditor.cbDropDownList.ItemIndex = indexNew
			return false
		end
		--Restore new index
		DDLEditor.cbDropDownList.ItemIndex = indexNew
	end
	return true
end

local function DDLEditor_rename()
	local newName
	if DDLEditor.cbDropDownList.ItemIndex ~= -1 then
		newName = queryName(1)
		if newName ~= nil then
			local luaScript = getLuaScript()
			if luaScript == nil then return end
			local oldName = DDLEditor.cbDropDownList.Items[DDLEditor.cbDropDownList.ItemIndex]
			--Rename all three definitions (list / names / options) of the selected dropdown list.
			local prefixes = { DDLEditor.Prefix, DDLEditor.NamesPrefix, DDLEditor.OptionsPrefix }
			for i = 1, #prefixes do
				luaScript.Text = luaScript.Text:gsub(prefixes[i] .. oldName, prefixes[i] .. newName)
			end
			DDLEditor.cbDropDownList.Items[DDLEditor.cbDropDownList.ItemIndex] = newName
		end
	end
end

local function DDLEditor_changePrefix()
	applyPrefixChange("Change dropdown list prefix", 'Prefix', DDLEditor.NamesPrefix, DDLEditor.OptionsPrefix)
end

local function DDLEditor_changeNamesPrefix()
	applyPrefixChange("Change names prefix", 'NamesPrefix', DDLEditor.Prefix, DDLEditor.OptionsPrefix)
end

local function DDLEditor_changeOptionsPrefix()
	applyPrefixChange("Change options prefix", 'OptionsPrefix', DDLEditor.Prefix, DDLEditor.NamesPrefix)
end

local function addScripts()
	local luaScript = getLuaScript()
	if luaScript == nil then return end
	--Refuses to touch the script when the shared block markers are corrupted
	local blockNames = { SHARED_BLOCK_NAME, SHARED_CALLS_BLOCK_NAME }
	for i = 1, #blockNames do
		local verified, markerErr = markedBlock.verifyForSet(luaScript.Text, blockNames[i])
		if verified == nil then
			messageDialog('Shared block ' .. blockNames[i] .. ' markers are invalid: ' .. markerErr, mtError, mbOK)
			return
		end
	end
	--Deletes any legacy addDropDownList calls written before marker blocks existed
	luaScript.Text = string.gsub(luaScript.Text, 'addDropDownList%([^l][^i][^s][^t].[^%.][^%.][^%.]%S*%s*', '')
	--Builds the shared function block and the call block from the current dropdown lists
	local functionContent = ''
	local callsContent = ''
	if DDLEditor.cbDropDownList.Items.Count > 0 and luaScript.Text:find(DDLEditor.NamesPrefix) ~= nil then
		functionContent = [[
local MANAGED_PREFIX = ']] .. DDLEditor.Prefix .. [['
local ddlApply = dofile(getCheatEngineDir() .. "autorun/ce-extra/plugin/DDLEditor/ddl-apply.lua")

--Applies a dropdown list to the address list entries selected by a name list.
--list holds the dropdown values.
--listName holds Lua patterns matched against each entry's description.
--Written as 'name:parent', it also requires the parent's description to match.
--listOptions holds the optional display flags.
--listTag holds the prefixed list name; its prefix is stripped into DropDownList.DDLEditorManaged.
function addDropDownList(list,...)
	local listName, listOptions, listTag = ...
	local managedName = listTag and listTag:sub(#MANAGED_PREFIX + 1) or nil
	ddlApply.apply(list, listName, listOptions, managedName)
end
]]
		--Adds standalone addDropDownList commands
		for i = 0, DDLEditor.cbDropDownList.Items.Count - 1 do
			local a = DDLEditor.Prefix .. DDLEditor.cbDropDownList.Items[i]
			local b = DDLEditor.NamesPrefix .. DDLEditor.cbDropDownList.Items[i]
			local c = DDLEditor.OptionsPrefix .. DDLEditor.cbDropDownList.Items[i]
			--The prefixed name rides along as a string literal so rename/prefix gsubs keep it in sync; the function strips the prefix into DDLEditorManaged
			local tag = "'" .. a .. "'"
			if luaScript.Text:find(b) ~= nil then
				if luaScript.Text:find(c) ~= nil then
					callsContent = callsContent .. 'addDropDownList(' .. a .. ',' .. b .. ',' .. c .. ',' .. tag .. ')\r\n'
				else
					callsContent = callsContent .. 'addDropDownList(' .. a .. ',' .. b .. ',nil,' .. tag .. ')\r\n'
				end
			end
		end
	end
	--The fix applies only while the shared block markers are absent; a function beside existing markers comes from a manual edit, where an automatic replacement is unreliable, so it is reported instead of touched
	local bs, be, es, ee = markedBlock.find(luaScript.Text, SHARED_BLOCK_NAME)
	if bs == nil then
		--Legacy migration only: with no markers the whole script is outside text, so this frozen 11-end pattern deletes the old function and set() writes the current one back inside the new block
		--The pattern is deliberately frozen: code inside the markers is managed by set(), never by retuning this gsub to template changes
		luaScript.Text = string.gsub(luaScript.Text,
			'%s*function%s*addDropDownList.-end.-end.-end.-end.-end.-end.-end.-end.-end.-end.-end%s*', '')
	else
		--Scans only the text outside the markers
		local outside = luaScript.Text:sub(1, bs - 1) .. luaScript.Text:sub(ee + 1)
		if outside:find('function%s*addDropDownList') ~= nil then
			print('DDLEditor warning: function addDropDownList found outside the ' .. SHARED_BLOCK_NAME .. ' block; left unchanged')
		end
	end
	local newText, err = markedBlock.set(luaScript.Text, SHARED_BLOCK_NAME, functionContent)
	if newText == nil then
		messageDialog('Shared block ' .. SHARED_BLOCK_NAME .. ' could not be updated: ' .. err, mtError, mbOK)
		return
	end
	--Writes the calls into the second block, appended after the first block when it is new
	newText, err = markedBlock.set(newText, SHARED_CALLS_BLOCK_NAME, callsContent)
	if newText == nil then
		messageDialog('Shared block ' .. SHARED_CALLS_BLOCK_NAME .. ' could not be updated: ' .. err, mtError, mbOK)
		return
	end
	luaScript.Text = newText
end

--Main---------------------------------------------------------------------------------------------

--Create combo box popup menu
local cbDropDownListPopupMenu = createPopupMenu(DDLEditor)
local renameBtn = createMenuItem(cbDropDownListPopupMenu)
local prefixBtn = createMenuItem(cbDropDownListPopupMenu)
local namesPrefixBtn = createMenuItem(cbDropDownListPopupMenu)
local optionsPrefixBtn = createMenuItem(cbDropDownListPopupMenu)
renameBtn.Caption = 'Rename'
prefixBtn.Caption = 'Change dropdown list prefix'
namesPrefixBtn.Caption = 'Change names prefix'
optionsPrefixBtn.Caption = 'Change options prefix'
DDLEditor.cbDropDownList.PopupMenu = cbDropDownListPopupMenu
cbDropDownListPopupMenu.Items.add(renameBtn)
cbDropDownListPopupMenu.Items.add(prefixBtn)
cbDropDownListPopupMenu.Items.add(namesPrefixBtn)
cbDropDownListPopupMenu.Items.add(optionsPrefixBtn)

--Load config file. Create new one if not exists.
DDLEditor.configFile = createStringlist()
local loadResult = loadConfig()
if not loadResult then
	saveConfig()
end

--Events-------------------------------------------------------------------------------------------

DDLEditor.onShow = DDLEditor_refresh

---------------

DDLEditor.cbDropDownList.onChange =
		function()
			if not DDLEditor_saveConfirm() then
				DDLEditor.cbDropDownList.ItemIndex = DDLEditor.lastSelected
				return
			end
			DDLEditor_loadSelection()
		end
renameBtn.onClick = DDLEditor_rename
prefixBtn.onClick = DDLEditor_changePrefix
namesPrefixBtn.onClick = DDLEditor_changeNamesPrefix
optionsPrefixBtn.onClick = DDLEditor_changeOptionsPrefix

---------------

DDLEditor.btnRefreshDropDown.onClick =
		function()
			if not DDLEditor_saveConfirm() then return end
			DDLEditor_refresh()
		end
DDLEditor.btnSaveDropDown.onClick =
		function()
			if DDLEditor_save() then resetSaveBtn() end
		end
DDLEditor.btnAddDropDown.onClick =
		function()
			if not DDLEditor_saveConfirm() then return end
			DDLEditor_add()
		end
DDLEditor.btnDeleteDropDown.onClick =
		function()
			if DDLEditor.cbDropDownList.ItemIndex ~= -1 then DDLEditor_delete() end
		end

---------------

DDLEditor.btnExecute.onClick =
		function()
			if not DDLEditor_saveConfirm() then return end
			DDEditor_execute()
		end
local function DDLEditor_close()
	if not DDLEditor_saveConfirm() then return end
	addScripts()
	saveConfig()
	DDLEditor.hide()
end
DDLEditor.btnDone.onClick = DDLEditor_close
DDLEditor.onClose = DDLEditor_close

---------------

DDLEditor.mmList.onChange = boldSaveBtn
DDLEditor.mmMatch.onChange = boldSaveBtn
DDLEditor.chkReadOnly.onChange = boldSaveBtn
DDLEditor.chkDescriptionOnly.onChange = boldSaveBtn
DDLEditor.chkDisplayLike.onChange = boldSaveBtn
DDLEditor.chkOutputLog.onChange =
		function()
			DDLEditor.OutputLog = DDLEditor.chkOutputLog.Checked
		end

--End of the implementation ----------------------------------------------------
