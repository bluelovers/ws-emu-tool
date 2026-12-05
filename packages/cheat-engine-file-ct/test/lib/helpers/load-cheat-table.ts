import fs from 'node:fs';
import path from 'node:path';
import { CheatTable } from '../../../lib/cheat-table';
import { __ROOT_WS } from '../../../../../__root_ws';

const __CT_PATH = path.join(__ROOT_WS, 'file-ct/snes9x/SF16274_銀河戰國群雄傳.CT');

/**
 * 載入目標 CT 檔並回傳 CheatTable 實例
 */
export function _loadCheatTable(): CheatTable
{
	return new CheatTable(fs.readFileSync(__CT_PATH));
}
