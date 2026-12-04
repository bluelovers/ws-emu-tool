/// <reference types="node" />

/**
 * CheatTable 讀寫驗證腳本
 */
import fs from 'node:fs';
import path from 'node:path';
import { CheatTable } from '../lib/cheat-table';

const ctPath = path.join(__dirname, '../../../file-ct/snes9x/SF16274_銀河戰國群雄傳.CT');
const table = new CheatTable(fs.readFileSync(ctPath));

const top = table.entries;
console.log('[1] top-level entries:', top.length);

const group = table.findEntryByDescription('或星資訊');
console.log('[2] find group "或星資訊":', group?.description, 'groupHeader =', group?.groupHeader, 'children =', group?.children.length);

const leaf = table.findEntryByDescription('技術力 (顯示)');
console.log('[3] find leaf "技術力 (顯示)":', leaf?.address, '| type =', leaf?.variableType);

const all = table.filterEntries(() => true);
console.log('[4] total entries (all levels):', all.length);

const xml = table.toString();
console.log('[5] serialize length:', xml.length);

const reparsed = new CheatTable(xml);
console.log('[6] re-parse top entries:', reparsed.entries.length, '| total:', reparsed.filterEntries(() => true).length);

const same = reparsed.toString() === xml;
console.log('[7] round-trip stable:', same);

if (!same || top.length === 0 || !group || !leaf)
{
	console.error('FAILED');
	process.exit(1);
}

console.log('OK');
