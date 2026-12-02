-- ============================================================================
-- ce-extra loader — loads ce-extra/init.lua (the ce-extra entry file)
-- ============================================================================
-- Directory resolution: CE_EXTRA_DIR global (points at the entry file's
-- directory) first, then this file's own directory + ./ce-extra
-- (File -> Execute Script). Both files resolve to the same folder, so the
-- entry's own relative lookups stay valid either way.
local EXTRA_DIR = CE_EXTRA_DIR
if type(EXTRA_DIR) ~= "string" or EXTRA_DIR == "" then
    if type(debug) == "table" and type(debug.getinfo) == "function" then
        local info = debug.getinfo(1, "S")
        local src = info and info.source
        if type(src) == "string" and src:sub(1, 1) == "@" then
            EXTRA_DIR = src:sub(2):match("^(.*)[/\\][^/\\]*$")
        end
    end
    if type(EXTRA_DIR) == "string" and EXTRA_DIR ~= "" then
        EXTRA_DIR = EXTRA_DIR .. "/ce-extra"
    end
end
if type(EXTRA_DIR) ~= "string" or EXTRA_DIR == "" then
    error("[load_ce_extra] Cannot locate ce-extra/init.lua. Set the CE_EXTRA_DIR global (the ce-extra directory) before loading this file.")
end
EXTRA_DIR = EXTRA_DIR:gsub("[/\\]+$", "")
if EXTRA_DIR:match("%.lua$") then
    error("[load_ce_extra] CE_EXTRA_DIR must point at the ce-extra directory, not a file: " .. EXTRA_DIR)
end

dofile(EXTRA_DIR .. "/init.lua")
