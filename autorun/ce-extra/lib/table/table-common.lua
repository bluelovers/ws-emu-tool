--與功能無關的純表處理（不依賴 Cheat Engine API），供各模組共用。

local tableCommon = {}

--表的淺複製：僅複製第一層鍵值，巢狀表以參考傳遞；回傳新表，不動來源。
function tableCommon.shallowCopy(src)
	local out = {}
	for key, value in pairs(src) do
		out[key] = value
	end
	return out
end

return tableCommon
