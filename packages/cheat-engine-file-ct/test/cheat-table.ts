/// <reference types="node" />

/**
 * CheatTable 讀寫驗證腳本
 */
import fs from 'node:fs';
import path from 'node:path';
import { CheatTable } from '../lib/cheat-table';
import { EnumPathWildcard, _isPathQueryResultError } from '../lib/cheat-path';
import { _isEntryQueryResultError } from '../lib/entry-query';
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
console.log('[14] empty query rejected:', _isEntryQueryResultError(noCond) && noCond.error_code);

const fnErr = table.findEntries({ fn: () => { throw new Error('boom') } });
console.log('[15] fn throw -> FN_ERROR:', _isEntryQueryResultError(fnErr) && fnErr.error_code);

const badRe = table.findEntries({ re: '(' });
console.log('[16] invalid re rejected:', _isEntryQueryResultError(badRe) && badRe.error_code);

const p1 = table.findEntryByPath({ steps: [{ text: '或星資訊' }, EnumPathWildcard.SINGLE] });
console.log('[17] path text+*:', p1.success && `${p1.depth} -> ${p1.record.description}`);

const p2 = table.findEntryByPath({ steps: [{ text: '或星資訊' }, EnumPathWildcard.MULTI, { re: '工業力' }] });
console.log('[18] path text+**+re:', p2.success && `${p2.depth} -> ${p2.record.description}`);

const pAll = table.findEntryByPathAll({ steps: [{ re: '技術力' }] });
console.log('[19] path-all re:', pAll.success && `${pAll.total} results`);

const pMiss = table.findEntryByPath({ steps: [{ text: '不存在的條目' }] });
console.log('[20] path NOT_FOUND:', _isPathQueryResultError(pMiss) && pMiss.error_code);

const qText = table.findEntryByPath({ steps: [{ text: '陣營 (?)' }] });
console.log('[21] text with ( ) ? metachars exact:', qText.success && qText.record.description);

const qText2 = table.findEntryByPath({ steps: [{ text: '建造 建有數量 +6 ( 3 bytes ) 最大 999999' }] });
console.log('[22] text with + ( ) metachars exact:', qText2.success && qText2.record.description);

const qAnchored = table.findEntryByPath({ steps: [{ text: '陣營 (' }] });
console.log('[23] partial text not over-matched:', _isPathQueryResultError(qAnchored) && qAnchored.error_code);

const qRe = table.findEntries({ re: '體力 \\(攻方' });
console.log('[24] re treats .+? etc as regex:', qRe.success && `${qRe.total} -> ${qRe.records[0]?.description}`);

const qReDot = table.findEntries({ re: '陣營.' });
console.log('[25] re unescaped . matches one char:', qReDot.success && qReDot.total);

const qReBad = table.findEntries({ re: '陣營 (?)' });
console.log('[26] re unescaped ( ? rejected:', _isEntryQueryResultError(qReBad) && qReBad.error_code);

if (!same || top.length === 0 || !group || !leaf
	|| !byRe.success || byRe.total === 0
	|| !byAddr.success || byAddr.total !== 1
	|| !byTop.success || byTop.total !== top.length
	|| !byParent.success || byParent.total !== group?.children.length
	|| !byFn.success || byFn.returned !== 5 || byFn.total < 5
	|| !byAll.success
	|| noCond.success || fnErr.success || badRe.success
	|| !p1.success || p1.depth !== 2
	|| !p2.success || p2.record.description !== '"工業力 (顯示)"'
	|| !pAll.success || pAll.total !== byRe.total
	|| pMiss.success
	|| !qText.success || qText.record.description !== '"陣營 (?)"'
	|| !qText2.success
	|| qAnchored.success
	|| !qRe.success || qRe.total === 0
	|| !qReDot.success || qReDot.total === 0
	|| qReBad.success)
{
	console.error('FAILED');
	process.exit(1);
}

console.log('OK');
