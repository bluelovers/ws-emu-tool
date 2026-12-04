dofile(getCheatEngineDir() .. [[autorun/ce-extra/emu/snes9x/structure/SF16274/char-structure.lua]])

-- 艦隊（非戰鬥）根分組描述。
local FLEET_ROOT_DESC = "艦隊 (非戰鬥) 0x50"

-- 艦隊（非戰鬥）角色結構產生邏輯：建置流程與 snes_build_char_structure
-- 共用（其他角色／區段群組／角色 N、退役與收尾驗證），角色名改以
-- CHAR_MAP_FILE_PATH 的對應表覆蓋；對應表為唯讀來源，不寫回。
--
--   opts.count  同 snes_build_char_structure；根分組固定為 FLEET_ROOT_DESC。
function snes_build_fleet_structure(opts)
	opts = opts or {}
	return snes_build_char_structure({
		count = opts.count,
		root_desc = FLEET_ROOT_DESC,
		name_map = true,
	})
end
