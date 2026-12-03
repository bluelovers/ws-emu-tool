--- Offset calculation helpers: forward address (base + offset x n), inverse
--- stride solved from two addresses, and conversion between string and
--- computable addresses.
---
--- ```lua
--- local offsetCalc = dofile("autorun/ce-extra/lib/offset-calc.lua")
--- local addr = offsetCalc.addressAt(0x7E5690, 0x150, 3)
--- local stride = offsetCalc.offsetBetween(0x7E6E3E, 0x7E774E, 29)
--- local n = offsetCalc.parseAddress("7E5690")
--- local s = offsetCalc.formatAddress(0x7E5690, "hex")
--- ```
local offsetCalc = {}

--Named output presets for offsetCalc.formatAddress: '0x' (default, 0x-prefixed
--uppercase hex), 'hex' (bare uppercase hex) and 'dec' (decimal).
local FORMATS = {
	["0x"] = "0x%X",
	hex = "%X",
	dec = "%d",
}

--Returns the address reached from base after n steps of offset. base and n
--are optional and default to 0 when omitted, so each omitted term drops out
--of the sum.
function offsetCalc.addressAt(base, offset, n)
	base = base or 0
	n = n or 0
	return base + offset * n
end

--Returns the offset satisfying addrA + offset x n = addrB, i.e. the stride
--between two known addresses over n steps. Returns nil plus 'invalid-n' when
--n is missing or zero, since the division would be undefined.
function offsetCalc.offsetBetween(addrA, addrB, n)
	if n == nil or n == 0 then return nil, "invalid-n" end
	return (addrB - addrA) / n
end

--Parses a string address into a computable number, accepting an optional
--0x/0X prefix and surrounding whitespace. Digits without the prefix are read
--as hex because bare address strings (e.g. 412C04 in CT files) are hex.
--Numbers pass through unchanged; anything else returns nil plus 'invalid'.
function offsetCalc.parseAddress(str)
	if type(str) == "number" then return str end
	if type(str) ~= "string" then return nil, "invalid" end
	local digits = str:match("^%s*(.-)%s*$")
	if digits:sub(1, 2):lower() == "0x" then digits = digits:sub(3) end
	if not digits:match("^%x+$") then return nil, "invalid" end
	return tonumber(digits, 16)
end

--Formats a computable address as a string with the preset named by fmt:
--'0x' (default) yields 0x7E5690, 'hex' yields 7E5690, 'dec' yields 5164688.
--Returns nil plus 'invalid-format' for an unknown preset.
function offsetCalc.formatAddress(value, fmt)
	local template = FORMATS[fmt or "0x"]
	if template == nil then return nil, "invalid-format" end
	return string.format(template, value)
end

return offsetCalc
