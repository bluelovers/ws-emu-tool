
local menu = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/menu.lua")

--- Get the main menu items collection
local function getMainMenu()
	return getMainForm().Menu.Items
end

--- Get or create the "Extra" menu item under the main menu
local function getMainMenuExtra()
	local mf = getMainMenu()
	local miExtra = menu.ensure(mf, {
		name = 'miExtra',
		caption = 'Extra',
		index = mf.Count - 2,
	})
	return miExtra
end

local function ensureSubMenuOfExtra(caption)
	local miExtra = getMainMenuExtra()
	return menu.ensure(miExtra, caption)
end

return {
	getMainMenu = getMainMenu,
	getMainMenuExtra = getMainMenuExtra,
	ensureSubMenuOfExtra = ensureSubMenuOfExtra,
}
