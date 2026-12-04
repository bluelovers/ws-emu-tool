/**
 * Cheat Engine 環境檢查：從 `.env` 取得 CE 主目錄與 MCP Bridge 路徑，
 * 逐一驗證其存在與 AI_Context 文件是否齊備，並同步 `celua.txt` 至 `test/cache`，
 * 作為 CE Lua API 查證的快取 (Cache) 來源。
 */
import dotenv from 'dotenv';
import { __ROOT, __TEST_CACHE } from '../__root';
import { basename, join } from 'upath2';
import { fsStatExistsSync } from 'fs-stat';
import { copyFileSync } from 'node:fs';
import { globSync } from 'fast-glob';

/**
 * 讀取專案 `.env` 並以 override 覆寫 (Override) 環境變數：
 * 確保下方路徑一律以 `.env` 內容為準，不受外層 shell 既有變數影響
 */
dotenv.config({
	path: join(__ROOT, '.env'),
	override: true,
});

/** 全檔檢查基準的兩條路徑根：CE 主目錄與 MCP Bridge 根目錄 */
const { CHEAT_ENGINE_PATH, CHEAT_ENGINE_MCP_BRIDGE_PATH } = process.env;

console.log('');
console.log('=== CE Paths Env ===');
console.dir({
	CHEAT_ENGINE_PATH,
	CHEAT_ENGINE_MCP_BRIDGE_PATH,
});

console.log('');
console.log('=== CE Paths Stat ===');
/**
 * 根路徑任一缺漏，其下的文件列舉與快取同步都會落空，
 * 故先逐條標示存在狀態方便定位
 */
[
	CHEAT_ENGINE_PATH,
	CHEAT_ENGINE_MCP_BRIDGE_PATH,
].forEach((path) =>
{
	_printPathStatus(path!);
});

_try(() =>
{

	console.log('');
	console.log('=== Cheat Engine Files ===', CHEAT_ENGINE_PATH);

	const ignore = [
		'**/CE_MCP_Bridge_Loader.lua',
		'**/load_ce_extra.lua',

		'!autorun/ce-extra',
	];

	for (const path of globSync([
		'autorun/**/*.lua',
	], {
		onlyFiles: true,
		cwd: CHEAT_ENGINE_PATH,
		unique: true,
		ignore,
	}))
	{
		const fullPath = join(CHEAT_ENGINE_PATH!, path);
		_printPathStatus(path, fullPath);
	}

	console.log('');
	console.log('=== CE Form Files ===');

	for (const path of globSync([
		'autorun/**/*.frm',
	], {
		onlyFiles: true,
		cwd: CHEAT_ENGINE_PATH,
		unique: true,
		ignore,
	}))
	{
		const fullPath = join(CHEAT_ENGINE_PATH!, path);
		_printPathStatus(path, fullPath);
	}

	console.log('');
	console.log('=== CE Config Files ===');

	for (const path of globSync([
		'autorun/.config/**',
		'autorun/**/*.cfg',
	], {
		onlyFiles: true,
		cwd: CHEAT_ENGINE_PATH,
		unique: true,
		ignore,
	}))
	{
		const fullPath = join(CHEAT_ENGINE_PATH!, path);
		_printPathStatus(path, fullPath);
	}

	console.log('');
	console.log('=== MCP & CE Extra Files ===');

	for (const path of globSync(ignore, {
		onlyFiles: true,
		cwd: CHEAT_ENGINE_PATH,
		unique: true,
	}))
	{
		const fullPath = join(CHEAT_ENGINE_PATH!, path);
		_printPathStatus(path, fullPath);
	}

});

_try(() =>
{
	console.log('');
	console.log('=== CE Lua Files ===');

	/**
	 * 將 CE 官方的 CE Lua API 文件 `celua.txt` 複製進 `test/cache` 覆寫舊副本：
	 * 該目錄為唯讀落地副本，來源更新時一律由本段重新取得
	 */
	[
		join(CHEAT_ENGINE_PATH!, 'celua.txt')
	].forEach((path) =>
	{
		_printPathStatus(path);
		copyFileSync(path, join(__TEST_CACHE, basename(path)));
	});
});

_try(() =>
{

	console.log('');
	console.log('=== MCP Bridge Files ===', CHEAT_ENGINE_MCP_BRIDGE_PATH);
	/**
	 * 列舉 Bridge 根目錄下的 AI_Context 說明文件與根層 `*.lua`，
	 * 確認 MCP 文件與腳本落地齊備
	 */
	for (const path of globSync([
		'AI_Context/**/*.md',
		'**/*.lua',
	], {
		onlyFiles: true,
		cwd: CHEAT_ENGINE_MCP_BRIDGE_PATH,
	}))
	{
		const fullPath = join(CHEAT_ENGINE_MCP_BRIDGE_PATH!, path);
		_printPathStatus(path, fullPath);
	}

});

/**
 * 輸出單一路徑的存在狀態
 *
 * @param path - 顯示於輸出的路徑字串
 * @param fullPath - 實際檢查的完整路徑，省略時直接檢查 `path`
 */
function _printPathStatus(path: string, fullPath?: string)
{
	const exists = fsStatExistsSync(fullPath || path, {});
	// console.dir({
	// 	path,
	// 	exists,
	// });
	console.log(exists ? '✅' : '❌', path);
}

function _try<T>(fn: () => T): T
{
	try {
		return fn();
	} catch (error) {
		console.error(error);
	}
	return undefined as unknown as T;
}
