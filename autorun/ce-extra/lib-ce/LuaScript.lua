
--- Accessing a Cheat Table's main Lua script ( LuaScript )
--- https://forum.cheatengine.org/viewtopic.php?p=5780627&sid=d8af90c0089e806ff6d3b46eb1dfe6de
---
--- ```lua
---
--- getLuaScriptLines().add('Something')
--- getLuaScriptLines().add('Something else')
--- getLuaScriptLines().add('another line')
--- getLuaScriptLines().add('done')
---
--- print(getLuaScriptLines().Text)
--- // first line
--- print(getLuaScriptLines()[0])
---
--- // insert first line
--- getLuaScriptLines().Insert(0, 'endxxxxxx')
--- // delete first line
--- getLuaScriptLines().Delete(0)
---
--- // lines count
--- print(getLuaScriptLines().count)
---
--- ```
function getLuaScriptLines()
	for i = getFormCount() - 1, 0, -1 do
		local f = getForm(i)
		if (f.ClassName == 'TfrmAutoInject') and (f.IsEditing == false) and (f.ScriptMode == 'smLua') then
			return f.Assemblescreen.Lines
		end
	end
end
