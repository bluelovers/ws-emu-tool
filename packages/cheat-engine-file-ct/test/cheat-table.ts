/// <reference types="node" />

/**
 * CheatTable 讀寫驗證腳本
 */
import fs from 'node:fs';
import path from 'node:path';
import { CheatTable } from '../lib/cheat-table';
import { __ROOT_WS } from '../../../__root_ws';

const ctPath = path.join(__ROOT_WS, 'file-ct/snes9x/SF16274_銀河戰國群雄傳.CT');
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

const byRe = table.findEntries({ re: '技術力' });
console.log('[8] findEntries re 技術力:', byRe.success && `${byRe.total}/${byRe.returned}`);

const byAddr = table.findEntries({ addr: '"snes9x-x64.exe"+412C04+0x7E1B92' });
console.log('[9] findEntries addr:', byAddr.success && `${byAddr.total} -> ${byAddr.records[0]?.description}`);

const byTop = table.findEntries({ parentId: -1 });
console.log('[10] findEntries parentId=-1 (top):', byTop.success && byTop.total);

const byParent = table.findEntries({ parentId: group?.numericId });
console.log('[11] findEntries parentId=group:', byParent.success && `${byParent.total} -> ${byParent.records.map(r => r.description).join(', ')}`);

const byFn = table.findEntries({ fn: (e, d) => d.includes('體') && e.variableType === '2 Bytes', limit: 5 });
console.log('[12] findEntries fn+limit:', byFn.success && `${byFn.total}/${byFn.returned}`);

const byAll = table.findEntries({ re: '技術力', parentId: -1 });
console.log('[13] findEntries re+parentId AND:', byAll.success && byAll.total);

const noCond = table.findEntries({});
console.log('[14] empty query rejected:', !noCond.success && noCond.error_code);

const fnErr = table.findEntries({ fn: () => { throw new Error('boom') } });
console.log('[15] fn throw -> FN_ERROR:', !fnErr.success && fnErr.error_code);

const badRe = table.findEntries({ re: '(' });
console.log('[16] invalid re rejected:', !badRe.success && badRe.error_code);

if (!same || top.length === 0 || !group || !leaf
	|| !byRe.success || byRe.total === 0
	|| !byAddr.success || byAddr.total !== 1
	|| !byTop.success || byTop.total !== top.length
	|| !byParent.success || byParent.total !== group?.children.length
	|| !byFn.success || byFn.returned !== 5 || byFn.total < 5
	|| !byAll.success
	|| noCond.success || fnErr.success || badRe.success)
{
	console.error('FAILED');
	process.exit(1);
}

console.log('OK');
