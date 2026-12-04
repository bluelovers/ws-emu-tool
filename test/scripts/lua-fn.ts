/**
 * 除非執行時因為不存在 而報錯 否則不需要刪除未使用的引用
 *
 * 掃描 lua 腳本收集函數名稱並輸出 JSON：
 * `defined` 為本專案定義的函數；`ceApi` 為其餘被呼叫且記載於 `celua.txt` 的名稱，
 * 未見於 `celua.txt` 的殘留名稱另存 `ceApiUnknown` 欄位。
 *
 * 呼叫名稱會先剔除註解、字串、Lua 標準庫、字串／io 方法、函數參數與本專案客製前綴，
 * 再以 `celua-api.ts` 解析出的已知清單分欄，區分真正的 CE API 與待查項目。
 */
import { readFile } from 'node:fs/promises';
import { isAbsolute } from 'node:path';
import { join } from 'upath2';
import { newJSONC } from 'jsonc-handler';
import { outputJSON } from '@bluelovers/fs-json';
import { globStream } from 'fast-glob';
import { loadCeluaApiNames } from './celua-api';
import { __TEST_CACHE, __TEST_CE_EXTRA, __TEST_TEMP } from '../__root';

/** Lua 語法關鍵字：`if (x)` 這類寫法不是函數呼叫，收集時須排除 */
const LUA_KEYWORDS = new Set([
	'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function',
	'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return',
	'then', 'true', 'until', 'while',
]);

/** Lua 標準庫全域函數：非 CE API */
const LUA_STDLIB_GLOBALS = new Set([
	'assert', 'collectgarbage', 'dofile', 'error', 'gcinfo', 'getfenv', 'getmetatable',
	'ipairs', 'load', 'loadfile', 'loadstring', 'module', 'next', 'pairs', 'pcall',
	'print', 'rawequal', 'rawget', 'rawlen', 'rawset', 'require', 'select',
	'setfenv', 'setmetatable', 'tonumber', 'tostring', 'type', 'unpack', 'warn', 'xpcall',
]);

/** Lua 標準庫命名空間：`string.format`、`io.open` 這類呼叫整筆剔除 */
const LUA_STDLIB_NAMESPACES = new Set([
	'bit', 'bit32', 'coroutine', 'debug', 'io', 'math', 'os', 'package', 'string', 'table', 'utf8',
]);

/** Lua 字串物件方法：接收者多為變數或字串常量（`desc:match`、`("x"):format`） */
const LUA_STRING_METHODS = new Set([
	'byte', 'char', 'dump', 'find', 'format', 'gmatch', 'gsub', 'len', 'lower',
	'match', 'pack', 'rep', 'reverse', 'sub', 'unpack', 'upper',
]);

/** Lua io 檔案物件方法：接收者為 `io.open` 回傳的檔案句柄（`dst:write`） */
const LUA_IO_METHODS = new Set([
	'close', 'flush', 'lines', 'read', 'seek', 'setvbuf', 'write',
]);

/**
 * 本專案客製過濾前綴：這些物件由專案建立，
 * 其方法呼叫（表單與表單元件）不計入 CE API
 */
const PROJECT_FILTER_PREFIXES = [
	'DDLEditor',
	'luaScript',
];

/** 本專案客製過濾名稱：與 CE API 同名但屬於專案的呼叫 */
const PROJECT_FILTER_NAMES = new Set<string>([]);

/** 函數定義：`function foo`、`local function foo`、`function M.foo`、`function M:foo` */
const RE_FUNCTION_DEF = /\b(?:local\s+)?function\s+([A-Za-z_][\w]*(?:[.:][\w]+)*)/g;

/** 匿名函數指派：`local foo = function(...)`，其名稱同屬專案定義 */
const RE_LOCAL_FN_DEF = /\blocal\s+([A-Za-z_][\w]*)\s*=\s*function\b/g;

/** 函數參數：收集後用於剔除參數被當作函數呼叫的名稱（`fn(rec)`、`after(x)`） */
const RE_FUNCTION_PARAMS = /\bfunction\s*(?:[A-Za-z_][\w.:]*\s*)?\(([^)]*)\)/g;

/** 區域變數宣告：`local a, b = ...`，同屬參數類名稱 */
const RE_LOCAL_DECL = /\blocal\s+(?:function\s+)?([A-Za-z_][\w]*(?:\s*,\s*[A-Za-z_][\w]*)*)/g;

/** 函數呼叫：取 `(` 前的完整名稱（`foo`、`M.foo`、`M:foo`） */
const RE_FUNCTION_CALL = /\b([A-Za-z_][\w]*(?:\s*[.:]\s*[A-Za-z_][\w]*)*)\s*\(/g;

/**
 * 註解與字串一併剔除：
 *
 * 1. 區塊註解 `--[==[ ]==]`、行註解 `--`
 * 2. 長字串 `[[ ]]`、雙引號與單引號字串
 *
 * 字串若不剔除，`" file(s)"`、`"%d ("` 會被誤判為函數呼叫
 */
const RE_COMMENT_OR_STRING = /--\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|\[(=*)\[[\s\S]*?\]\2\]|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'/g;

/** 統一名稱格式：移除 `.` / `:` 周圍空白（`M . foo` → `M.foo`） */
function normalizeFunctionName(name: string)
{
	return name.replace(/\s+/g, '');
}

/** 取末段名稱（`M.foo` → `foo`）：呼叫與定義的前綴可能不同 */
function bareFunctionName(name: string)
{
	return name.split(/[.:]/).pop()!;
}

/** 取首段名稱（`M.foo` → `M`）：用於判斷命名空間與專案前綴 */
function headFunctionName(name: string)
{
	return name.split(/[.:]/)[0];
}

/** 依分隔號切開參數串，取得參數名稱清單（略過 `...` 與空白） */
function splitParamNames(params: string)
{
	return params
		.split(',')
		.map(part => part.trim())
		.filter(part => /^[A-Za-z_][\w]*$/.test(part));
}

(async () =>
{
	const scanRoot = __TEST_CE_EXTRA;

	console.log('scanRoot', scanRoot);

	/** 本專案定義的函數名稱 */
	const definedNames = new Set<string>();

	/** 被呼叫的函數名稱 */
	const usedNames = new Set<string>();

	/** 函數參數與區域變數名稱：其呼叫不屬於全域 API */
	const localVarNames = new Set<string>();

	let fileCount = 0;

	/**
	 * 逐檔處理：
	 *
	 * 1. 剝除註解與字串，避免其中內容被誤判為函數呼叫
	 * 2. 收集 `function` 定義、參數與區域變數名稱
	 * 3. 收集 `(` 前的呼叫名稱並排除 Lua 語法關鍵字
	 */
	for await (const entry of globStream([

		'**/*.lua',

	], {
		cwd: scanRoot,
		onlyFiles: true,
	}))
	{
		const entryPath = typeof entry === 'string' ? entry : (entry as any).path as string;
		const filePath = isAbsolute(entryPath) ? entryPath : join(scanRoot, entryPath);

		const source = await readFile(filePath, 'utf8');
		const code = source.replace(RE_COMMENT_OR_STRING, '');

		fileCount++;

		for (const match of code.matchAll(RE_FUNCTION_DEF))
		{
			definedNames.add(normalizeFunctionName(match[1]));
		}

		for (const match of code.matchAll(RE_LOCAL_FN_DEF))
		{
			definedNames.add(normalizeFunctionName(match[1]));
		}

		for (const match of code.matchAll(RE_FUNCTION_PARAMS))
		{
			for (const name of splitParamNames(match[1]))
			{
				localVarNames.add(name);
			}
		}

		for (const match of code.matchAll(RE_LOCAL_DECL))
		{
			for (const name of match[1].split(','))
			{
				const trimmed = name.trim();

				if (/^[A-Za-z_][\w]*$/.test(trimmed))
				{
					localVarNames.add(trimmed);
				}
			}
		}

		for (const match of code.matchAll(RE_FUNCTION_CALL))
		{
			const name = normalizeFunctionName(match[1]);

			if (LUA_KEYWORDS.has(name))
			{
				continue;
			}

			usedNames.add(name);
		}
	}

	/** 本專案定義的函數（排序後） */
	const defined = [...definedNames].sort();

	/** 定義名稱的末段集合：跨模組呼叫的前綴可能與定義不同 */
	const definedBareNames = new Set(defined.map(bareFunctionName));

	/**
	 * 扣除下列各項後的呼叫名稱：
	 *
	 * 1. 本專案定義（含跨模組前綴差異）與函數參數／區域變數
	 * 2. Lua 標準庫（全域函數與命名空間）
	 * 3. 字串／io 物件方法
	 * 4. 本專案客製過濾前綴與名稱
	 */
	const ceApiResidual = [...usedNames]
		.filter((name) =>
		{
			const bare = bareFunctionName(name);
			const head = headFunctionName(name);
			const isQualified = name.includes('.') || name.includes(':');

			return !definedNames.has(name)
				&& !definedBareNames.has(bare)
				&& !localVarNames.has(bare)
				&& !LUA_STDLIB_GLOBALS.has(name)
				&& !LUA_STDLIB_NAMESPACES.has(head)
				&& !LUA_STRING_METHODS.has(bare)
				&& !(isQualified && LUA_IO_METHODS.has(bare))
				&& !PROJECT_FILTER_PREFIXES.some(prefix => name === prefix || name.startsWith(prefix + '.') || name.startsWith(prefix + ':'))
				&& !PROJECT_FILTER_NAMES.has(name);
		})
		.sort();

	/** `celua.txt` 記載的 CE API 名稱集合：殘留名稱據此分欄 */
	const celuaApiNames = new Set(await loadCeluaApiNames());

	/** 記載於 `celua.txt` 的已知 CE API（排序後） */
	const ceApi: string[] = [];

	/** 未見於 `celua.txt` 的殘留名稱（排序後），供人工查證 */
	const ceApiUnknown: string[] = [];

	for (const name of ceApiResidual)
	{
		(celuaApiNames.has(bareFunctionName(name)) ? ceApi : ceApiUnknown).push(name);
	}

	console.log('files', fileCount, 'defined', defined.length, 'used', usedNames.size, 'locals', localVarNames.size, 'celuaApi', celuaApiNames.size, 'ceApi', ceApi.length, 'ceApiUnknown', ceApiUnknown.length);

	await Promise.all([
		outputJSON(join(__TEST_CACHE, 'lua-fn.json'), {
			defined,
			// ceApi,
			// ceApiUnknown,
		}),
		outputJSON(join(__TEST_CACHE, 'lua-fn-ce.json'), {
			ceApi,
			ceApiUnknown,
		}),
	]);

})();
