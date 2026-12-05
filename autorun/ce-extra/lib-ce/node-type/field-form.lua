local enum = dofile(getCheatEngineDir() .. "autorun/ce-extra/lib/syntax/enum.lua")

-- node-type 欄位 form（CT 呈現形式）的已知值：
-- 節點定義（MemoryRecord.lua / DropDownList.lua 的 form 欄位）
-- 與 core.lua 的載入驗證都引用此處
-- form 屬封閉集合：core.node_def 只接受這三個成員，載入即驗證。
return enum.enumCreate({
	-- 節點元素上的屬性（如 <CheatEntry NoCheckbox="1">）。
	Attr = "attr",
	-- 節點的子元素，值在文字內容（如 <Description>…</Description>）。
	Elem = "elem",
	-- 節點的子元素，值在該子元素的屬性集：每個旗標一個屬性、值為 "1"、缺席省略
	-- （如 <Options moHideChildren="1" moManualExpandCollapse="1"/>）。
	ElemAttrs = "elem-attrs",
}, "ENUM_NT_FORMS")
