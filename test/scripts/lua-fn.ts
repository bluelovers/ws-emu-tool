/**
 * 除非執行時因為不存在 而報錯 否則不需要刪除未使用的引用
 *
 * 掃描 lua 腳本收集函數名稱並輸出 JSON：
 * `defined` 為本專案定義的函數；`ceApi` 為其餘被呼叫的名稱，視為 CE 提供的 lua API。
 */
import { readFile } from 'node:fs/promises';
import { isAbsolute } from 'node:path';
import { join } from 'upath2';
import { newJSONC } from 'jsonc-handler';
import { outputJSON } from '@bluelovers/fs-json';
import { globStream } from 'fast-glob';
import { __TEST_CE_EXTRA, __TEST_TEMP } from '../__root';

/** Lua 語法關鍵字：`if (x)` 這類寫法不是函數呼叫，收集時須排除 */
const LUA_KEYWORDS = new Set([
	'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function',
	'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return',
	'then', 'true', 'until', 'while',
]);

/** 函數定義：`function foo`、`local function foo`、`function M.foo`、`function M:foo` */
const RE_FUNCTION_DEF = /\b(?:local\s+)?function\s+([A-Za-z_][\w]*(?:[.:][\w]+)*)/g;

/** 函數呼叫：取 `(` 前的完整名稱（`foo`、`M.foo`、`M:foo`） */
const RE_FUNCTION_CALL = /\b([A-Za-z_][\w]*(?:\s*[.:]\s*[A-Za-z_][\w]*)*)\s*\(/g;

/** 區塊註解 `--[[ ]]` / `--[==[ ]==]`，剝除後才不會被誤判為函數呼叫 */
const RE_BLOCK_COMMENT = /--\[(=*)\[[\s\S]*?\]\1\]/g;

/** 行註解 `--`，剝除後才不會被誤判為函數呼叫 */
const RE_LINE_COMMENT = /--[^\n]*/g;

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

(async () =>
{
	const scanRoot = __TEST_CE_EXTRA;

	console.log('scanRoot', scanRoot);

	/** 本專案定義的函數名稱 */
	const definedNames = new Set<string>();

	/** 被呼叫的函數名稱 */
	const usedNames = new Set<string>();

	let fileCount = 0;

	/**
	 * 逐檔處理：
	 *
	 * 1. 讀取檔案並剝除註解，避免註解內容被誤判為函數呼叫
	 * 2. 收集 `function` 定義名稱
	 * 3. 收集 `(` 前的呼叫名稱並排除 Lua 語法關鍵字
	 */
	for await (const entry of globStream([

		'**/*.lua',

	], {
		cwd: scanRoot,
		onlyFiles: true,
	}))
	{
		const entryPath = typeof entry === 'string' ? entry : entry.path;
		const filePath = isAbsolute(entryPath) ? entryPath : join(scanRoot, entryPath);

		const source = await readFile(filePath, 'utf8');
		const code = source
			.replace(RE_BLOCK_COMMENT, '')
			.replace(RE_LINE_COMMENT, '');

		fileCount++;

		for (const match of code.matchAll(RE_FUNCTION_DEF))
		{
			definedNames.add(normalizeFunctionName(match[1]));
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

	/** 扣除本專案定義後的呼叫名稱，即 CE 提供的 lua API */
	const ceApi = [...usedNames]
		.filter(name => !definedNames.has(name) && !definedBareNames.has(bareFunctionName(name)))
		.sort();

	console.log('files', fileCount, 'defined', defined.length, 'used', usedNames.size, 'ceApi', ceApi.length);

	await outputJSON(join(__TEST_TEMP, 'lua-fn.json'), {
		defined,
		ceApi,
	});

})();
