--與功能無關的純文字處理（不依賴 Cheat Engine API），供各模組共用。

local textCommon = {}

--'true' 字串轉為布林值；其餘（含缺漏）一律為 false。
function textCommon.toBoolean(value)
	if value == 'true' then
		return true
	end
	return false
end

--換行正規化：\r\n 統一為 \n，使跨來源取得的同一段文字可直接比對。
function textCommon.normalizeNewlines(s)
	return (tostring(s):gsub("\r\n", "\n"))
end

--逸出字串中的魔術字元，使其可安全用於 Lua pattern 比對。
function textCommon.escapePattern(s)
	return (s:gsub("(%W)", "%%%1"))
end

return textCommon
