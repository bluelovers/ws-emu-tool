--- Marked block helpers: locate, verify, trim and replace the content between
--- `-- BEGIN <name> ===` and `-- END <name> ===` comment markers.
---
--- ```lua
--- local markedBlock = dofile("autorun/ce-extra/lib/marked-block.lua")
--- local text, err = markedBlock.set(text, 'SNES9X-SHARED', code)
--- ```
local markedBlock = {}

local textCommon = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/text/text-common.lua")

--Returns the start/end positions of every occurrence of pattern in text.
local function findAll(text, pattern)
	local positions = {}
	local init = 1
	while true do
		local s, e = string.find(text, pattern, init)
		if s == nil then break end
		positions[#positions + 1] = { s, e }
		init = e + 1
	end
	return positions
end

--Detects the line ending used by text.
local function detectEol(text)
	if text:find("\r\n", 1, true) then return "\r\n" end
	if text:find("\n", 1, true) then return "\n" end
	return "\r\n"
end

--Splits text into lines without their line endings, also dropping the \r of
--a CRLF pair so it cannot leak into the reassembled text.
local function splitLines(text)
	local lines = {}
	local pos = 1
	while true do
		local nl = string.find(text, "\n", pos, true)
		if nl == nil then
			lines[#lines + 1] = (string.sub(text, pos):gsub("\r$", ""))
			return lines
		end
		lines[#lines + 1] = (string.sub(text, pos, nl - 1):gsub("\r$", ""))
		pos = nl + 1
	end
end

--Builds the blank-line padded content between two markers.
local function padded(eol, content)
	if content == "" then return eol .. eol end
	return eol .. eol .. content .. eol .. eol
end

--Clamps a blank-line count to the range 1..2 (three or more collapse to two).
local function clampBlanks(blanks)
	if blanks < 1 then return 1 end
	if blanks > 2 then return 2 end
	return blanks
end

--Normalizes the text in front of a marker so it ends with one or two blank
--lines before the marker line, collapsing three or more to two. An empty
--prefix (marker at the very start) is kept as is; a prefix made only of
--whitespace becomes a single blank line.
local function padBefore(prefix, eol)
	if prefix == "" then return prefix end
	local base = prefix:gsub("[\r\n \t]*$", "")
	local newlines = select(2, prefix:sub(#base + 1):gsub("\n", ""))
	if base == "" then
		return string.rep(eol, clampBlanks(newlines))
	end
	return base .. string.rep(eol, clampBlanks(newlines - 1) + 1)
end

--Normalizes the text after a marker so it starts with one or two blank lines
--after the marker line, collapsing three or more to two, keeping the rest
--untouched.
local function padAfter(suffix, eol)
	local _, leadEnd = suffix:find("^([ \t]*\r?\n)+")
	local lead = suffix:sub(1, leadEnd or 0)
	local newlines = select(2, lead:gsub("\n", ""))
	local rest = suffix:sub(#lead + 1)
	return string.rep(eol, clampBlanks(newlines - 1) + 1) .. rest
end

--Builds the BEGIN and END marker lines of a block name.
function markedBlock.markers(name)
	return "-- BEGIN " .. name .. " ===", "-- END " .. name .. " ==="
end

--Builds the Lua patterns matching the marker lines of markedBlock.markers.
local function markerPatterns(name)
	local beginMarker, endMarker = markedBlock.markers(name)
	return textCommon.escapePattern(beginMarker), textCommon.escapePattern(endMarker)
end

--Removes blank lines at the start and end of the code, keeping the
--indentation of the first and last real code lines.
--Returns the trimmed code joined with the line ending detected from it.
function markedBlock.trim(code)
	local lines = splitLines(code)
	local first = 1
	local last = #lines
	while first <= last and lines[first]:match("^[ \t\r]*$") do first = first + 1 end
	while last >= first and lines[last]:match("^[ \t\r]*$") do last = last - 1 end
	if first > last then return "" end
	return table.concat(lines, detectEol(code), first, last)
end

--Locates both markers, checking that each exists exactly once and in the
--correct order.
--Returns beginStart, beginEnd, endStart, endEnd or nil plus an error reason.
local function locateMarkers(text, name)
	local beginPattern, endPattern = markerPatterns(name)
	local begins = findAll(text, beginPattern)
	local ends = findAll(text, endPattern)
	if #begins == 0 and #ends == 0 then return nil, "not-found" end
	if #begins > 1 or #ends > 1 then return nil, "duplicate" end
	if #begins == 0 or #ends == 0 then return nil, "unmatched" end
	if ends[1][1] < begins[1][1] then return nil, "unmatched" end
	return begins[1][1], begins[1][2], ends[1][1], ends[1][2]
end

--Checks that both markers exist exactly once and in the correct order.
--Returns true, or nil plus 'not-found', 'duplicate' or 'unmatched'.
function markedBlock.verify(text, name)
	local bs, err = locateMarkers(text, name)
	if bs == nil then return nil, err end
	return true
end

--Checks the block is safe for markedBlock.set: an absent block counts as
--valid (set() creates it), only duplicate or unmatched markers are rejected.
--Returns true, or nil plus 'duplicate' or 'unmatched'.
function markedBlock.verifyForSet(text, name)
	local verified, err = markedBlock.verify(text, name)
	if verified ~= nil or err == "not-found" then return true end
	return nil, err
end

--Locates the marked block of name.
--Returns beginStart, beginEnd, endStart, endEnd or nil plus an error reason.
function markedBlock.find(text, name)
	return locateMarkers(text, name)
end

--Returns the trimmed content of the marked block, or nil plus an error reason.
function markedBlock.get(text, name)
	local bs, be, es, ee = markedBlock.find(text, name)
	if bs == nil then return nil, be end
	return markedBlock.trim(text:sub(be + 1, es - 1))
end

--Trims the code first, then replaces the content between the existing markers.
--Returns the new text or nil plus an error reason.
function markedBlock.replace(text, name, content)
	content = markedBlock.trim(content)
	local bs, be, es, ee = markedBlock.find(text, name)
	if bs == nil then return nil, be end
	local eol = detectEol(text)
	return text:sub(1, be) .. eol .. content .. eol .. text:sub(es)
end

--Trims the code first, then replaces the marked block content, appending a new
--block when it does not exist. The code is always padded with blank lines
--inside the markers, and the surrounding text is normalized so the block keeps
--one or two blank lines before the BEGIN marker and after the END marker,
--collapsing three or more blank lines to two.
--An empty content on a missing block leaves the text unchanged.
--Returns the new text or nil plus an error reason.
function markedBlock.set(text, name, content)
	content = markedBlock.trim(content)
	local bs, be, es, ee = markedBlock.find(text, name)
	local eol = detectEol(text)
	local beginMarker, endMarker = markedBlock.markers(name)
	if bs ~= nil then
		return padBefore(text:sub(1, bs - 1), eol)
				.. beginMarker .. padded(eol, content) .. endMarker
				.. padAfter(text:sub(ee + 1), eol)
	end
	if be ~= "not-found" then return nil, be end
	if content == "" then return text end
	return padBefore(text, eol)
			.. beginMarker .. padded(eol, content) .. endMarker .. padAfter("", eol)
end

return markedBlock
