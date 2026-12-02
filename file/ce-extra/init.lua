-- ============================================================================
-- ce-extra entry — loads every .lua under the registered target directories
-- ============================================================================
-- Reusable loader: appendDir() detects one directory's *.lua files and
-- appends them into `files`, so future targets only need another appendDir()
-- call in buildFileList() (any extra path list can be spliced in as well).
-- Loaded by load_ce_extra.lua, or execute this file directly via
-- File -> Execute Script.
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

-- Guard: depending on the CE build, getFileList returns either bare file
-- names or absolute paths. Only join bare names; never re-join a full path.
local function toFullPath(dir, entry)
    if type(entry) ~= "string" or entry == "" then
        return nil
    end
    if entry:match("^%a:[/\\]") or entry:match("^[/\\][/\\]") then
        return entry
    end
    return dir .. "/" .. entry
end

-- Reusable: detect every *.lua in `dir` and append the paths into `files`.
local function appendDir(files, dir, mask)
    local list = getFileList(dir, mask or "*.lua", false) or {}
    for i = 1, #list do
        local path = toFullPath(dir, list[i])
        if path then
            files[#files + 1] = path
        end
    end
end

-- Build the full load list; `files` stays a plain extensible table.
local function buildFileList()
    local files = {}
    appendDir(files, SELF_DIR .. "/custom-type")
    -- appendDir(files, SELF_DIR .. "/emu")   -- future target example
    -- table.sort(files)
    return files
end

local function loadAll()
    local files = buildFileList()
    for i = 1, #files do
        local ok, err = pcall(dofile, files[i])
        if not ok then
            error("[ce-extra] Failed to load " .. files[i] .. ": " .. tostring(err))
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
-- Name guard prevents duplicate items when this file is executed again.
local mf = getMainForm().Menu.Items
local miExtra
for i = 0, mf.Count - 1 do
    if mf[i].Name == 'miExtra' then miExtra = mf[i] end
end
if miExtra == nil then
    miExtra = createMenuItem(mf)
    miExtra.Name = 'miExtra'
    miExtra.Caption = 'Extra'
    mf.insert(mf.Count - 2, miExtra)
end

local miReload
for i = 0, miExtra.Count - 1 do
    if miExtra[i].Name == 'miCeExtraReload' then miReload = miExtra[i] end
end
if miReload == nil then
    miReload = createMenuItem(miExtra)
    miReload.Name = 'miCeExtraReload'
    miReload.Caption = 'Reload ce-extra'
    miReload.onClick = function()
        local loaded, count = pcall(loadAll)
        if loaded then
            print("[ce-extra] reloaded " .. count .. " file(s)")
        else
            messageDialog('Reload ce-extra failed:\r\n' .. tostring(count), mtError, mbOK)
        end
    end
    miExtra.add(miReload)
end
