-- ============================================================================
-- ce-extra entry — loads every .lua under the registered target directories
-- ============================================================================
-- Reusable loader: appendDir() detects one directory's *.lua files and
-- appends them into `files`, so future targets only need another appendDir()
-- call in buildFileList() (any extra path list can be spliced in as well).
-- Loaded by load_ce_extra.lua, or execute this file directly via
-- File -> Execute Script.
-- Internal api: a loaded file may return a function; loadAll() calls it
-- right after that file loads, passing SELF_DIR so the api can locate the
-- ce-extra directory regardless of the working directory.
local SELF_DIR
if type(debug) == "table" and type(debug.getinfo) == "function" then
	local info = debug.getinfo(1, "S")
	local src = info and info.source
	if type(src) == "string" and src:sub(1, 1) == "@" then
		SELF_DIR = src:sub(2):match("^(.*)[/\\][^/\\]*$")
	end
end
if type(SELF_DIR) ~= "string" or SELF_DIR == "" then
	error("[ce-extra] Cannot locate ce-extra directory.")
end
SELF_DIR = SELF_DIR:gsub("[/\\]+$", "")

local io = dofile(SELF_DIR .. "/lib-ce/io-ce.lua")

-- Build the full load list; `files` stays a plain extensible table.
local function buildFileList()
	local files = {}
	io.appendDir(files, SELF_DIR .. "/custom-type")
	io.appendDir(files, SELF_DIR .. "/plugin")
	-- appendDir(files, SELF_DIR .. "/emu")   -- future target example
	-- table.sort(files)
	return files
end

local function loadAll()
	local files = buildFileList()
	for i = 1, #files do
		print("[ce-extra] Loading " .. files[i])
		local ok, result = pcall(dofile, files[i])
		if not ok then
			error("[ce-extra] Failed to load " .. files[i] .. ": " .. tostring(result))
		end
		-- Internal api: a function returned by the file runs right after it
		-- loaded, so the file keeps its position in the load order.
		if type(result) == "function" then
			local apiOk, apiErr = pcall(result, SELF_DIR)
			if not apiOk then
				error("[ce-extra] Failed to run api of " .. files[i] .. ": " .. tostring(apiErr))
			end
		end
	end
	return #files
end

-- Initial auto-load (failures print instead of blocking with a dialog).
local ok, result = pcall(loadAll)
if ok then
	print("[ce-extra] loaded " .. result .. " file(s)")
else
	print("[ce-extra] load failed: " .. tostring(result))
end

-- Menu: Extra -> Reload ce-extra (re-runs every registered load target).
-- menu.ensure() owns the create-once name guard: re-executing this file
-- finds the existing items instead of duplicating them.
local menu = dofile(SELF_DIR .. "/lib-ce/menu-ce.lua")

menu.ensureSubMenuOfExtra({
	name = 'miCeExtraReload',
	caption = 'Reload ce-extra',
	onClick = function()
		local loaded, count = pcall(loadAll)
		if loaded then
			print("[ce-extra] reloaded " .. count .. " file(s)")
		else
			messageDialog('Reload ce-extra failed:\r\n' .. tostring(count), mtError, mbOK)
		end
	end,
})
