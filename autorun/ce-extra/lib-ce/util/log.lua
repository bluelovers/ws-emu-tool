-- 共用日誌 (Log) 模組：各模組以 log_create 建立實例並掛上前綴 (Prefix)
-- 標示來源，等級判斷與組行由實例方法承接。
-- 設定分兩層：系統層 (log_setup) 影響所有實例，實例層於 log_create 指定、
-- 未指定者沿用系統層；另有心跳 (Heartbeat) 記錄，讓長時間跑動期間的沉默
-- 不被誤判為卡死。

local logEnum = dofile(getCheatEngineDir() .. [[autorun/ce-extra/lib/syntax/enum.lua]])

-- 日誌等級：數值越大越詳盡；關閉日誌一律走 enabled=false，不另設等級。
ENUM_LOG_LEVELS = logEnum.enumCreate({
	-- 只記錄錯誤。
	error = 1,
	-- 記錄警告與錯誤。
	warn = 2,
	-- 一般進度，預設等級門檻。
	info = 3,
	-- 除錯用的細節。
	debug = 4,
	-- 最詳盡的追蹤。
	trace = 5,
}, "LOG_LEVELS")

-- 實例建立後可調整的設定欄位：目前只開放 enabled，其餘待擴充。
local ENUM_LOG_SETTABLE = logEnum.enumCreate({ enabled = true }, "LOG_SETTABLE")

-- 等級標籤反查（數值 → 標籤文字）：供日誌行標示所屬等級，亦作為數值等級的合法集合。
local log_level_text = {}
for k, v in logEnum.enumPairs(ENUM_LOG_LEVELS) do
	log_level_text[v] = string.upper(k)
end

-- 系統層設定：prefix 為行前綴、enabled 為開關、level 為等級門檻、timestamp
-- 控制時間標記、level_label 控制是否標示等級。以全域表保存，重複 dofile
-- 載入時沿用既有設定。
LOG_STATE = LOG_STATE or {
	prefix = "",
	enabled = true,
	level = ENUM_LOG_LEVELS.info,
	timestamp = true,
	level_label = true,
}

-- 解讀等級：成員名（"info"）與其數值都須落在 Enum 內；未知名稱或數值拋錯，
-- 避免呼叫端以任意數字繞過 Enum 這個單一事實來源。
local function log_level_of(level)
	if type(level) == "number" then
		if log_level_text[level] ~= nil then return level end
	elseif type(level) == "string" and logEnum.enumHas(ENUM_LOG_LEVELS, level) then
		return ENUM_LOG_LEVELS[level]
	end
	error("unknown log level: " .. tostring(level), 2)
end

-- 套用兩層共用的設定欄位（prefix / enabled / level / timestamp / level_label）
-- 到 target：opts 未給定的欄位維持 target 原值，level 經 Enum 解讀。
local function log_apply_settings(target, opts)
	if opts.prefix ~= nil then target.prefix = tostring(opts.prefix) end
	if opts.enabled ~= nil then target.enabled = not not opts.enabled end
	if opts.level ~= nil then target.level = log_level_of(opts.level) end
	if opts.timestamp ~= nil then target.timestamp = not not opts.timestamp end
	if opts.level_label ~= nil then target.level_label = not not opts.level_label end
end

-- 實例的生效設定：實例有指定者優先，否則沿用系統層 LOG_STATE 同名欄位。
local function log_effective(inst, key)
	local v = inst[key]
	if v ~= nil then return v end
	return LOG_STATE[key]
end

-- 組出完整日誌行："[時間] [前綴] [等級] 訊息"，關閉的項目略過。
local function log_format(inst, level, msg)
	local out = {}
	if log_effective(inst, "timestamp") then
		out[#out + 1] = "[" .. os.date("%H:%M:%S") .. "]"
	end
	local prefix = log_effective(inst, "prefix") or ""
	if prefix ~= "" then
		out[#out + 1] = "[" .. prefix .. "]"
	end
	if log_effective(inst, "level_label") then
		out[#out + 1] = "[" .. log_level_text[level] .. "]"
	end
	out[#out + 1] = msg
	return table.concat(out, " ")
end

-- 實例的共用日誌行：日誌關閉或等級高於目前門檻時略過（回傳 false）。
-- 各參數以 tostring 併成單一訊息，以單空格分隔。
local function log_emit(inst, level, ...)
	if not log_effective(inst, "enabled") then return false end
	if level > log_effective(inst, "level") then return false end
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring((select(i, ...)))
	end
	print(log_format(inst, level, table.concat(parts, " ")))
	return true
end

-- 讀取系統層設定快照；log_setup 只寫入，讀取一律走此函式。
function log_config()
	return {
		prefix = LOG_STATE.prefix,
		enabled = LOG_STATE.enabled,
		level = LOG_STATE.level,
		timestamp = LOG_STATE.timestamp,
		level_label = LOG_STATE.level_label,
	}
end

-- 設定系統層日誌：接受 prefix / enabled / level / timestamp / level_label，
-- opts 未給定的欄位維持原值，level 可給成員名或數值。
function log_setup(opts)
	if opts == nil then return end
	log_apply_settings(LOG_STATE, opts)
end

-- 建立日誌實例：prefix 為行前綴，標示日誌來源（取函式或模組名稱）。
-- prefix / enabled / level / timestamp / level_label 未給定者沿用 LOG_STATE。
function log_create(opts)
	opts = opts or {}
	local inst = {}
	log_apply_settings(inst, opts)

	-- 各等級的日誌行：等級差異只在傳給 log_emit 的 Enum 成員，其餘行為一致。
	function inst:log_error(...) return log_emit(self, ENUM_LOG_LEVELS.error, ...) end
	function inst:log_warn(...) return log_emit(self, ENUM_LOG_LEVELS.warn, ...) end
	function inst:log_info(...) return log_emit(self, ENUM_LOG_LEVELS.info, ...) end
	function inst:log_debug(...) return log_emit(self, ENUM_LOG_LEVELS.debug, ...) end
	function inst:log_trace(...) return log_emit(self, ENUM_LOG_LEVELS.trace, ...) end

	-- 建立後調整實例設定：目前只開放 enabled，其餘欄位待擴充時再放開。
	function inst:log_set(changes)
		if changes == nil then return end
		for k in pairs(changes) do
			if not logEnum.enumHas(ENUM_LOG_SETTABLE, k) then
				error("log_set: unsupported option: " .. tostring(k), 2)
			end
		end
		if changes.enabled ~= nil then self.enabled = not not changes.enabled end
	end

	-- 心跳計時器：記錄起始時刻、上次記錄時刻與累計次數。
	function inst:log_beat_new()
		local now = os.time()
		return { started = now, last = now, count = 0 }
	end

	-- 心跳記錄：count（預設 1）累加進計時器，距上次記錄滿 interval 秒（預設 1）
	-- 才記一行 "elapsed=<Ns> count=<N>"，回傳 true 表示本次已記錄。
	-- 日誌關閉、等級不足或間隔未滿時只累計不記錄。
	function inst:log_beat(timer, interval, count)
		timer.count = timer.count + (count or 1)
		local now = os.time()
		if now - timer.last < (interval or 1) then return false end
		timer.last = now
		return log_emit(self, ENUM_LOG_LEVELS.info,
			string.format("elapsed=%ds count=%d", now - timer.started, timer.count))
	end

	return inst
end
