--- Read-only enum factory: the field table is frozen behind a proxy that
--- raises on an unknown read and on every write.
---
--- ```lua
--- local enum = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/syntax/enum.lua")
--- local Direction = enum.enumCreate({
--- 	Up = "UP",
--- 	Down = "DOWN",
--- 	Left = "LEFT",
--- 	Right = "RIGHT",
--- }, "Direction")
---
--- print(Direction.Up) -- UP
--- print(Direction.Nope) -- error: invalid enum field Direction.Nope
--- Direction.Up = "NO" -- error: enum Direction is read-only
--- for _, value in enum.enumPairs(Direction) do print(value) end
--- ```
---
--- Array form keeps definition order (`enum.enumPairs` walks the indices in
--- ascending order) and additionally exposes each string element as a named
--- field, so `Options.moManualExpandCollapse` and `Options[3]` both read
--- "moManualExpandCollapse". One table cannot carry both: Lua records no
--- iteration order for string keys, so order must come from the array shape
--- while the named lookup is derived from its element values.
---
--- `pairs(Direction)` also works, but only on Lua 5.2+; use enum.enumPairs when
--- the target may run on LuaJIT/5.1, where `pairs` ignores `__pairs`.
---
--- Every exported function keeps the `enum` prefix even though it hangs off the
--- `enum` table, so a search for `enumCreate`/`enumPairs`/`enumHas` returns only
--- this module's call sites instead of every `create`/`pairs`/`has` in the
--- project. The same rule applies to this file's private helpers.
local enum = {}

local tableCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/table/table-common.lua")

--Maps each proxy to its frozen source, weak on the key so a dropped enum can
--be collected together with the proxy that is its only strong reference.
local enumSources = setmetatable({}, { __mode = "k" })

--Maps each proxy to the named field lookup derived from an array-form source
--(element value → itself); keyed enums have none and stay lookup-free.
local enumNameFields = setmetatable({}, { __mode = "k" })

--Builds that lookup: only string elements can serve as names, and the element
--value is what a named read must yield.
local function enumNameLookup(source)
	local names = nil
	for i = 1, #source do
		local value = source[i]
		if type(value) == "string" then
			names = names or {}
			names[value] = value
		end
	end
	return names
end

--Builds the read error for a missing field, blaming the caller's line.
local function enumMissingField(name, key)
	if name == nil then
		return "invalid enum field: " .. tostring(key)
	end
	return ("invalid enum field %s.%s"):format(name, tostring(key))
end

--Builds the write error raised by any assignment through the proxy.
local function enumReadOnly(name)
	if name == nil then
		return "enum is read-only"
	end
	return ("enum %s is read-only"):format(name)
end

--Returns an iterator over the enum's fields, usable as
--`for key, value in enum.enumPairs(direction) do ... end`.
function enum.enumPairs(e)
	local source = enumSources[e]
	if source == nil then
		error("expected an enum created by enum.enumCreate", 2)
	end
	return next, source, nil
end

--Returns true when key is one of the enum's fields, false otherwise.
--Reads the frozen source directly (array form: its named lookup), so a missing
--field never raises.
function enum.enumHas(e, key)
	local source = enumSources[e]
	if source == nil then
		error("expected an enum created by enum.enumCreate", 2)
	end
	if rawget(source, key) ~= nil then return true end
	local names = enumNameFields[e]
	return names ~= nil and names[key] ~= nil
end

--Returns a read-only proxy exposing the fields of tbl.
--name is optional and only used to make errors name the enum.
function enum.enumCreate(tbl, name)
	if type(tbl) ~= "table" then
		error("enum.enumCreate expects a table, got " .. type(tbl), 2)
	end
	--Copies the field table so later edits by the caller cannot change the enum.
	local source = tableCommon.shallowCopy(tbl)
	--Array form: named reads fall back to the element values (nil for keyed enums).
	local names = enumNameLookup(source)
	local proxy = setmetatable({}, {
		__index = function(_, key)
			--Read through to the frozen source; raise only on an unknown key.
			local value = source[key]
			if value == nil and names ~= nil then
				value = names[key]
			end
			if value == nil then
				error(enumMissingField(name, key), 2)
			end
			return value
		end,
		__newindex = function()
			error(enumReadOnly(name), 2)
		end,
		--Honoured by `pairs` on Lua 5.2+ only; kept for that runtime.
		__pairs = function()
			return next, source, nil
		end,
		__tostring = function()
			local count = 0
			for _ in next, source do
				count = count + 1
			end
			if name == nil then
				return ("enum<%d fields>"):format(count)
			end
			return ("enum %s<%d fields>"):format(name, count)
		end,
	})
	enumSources[proxy] = source
	enumNameFields[proxy] = names
	return proxy
end

return enum
