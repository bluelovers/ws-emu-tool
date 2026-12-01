-- &gt;&gt;&gt; BEGIN SNES9X-SHARED snes9x 共用代碼 &lt;&lt;&lt;
-- 以下 API 由 snes9x 相關表格共用：基準位址取自 address list 中
-- base record 的 &lt;Address&gt;，據此把任意模組位址改寫成 "&lt;base&gt;+/-0xDELTA"。
-- 該 record 或 its Address 欄位不存在時一律拋錯，避免靜默產生錯誤位址。

-- Description pattern identifying the base record (ID 28) in the address list
SNES_BASE_DESC_PATTERN = "^base %(module%+412C04%)"

-- Parse '"module"+412C04' / 'module+412C04' / '0xABS' into (module, offset).
-- CE module offsets are bare hex ("snes9x-x64.exe"+BF47C6); 0x/0X prefix is optional.
local function parse_module_offset(expr)
  if type(expr) ~= "string" then return nil, nil end
  local offpat = "0?[xX]?(%x+)"
  local mod, off = expr:match('^%s*"([^"]+)"%s*%+%s*' .. offpat .. '%s*$')
  if not mod then
    mod, off = expr:match("^%s*([%w_%-%.]+)%s*%+%s*" .. offpat .. "%s*$")
  end
  if mod then return mod, tonumber(off, 16) end
  local abs = expr:match("^%s*0[xX][%x]+%s*$")
  if abs then return nil, tonumber(abs) end
  return nil, nil
end

-- Return the base record's &lt;Address&gt; expression (e.g. "snes9x-x64.exe"+412C04).
-- pattern overrides the description pattern (only for detection tests).
-- Raises an error when no matching record / non-empty Address exists.
function snes_base_address(pattern)
  local pat = pattern or SNES_BASE_DESC_PATTERN
  local list = getAddressList()
  for i = 0, list.Count - 1 do
    local rec = list.getMemoryRecord(i)
    if rec.Description and rec.Description:find(pat) and rec.Address and rec.Address ~= "" then
      return rec.Address
    end
  end
  error("SNES base record not found in address list: " .. tostring(pat), 2)
end

-- Rewrite an offset into "&lt;base&gt;+0xXXX"; the base comes from the record's
-- &lt;Address&gt; field. Accepts a number or a hex/decimal string as offset.
function snes_offset_address(offset, pattern)
  local base = snes_base_address(pattern)
  local n = tonumber(offset)
  if n == nil then
    error("invalid offset: " .. tostring(offset), 2)
  end
  return string.format("%s+0x%X", base, n)
end

-- Rewrite an absolute address expression (e.g. "snes9x-x64.exe"+BF47C6) into
-- "&lt;base&gt;+/-0xDELTA", rebased onto the record's &lt;Address&gt; field.
-- Errors when the base record is missing, the address is unparseable, or the
-- module differs from the base record's module.
function snes_rewrite_address(addr, pattern)
  local base = snes_base_address(pattern)
  local bmod, boff = parse_module_offset(base)
  local amod, aoff = parse_module_offset(addr)
  if amod == nil or aoff == nil then
    error("invalid address expression: " .. tostring(addr), 2)
  end
  if bmod == nil or boff == nil then
    error("base record address unparseable: " .. tostring(base), 2)
  end
  if amod ~= bmod then
    error(string.format("module mismatch: %s vs base %s", tostring(amod), tostring(bmod)), 2)
  end
  local delta = aoff - boff
  local sign = delta &lt; 0 and "-" or "+"
  return string.format("%s%s0x%X", base, sign, delta &lt; 0 and -delta or delta)
end

-- Locate a record by numeric ID or exact Description; errors when absent.
local function find_record(target)
  local list = getAddressList()
  for i = 0, list.Count - 1 do
    local rec = list.getMemoryRecord(i)
    if rec.ID == target or rec.Description == target then
      return rec
    end
  end
  error("record not found: " .. tostring(target), 2)
end

-- True when the expression is already written relative to base (base+0x..),
-- so re-basing it again would be wrong.
local function is_base_relative(base, expr)
  return type(expr) == "string"
    and expr:sub(1, #base) == base
    and expr:sub(#base + 1, #base + 1) == "+"
end

-- Rewrite one record's &lt;Address&gt; onto the base record. target is a record ID
-- (number) or an exact Description (string). The base record itself is
-- excluded; missing record / address stays an error.
function snes_update_record_address(target, addr)
  local rec = find_record(target)
  if rec.Description and rec.Description:find(SNES_BASE_DESC_PATTERN) then
    error("base record excluded from update: " .. tostring(target), 2)
  end
  rec.Address = snes_rewrite_address(addr)
  return rec.Address
end

-- Rewrite every record's &lt;Address&gt; onto the base record. Skipped: records
-- matching SNES_BASE_DESC_PATTERN, records without a module+offset address,
-- addresses already based, and module-mismatched addresses.
-- Returns "updated=&lt;n&gt; skipped=&lt;m&gt;".
function snes_update_all_records()
  local base = snes_base_address()
  local list = getAddressList()
  local updated, skipped = 0, 0
  for i = 0, list.Count - 1 do
    local rec = list.getMemoryRecord(i)
    local desc = rec.Description or ""
    local addr = rec.Address or ""
    if addr ~= "" and not desc:find(SNES_BASE_DESC_PATTERN) and not is_base_relative(base, addr) then
      local ok, rewritten = pcall(snes_rewrite_address, addr)
      if ok then
        rec.Address = rewritten
        updated = updated + 1
      else
        skipped = skipped + 1
      end
    elseif addr ~= "" then
      skipped = skipped + 1
    end
  end
  return string.format("updated=%d skipped=%d", updated, skipped)
end

snes_update_all_records()
-- &gt;&gt;&gt; END SNES9X-SHARED &lt;&lt;&lt;
