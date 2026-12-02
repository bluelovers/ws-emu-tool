--- Marked block helpers: locate, verify and replace the content between
--- `-- BEGIN <name> ===` and `-- END <name> ===` comment markers.
---
--- ```lua
--- local markedBlock = dofile("autorun/ce-extra/lib/marked-block.lua")
--- local text, err = markedBlock.set(text, 'SNES9X-SHARED', content)
--- ```
local markedBlock = {}

--Escapes magic characters of a block name for use in Lua patterns.
local function escapeName(name)
	return (name:gsub("(%W)","%%%1"))
end

--Returns the start/end positions of every occurrence of pattern in text.
local function findAll(text, pattern)
	local positions = {}
	local init = 1
	while true do
		local s, e = string.find(text, pattern, init)
		if s == nil then break end
		positions[#positions+1] = {s, e}
		init = e + 1
	end
	return positions
end

--Detects the line ending used by text.
local function detectEol(text)
	if text:find("\r\n",1,true) then return "\r\n" end
	if text:find("\n",1,true) then return "\n" end
	return "\r\n"
end

--Builds the BEGIN and END marker lines of a block name.
function markedBlock.markers(name)
	return "-- BEGIN "..name.." ===", "-- END "..name.." ==="
end

--Checks that both markers exist exactly once and in the correct order.
--Returns true, or nil plus 'not-found', 'duplicate' or 'unmatched'.
function markedBlock.verify(text, name)
	local begins = findAll(text,"%-%- BEGIN "..escapeName(name).." ===")
	local ends = findAll(text,"%-%- END "..escapeName(name).." ===")
	if #begins == 0 and #ends == 0 then return nil,"not-found" end
	if #begins > 1 or #ends > 1 then return nil,"duplicate" end
	if #begins == 0 or #ends == 0 then return nil,"unmatched" end
	if ends[1][1] < begins[1][1] then return nil,"unmatched" end
	return true
end

--Locates the marked block of name.
--Returns beginStart, beginEnd, endStart, endEnd or nil plus an error reason.
function markedBlock.find(text, name)
	local ok, err = markedBlock.verify(text, name)
	if ok ~= true then return nil, err end
	local bs, be = string.find(text,"%-%- BEGIN "..escapeName(name).." ===")
	local es, ee = string.find(text,"%-%- END "..escapeName(name).." ===")
	return bs, be, es, ee
end

--Replaces the content between the existing markers.
--Returns the new text or nil plus an error reason.
function markedBlock.replace(text, name, content)
	local bs, be, es, ee = markedBlock.find(text, name)
	if bs == nil then return nil, be end
	local eol = detectEol(text)
	return text:sub(1,be)..eol..content..eol..text:sub(es)
end

--Replaces the marked block content, appending a new block when it does not exist.
--An empty content on a missing block leaves the text unchanged.
--Returns the new text or nil plus an error reason.
function markedBlock.set(text, name, content)
	local bs, be, es, ee = markedBlock.find(text, name)
	if bs ~= nil then
		local eol = detectEol(text)
		return text:sub(1,be)..eol..content..eol..text:sub(es)
	end
	if be ~= "not-found" then return nil, be end
	if content == "" then return text end
	local eol = detectEol(text)
	local beginMarker, endMarker = markedBlock.markers(name)
	if text ~= "" and text:sub(-1):match("[\r\n]") == nil then text = text..eol end
	return text..beginMarker..eol..content..eol..endMarker
end

return markedBlock
