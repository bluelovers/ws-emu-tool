--Initializer--------------------------------------------------------------------------------------

--Internal api of this plugin: init.lua's loader calls it right after this
--file loads, passing SELF_DIR (the ce-extra directory) so the bundled form
--file is copied from the right location regardless of the working directory.
return function(ceExtraRootDir)
	--Byte-exact copy (binary mode) so the .frm content is never altered on the way.
	local function copyFile(srcPath, dstPath)
		local src, readErr = io.open(srcPath, 'rb')
		if src == nil then return false, readErr end
		local content = src:read('*a')
		src:close()
		if content == nil then return false, 'Could not read ' .. srcPath end
		local dst, writeErr = io.open(dstPath, 'wb')
		if dst == nil then return false, writeErr end
		local written, err = dst:write(content)
		dst:close()
		if written == nil then return false, err end
		return true
	end

	local formFile = getCheatEngineDir() .. [[\autorun\forms\DDLEditor.frm]]
	if not fileExists(formFile) then
		local formSource = ceExtraRootDir .. "/forms/DDLEditor.frm"
		local copied, err = copyFile(formSource, formFile)
		if not copied then
			error('DDLEditor: could not copy the form file to ' .. formFile .. ': ' .. tostring(err))
		end
		print('[ce-extra] DDLEditor: installed ' .. formSource .. ' -> ' .. formFile)
	end

	local DDLForm = createFormFromFile(formFile)

	--Menu-------------------------------------------------------------------------------------------
	local menu = dofile("autorun/ce-extra/lib-ce/menu-ce.lua")
	menu.ensureSubMenuOfExtra({
		name = 'miDDL',
		caption = 'Dropdown List Editor',
		onClick = function()
			--Re-runs the implementation on every press so the editor always
			--opens with the latest version of the code.
			local loaded, err = pcall(dofile, ceExtraRootDir .. "/plugin/DDLEditor/main.lua")
			if not loaded then
				messageDialog('Dropdown List Editor failed to load.' .. '\r\n' .. tostring(err), mtError, mbOK)
				return
			end
			DDLEditor.show()
			DDLEditor.lastSelected = DDLEditor.cbDropDownList.ItemIndex
		end
	})
end
