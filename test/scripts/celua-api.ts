/**
 * 解析 CE 官方文件快取 `celua.txt`，收集其中記載的 CE Lua API 名稱。
 *
 * 名稱取自函式與類別方法的簽章行（識別字後接 `(`），供 `lua-fn.ts` 比對掃描結果；
 * 直接執行本檔時另輸出 JSON 紀錄至 `test/cache/celua-api.json`。
 */
import { readFile } from 'node:fs/promises';
import { join } from 'upath2';
import { outputJSON } from '@bluelovers/fs-json';
import { __TEST_CACHE } from '../__root';

/** 簽章行：行首識別字（可含縮排與 `function ` 前綴）後接 `(` 即為 API 名稱 */
const RE_CELUA_FN_DEF = /^\s*(?:function\s+)?([A-Za-z_][\w]*)\s*\(/;

/** 同行以 ` / ` 並列的第二個簽章（`readShortInteger(address) / readByte(address)`） */
const RE_CELUA_FN_DEF_ALT = /\)\s*\/\s*([A-Za-z_][\w]*)\s*\(/;

/**
 * 解析 `celua.txt` 內容，回傳已記載的 CE API 名稱（排序後）
 *
 * @param source - `celua.txt` 檔案內容
 */
function parseCeluaApiNames(source: string): string[]
{
	const celuaApiNames = new Set<string>();

	/**
	 * 逐行取簽章名稱：
	 *
	 * 1. 行首簽章涵蓋全域函式與縮排的類別方法
	 * 2. ` / ` 並列簽章補捉同一行的第二個名稱
	 */
	for (const line of source.split(/\r?\n/))
	{
		const defMatch = line.match(RE_CELUA_FN_DEF);

		if (defMatch)
		{
			celuaApiNames.add(defMatch[1]);
		}

		const altMatch = line.match(RE_CELUA_FN_DEF_ALT);

		if (altMatch)
		{
			celuaApiNames.add(altMatch[1]);
		}
	}

	return [...celuaApiNames].sort();
}

/**
 * 讀取 `test/cache/celua.txt` 並回傳已記載的 CE API 名稱（排序後）
 */
export async function loadCeluaApiNames(): Promise<string[]>
{
	const source = await readFile(join(__TEST_CACHE, 'celua.txt'), 'utf8');

	return parseCeluaApiNames(source);
}

(async () =>
{
	/**
	 * 僅直接執行本檔時輸出 JSON 紀錄；
	 * 被 `lua-fn.ts` 匯入時 `argv[1]` 指向該腳本，直接略過
	 */
	if (!process.argv[1]?.endsWith('celua-api.ts'))
	{
		return;
	}

	const celuaApi = await loadCeluaApiNames();

	console.log('celuaApi', celuaApi.length);

	await outputJSON(join(__TEST_CACHE, 'celua-api.json'), {
		celuaApi,
	});

})();
